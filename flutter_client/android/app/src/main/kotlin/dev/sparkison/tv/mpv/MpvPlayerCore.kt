package dev.sparkison.tv.mpv

import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Surface
import android.view.SurfaceHolder
import android.view.SurfaceView
import dev.sparkison.tv.DeviceMemoryClass
import dev.sparkison.tv.FrameRateManager
import dev.sparkison.tv.PosterOverlay
import dev.sparkison.tv.libmpv.EndFileReason
import dev.sparkison.tv.libmpv.LogLevel
import dev.sparkison.tv.libmpv.MpvEvent
import dev.sparkison.tv.libmpv.MpvException
import dev.sparkison.tv.libmpv.MpvPlayer
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Native Android/Android TV mpv playback core.
 *
 * Modeled on `macos/Runner/MpvPlayer/MpvPlayerCore.swift` and
 * `ios/Runner/MpvPlayer/MpvPlayerCore.swift`, adapted for Android's
 * `SurfaceView`/`Surface` embedding and the `dev.sparkison.tv.libmpv` libmpv
 * Kotlin bindings instead of raw libmpv C calls -- vendored in-project under
 * `android/libmpv/` (imported from the libmpv-android fork,
 * github.com/edde746/libmpv-android, itself based on mpv-android/mpv-android,
 * LGPL/GPL-2.0-or-later) with the native `libmpv`/FFmpeg binaries supplied by
 * the pinned `mpv-build` tarballs, the same approach the open-source Plezy
 * player (github.com/edde746/plezy, GPL-3.0), whose Apple mpv cores this
 * codebase's own Apple backends are modeled on, uses for its own Android
 * core.
 *
 * Renders through `vo=gpu-next,gpu` + `gpu-context=android` +
 * `hwdec=mediacodec-copy`, handing mpv a `Surface` directly via
 * `attachSurface`/`detachSurface` so mpv owns and draws into that surface
 * itself, rather than going through a Flutter texture/SurfaceTexture
 * bridge. Subtitles are rendered natively (mpv's own libass compositing).
 *
 * Each `dev.sparkison.tv.libmpv.MpvPlayer` owns its own native session, and
 * the JNI layer refuses calls and drops callbacks for a session it retired, so
 * a closing core can never touch its successor. [MpvPlayerPlugin] still keeps
 * only one [MpvPlayerCore] attached at a time, closing the previous one first.
 */
class MpvPlayerCore(
    private val viewId: Int,
    private val context: Context,
    private val delegate: MpvPlayerCoreDelegate,
    private val frameRateManager: FrameRateManager,
) {
    interface MpvPlayerCoreDelegate {
        fun mpvPlayerCore(core: MpvPlayerCore, event: Map<String, Any?>)
    }

    // dev.sparkison.tv.libmpv's `suspend fun command()`/`setProperty()`/etc. are not
    // real suspend functions -- they call their blocking native JNI
    // counterpart directly on whatever thread invokes them, with no internal
    // dispatcher hop (see the comment on `MpvPlayer.create` in
    // android/libmpv/ for why that's load-bearing, not incidental). Running
    // this scope on
    // Dispatchers.Main, as this class previously did, meant every mpv
    // command/property/create/attach call -- including `loadfile`, which can
    // block for several seconds opening a slow live stream -- executed
    // directly on the Android UI thread, starving Choreographer (observed as
    // "Skipped N frames!" and visibly janky UI on real Android TV hardware).
    // `limitedParallelism(1)` moves all of that off the UI thread while
    // still confining it to one thread at a time, same as Main was -- other
    // fields in this class (readyEmitted, lastErrorLogText, disposed) are read
    // and written without their own synchronization, relying on exactly that
    // single-threaded assumption; a plain multi-threaded Dispatchers.IO would
    // turn those into real data races between e.g. the event pump and a
    // concurrent load(). [emit]/[emitError] below are the only places that
    // still need to reach the *main* thread specifically (Flutter channel
    // calls require it), and they hop there explicitly via [mainHandler].
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO.limitedParallelism(1))
    private val mainHandler = Handler(Looper.getMainLooper())
    private val mutex = Mutex()
    private var player: MpvPlayer? = null
    private var sequence = 0
    private var readyEmitted = false
    private var disposed = false

    // Surface lifecycle -- see MpvPlaceholderSurface's class doc for why a
    // placeholder exists at all, and this class's own `surfaceCreated`/
    // `surfaceDestroyed`/[refreshVideoOutput]/[handoffDestroyedSurface] for
    // how it's used. All read/written only while holding [mutex], except
    // [pendingSurface] and [videoOutputEpoch] -- both written from the
    // SurfaceHolder.Callback (main thread) and read from inside a
    // mutex-held block on [scope]'s IO thread, hence @Volatile.
    private var placeholder: MpvPlaceholderSurface? = null
    private var placeholderSurface: Surface? = null
    @Volatile private var pendingSurface: Surface? = null
    private var attachedSurface: Surface? = null
    private var hasAttachedSurface = false
    @Volatile private var videoOutputEpoch = 0L

    // The last error-level line mpv logged for the current file, reported with
    // a failed end-file: it names the actual failure (ffmpeg's "HTTP error
    // 404", "No format found, try lowering probescore or forcing the
    // format"), where the end-file's own error string only classifies it.
    // Reliable because the libmpv module delivers a failure's log lines ahead
    // of its end-file, in the same stream (Plezy 89f026b67).
    private var lastErrorLogText: String? = null

    // Dedup so an unrelated VIDEO_RECONFIG (e.g. an audio-only track change)
    // doesn't re-trigger a display-mode switch for the same fps.
    private var lastAppliedFps: Double = 0.0

    // Logs a missing `container-fps` once per load rather than on every
    // VIDEO_RECONFIG -- see [applyFrameRateFromContainer].
    private var reportedMissingFps = false

    // Set fresh on every load() -- see [FrameRateManager]'s class doc; off
    // by default (mirrors the open-source Plezy player's own opt-in
    // Android toggle, `matchContentFrameRate`, default off).
    private var matchDisplayRefreshRate: Boolean = false

    // False while this player is embedded (the EPG guide preview), so
    // browsing the guide never switches the display mode. Set on every
    // load() and by [setAllowDisplayModeChanges]; scope-confined like
    // [matchDisplayRefreshRate].
    private var allowDisplayModeChanges: Boolean = true

    // HDR GL surface -- see [applyHdrSurfaceIfNeeded]. Whether this core has
    // already engaged a BT.2020 PQ surface, which is sticky for the core's
    // whole life once true (see that function's doc). Always on where the
    // device supports it: the HDR on/off override is desktop only.
    private var hdrSurfaceEngaged: Boolean = false

    val surfaceView: SurfaceView = SurfaceView(context)

    // Runs the poster's async bitmap fetch on Main - [scope] above is
    // confined to a single IO thread and must never touch Views directly.
    // See `PosterLoader.kt`'s header comment for why this exists at all.
    val posterOverlay: PosterOverlay = PosterOverlay(
        context,
        CoroutineScope(SupervisorJob() + Dispatchers.Main),
    )

    init {
        // A plain SurfaceView punches a hole and composites *underneath* its
        // parent's own surface by default -- since this view is nested inside
        // a Flutter AndroidView (itself backed by a surface Flutter
        // composites), without this the video surface renders but is
        // entirely obscured by Flutter's own layer, showing as black.
        // setZOrderMediaOverlay (not setZOrderOnTop) keeps the elevation scoped
        // to this view's own parent instead of the whole window, so Flutter
        // overlays drawn above it in the widget tree (e.g. playback controls)
        // still composite on top instead of being pinned underneath at the
        // window level.
        surfaceView.setZOrderMediaOverlay(true)
        surfaceView.holder.addCallback(object : SurfaceHolder.Callback {
            override fun surfaceCreated(holder: SurfaceHolder) {
                pendingSurface = holder.surface.takeIf { it.isValid }
                videoOutputEpoch++
                refreshVideoOutput("surfaceCreated")
            }

            // A resize without a new surface (the EPG preview growing to full
            // screen, PiP): mpv's Android GPU context only learns the new size
            // from this, as mpv-android and Plezy do it.
            override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
                setProperty("android-surface-size", "${width}x$height")
            }

            override fun surfaceDestroyed(holder: SurfaceHolder) {
                pendingSurface = null
                handoffDestroyedSurface("surfaceDestroyed")
            }
        })

        // Created once per core and kept for its whole life (closed in
        // [dispose]) -- see MpvPlaceholderSurface's class doc for why.
        scope.launch {
            val created = try {
                MpvPlaceholderSurface.create()
            } catch (error: Exception) {
                Log.w(TAG, "Failed to create MPV placeholder surface", error)
                null
            }
            mutex.withLock {
                if (disposed || created == null) {
                    created?.close()
                    return@withLock
                }
                placeholder = created
                placeholderSurface = created.surface
            }
            // No-op (under the lock, [refreshVideoOutput] checks whether
            // anything actually needs attaching) unless nothing has claimed
            // the output yet -- the real surface may already have attached,
            // or been destroyed and handed off to this same placeholder,
            // before this finished.
            refreshVideoOutput("placeholderReady")
        }
    }

    /** Creates and initializes the mpv handle. Must be called once, before [load]. */
    fun initialize(onResult: (Boolean) -> Unit) {
        scope.launch {
            mutex.withLock {
                if (player != null || disposed) {
                    onResult(player != null)
                    return@withLock
                }
                try {
                    val created = MpvPlayer.create(context.applicationContext) {
                        // vo=gpu, not gpu-next -- named and root-caused via
                        // Plezy's own Android mpv core (github.com/edde746/plezy,
                        // GPL-3.0), whose `initialVideoOutput()` picks
                        // `gpu-next,gpu` only for software-decode sessions and
                        // plain `gpu` for hardware-decode ones (which this app's
                        // hwdec=mediacodec-copy below always is): gpu-next
                        // samples hardware-decoded frames as a
                        // `samplerExternalOES` that libplacebo declares in both
                        // shader stages, and the Tegra GLES linker rejects that
                        // pairing ("struct type mismatch between shaders for
                        // uniform") -- Plezy's own issue #2010, a solid blue
                        // screen with audio on Shield. On this app it manifested
                        // as a full process crash instead (harder to hit under
                        // HDR's extra shader permutations, apparently harder for
                        // the Tegra driver to fail gracefully from) -- confirmed
                        // via three rounds of real-Shield-hardware retesting,
                        // where disabling individual gpu-next HDR features
                        // (hdr-compute-peak, then tone-mapping/dither) only ever
                        // delayed the crash to the next shader compile rather
                        // than fixing it, because none of them were the actual
                        // incompatibility. gpu-next's Dolby Vision RPU reshaping
                        // benefit doesn't even apply here either way: FFmpeg's
                        // mediacodec wrapper exports no DOVI side data under
                        // hardware decode, so gpu-next couldn't reshape a
                        // hardware-decoded DV stream even without the crash.
                        // vo=gpu still tone-maps HDR-to-SDR via mpv's own
                        // (older, non-libplacebo) color management -- this is a
                        // switch to a different, Tegra-safe renderer, not a loss
                        // of HDR support.
                        setOption("vo", "gpu")
                        setOption("gpu-context", "android")
                        setOption("opengl-es", "yes")
                        setOption("hwdec", "mediacodec-copy")
                        setOption("hwdec-codecs", MpvDecoderPolicy.HARDWARE_CODECS)
                        // Async MediaCodec (API 31+) and a decoder thread with
                        // a frame queue, so a decoder that falls behind no
                        // longer stalls audio and frame presentation; see
                        // MpvDecoderPolicy.
                        setOption("vd-lavc-o", MpvDecoderPolicy.decoderOptions(Build.VERSION.SDK_INT))
                        for ((name, value) in MpvDecoderPolicy.queueOptions(DeviceMemoryClass.isLowRam(context))) {
                            setOption(name, value)
                        }
                        setOption("ao", "audiotrack,opensles")
                        // Pause on the last frame at EOF instead of unloading,
                        // so a seek after the video ends still works (matches
                        // the desktop/Apple cores).
                        setOption("keep-open", "yes")
                        // `fuzzy` auto-loads sidecar subtitle files (.srt/.vtt)
                        // next to a local/network URI whose filename fuzzily
                        // matches, in addition to explicit sub-add calls below.
                        setOption("sub-auto", "fuzzy")
                        // No ytdl_hook use in this app -- avoid the on_load hook
                        // cost and, on a failed open, a yt-dlp spawn with the
                        // stream's access token in its argv.
                        setOption("ytdl", "no")
                        // Builtin Lua scripts nothing in the app reaches;
                        // see UNUSED_BUILTIN_SCRIPT_OPTIONS. Best-effort:
                        // mpv only defines these with Lua built in, and a
                        // missing option must not stop the player starting.
                        for (name in UNUSED_BUILTIN_SCRIPT_OPTIONS) {
                            runCatching { setOption(name, "no") }
                        }
                        // Unlike the macOS/Windows/Linux cores, this vendored
                        // Android libmpv build has no font backend at all
                        // (no fontconfig, and no CoreText/DirectWrite
                        // equivalent to fall back to) -- confirmed both by
                        // device logcat ("can't find selected font
                        // provider") and by mpv-android/Plezy's own Android
                        // sources, which hit the exact same gap and solve it
                        // the same way: bundle a fallback font as an app
                        // asset, extract it once to internal storage, and
                        // point libass at it with sub-fonts-dir/sub-font.
                        // Without this, an SRT/ASS track with no embedded
                        // font attachment has literally nothing to draw
                        // glyphs with, so subtitles render as nothing rather
                        // than a fallback typeface. Only Latin/Cyrillic/Greek
                        // are covered (Noto Sans, not the CJK/Hangul-capable
                        // Noto variants) -- see extractSubtitleFontDir's doc
                        // comment for the tradeoff.
                        extractSubtitleFontDir(context.applicationContext)?.let { fontDir ->
                            setOption("sub-fonts-dir", fontDir)
                            setOption("sub-font", SUBTITLE_FONT_NAME)
                        }
                    }
                    player = created
                    collectEvents(created)
                    // Already holds [mutex] here (can't call through
                    // [refreshVideoOutput], which acquires it itself) --
                    // same candidate-then-placeholder fallback, applied
                    // directly.
                    val surface = currentCandidateSurface()
                        ?: surfaceView.holder.surface?.takeIf { it.isValid }
                        ?: placeholderSurface
                    if (surface != null) {
                        try {
                            created.attachSurface(surface)
                            attachedSurface = surface
                            hasAttachedSurface = true
                        } catch (error: Exception) {
                            emitError("attachSurface failed (initialize): ${error.message}", "android-mpv-error")
                        }
                    }
                    onResult(true)
                } catch (error: Exception) {
                    emitError("mpv_create failed: ${error.message}", "backend_unavailable")
                    onResult(false)
                }
            }
        }
    }

    // Only [pendingSurface] (not yet handed to mpv, just the latest one the
    // callback thread has seen) -- never [placeholderSurface], which
    // [refreshVideoOutput]/[handoffDestroyedSurface] fall back to themselves
    // when this is null or invalid.
    private fun currentCandidateSurface(): Surface? = pendingSurface?.takeIf { it.isValid }

    /**
     * Attaches whichever of [currentCandidateSurface] or [placeholderSurface]
     * mpv should be showing right now, unless a newer call already
     * superseded [refreshEpoch] (a destroy, or another surfaceCreated,
     * arrived before this one's turn on [scope]'s single-threaded queue) --
     * without this check, a resize that fires several rapid
     * destroy/create cycles (observed during a picture-in-picture window
     * transition) would run every intermediate attach in full, each one a
     * real mpv `wid` reassignment (a full VO + decoder reinit, not a cheap
     * swap -- see MpvPlaceholderSurface's class doc), instead of collapsing
     * straight to the last one.
     */
    private fun refreshVideoOutput(reason: String) {
        val refreshEpoch = videoOutputEpoch
        scope.launch {
            mutex.withLock {
                if (disposed || refreshEpoch != videoOutputEpoch) return@withLock
                val current = player ?: return@withLock
                val surface = currentCandidateSurface() ?: placeholderSurface ?: return@withLock
                if (hasAttachedSurface && attachedSurface === surface) return@withLock
                try {
                    current.attachSurface(surface)
                    attachedSurface = surface
                    hasAttachedSurface = true
                } catch (error: Exception) {
                    emitError("attachSurface failed ($reason): ${error.message}", "android-mpv-error")
                }
            }
        }
    }

    /**
     * SurfaceHolder.Callback#surfaceDestroyed must not return before mpv has
     * released its native reference to this surface -- Android frees the
     * underlying buffer queue the instant this call returns. Handing off to
     * [placeholderSurface] (rather than detaching to nothing, as this used
     * to) keeps mpv's decoder fed for however long the real surface stays
     * away: with no surface at all, its finite output-buffer pool fills up
     * and the hardware decoder itself stalls waiting for one to free up --
     * observed on real hardware as a frozen picture (audio unaffected) that
     * doesn't recover even once a real surface reattaches, because by then
     * the decoder session is wedged, not just the display path. Blocking
     * the caller for the handoff (bounded by [SURFACE_HANDOFF_TIMEOUT_MS] so
     * a wedged write queue can't hang the UI thread forever) and the
     * [videoOutputEpoch] check both ported from Plezy's mpv/MpvPlayerCore.kt
     * surface-retirement handling, which documents the same contract and
     * hazard; this core's simpler single-surface setup doesn't need the
     * fuller epoch/placeholder machinery backing its OSD plane and GPU
     * VO-target switching.
     */
    private fun handoffDestroyedSurface(reason: String) {
        videoOutputEpoch++
        val epoch = videoOutputEpoch
        val latch = CountDownLatch(1)
        scope.launch {
            mutex.withLock {
                try {
                    if (disposed || epoch != videoOutputEpoch) return@withLock
                    val current = player ?: return@withLock
                    val target = placeholderSurface ?: return@withLock
                    if (hasAttachedSurface && attachedSurface === target) return@withLock
                    try {
                        current.attachSurface(target)
                        attachedSurface = target
                        hasAttachedSurface = true
                    } catch (error: Exception) {
                        emitError("attachSurface failed ($reason): ${error.message}", "android-mpv-error")
                    }
                } finally {
                    latch.countDown()
                }
            }
        }
        try {
            if (!latch.await(SURFACE_HANDOFF_TIMEOUT_MS, TimeUnit.MILLISECONDS)) {
                Log.w(TAG, "Surface handoff ($reason) unacknowledged after ${SURFACE_HANDOFF_TIMEOUT_MS}ms")
            }
        } catch (error: InterruptedException) {
            Thread.currentThread().interrupt()
        }
    }

    fun load(
        uri: String,
        startPositionMs: Int,
        isLive: Boolean,
        isCatchup: Boolean,
        isGrowing: Boolean,
        userAgent: String?,
        headers: Map<String, String>?,
        externalSubtitles: List<Triple<String, String?, String?>>,
        matchDisplayRefreshRate: Boolean = false,
        allowDisplayModeChanges: Boolean = true,
        posterUrl: String? = null,
    ) {
        scope.launch {
            mutex.withLock {
                val current = player ?: return@withLock
                readyEmitted = false
                lastErrorLogText = null
                lastAppliedFps = 0.0
                reportedMissingFps = false
                mainHandler.post { posterOverlay.show(posterUrl) }
                // Written here, not synchronously in load()'s caller-thread
                // body, so it's only ever touched from this single-threaded
                // scope -- same invariant [readyEmitted]/[lastErrorLogText] rely on.
                this@MpvPlayerCore.matchDisplayRefreshRate = matchDisplayRefreshRate
                this@MpvPlayerCore.allowDisplayModeChanges = allowDisplayModeChanges
                if (matchDisplayRefreshRate && allowDisplayModeChanges) {
                    mainHandler.post { frameRateManager.log("mpv load: Auto Frame Rate on") }
                }
                try {
                    // Set on every load, like the options below: this handle is
                    // reused across loads, so a stream without its own headers
                    // or user agent must not inherit the previous stream's (an
                    // AIOStreams proxy's headers can carry credentials).
                    // "libmpv" is mpv's own default user agent.
                    current.setProperty("user-agent", userAgent?.takeIf { it.isNotEmpty() } ?: "libmpv")
                    current.setProperty(
                        "http-header-fields",
                        headers.orEmpty().entries.joinToString(",") { "${it.key}: ${it.value}" },
                    )
                    // Live sources get a larger demuxer probe budget -- ffmpeg's
                    // default analyzeduration/probesize can be too tight for a
                    // live MPEG-TS/HLS stream under network jitter (VPN hops,
                    // slow first-byte), especially at higher (UHD) bitrates:
                    // "No format found, try lowering probescore or forcing the
                    // format" is ffmpeg giving up before enough consistent data
                    // arrived, not a real format mismatch. Deliberately not
                    // forcing demuxer-lavf-format -- live sources vary (raw
                    // MPEG-TS vs real HLS depending on the server/proxy setup),
                    // so this only widens ffmpeg's own auto-probe window rather
                    // than assuming a container. Always set explicitly (not
                    // just when live) -- unlike the desktop backends, this mpv
                    // handle is reused across every load of this core, so a live-set override must not leak into a
                    // subsequent VOD/Series load on the same handle; the
                    // non-live values below match ffmpeg's own stock defaults,
                    // so this is a no-op for VOD, not a behavior change.
                    current.setProperty("demuxer-lavf-analyzeduration", if (isLive) "10" else "5")
                    current.setProperty("demuxer-lavf-probesize", if (isLive) "10000000" else "5000000")
                    // A catchup timeline comes from the EPG, not the file, so skip FFmpeg
                    // reading the end of the file to estimate its duration, and let the
                    // probe rewind inside a larger stream buffer: a catchup open then costs
                    // one request to the provider instead of three. Reset for every other
                    // load, for the same reason as above.
                    // An unfinished recording's playlist opens at its first segment: FFmpeg
                    // joins one near the end by default, and then maps seeks from there
                    // instead of from the start.
                    current.setProperty(
                        "demuxer-lavf-o",
                        when {
                            isCatchup -> "skip_estimate_duration_from_pts=1"
                            isGrowing -> "live_start_index=0"
                            else -> ""
                        },
                    )
                    current.setProperty("stream-buffer-size", if (isCatchup) "4MiB" else "128KiB")
                    // A live stream arrives at 1x, so mpv's default of
                    // resuming a stall once 1 s is buffered rides the live
                    // edge and stalls again on the next late segment. Resume
                    // with 6 s buffered instead (Plezy d74d3dafe; ExoPlayer
                    // waits 5 s after a rebuffer by default). Only a stall
                    // waits for it, never a channel start. Reset to mpv's
                    // default for every other load, as above.
                    current.setProperty("cache-pause-wait", if (isLive) "6" else "1")

                    val args = mutableListOf("loadfile", uri, "replace")
                    if (startPositionMs > 0) {
                        args.add("0")
                        args.add("start=${startPositionMs / 1000}")
                    }
                    current.command(*args.toTypedArray())

                    // Queued right after loadfile -- mpv processes commands in
                    // order, so each sidecar subtitle is attached to the file
                    // that was just queued rather than whatever was previously
                    // playing. A sidecar mpv can't load is skipped, not a
                    // failed load: command() throws on a rejected command.
                    for ((subtitleUri, title, language) in externalSubtitles) {
                        val subArgs = mutableListOf("sub-add", subtitleUri, "auto")
                        if (!title.isNullOrEmpty()) {
                            subArgs.add(title)
                            if (!language.isNullOrEmpty()) subArgs.add(language)
                        }
                        try {
                            current.command(*subArgs.toTypedArray())
                        } catch (error: MpvException) {
                            Log.w(TAG, "sub-add failed: ${error.message}")
                        }
                    }
                } catch (error: Exception) {
                    emitError("load failed: ${error.message}", "android-mpv-load-failed")
                }
            }
        }
    }

    fun play() = setProperty("pause", "no")

    fun pause() = setProperty("pause", "yes")

    fun seek(positionMs: Int) = command("seek", (positionMs / 1000.0).toString(), "absolute")

    /**
     * mpv's demuxer cache state, as JSON. Its `seekable-ranges` are the positions a seek
     * reaches without fetching more data, which Dart uses to plan catchup seeks.
     * [onResult] runs on the main thread.
     */
    fun seekWindow(onResult: (String?) -> Unit) {
        scope.launch {
            val state = mutex.withLock { player?.let { stringProperty(it, "demuxer-cache-state") } }
            mainHandler.post { onResult(state) }
        }
    }

    fun stop() = command("stop")

    fun setAudioTrack(trackId: String?) = setProperty("aid", trackId ?: "no")

    fun setSubtitleTrack(trackId: String?) = setProperty("sid", trackId ?: "no")

    fun addExternalSubtitle(uri: String, title: String?, language: String?) {
        scope.launch {
            mutex.withLock {
                val current = player ?: return@withLock
                val subArgs = mutableListOf("sub-add", uri, "select")
                if (!title.isNullOrEmpty()) {
                    subArgs.add(title)
                    if (!language.isNullOrEmpty()) subArgs.add(language)
                }
                try {
                    current.command(*subArgs.toTypedArray())
                    emit("PLAYBACK_RESTART", snapshot(current, includeTracks = true))
                } catch (error: Exception) {
                    Log.w(TAG, "sub-add failed: ${error.message}")
                }
            }
        }
    }

    fun setPlaybackSpeed(speed: Double) = setProperty("speed", speed.toString())

    /**
     * Audio or subtitle sync offset: `audio-delay` or `sub-delay`, in seconds
     * (positive plays them later). Any other property is ignored.
     */
    fun setSyncOffset(property: String, seconds: Double) {
        if (property != "audio-delay" && property != "sub-delay") return
        if (!seconds.isFinite()) return
        setProperty(property, seconds.toString())
    }

    /**
     * The subtitle style, as mpv options by name (`SubtitleStyle.mpvOptions`
     * on the Dart side). A null value puts back mpv's own default. Names
     * outside [SUBTITLE_STYLE_OPTIONS] are ignored.
     */
    fun setSubtitleStyle(options: Map<String, String?>) {
        scope.launch {
            mutex.withLock {
                val current = player ?: return@withLock
                for ((name, value) in options) {
                    if (name !in SUBTITLE_STYLE_OPTIONS) continue
                    try {
                        val resolved = value ?: current.getString("option-info/$name/default-value") ?: continue
                        current.setProperty(name, resolved)
                    } catch (_: Exception) {
                        // One refused option must not stop the rest.
                    }
                }
            }
        }
    }

    private fun setProperty(name: String, value: String) {
        scope.launch {
            mutex.withLock {
                try {
                    player?.setProperty(name, value)
                } catch (_: Exception) {
                    // Property write raced a teardown -- nothing to recover.
                }
            }
        }
    }

    private fun command(vararg args: String) {
        scope.launch {
            mutex.withLock {
                try {
                    player?.command(*args)
                } catch (_: Exception) {
                    // Command raced a teardown -- nothing to recover.
                }
            }
        }
    }

    /**
     * [onComplete] fires only once the native mpv handle has actually closed.
     *
     * [preserveDisplayMode]: true when this teardown is a mid-playback
     * backend handoff (e.g. the EAC3 ExoPlayer->mpv fallback) rather than a
     * genuine stop -- skips restoring the Auto Frame Rate switch so the
     * backend this hands off to doesn't immediately reapply it, avoiding a
     * visible restore-then-reswitch flicker. See [FrameRateManager]'s class doc.
     */
    fun dispose(preserveDisplayMode: Boolean = false, onComplete: () -> Unit) {
        mainHandler.post { posterOverlay.hide() }
        scope.launch {
            mutex.withLock {
                if (disposed) {
                    onComplete()
                    return@withLock
                }
                disposed = true
                val current = player
                player = null
                lastAppliedFps = 0.0
                if (!preserveDisplayMode) {
                    mainHandler.post { frameRateManager.restore() }
                }
                try {
                    current?.detachSurface()
                    // close() is a synchronous, blocking AutoCloseable
                    // teardown. This scope now already runs on Dispatchers.IO
                    // (see [scope]'s own doc comment), so this was never at
                    // risk of blocking the main thread/deadlocking on a
                    // pending Surface/Handler callback in the first place.
                    current?.close()
                } catch (_: Exception) {
                    // Already closed/closing.
                }
                hasAttachedSurface = false
                attachedSurface = null
                placeholder?.close()
                placeholder = null
                placeholderSurface = null
                onComplete()
            }
        }
    }

    // MARK: - Event pump

    private fun collectEvents(player: MpvPlayer) {
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            player.eventFlow.collect { event ->
                when (event) {
                    is MpvEvent.StartFile -> {
                        lastErrorLogText = null
                        emit("START_FILE", emptyMap())
                    }
                    is MpvEvent.LogMessage -> {
                        if (event.level == LogLevel.Error || event.level == LogLevel.Fatal) {
                            lastErrorLogText = event.text.trim().takeIf { it.isNotEmpty() }
                        }
                    }
                    is MpvEvent.FileLoaded -> {
                        readyEmitted = true
                        emit("FILE_LOADED", snapshot(player, includeTracks = true))
                        applyFrameRateFromContainer(player)
                    }
                    is MpvEvent.PlaybackRestart -> {
                        if (readyEmitted) {
                            emit("PLAYBACK_RESTART", snapshot(player, includeTracks = false))
                            // Matches the Dart side's own `_awaitingFirstFrame`
                            // gating, which also treats mpv's PLAYBACK_RESTART
                            // as the first real frame (see player_screen.dart).
                            mainHandler.post { posterOverlay.hide() }
                        }
                    }
                    is MpvEvent.VideoReconfig -> {
                        if (readyEmitted) {
                            emit("VIDEO_RECONFIG", snapshot(player, includeTracks = false))
                            applyFrameRateFromContainer(player)
                            applyHdrSurfaceIfNeeded(player)
                        }
                    }
                    is MpvEvent.AudioReconfig, is MpvEvent.Seek, is MpvEvent.QueueOverflow, is MpvEvent.Other -> {
                        // No Dart-side counterpart; the desktop/Apple cores
                        // don't forward these either.
                    }
                    is MpvEvent.EndFile -> {
                        if (event.reason == EndFileReason.Error) {
                            val detail = lastErrorLogText ?: event.errorMessage
                            lastErrorLogText = null
                            val message = if (detail.isNullOrEmpty()) {
                                "mpv end-file error"
                            } else {
                                "mpv end-file error: $detail"
                            }
                            emitError(message, "android-mpv-error")
                        } else if (event.reason == EndFileReason.Stop) {
                            // A `stop` ends the current file too, but only a
                            // real end of stream is END_FILE, which Dart reads
                            // as playback completed. The Windows core makes
                            // the same split.
                            emit("STOP", emptyMap())
                        } else if (event.reason == EndFileReason.Quit) {
                            emit("QUIT", emptyMap())
                        } else {
                            emit("END_FILE", emptyMap())
                        }
                    }
                    is MpvEvent.Shutdown -> emit("SHUTDOWN", emptyMap())
                }
            }
        }
    }

    // Auto Frame Rate (issue #283): mpv's own `container-fps` is the same
    // property the Windows backend reads for MaybeMatchRefreshRate and tvOS's
    // core reads for its AVDisplayManager criteria -- reused here for
    // consistency. Runs on this class's own IO-confined [scope]; the actual
    // Window mutation in [FrameRateManager] must happen on the main thread,
    // same as [emit]/[emitError] below.
    private suspend fun applyFrameRateFromContainer(player: MpvPlayer) {
        if (!matchDisplayRefreshRate || !allowDisplayModeChanges) return
        val fps = runCatching { player.getDouble("container-fps") }.getOrNull()
        if (fps == null || fps <= 0.0) {
            if (!reportedMissingFps && lastAppliedFps == 0.0) {
                reportedMissingFps = true
                mainHandler.post { frameRateManager.log("mpv: no container-fps yet, nothing to match") }
            }
            return
        }
        if (fps == lastAppliedFps) return
        lastAppliedFps = fps
        mainHandler.post { frameRateManager.applyForFrameRate(fps, "mpv container-fps") }
    }

    /**
     * Engages a real BT.2020 PQ GL surface for HDR10/HLG content, instead of
     * `vo=gpu`'s default software tone-map to SDR, the first time this core
     * sees HDR video -- called alongside [applyFrameRateFromContainer] on
     * every VIDEO_RECONFIG, which is mpv's own signal that `video-params` is
     * worth reading again.
     *
     * Deliberately not latched to "once, before any file opens" the way the
     * Plezy player this is ported from docs its own identical property
     * writes (`mpv/MpvPlayerCore.kt`'s `applyContentColorTransfer`): that
     * core is one mostly-single-title-per-core VOD/Series client, so
     * deciding up front from server metadata is enough. This app reuses one
     * core across many channel zaps/episodes within a session, often mixing
     * SDR and HDR sources, and (unlike Plezy) has no reliable per-stream
     * color-metadata from the server to decide with ahead of time -- so
     * instead this reacts to mpv's own decoded `video-params` and engages
     * the PQ surface the first time it actually sees HDR, then leaves it
     * engaged (a PQ-capable surface still displays SDR content correctly,
     * same as the Plezy core's own comment on this notes) rather than
     * switching back and forth. That one switch is still a real mpv `wid`
     * rebuild -- safe now that [handoffDestroyedSurface]'s placeholder keeps
     * the decoder fed through it, but not free, hence only ever doing it
     * once per core.
     */
    private suspend fun applyHdrSurfaceIfNeeded(player: MpvPlayer) {
        if (hdrSurfaceEngaged) return
        if (!DisplayHdrCaps.supportsHdr(context)) return
        val gamma = runCatching { player.getString("video-params/gamma") }.getOrNull()
        if (gamma != "pq" && gamma != "hlg") return
        val outputFormat = EglHdrCaps.pqOutputFormat() ?: return
        try {
            player.setProperty("android-surface-colorspace", "bt2020-pq")
            player.setProperty("egl-output-format", outputFormat)
            player.setProperty("target-trc", "pq")
            player.setProperty("target-prim", "bt.2020")
            hdrSurfaceEngaged = true
            mainHandler.post { frameRateManager.log("mpv: HDR GL surface engaged ($gamma, $outputFormat)") }
        } catch (error: MpvException) {
            // Best-effort upgrade: a libmpv build missing one of these keeps
            // the default sRGB surface and tone-maps HDR as it always did.
            Log.w(TAG, "HDR GL surface not applied: ${error.message}")
        }
    }

    /**
     * Turns display mode changes on or off for the stream already playing
     * (the EPG preview going full screen, and back): off restores the mode,
     * on applies the stream's Auto Frame Rate decision straight away.
     */
    fun setAllowDisplayModeChanges(allowed: Boolean) {
        scope.launch {
            mutex.withLock {
                if (allowDisplayModeChanges == allowed) return@withLock
                allowDisplayModeChanges = allowed
                lastAppliedFps = 0.0
                if (!matchDisplayRefreshRate) return@withLock
                if (allowed) {
                    player?.let { applyFrameRateFromContainer(it) }
                } else {
                    mainHandler.post { frameRateManager.restore() }
                }
            }
        }
    }

    private suspend fun snapshot(player: MpvPlayer, includeTracks: Boolean): Map<String, Any?> {
        val result = mutableMapOf<String, Any?>()
        runCatching { player.getDouble("time-pos") }.getOrNull()?.let {
            result["positionMs"] = (it * 1000).toInt()
        }
        runCatching { player.getDouble("duration") }.getOrNull()?.let {
            if (it > 0) result["durationMs"] = (it * 1000).toInt()
        }
        val paused = runCatching { player.getFlag("pause") }.getOrNull()
        if (paused != null) result["paused"] = paused
        runCatching { player.getFlag("core-idle") }.getOrNull()?.let {
            result["buffering"] = it && paused != true
        }
        runCatching { player.getDouble("speed") }.getOrNull()?.let { result["speed"] = it }
        runCatching { player.getDouble("video-params/aspect") }.getOrNull()?.let {
            if (it > 0) result["videoAspectRatio"] = it
        }
        stringProperty(player, "aid")?.let { result["aid"] = it }
        stringProperty(player, "sid")?.let { result["sid"] = it }

        if (includeTracks) {
            val tracks = trackList(player)
            result["audioTracks"] = tracks.filter { it["type"] == "audio" }
                .map { mapOf("id" to it["id"], "label" to it["label"], "language" to it["language"]) }
            result["subtitleTracks"] = tracks.filter { it["type"] == "sub" }
                .map { mapOf("id" to it["id"], "label" to it["label"], "language" to it["language"]) }
        }

        return result
    }

    private suspend fun stringProperty(player: MpvPlayer, name: String): String? {
        val value = runCatching { player.getString(name) }.getOrNull() ?: return null
        return if (value.isEmpty() || value == "no") null else value
    }

    private suspend fun trackList(player: MpvPlayer): List<Map<String, Any?>> {
        val count = runCatching { player.getInt("track-list/count") }.getOrNull() ?: return emptyList()
        val tracks = mutableListOf<Map<String, Any?>>()
        for (i in 0 until count) {
            val type = runCatching { player.getString("track-list/$i/type") }.getOrNull()
            if (type != "audio" && type != "sub") continue
            val id = runCatching { player.getInt("track-list/$i/id") }.getOrNull() ?: continue
            val lang = runCatching { player.getString("track-list/$i/lang") }.getOrNull()
            val title = runCatching { player.getString("track-list/$i/title") }.getOrNull()
            tracks.add(
                mapOf(
                    "id" to id.toString(),
                    "type" to type,
                    "label" to (title ?: lang ?: "Track $id"),
                    "language" to lang,
                ),
            )
        }
        return tracks
    }

    // Called from whichever thread the underlying mpv event/error actually
    // arrived on -- now Dispatchers.IO for everything in this class, a real
    // thread pool rather than Main's single thread -- but Flutter method/
    // event channel calls require the main thread, so this is the one place
    // that hops there explicitly rather than relying on the caller's
    // dispatcher. [sequence] is only ever touched inside the posted block so
    // concurrent callers (e.g. the event pump and a load() error racing each
    // other) can't torn-read/torn-write it -- it's also assigned in actual
    // delivery order this way, which is what the Dart-side dedup by sequence
    // number needs, not native-side generation order.
    private fun emit(kind: String, extra: Map<String, Any?>) {
        val payload = mutableMapOf<String, Any?>("viewId" to viewId, "kind" to kind)
        payload.putAll(extra)
        mainHandler.post {
            sequence += 1
            payload["sequence"] = sequence
            delegate.mpvPlayerCore(this, payload)
        }
    }

    private fun emitError(message: String, code: String) {
        mainHandler.post {
            sequence += 1
            delegate.mpvPlayerCore(
                this,
                mapOf(
                    "viewId" to viewId,
                    "sequence" to sequence,
                    "kind" to "ERROR",
                    "message" to message,
                    "code" to code,
                    "recoverable" to true,
                ),
            )
        }
    }

    companion object {
        /**
         * mpv's builtin Lua scripts that nothing in the app reaches: the stats
         * overlay, console, selection menus, drag-to-pan, the `open` prompt and
         * the context menu answer key bindings and script messages this app
         * never sends, and auto-profiles serves a config file the player never
         * reads. Each is a Lua state started by `mpv_initialize`, most keep a
         * thread for the life of the player, and the first `loadfile` waits
         * for all of them: about 50 ms to first frame and 4-6 MB of native
         * heap per player. Options, so set before init.
         */
        private val UNUSED_BUILTIN_SCRIPT_OPTIONS = listOf(
            "load-stats-overlay",
            "load-console",
            "load-auto-profiles",
            "load-select",
            "load-positioning",
            "load-commands",
            "load-context-menu",
        )

        private val SUBTITLE_STYLE_OPTIONS = setOf(
            "sub-scale",
            "sub-color",
            "sub-bold",
            "sub-outline-color",
            "sub-outline-size",
            "sub-shadow-offset",
            "sub-shadow-color",
            "sub-border-style",
            "sub-back-color",
            "sub-margin-y",
        )

        private const val TAG = "MpvPlayerCore"

        // How long surfaceDestroyed blocks waiting for the queued handoff to
        // the placeholder to actually run -- ported from Plezy's own tuned
        // value (mpv/MpvPlayerCore.kt's SURFACE_HANDOFF_TIMEOUT_MS). Past
        // this, Android reclaims the surface regardless of what mpv is
        // doing with it; the handoff itself stays queued and completes
        // whenever the write queue gets to it.
        private const val SURFACE_HANDOFF_TIMEOUT_MS = 2_000L

        // libass matches a subtitle's requested font against the name-table
        // family of every file it finds in sub-fonts-dir -- this has to be
        // the actual family name baked into NotoSans-Regular.ttf, not the
        // asset's file name, or libass would look for a font called
        // "sub-fonts-dir" and fall back to nothing again.
        private const val SUBTITLE_FONT_NAME = "Noto Sans"
        private const val SUBTITLE_FONT_ASSET = "fonts/NotoSans-Regular.ttf"
        private const val SUBTITLE_FONT_FILE = "NotoSans-Regular.ttf"

        // Noto Sans (SIL Open Font License 1.1, bundled OFL.txt alongside it
        // in the asset) only covers Latin/Cyrillic/Greek -- CJK, Hangul, and
        // Arabic subtitle tracks will still render as boxes/nothing on this
        // backend, same as before this fix, since a single fallback font
        // can't cover every script and libass has no system-font fallback to
        // reach for beyond what's in this directory. That mirrors Plezy's
        // own fix for this exact gap (github.com/edde746/plezy, GPL-3.0,
        // issue #1932), which likewise ships bundled font files rather than
        // relying on a font provider that doesn't exist on this platform.
        //
        // Returns the extracted font's parent directory (for sub-fonts-dir),
        // or null if extraction failed -- callers should treat that as
        // "subtitles keep working without a fallback font" rather than
        // aborting mpv creation over it.
        private fun extractSubtitleFontDir(context: Context): String? {
            return try {
                val fontDir = File(context.filesDir, "subtitle_fonts")
                val fontFile = File(fontDir, SUBTITLE_FONT_FILE)
                if (!fontFile.exists()) {
                    fontDir.mkdirs()
                    context.assets.open(SUBTITLE_FONT_ASSET).use { input ->
                        fontFile.outputStream().use { output -> input.copyTo(output) }
                    }
                }
                fontDir.path
            } catch (error: Exception) {
                Log.w(TAG, "Failed to extract subtitle fallback font", error)
                null
            }
        }
    }
}
