// Native iOS mpv playback core.
//
// Modeled directly on Plezy's ios/Runner/MpvPlayer/MpvPlayerCore.swift and
// shared/apple/MpvPlayer/MpvPlayerCoreBase.swift (github.com/edde746/plezy,
// GPL-3.0), ported under this app's own GPL-3.0 license -- see repository
// root LICENSE and docs/release/license-notices-checklist.md.
//
// Renders through `vo=avfoundation` + `hwdec=videotoolbox`, handing mpv an
// AVSampleBufferDisplayLayer directly via the `wid` option (mpv's
// vo_avfoundation driver renders straight to that layer), rather than going
// through libmpv's separate render-API embedding path or a Flutter
// texture/CVPixelBuffer bridge. Subtitles are rendered natively (mpv's own
// libass compositing).
//
// Deliberately does NOT set `force-seekable=yes` -- see the macOS core's
// header comment and docs/migration/desktop-libmpv-feasibility.md for why.
//
// Requests EDR (Extended Dynamic Range) rendering on the display layer when
// the source signals HDR (`video-params/sig-peak > 1.0`) -- ported from
// Plezy's `updateEDRMode` (ios/Runner/MpvPlayer/MpvPlayerCore.swift).
// Simplified relative to that reference: no user-facing HDR toggle, since
// this app applies HDR automatically per source everywhere (matching the
// Windows/Linux/tvOS HDR paths). Unlike tvOS, iOS EDR is requested directly
// on the render surface -- no HDMI display-mode switch is needed.

import AVFoundation
import Libmpv
import UIKit

protocol MpvPlayerCoreDelegate: AnyObject {
  func mpvPlayerCore(_ core: MpvPlayerCore, didEmit event: [String: Any])
  /// Picture-in-picture opened or closed (see MpvPipController.onActiveChanged).
  func mpvPlayerCore(_ core: MpvPlayerCore, pictureInPictureActive active: Bool, restored: Bool)
  /// The PiP window's play/pause and skip buttons, for Dart to act on.
  func mpvPlayerCore(_ core: MpvPlayerCore, pictureInPictureSetPlaying playing: Bool)
  func mpvPlayerCore(_ core: MpvPlayerCore, pictureInPictureSkip seconds: Double)
}

final class MpvPlayerCore {
  let viewId: Int
  weak var delegate: MpvPlayerCoreDelegate?

  private var mpv: OpaquePointer?
  private let queue: DispatchQueue
  private var sequence = 0
  private var readyEmitted = false
  private var disposed = false

  // Set once from `attach(to:)` so `updateEDRMode` can toggle EDR on it.
  private weak var videoLayer: AVSampleBufferDisplayLayer?
  private var videoOutputWasConfigured = false

  // Background audio: iOS doesn't let a backgrounded app draw, so while
  // audio keeps playing in the background, video decoding is switched off
  // (`vid=no`) and back on when the app returns. Only then: turning video
  // back on makes a live stream wait for its next keyframe (seconds of
  // black), so a player that's paused in the background (Background audio
  // off) keeps its video. Both flags are only touched on `queue`.
  private var lifecycleObservers: [NSObjectProtocol] = []
  private var inBackground = false
  private var sourceIsLive = false
  private var sourceUri: String?
  // Set while a live stream is reopened on the way back to the foreground;
  // hides that swap's stop/start from Dart, which sees playback carry on.
  private var reopeningLiveStream = false
  private var videoSuspendedForBackground = false
  // Set once in `attach`, before `queue` has any work: no display layer.
  private var audioOnly = false
  // Main thread only; created in `attach`. While PiP shows the video, the
  // background handling below keeps it on. `pictureInPictureActive` is the
  // `queue` copy of its state.
  private var pipController: MpvPipController?
  private var pictureInPictureActive = false

  // Leaving the app with Background audio off pauses from Dart a moment
  // after iOS reports the move; wait that out before deciding.
  private static let backgroundSettleDelay: TimeInterval = 1.0

  init(viewId: Int) {
    self.viewId = viewId
    self.queue = DispatchQueue(label: "m3u_tv.apple_mpv.\(viewId)")
    // A player created in the background (a channel change from the lock
    // screen or CarPlay) missed the notification below. Thinking it's in
    // the foreground, it kept video on, so the layer's decoder was
    // interrupted under a running video output and the picture stalled on
    // return. Created on main, before `queue` has any work.
    inBackground = Self.phoneSceneIsInBackground()
    observeAppLifecycle()
  }

  private static func phoneSceneIsInBackground() -> Bool {
    UIApplication.shared.connectedScenes.contains {
      $0.session.role == .windowApplication && $0.activationState == .background
    }
  }

  // Follows the phone's window scene rather than the app: once CarPlay is
  // connected, the app stays active in its car scene while the phone screen
  // is off, so app-wide background notifications never arrive.
  private func observeAppLifecycle() {
    let center = NotificationCenter.default
    lifecycleObservers = [
      center.addObserver(
        forName: UIScene.didEnterBackgroundNotification,
        object: nil,
        queue: .main
      ) { [weak self] notification in
        guard let self, Self.isPhoneScene(notification) else { return }
        self.queue.async { self.inBackground = true }
        self.queue.asyncAfter(deadline: .now() + Self.backgroundSettleDelay) { [weak self] in
          self?.suspendVideoIfPlayingInBackground()
        }
      },
      center.addObserver(
        forName: UIScene.willEnterForegroundNotification,
        object: nil,
        queue: .main
      ) { [weak self] notification in
        guard let self, Self.isPhoneScene(notification) else { return }
        self.flushVideoLayerIfInterrupted()
        self.queue.async { self.resumeVideoForForeground() }
      },
    ]
  }

  private static func isPhoneScene(_ notification: Notification) -> Bool {
    (notification.object as? UIScene)?.session.role == .windowApplication
  }

  /// iOS interrupts the display layer's decoder while the app is in the
  /// background, and the layer then ignores every new frame (the picture
  /// freezes) until it's flushed. Runs on the way back to the foreground,
  /// while mpv isn't feeding the layer (video off, or paused): flushing under
  /// a running video output stalls mpv until the next pause/play.
  /// Must run on main.
  private func flushVideoLayerIfInterrupted() {
    guard let videoLayer,
          videoLayer.requiresFlushToResumeDecoding || videoLayer.status == .failed else { return }
    videoLayer.flush()
  }

  /// On `queue`. Also called when playback starts while in the background
  /// (Play from the lock screen).
  private func suspendVideoIfPlayingInBackground() {
    guard !audioOnly, inBackground, !pictureInPictureActive, !videoSuspendedForBackground,
          let handle = mpv, !disposed else { return }
    var paused: Int32 = 0
    _ = mpv_get_property(handle, "pause", MPV_FORMAT_FLAG, &paused)
    guard paused == 0 else { return }
    videoSuspendedForBackground = true
    mpv_set_property_string(handle, "vid", "no")
  }

  /// On `queue`.
  private func resumeVideoForForeground() {
    inBackground = false
    guard !audioOnly, let handle = mpv, !disposed else { return }
    if videoSuspendedForBackground {
      videoSuspendedForBackground = false
      mpv_set_property_string(handle, "vid", "auto")
      // On demand, mpv refills the video it skipped by seeking. Live can't:
      // its buffer was read ahead with audio only, so the video restarts
      // that far ahead of playback and sits on one frame for as long as the
      // buffer is (10s+ on IPTV). Dropping that buffer isn't enough either:
      // the open connection only delivers in real time, so playback runs dry
      // a second later and waits out the live rebuffer. A fresh connection
      // gets the server's initial burst, so reopening starts like a channel
      // change does.
      if sourceIsLive, let uri = sourceUri {
        reopeningLiveStream = true
        command(handle, ["loadfile", uri, "replace"])
      }
      return
    }
    // A paused player kept its video, but the flush on the way back cleared
    // the frame on screen: redraw it rather than show black until play
    // (Plezy's `forceDraw`). Turning video back on above redraws by itself.
    var paused: Int32 = 0
    _ = mpv_get_property(handle, "pause", MPV_FORMAT_FLAG, &paused)
    if paused != 0 {
      command(handle, ["seek", "0", "relative+exact"])
    }
  }

  /// Creates and initializes the mpv handle, targeting `displayLayer` as the
  /// render surface, or with no video at all when it's nil (CarPlay, which
  /// plays audio with no phone screen to draw on). Must be called once,
  /// before `load`.
  func attach(to displayLayer: AVSampleBufferDisplayLayer?) {
    audioOnly = displayLayer == nil
    let carConnected = UIApplication.shared.connectedScenes.contains {
      $0.session.role == .carTemplateApplication
    }
    if let displayLayer {
      self.videoLayer = displayLayer
      setUpPictureInPicture(on: displayLayer)
    }
    queue.async { [weak self] in
      guard let self, self.mpv == nil else { return }

      guard let handle = mpv_create() else {
        self.emitError(message: "mpv_create failed", code: "backend_unavailable")
        return
      }
      self.mpv = handle

      if let displayLayer {
        var layerPointer = Int64(
          bitPattern: UInt64(UInt(bitPattern: Unmanaged.passUnretained(displayLayer).toOpaque()))
        )
        mpv_set_option(handle, "wid", MPV_FORMAT_INT64, &layerPointer)
      } else {
        // Video is never decoded, so the live keyframe wait and the
        // background handling above don't apply.
        mpv_set_option_string(handle, "vid", "no")
      }

      // Must be set before mpv_initialize -- Plezy's tvOS core notes this
      // ordering avoids a freeze on player exit specific to this VO; iOS
      // shares the same avfoundation VO so it shares the same requirement.
      mpv_set_option_string(handle, "avfoundation-composite-osd", "yes")
      mpv_set_option_string(handle, "vo", "avfoundation")
      // mpv's default title expands media-title on every OSD update, to name
      // a window and audio stream nothing here uses: a constant one saves
      // about 2% of player CPU. macOS keeps the default.
      mpv_set_option_string(handle, "title", "mpv")
      // Host-clock presentation, as on tvOS: samples carry mpv's scheduled
      // display time against a clock that only moves forward, so seeks and
      // audio-clock drift never reach the display layer's timebase. iOS
      // defaults to media time (Plezy 5f644f17f).
      mpv_set_option_string(handle, "avfoundation-presentation", "host")
      mpv_set_option_string(handle, "hwdec", "videotoolbox")
      mpv_set_option_string(handle, "hwdec-codecs", "all")
      mpv_set_option_string(handle, "hwdec-software-fallback", "yes")
      mpv_set_option_string(handle, "keep-open", "yes")
      mpv_set_option_string(handle, "vd-lavc-dr", "yes")
      // AVFoundation output first: mpv's default, ao_audiounit, sizes its
      // output from the route's hardware channels, and AirPods report 2 even
      // with Spatial Audio, so every 5.1/7.1 source was folded to stereo.
      // AVSampleBufferAudioRenderer takes the decoder's full layout, which
      // the system spatializes. audiounit stays as the fallback if it fails
      // to open (Plezy f1708dd6e).
      // audiounit while CarPlay is connected (and for CarPlay's audio-only
      // core): the AVFoundation output stalled every second or so playing to
      // the car (playback kept flipping between buffering and playing), and
      // the car has no use for Spatial Audio. Chosen when the player is
      // created, so a car connecting mid-stream applies from the next one.
      mpv_set_option_string(handle, "ao", audioOnly || carConnected ? "audiounit" : "avfoundation,audiounit")
      // Without it ao_audiounit sets the audio session to mix with other
      // apps, and a mixing app can't be the Now Playing app: CarPlay and the
      // lock screen showed nothing and stopped passing on their buttons.
      // ao_avfoundation never mixes; this keeps its audiounit fallback the same.
      mpv_set_option_string(handle, "audio-exclusive", "yes")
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
        ("vo-configured", MPV_FORMAT_FLAG),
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
      // CarPlay's player has no screen to show what went wrong: mpv's own
      // warnings go to the device log.
      if displayLayer == nil {
        mpv_request_log_messages(handle, "warn")
      }
    }
  }

  /// Whether leaving the app moves this player into picture-in-picture.
  /// Main thread.
  func setAutoPictureInPicture(_ enabled: Bool) {
    pipController?.setAutomaticStart(enabled)
  }

  private func setUpPictureInPicture(on displayLayer: AVSampleBufferDisplayLayer) {
    guard MpvPipController.isSupported else { return }
    let pip = MpvPipController(layer: displayLayer)
    pip.isPlaying = { [weak self] in self?.pipPlaybackState().playing ?? false }
    pip.duration = { [weak self] in
      guard let self else { return 0 }
      let state = self.pipPlaybackState()
      return state.live ? 0 : state.duration
    }
    pip.position = { [weak self] in self?.pipPlaybackState().position ?? 0 }
    pip.onActiveChanged = { [weak self] active, restored in
      guard let self else { return }
      self.queue.async {
        self.pictureInPictureActive = active
        // Closed with the app still in the background: from here on it's an
        // ordinary background, so video goes off once Dart has had its say
        // (it pauses when Background audio is off).
        if !active && !restored && self.inBackground {
          self.queue.asyncAfter(deadline: .now() + Self.backgroundSettleDelay) { [weak self] in
            self?.suspendVideoIfPlayingInBackground()
          }
        }
      }
      self.delegate?.mpvPlayerCore(self, pictureInPictureActive: active, restored: restored)
    }
    pip.onSetPlaying = { [weak self] playing in
      guard let self else { return }
      self.delegate?.mpvPlayerCore(self, pictureInPictureSetPlaying: playing)
    }
    pip.onSkip = { [weak self] seconds in
      guard let self else { return }
      self.delegate?.mpvPlayerCore(self, pictureInPictureSkip: seconds)
    }
    pipController = pip
  }

  // What AVKit's PiP callbacks read. They arrive on main, which must never
  // wait on mpv: while a stream opens, mpv's video output waits on main to
  // set up the layer, so blocking main on mpv deadlocks the app. Filled from
  // mpv's own property-change events on `queue` instead.
  private let pipStateLock = NSLock()
  private var pipPaused = true
  private var pipPosition: Double = 0
  private var pipDuration: Double = 0
  private var pipLive = false

  private func pipPlaybackState() -> (playing: Bool, position: Double, duration: Double, live: Bool) {
    pipStateLock.lock()
    defer { pipStateLock.unlock() }
    return (!pipPaused, pipPosition, pipDuration, pipLive)
  }

  /// On `queue`, from a property-change event.
  private func cachePipProperty(_ event: mpv_event) {
    guard let data = event.data else { return }
    let property = data.assumingMemoryBound(to: mpv_event_property.self).pointee
    guard let value = property.data else { return }
    pipStateLock.lock()
    defer { pipStateLock.unlock() }
    switch event.reply_userdata {
    case Self.timePosPropertyIndex where property.format == MPV_FORMAT_DOUBLE:
      pipPosition = value.load(as: Double.self)
    case Self.durationPropertyIndex where property.format == MPV_FORMAT_DOUBLE:
      pipDuration = value.load(as: Double.self)
    case Self.pausePropertyIndex where property.format == MPV_FORMAT_FLAG:
      pipPaused = value.load(as: Int32.self) != 0
    default:
      break
    }
  }

  private func resetPipState(live: Bool) {
    pipStateLock.lock()
    defer { pipStateLock.unlock() }
    pipPosition = 0
    pipDuration = 0
    pipLive = live
  }

  private func invalidatePictureInPicture() {
    DispatchQueue.main.async { [weak self] in
      self?.pipController?.invalidatePlaybackState()
    }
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
    prebufferLive: Bool = false
  ) {
    pipController?.setLive(isLive)
    resetPipState(live: isLive)
    queue.async { [weak self] in
      guard let self, let handle = self.mpv else { return }
      self.readyEmitted = false
      self.sourceIsLive = isLive
      self.sourceUri = uri
      self.reopeningLiveStream = false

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

  /// `completion` fires only once `mpv_terminate_destroy` has actually
  /// finished -- that call blocks until mpv's internal render thread has
  /// stopped touching the `AVSampleBufferDisplayLayer` handed to it via
  /// `wid` (an unretained pointer -- `Unmanaged.passUnretained` -- so ARC
  /// has no idea mpv still needs it alive). If the plugin's `dispose`
  /// method-channel call resolved before mpv actually stopped, Dart could
  /// tear down the platform view -- deallocating that layer -- while mpv's
  /// render thread was still mid-write to it: a use-after-free that
  /// reliably crashes with EXC_BAD_ACCESS on stop. Mirrors the tvOS core's
  /// `dispose(completion:)`, which macOS/iOS shared this exact crash class
  /// with before being fixed.
  func dispose(completion: @escaping () -> Void) {
    pipController?.teardown()
    pipController = nil
    for observer in lifecycleObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    lifecycleObservers = []
    // Captures `self` strongly, deliberately -- not `[weak self]`. mpv holds
    // an *unretained* raw pointer to this instance (`wid`, and the wakeup
    // callback below via `Unmanaged.passUnretained`) for as long as the mpv
    // handle is alive, and can call into it from its own internal thread at
    // any time until `mpv_terminate_destroy` actually unregisters it. If
    // this instance's only strong reference (MpvPlayerPlugin's `cores`
    // entry) were dropped before this block runs, ARC could deallocate it
    // while mpv still holds that raw pointer -- an EXC_BAD_ACCESS in the
    // wakeup callback's `Unmanaged...takeUnretainedValue()`. Capturing
    // `self` here keeps it alive for the full duration of teardown.
    queue.async {
      guard let handle = self.mpv, !self.disposed else {
        DispatchQueue.main.async { completion() }
        return
      }
      self.disposed = true
      mpv_set_wakeup_callback(handle, nil, nil)
      mpv_terminate_destroy(handle)
      self.mpv = nil
      DispatchQueue.main.async { completion() }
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
      if reopeningLiveStream { return }
      emit(kind: "START_FILE", extra: [:])
    case MPV_EVENT_FILE_LOADED:
      reopeningLiveStream = false
      readyEmitted = true
      emit(kind: "FILE_LOADED", extra: snapshot(includeTracks: true))
    case MPV_EVENT_PLAYBACK_RESTART:
      invalidatePictureInPicture()
      DispatchQueue.main.async { [weak self] in self?.pipController?.seekFinished() }
      emit(kind: "PLAYBACK_RESTART", extra: snapshot(includeTracks: true))
    case MPV_EVENT_PROPERTY_CHANGE:
      cachePipProperty(event)
      if event.reply_userdata == Self.pausePropertyIndex {
        suspendVideoIfPlayingInBackground()
        invalidatePictureInPicture()
      }
      if event.reply_userdata == Self.voConfiguredPropertyIndex {
        var configured: Int32 = 0
        if let handle = mpv { _ = mpv_get_property(handle, "vo-configured", MPV_FORMAT_FLAG, &configured) }
        let voConfigured = configured != 0
        DispatchQueue.main.async { [weak self] in self?.updateVideoLayerVisibility(voConfigured: voConfigured) }
      }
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
        if endFile.reason == MPV_END_FILE_REASON_STOP && reopeningLiveStream {
          return
        }
        if endFile.reason == MPV_END_FILE_REASON_ERROR {
          reopeningLiveStream = false
          let message = String(cString: mpv_error_string(endFile.error))
          emitError(message: message, code: "apple-mpv-error")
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
    case MPV_EVENT_LOG_MESSAGE:
      if let message = event.data?.assumingMemoryBound(to: mpv_event_log_message.self).pointee {
        let prefix = message.prefix.map { String(cString: $0) } ?? "mpv"
        let text = message.text.map { String(cString: $0) } ?? ""
        NSLog("[mpv/%@] %@", prefix, text.trimmingCharacters(in: .newlines))
      }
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
  private static let timePosPropertyIndex: UInt64 = 0
  private static let durationPropertyIndex: UInt64 = 1
  private static let pausePropertyIndex: UInt64 = 2
  private static let sigPeakPropertyIndex: UInt64 = 10

  /// Index of `vo-configured` in the `observed` array in `attach(to:)`.
  private static let voConfiguredPropertyIndex: UInt64 = 11

  /// mpv keeps the last image on the layer when it closes its video output
  /// (mpv-build 0502a36: removing a displayed image can freeze the display)
  /// and leaves hiding it to us. Without this, an audio-only file after a
  /// video one keeps showing the old picture. Hidden only after a first video
  /// output, so the view stays black until then. Must run on main.
  private func updateVideoLayerVisibility(voConfigured: Bool) {
    if voConfigured { videoOutputWasConfigured = true }
    guard let videoLayer, videoOutputWasConfigured else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    videoLayer.isHidden = !voConfigured
    CATransaction.commit()
  }

  /// Toggles EDR rendering on the display layer based on the source's HDR
  /// peak signal. Must run on main (layer property mutation). Ported from
  /// Plezy's `updateEDRMode` -- see file header for what was left out.
  private func updateEDRMode(sigPeak: Double) {
    guard let videoLayer else { return }

    let shouldEnableEDR = sigPeak > 1.0
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if #available(iOS 26.0, *) {
      videoLayer.preferredDynamicRange = shouldEnableEDR ? .high : .standard
    } else if #available(iOS 17.0, *) {
      videoLayer.wantsExtendedDynamicRangeContent = shouldEnableEDR
    }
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
        default:
          break
        }
      }

      guard let id, let type, type == "audio" || type == "sub" else { continue }
      tracks.append([
        "id": id,
        "type": type,
        "label": title ?? lang ?? "Track \(id)",
        "language": lang as Any,
      ])
    }
    return tracks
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
