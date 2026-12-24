// Native macOS mpv playback core.
//
// Modeled directly on Plezy's macos/Runner/MpvPlayer/MpvPlayerCore.swift and
// shared/apple/MpvPlayer/MpvPlayerCoreBase.swift (github.com/edde746/plezy,
// GPL-3.0), ported under this app's own GPL-3.0 license -- see repository
// root LICENSE and docs/release/license-notices-checklist.md.
//
// Renders through `vo=gpu-next` + `gpu-context=moltenvk` +
// `hwdec=videotoolbox`, handing mpv the NSView's layer directly via the
// `wid` option so mpv owns and draws into that surface itself, rather than
// going through libmpv's separate render-API embedding path or a Flutter
// texture/CVPixelBuffer bridge. Subtitles are rendered natively (mpv's own
// libass compositing, baked into the gpu-next/libplacebo output).
//
// Deliberately does NOT set `force-seekable=yes` -- that option caused a
// 900% CPU spike (full-stream probing) in a prior, reverted macOS prototype.
// See docs/migration/desktop-libmpv-feasibility.md, "macOS: not planned",
// for that history.
//
// Requests EDR (Extended Dynamic Range) rendering on the Metal layer when
// the source signals HDR (`video-params/sig-peak > 1.0`) and this display
// actually supports it -- ported from Plezy's `updateEDRMode`
// (macos/Runner/MpvPlayer/MpvPlayerCore.swift). Simplified relative to that
// reference: no user-facing HDR toggle, since this app applies HDR
// automatically per source everywhere (matching the Windows/Linux/tvOS HDR
// paths).

import AppKit
import Libmpv

protocol MpvPlayerCoreDelegate: AnyObject {
  func mpvPlayerCore(_ core: MpvPlayerCore, didEmit event: [String: Any])
}

/// MoltenVK's `vkCreateMetalSurfaceEXT` (`MVKSurface::initLayer`) requires an
/// actual `CAMetalLayer` -- handing mpv a plain `NSView`-backed layer via
/// `wid` crashes inside MoltenVK trying to treat it as one. Ported from
/// Plezy's `MpvMetalLayer` (shared/apple/MpvPlayer/MpvPlayerCoreBase.swift).
final class MpvMetalLayer: CAMetalLayer {
  // MoltenVK can write a 1x1 drawable size while it rebuilds the swapchain;
  // the moltenvk context polls drawableSize every frame, so accepting it
  // resizes mpv to 1x1 and back - a swapchain rebuild loop that shows as
  // flicker. Rejecting <= 1 (not just 0) is the actual workaround from
  // https://github.com/mpv-player/mpv/pull/13651, as upstream mpv and Plezy
  // apply it.
  override var drawableSize: CGSize {
    get { super.drawableSize }
    set {
      guard Int(newValue.width) > 1, Int(newValue.height) > 1 else { return }
      super.drawableSize = newValue
    }
  }

  // MoltenVK sets this from libmpv's VO thread when it tags the layer for the
  // negotiated swapchain colorspace. Core Animation layer state written off
  // the main thread is unsafe, and the screen only enters EDR mode for a
  // main-thread write, so marshal it there (as Plezy does).
  override var wantsExtendedDynamicRangeContent: Bool {
    get { super.wantsExtendedDynamicRangeContent }
    set {
      if Thread.isMainThread {
        super.wantsExtendedDynamicRangeContent = newValue
      } else {
        DispatchQueue.main.async {
          super.wantsExtendedDynamicRangeContent = newValue
        }
      }
    }
  }
}

final class MpvPlayerCore {
  let viewId: Int
  weak var delegate: MpvPlayerCoreDelegate?

  private var mpv: OpaquePointer?
  private let queue: DispatchQueue
  private var sequence = 0
  private var readyEmitted = false
  private var disposed = false
  private var metalLayer: MpvMetalLayer?
  private var frameObserver: NSObjectProtocol?
  private var windowObservers: [NSObjectProtocol] = []
  private weak var observedWindow: NSWindow?

  // Set once from `attach(to:)` so `updateEDRMode` can check the actual
  // display's EDR headroom via `hostView.window?.screen`.
  private weak var hostView: NSView?

  init(viewId: Int) {
    self.viewId = viewId
    self.queue = DispatchQueue(label: "m3u_tv.mac_mpv.\(viewId)")
  }

  /// Creates and initializes the mpv handle, targeting a `CAMetalLayer`
  /// inserted into `view`'s layer as the render surface. Must be called
  /// once, before `load`.
  func attach(to view: NSView) {
    // Layer/view mutation is AppKit UI work and must happen on the main
    // thread -- everything else below is safe to do on the mpv queue.
    self.hostView = view
    view.wantsLayer = true
    let metalLayer = MpvMetalLayer()
    metalLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
    view.layer?.addSublayer(metalLayer)
    self.metalLayer = metalLayer

    // `CAMetalLayer.drawableSize` is independent of `frame`/`bounds` and is
    // never synced by AppKit automatically. The `AppKitView` is also
    // created with `frame: .zero` before Flutter lays it out (see
    // MpvPlayerPlatformView.swift), so the size at `attach()` time is not
    // yet the real one either -- track every subsequent frame change so
    // libplacebo's swapchain gets a real drawable size once layout
    // actually happens. Without this, `vo/gpu-next` silently fails its
    // `reconfig` (drawable size 0x0) and mpv drops the video track
    // entirely, falling back to audio-only playback with a black screen.
    view.postsFrameChangedNotifications = true
    updateMetalLayerGeometry(metalLayer, for: view)
    frameObserver = NotificationCenter.default.addObserver(
      forName: NSView.frameDidChangeNotification,
      object: view,
      queue: .main
    ) { [weak self] _ in
      self?.syncGeometry()
    }
    // The view has no window at creation, and fullscreen moves the window into
    // its own Space and can change its screen and backing scale. Re-sync on
    // all of those rather than relying only on frame-change notifications,
    // which can stop short of the final fullscreen size. Mirrors Plezy's
    // windowDidEnterFullScreen/windowDidExitFullScreen -> updateFrame().
    (view as? MpvPlayerNSView)?.onWindowOrScaleChange = { [weak self] in
      self?.observeHostWindow()
      self?.syncGeometry()
    }
    observeHostWindow()

    queue.async { [weak self] in
      guard let self, self.mpv == nil else { return }

      guard let handle = mpv_create() else {
        self.emitError(message: "mpv_create failed", code: "backend_unavailable")
        return
      }
      self.mpv = handle

      var layerPointer = Int64(bitPattern: UInt64(UInt(bitPattern: Unmanaged.passUnretained(metalLayer).toOpaque())))
      mpv_set_option(handle, "wid", MPV_FORMAT_INT64, &layerPointer)

      mpv_set_option_string(handle, "vo", "gpu-next")
      mpv_set_option_string(handle, "gpu-context", "moltenvk")
      mpv_set_option_string(handle, "hwdec", "videotoolbox")
      mpv_set_option_string(handle, "hwdec-codecs", "all")
      mpv_set_option_string(handle, "hwdec-software-fallback", "yes")
      mpv_set_option_string(handle, "keep-open", "yes")
      mpv_set_option_string(handle, "vd-lavc-dr", "yes")
      // `fuzzy` auto-loads sidecar subtitle files (`.srt`/`.vtt`) next to a
      // local/network URI whose filename fuzzily matches, in addition to
      // whatever `sub-add` calls `load(subtitles:)` issues explicitly below.
      mpv_set_option_string(handle, "sub-auto", "fuzzy")
      // This app only ever plays direct/proxy/server URLs, never generic
      // web pages, and never bundles a youtube-dl/yt-dlp binary -- mpv's
      // built-in ytdl_hook script would otherwise try (and fail to find)
      // one on every URL load, surfacing as an opaque "ytdl_hook:
      // youtube-dl failed: not found or not enough permissions" end-file
      // error even for plain local/network media.
      mpv_set_option_string(handle, "ytdl", "no")
      // This app owns 100% of the playback UI in Flutter, so none of mpv's
      // built-in Lua scripts (osc.lua, console.lua, stats.lua, ytdl_hook.lua,
      // etc.) are needed. NOTE: this does NOT stop them from loading --
      // ytdl_hook.lua in particular is loaded unconditionally by libmpv
      // 0.41's player/scripting.c regardless of this option -- it only
      // covers scripts autoloaded from config script directories. Real fix
      // for the resulting Apple Silicon JIT crash is the
      // `disable-executable-page-protection` entitlement (see
      // macos/Runner/Release.entitlements); this is left set as-is since it
      // does no harm and covers any scripts a user config directory might
      // introduce.
      mpv_set_option_string(handle, "load-scripts", "no")
      // Deliberately no `force-seekable` -- see file header.

      let observed: [(String, mpv_format)] = [
        ("time-pos", MPV_FORMAT_DOUBLE),
        ("duration", MPV_FORMAT_DOUBLE),
        ("pause", MPV_FORMAT_FLAG),
        ("core-idle", MPV_FORMAT_FLAG),
        ("eof-reached", MPV_FORMAT_FLAG),
        ("speed", MPV_FORMAT_DOUBLE),
        ("aid", MPV_FORMAT_STRING),
        ("sid", MPV_FORMAT_STRING),
        ("track-list", MPV_FORMAT_NODE),
        ("video-params/aspect", MPV_FORMAT_DOUBLE),
        // EDR input -- appended rather than interleaved so the indices
        // above (relied on by trackRelatedPropertyIndices) don't shift.
        ("video-params/sig-peak", MPV_FORMAT_DOUBLE),
      ]
      for (index, entry) in observed.enumerated() {
        mpv_observe_property(handle, UInt64(index), entry.0, entry.1)
      }

      let context = Unmanaged.passUnretained(self).toOpaque()
      mpv_set_wakeup_callback(handle, { context in
        guard let context else { return }
        let core = Unmanaged<MpvPlayerCore>.fromOpaque(context).takeUnretainedValue()
        core.queue.async { core.drainEvents() }
      }, context)

      let result = mpv_initialize(handle)
      if result < 0 {
        self.emitError(message: "mpv_initialize failed (\(result))", code: "backend_unavailable")
        mpv_terminate_destroy(handle)
        self.mpv = nil
        return
      }
    }
  }

  private func syncGeometry() {
    guard let view = hostView, let metalLayer else { return }
    updateMetalLayerGeometry(metalLayer, for: view)
  }

  /// Watches the window the view currently lives in. Called again whenever
  /// the view moves to another window (or out of one), so the observers never
  /// point at a stale window.
  private func observeHostWindow() {
    let window = hostView?.window
    if window === observedWindow { return }
    removeWindowObservers()
    observedWindow = window
    guard let window else { return }
    let names: [Notification.Name] = [
      NSWindow.didEnterFullScreenNotification,
      NSWindow.didExitFullScreenNotification,
      NSWindow.didChangeBackingPropertiesNotification,
      NSWindow.didChangeScreenNotification,
      NSWindow.didEndLiveResizeNotification,
    ]
    windowObservers = names.map { name in
      NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) {
        [weak self] _ in
        self?.syncGeometry()
      }
    }
  }

  private func removeWindowObservers() {
    for observer in windowObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    windowObservers = []
    observedWindow = nil
  }

  private func updateMetalLayerGeometry(_ metalLayer: MpvMetalLayer, for view: NSView) {
    let scale = view.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
    // A sublayer's frame is implicitly animated by Core Animation (~0.25s),
    // while drawableSize applies at once. During the fullscreen animation's
    // stream of resizes that left mpv's swapchain rendering into a layer
    // whose on-screen size lagged its drawable: stretched or frozen video and
    // swapchain churn going in and out of fullscreen. Apply both atomically,
    // as Plezy's `withoutLayerAnimations` does.
    //
    // Only writes what actually changed: this runs on every frame-change
    // notification of the platform view (plus window/scale events), and
    // re-asserting identical geometry on the live swapchain's layer gives
    // MoltenVK reason to treat the surface as changed and rebuild it.
    //
    // The view is sized by Flutter's AspectRatio, so its bounds are usually
    // fractional (1493pt wide at 16:9 is 839.81pt tall). Swapchain extents
    // are whole pixels, and MoltenVK reports the surface suboptimal - forcing
    // a rebuild on every present - whenever drawableSize differs from the
    // layer's bounds x contentsScale. Snap the drawable to whole pixels and
    // size the layer to exactly that, so the two always agree.
    let bounds = view.bounds
    let drawableSize = CGSize(
      width: (bounds.width * scale).rounded(),
      height: (bounds.height * scale).rounded()
    )
    let frame = CGRect(
      origin: bounds.origin,
      size: CGSize(width: drawableSize.width / scale, height: drawableSize.height / scale)
    )
    guard
      metalLayer.frame != frame
        || metalLayer.contentsScale != scale
        || metalLayer.drawableSize != drawableSize
    else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if metalLayer.frame != frame { metalLayer.frame = frame }
    if metalLayer.contentsScale != scale { metalLayer.contentsScale = scale }
    if metalLayer.drawableSize != drawableSize { metalLayer.drawableSize = drawableSize }
    CATransaction.commit()
  }

  func load(
    uri: String,
    title: String?,
    startPositionMs: Int,
    isLive: Bool,
    isCatchup: Bool,
    isGrowing: Bool,
    userAgent: String?,
    headers: [String: String]?,
    externalSubtitles: [(uri: String, title: String?, language: String?)] = [],
    deinterlace: Bool = false,
    prebufferLive: Bool = false,
    surroundSound: Bool = false,
    audioPassthrough: Bool = false
  ) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      self.readyEmitted = false

      // Set on every load, like the options below: this handle persists across loads, so
      // a stream without its own headers or user agent must not inherit the previous
      // stream's (an AIOStreams proxy's headers can carry credentials). `libmpv` is mpv's
      // own default user agent.
      mpv_set_option_string(handle, "user-agent", userAgent.flatMap { $0.isEmpty ? nil : $0 } ?? "libmpv")
      // Live sources get a larger demuxer probe budget -- ffmpeg's default
      // analyzeduration/probesize can be too tight for a live MPEG-TS/HLS
      // stream under network jitter (VPN hops, slow first-byte), especially
      // at higher (UHD) bitrates: "No format found, try lowering probescore
      // or forcing the format" is ffmpeg giving up before enough consistent
      // data arrived, not a real format mismatch. Deliberately not forcing
      // demuxer-lavf-format -- live sources vary (raw MPEG-TS vs real HLS
      // depending on the server/proxy setup), so this only widens ffmpeg's
      // own auto-probe window rather than assuming a container. Always set
      // explicitly (not just when live) -- this mpv handle persists across
      // every load (see `attach(to:)`), so a live-set override must not leak
      // into a subsequent VOD/Series load on the same handle; the non-live
      // values match ffmpeg's own stock defaults, so this is a no-op for
      // VOD, not a behavior change.
      mpv_set_option_string(handle, "demuxer-lavf-analyzeduration", isLive ? "10" : "5")
      mpv_set_option_string(handle, "demuxer-lavf-probesize", isLive ? "10000000" : "5000000")
      // A catchup timeline comes from the EPG, not the file, so skip FFmpeg reading the end
      // of the file to estimate its duration, and let the probe rewind inside a larger
      // stream buffer: a catchup open then costs one request to the provider instead of
      // three. Reset for every other load, since this handle persists across loads.
      // An unfinished recording's playlist opens at its first segment: FFmpeg joins one near
      // the end by default, and then maps seeks from there instead of from the start.
      mpv_set_option_string(
        handle, "demuxer-lavf-o",
        isCatchup ? "skip_estimate_duration_from_pts=1" : isGrowing ? "live_start_index=0" : "")
      mpv_set_option_string(handle, "stream-buffer-size", isCatchup ? "4MiB" : "128KiB")
      // The Deinterlace setting: `auto` filters only frames flagged interlaced. Set on
      // every load, since this handle persists across loads.
      mpv_set_option_string(handle, "deinterlace", deinterlace ? "auto" : "no")
      // The Surround Sound setting: mpv's default `auto-safe` keeps a 5.1 mix at stereo
      // on most HDMI outputs, so ask for 5.1 PCM and fall back to stereo. Passthrough
      // sends AC-3 and DTS undecoded, the two formats macOS can hand to an HDMI receiver;
      // E-AC-3 and TrueHD still decode to PCM. Set on every load, with mpv's defaults
      // when off, since this handle persists across loads.
      mpv_set_option_string(handle, "audio-channels", surroundSound ? "5.1,stereo" : "auto-safe")
      mpv_set_option_string(handle, "audio-spdif", surroundSound && audioPassthrough ? "ac3,dts" : "")
      // A live stream arrives at 1x, so mpv's default of resuming a stall once 1 s is
      // buffered rides the live edge and stalls again on the next late segment. Resume
      // with 6 s buffered instead (Plezy d74d3dafe). The Buffer Live Streams setting
      // also holds the first frame until then, which costs that wait on every channel
      // change. Set on every load, since this handle persists across loads.
      mpv_set_option_string(handle, "cache-pause-wait", isLive ? "6" : "1")
      mpv_set_option_string(handle, "cache-pause-initial", isLive && prebufferLive ? "yes" : "no")
      let headerString = (headers ?? [:]).map { "\($0.key): \($0.value)" }.joined(separator: ",")
      mpv_set_option_string(handle, "http-header-fields", headerString)

      var args: [String?] = ["loadfile", uri, "replace"]
      if startPositionMs > 0 {
        args.append("0")
        args.append("start=\(startPositionMs / 1000)")
      }
      self.command(handle, args.compactMap { $0 })

      // Queued right after `loadfile` -- mpv processes commands in order, so
      // each sidecar subtitle is attached to the file that was just queued
      // rather than whatever was previously playing.
      for subtitle in externalSubtitles {
        var subArgs = ["sub-add", subtitle.uri, "auto"]
        if let title = subtitle.title, !title.isEmpty {
          subArgs.append(title)
          if let language = subtitle.language, !language.isEmpty {
            subArgs.append(language)
          }
        }
        self.command(handle, subArgs)
      }
    }
  }

  func play() {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      mpv_set_property_string(handle, "pause", "no")
    }
  }

  func pause() {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      mpv_set_property_string(handle, "pause", "yes")
    }
  }

  func seek(positionMs: Int) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      self.command(handle, ["seek", String(Double(positionMs) / 1000.0), "absolute"])
    }
  }

  /// mpv's demuxer cache state, as JSON. Its `seekable-ranges` are the positions a seek
  /// reaches without fetching more data, which Dart uses to plan catchup seeks.
  func seekWindow(completion: @escaping (String?) -> Void) {
    queue.async { [weak self] in
      var state: String?
      if let self, let handle = self.mpv {
        state = self.stringProperty(handle, "demuxer-cache-state")
      }
      DispatchQueue.main.async { completion(state) }
    }
  }

  func stop() {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      self.command(handle, ["stop"])
    }
  }

  func setAudioTrack(trackId: String?) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      mpv_set_property_string(handle, "aid", trackId ?? "no")
    }
  }

  func setSubtitleTrack(trackId: String?) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      mpv_set_property_string(handle, "sid", trackId ?? "no")
    }
  }

  func addExternalSubtitle(uri: String, title: String?, language: String?) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      var subArgs = ["sub-add", uri, "select"]
      if let title, !title.isEmpty {
        subArgs.append(title)
        if let language, !language.isEmpty {
          subArgs.append(language)
        }
      }
      self.command(handle, subArgs)
    }
  }

  func setPlaybackSpeed(_ speed: Double) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      mpv_set_property_string(handle, "speed", String(speed))
    }
  }

  /// Audio or subtitle sync offset: `audio-delay` or `sub-delay`, in
  /// seconds (positive plays them later). Any other property is ignored.
  func setSyncOffset(_ property: String, seconds: Double) {
    guard property == "audio-delay" || property == "sub-delay",
      seconds.isFinite
    else { return }
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      mpv_set_property_string(handle, property, String(seconds))
    }
  }

  private static let subtitleStyleOptions: Set<String> = [
    "sub-scale", "sub-color", "sub-bold", "sub-outline-color", "sub-outline-size",
    "sub-shadow-offset", "sub-shadow-color", "sub-border-style", "sub-back-color",
    "sub-margin-y",
  ]

  /// The subtitle style, as mpv options by name (`SubtitleStyle.mpvOptions`
  /// on the Dart side). A nil value puts back mpv's own default. Names
  /// outside `subtitleStyleOptions` are ignored.
  func setSubtitleStyle(_ options: [String: String?]) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      for (name, value) in options where Self.subtitleStyleOptions.contains(name) {
        guard let resolved = value ?? Self.defaultOptionValue(handle, name) else { continue }
        mpv_set_property_string(handle, name, resolved)
      }
    }
  }

  private static func defaultOptionValue(_ handle: OpaquePointer, _ name: String) -> String? {
    guard let raw = mpv_get_property_string(handle, "option-info/\(name)/default-value") else {
      return nil
    }
    defer { mpv_free(raw) }
    return String(cString: raw)
  }

  func setVolume(_ volume: Double) {
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      mpv_set_property_string(handle, "volume", String(volume))
    }
  }

  /// `completion` fires only once `mpv_terminate_destroy` has actually
  /// finished -- that call blocks until mpv's internal render thread has
  /// stopped touching the `CAMetalLayer` handed to it via `wid` (an
  /// unretained pointer -- `Unmanaged.passUnretained` -- so ARC has no idea
  /// mpv still needs it alive). If the plugin's `dispose` method-channel
  /// call resolved before mpv actually stopped, Dart could tear down the
  /// platform view -- deallocating that layer -- while mpv's render thread
  /// was still mid-write to it: a use-after-free that reliably crashes with
  /// EXC_BAD_ACCESS on stop. Mirrors the tvOS/iOS cores' `dispose(completion:)`.
  func dispose(completion: @escaping () -> Void) {
    // Deliberately a strong capture, not `[weak self]`: `MpvPlayerPlugin`
    // calls `dispose(completion:)` and only drops its own dictionary entry
    // -- the only other strong reference -- once `completion` fires. A weak
    // capture would let ARC deallocate `self` before this block runs, so
    // `guard let self` would fail silently and
    // `mpv_terminate_destroy`/unregistering the wakeup callback would never
    // happen. mpv's core thread would keep running with its wakeup callback
    // pointing at freed memory, crashing (SIGSEGV) the next time it fires
    // an event. Keeping `self` alive until real teardown completes here is
    // required, not just tidiness.
    queue.async {
      guard let handle = self.mpv, !self.disposed else {
        DispatchQueue.main.async { completion() }
        return
      }
      self.disposed = true
      mpv_set_wakeup_callback(handle, nil, nil)
      mpv_terminate_destroy(handle)
      self.mpv = nil
      DispatchQueue.main.async {
        if let frameObserver = self.frameObserver {
          NotificationCenter.default.removeObserver(frameObserver)
          self.frameObserver = nil
        }
        self.removeWindowObservers()
        (self.hostView as? MpvPlayerNSView)?.onWindowOrScaleChange = nil
        self.metalLayer?.removeFromSuperlayer()
        self.metalLayer = nil
        completion()
      }
    }
  }

  // MARK: - Event pump

  private func drainEvents() {
    guard let handle = mpv, !disposed else { return }
    while true {
      guard let event = mpv_wait_event(handle, 0) else { break }
      if event.pointee.event_id == MPV_EVENT_NONE { break }
      handle_(event: event.pointee)
    }
  }

  private func handle_(event: mpv_event) {
    switch event.event_id {
    case MPV_EVENT_START_FILE:
      emit(kind: "START_FILE", extra: [:])
    case MPV_EVENT_FILE_LOADED:
      readyEmitted = true
      emit(kind: "FILE_LOADED", extra: snapshot(includeTracks: true))
    case MPV_EVENT_PLAYBACK_RESTART:
      emit(kind: "PLAYBACK_RESTART", extra: snapshot(includeTracks: true))
    case MPV_EVENT_PROPERTY_CHANGE:
      if event.reply_userdata == Self.sigPeakPropertyIndex {
        var sigPeak: Double = 0
        if let handle = mpv, mpv_get_property(handle, "video-params/sig-peak", MPV_FORMAT_DOUBLE, &sigPeak) >= 0
        {
          DispatchQueue.main.async { [weak self] in self?.updateEDRMode(sigPeak: sigPeak) }
        }
      }
      if readyEmitted {
        // Most property-change events are `time-pos` ticks (essentially
        // every frame during playback); only re-walk the track list when
        // the property that actually changed is track-related, so a
        // position tick doesn't pay for an mpv_get_property(track-list)
        // NODE walk + Dart-side re-parse dozens of times a second.
        let includeTracks = Self.trackRelatedPropertyIndices.contains(event.reply_userdata)
        emit(kind: "PLAYBACK_RESTART", extra: snapshot(includeTracks: includeTracks))
      }
    case MPV_EVENT_END_FILE:
      if let data = event.data {
        let endFile = data.assumingMemoryBound(to: mpv_event_end_file.self).pointee
        if endFile.reason == MPV_END_FILE_REASON_ERROR {
          let message = String(cString: mpv_error_string(endFile.error))
          emitError(message: message, code: "mac-mpv-error")
          return
        }
        // A `stop` (or quit) ends the current file too, but only a real end
        // of stream is END_FILE, which Dart reads as playback completed. The
        // Windows core makes the same split.
        if endFile.reason == MPV_END_FILE_REASON_STOP {
          emit(kind: "STOP", extra: [:])
          return
        }
        if endFile.reason == MPV_END_FILE_REASON_QUIT {
          emit(kind: "QUIT", extra: [:])
          return
        }
      }
      emit(kind: "END_FILE", extra: [:])
    case MPV_EVENT_IDLE, MPV_EVENT_SHUTDOWN:
      emit(kind: "SHUTDOWN", extra: [:])
    default:
      break
    }
  }

  /// Indices passed to `mpv_observe_property` in `attach(to:)` for
  /// properties whose change should trigger a `track-list` re-walk in
  /// `snapshot(includeTracks:)` -- `aid`, `sid`, `track-list`.
  private static let trackRelatedPropertyIndices: Set<UInt64> = [6, 7, 8]

  /// Index of `video-params/sig-peak` in the `observed` array in `attach(to:)`.
  private static let sigPeakPropertyIndex: UInt64 = 10

  /// Toggles EDR rendering on the Metal layer based on the source's HDR
  /// peak signal and this display's actual EDR headroom. Must run on main
  /// (layer property mutation). Ported from Plezy's `updateEDRMode` -- see
  /// file header for what was left out.
  private func updateEDRMode(sigPeak: Double) {
    guard let metalLayer else { return }

    let screen = hostView?.window?.screen ?? NSScreen.main
    let potentialHeadroom = screen?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1.0
    let shouldEnableEDR = sigPeak > 1.0 && potentialHeadroom > 1.0

    CATransaction.begin()
    CATransaction.setDisableActions(true)
    metalLayer.wantsExtendedDynamicRangeContent = shouldEnableEDR
    CATransaction.commit()
  }

  private func snapshot(includeTracks: Bool) -> [String: Any] {
    guard let handle = mpv else { return [:] }
    var result: [String: Any] = [:]

    var doublePos: Double = 0
    if mpv_get_property(handle, "time-pos", MPV_FORMAT_DOUBLE, &doublePos) >= 0 {
      result["positionMs"] = Int(doublePos * 1000)
    }
    var doubleDur: Double = 0
    if mpv_get_property(handle, "duration", MPV_FORMAT_DOUBLE, &doubleDur) >= 0, doubleDur > 0 {
      result["durationMs"] = Int(doubleDur * 1000)
    }
    var pauseFlag: Int32 = 0
    if mpv_get_property(handle, "pause", MPV_FORMAT_FLAG, &pauseFlag) >= 0 {
      result["paused"] = pauseFlag != 0
    }
    var idleFlag: Int32 = 0
    if mpv_get_property(handle, "core-idle", MPV_FORMAT_FLAG, &idleFlag) >= 0 {
      result["buffering"] = idleFlag != 0 && (result["paused"] as? Bool) != true
    }
    var speed: Double = 1
    if mpv_get_property(handle, "speed", MPV_FORMAT_DOUBLE, &speed) >= 0 {
      result["speed"] = speed
    }
    var aspect: Double = 0
    if mpv_get_property(handle, "video-params/aspect", MPV_FORMAT_DOUBLE, &aspect) >= 0, aspect > 0 {
      result["videoAspectRatio"] = aspect
    }

    if let aid = stringProperty(handle, "aid") {
      result["aid"] = aid
    }
    if let sid = stringProperty(handle, "sid") {
      result["sid"] = sid
    }

    if includeTracks {
      let tracks = trackList(handle)
      result["audioTracks"] = tracks.filter { $0["type"] as? String == "audio" }
        .map { ["id": $0["id"] as Any, "label": $0["label"] as Any, "language": $0["language"] as Any] }
      result["subtitleTracks"] = tracks.filter { $0["type"] as? String == "sub" }
        .map { ["id": $0["id"] as Any, "label": $0["label"] as Any, "language": $0["language"] as Any] }
    }

    return result
  }

  private func stringProperty(_ handle: OpaquePointer, _ name: String) -> String? {
    guard let raw = mpv_get_property_string(handle, name) else { return nil }
    defer { mpv_free(raw) }
    let value = String(cString: raw)
    return value.isEmpty || value == "no" ? nil : value
  }

  private func trackList(_ handle: OpaquePointer) -> [[String: Any]] {
    var node = mpv_node()
    guard mpv_get_property(handle, "track-list", MPV_FORMAT_NODE, &node) >= 0 else { return [] }
    defer { mpv_free_node_contents(&node) }
    guard node.format == MPV_FORMAT_NODE_ARRAY, let list = node.u.list else { return [] }

    var tracks: [[String: Any]] = []
    for i in 0..<Int(list.pointee.num) {
      guard let itemNode = list.pointee.values?[i] else { continue }
      guard itemNode.format == MPV_FORMAT_NODE_MAP, let map = itemNode.u.list else { continue }

      var id: String?
      var type: String?
      var lang: String?
      var title: String?
      var codec: String?
      var channelCount: Int?
      for j in 0..<Int(map.pointee.num) {
        guard let key = map.pointee.keys?[j] else { continue }
        let keyName = String(cString: key)
        let valueNode = map.pointee.values?[j]
        switch keyName {
        case "id":
          if let valueNode, valueNode.format == MPV_FORMAT_INT64 {
            id = String(valueNode.u.int64)
          }
        case "type":
          if let valueNode, valueNode.format == MPV_FORMAT_STRING, let cstr = valueNode.u.string {
            type = String(cString: cstr)
          }
        case "lang":
          if let valueNode, valueNode.format == MPV_FORMAT_STRING, let cstr = valueNode.u.string {
            lang = String(cString: cstr)
          }
        case "title":
          if let valueNode, valueNode.format == MPV_FORMAT_STRING, let cstr = valueNode.u.string {
            title = String(cString: cstr)
          }
        case "codec":
          if let valueNode, valueNode.format == MPV_FORMAT_STRING, let cstr = valueNode.u.string {
            codec = String(cString: cstr)
          }
        case "demux-channel-count":
          if let valueNode, valueNode.format == MPV_FORMAT_INT64, valueNode.u.int64 > 0 {
            channelCount = Int(valueNode.u.int64)
          }
        default:
          break
        }
      }

      guard let id, let type, type == "audio" || type == "sub" else { continue }
      var label = title ?? lang ?? "Track \(id)"
      if type == "audio" {
        let details = [Self.audioCodecName(codec), Self.channelLayoutName(channelCount)]
          .compactMap { $0 }
        if !details.isEmpty { label += " (\(details.joined(separator: " ")))" }
      }
      tracks.append([
        "id": id,
        "type": type,
        "label": label,
        "language": lang as Any,
      ])
    }
    return tracks
  }

  /// Brand names for the codecs a receiver displays, so tracks that share a
  /// language can be told apart in the audio picker.
  private static func audioCodecName(_ codec: String?) -> String? {
    switch codec {
    case nil: return nil
    case "ac3": return "Dolby Digital"
    case "eac3": return "Dolby Digital Plus"
    case "truehd": return "Dolby TrueHD"
    case "dts": return "DTS"
    case let other?: return other.uppercased()
    }
  }

  private static func channelLayoutName(_ channels: Int?) -> String? {
    switch channels {
    case nil: return nil
    case 1: return "Mono"
    case 2: return "Stereo"
    case 6: return "5.1"
    case 8: return "7.1"
    case let count?: return "\(count) ch"
    }
  }

  private func command(_ handle: OpaquePointer, _ args: [String]) {
    var cArgs: [UnsafePointer<CChar>?] = args.map { strdup($0).map { UnsafePointer($0) } }
    cArgs.append(nil)
    _ = mpv_command(handle, &cArgs)
    for pointer in cArgs where pointer != nil {
      free(UnsafeMutableRawPointer(mutating: pointer))
    }
  }

  private func emit(kind: String, extra: [String: Any]) {
    sequence += 1
    var payload: [String: Any] = ["viewId": viewId, "sequence": sequence, "kind": kind]
    payload.merge(extra) { _, new in new }
    delegate?.mpvPlayerCore(self, didEmit: payload)
  }

  private func emitError(message: String, code: String) {
    sequence += 1
    delegate?.mpvPlayerCore(self, didEmit: [
      "viewId": viewId,
      "sequence": sequence,
      "kind": "ERROR",
      "message": message,
      "code": code,
      "recoverable": true,
    ])
  }
}
