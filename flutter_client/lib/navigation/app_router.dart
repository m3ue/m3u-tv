import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:m3u_tv/playback/android_mpv_backend.dart';
import 'package:m3u_tv/playback/android_playback_adapter.dart';
import 'package:m3u_tv/playback/apple_avkit_backend.dart';
import 'package:m3u_tv/playback/apple_mpv_native_backend.dart';
import 'package:m3u_tv/playback/desktop_libmpv_backend.dart';
import 'package:m3u_tv/playback/mac_mpv_native_backend.dart';
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/playback/web_video_backend.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/shared/host_platform.dart';
import 'package:m3u_tv/transcoding/transcoding.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder screen used when a route target cannot be resolved.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text(title, style: Theme.of(context).textTheme.headlineMedium),
      ),
    );
  }
}

/// How much of an unfinished DVR recording exists, since players don't all
/// report a length for a playlist that is still being written.
@immutable
class DvrWindow {
  const DvrWindow({
    required this.recorded,
    required this.measuredAt,
    required this.isGrowing,
  });

  /// How far behind the end of the recording "watch live" starts, and how
  /// close to it a seek may land: the newest segments may not be listed yet.
  static const Duration liveMargin = Duration(seconds: 20);

  final Duration recorded;
  final DateTime measuredAt;

  /// False while finalizing: the playlist is still served but complete.
  final bool isGrowing;

  Duration get length =>
      isGrowing ? recorded + clock.now().difference(measuredAt) : recorded;

  Duration get livePosition =>
      length > liveMargin ? length - liveMargin : Duration.zero;
}

/// Player route arguments.
class PlayerArgs {
  const PlayerArgs({
    required this.streamUrl,
    required this.title,
    required this.type,
    this.streamId,
    this.seriesId,
    this.seasonNumber,
    this.startPosition,
    this.epgChannelId,
    this.sportsFixtureKey,
    this.logoUrl,
    this.videoCodec,
    this.audioCodec,
    this.userAgent,
    this.headers = const <String, String>{},
    this.metadata = const <String, Object?>{},
    this.transcoded = false,
    this.dvrRecordingId,
    this.dvrWindow,
  });

  /// Live playback of [channel]. Shared by the full-screen player and the
  /// EPG preview so both request the same stream with the same metadata.
  factory PlayerArgs.liveChannel(Channel channel, {String? sportsFixtureKey}) =>
      PlayerArgs(
        streamUrl: channel.streamUrl,
        title: channel.name,
        type: 'live',
        streamId: channel.id,
        epgChannelId: channel.epgChannelId ?? channel.tvgName ?? channel.name,
        sportsFixtureKey: sportsFixtureKey,
        logoUrl: channel.logoUrl,
        headers: channel.headers,
      );

  /// Playback of a DVR [recording]: the growing HLS playlist while it is still
  /// recording or finalizing, otherwise the finished file. Both are on-demand
  /// content: an unfinished recording is seekable from its start, and none of
  /// live TV's channel, pause or EPG behavior applies to it. Only call for a
  /// [DvrRecording.isPlayable] recording.
  factory PlayerArgs.dvrRecording(DvrRecording recording) => PlayerArgs(
    streamUrl: recording.playbackUrl!,
    title: recording.title,
    type: 'vod',
    dvrRecordingId: recording.id,
    dvrWindow: recording.playsLivePlaylist
        ? DvrWindow(
            recorded: Duration(seconds: recordedSeconds(recording)),
            measuredAt: clock.now(),
            isGrowing: recording.isInProgress,
          )
        : null,
    metadata: <String, Object?>{
      'dvr_uuid': recording.uuid,
      'dvr_status': recording.status.name,
      if (recording.subtitle != null) 'subtitle': recording.subtitle,
      if (recording.channelName != null) 'channel_name': recording.channelName,
      if (recording.seasonNumber != null)
        'season_number': recording.seasonNumber,
      if (recording.episodeNumber != null)
        'episode_number': recording.episodeNumber,
      if (recording.edlUrl != null) 'edl_url': recording.edlUrl,
    },
  );

  /// Seconds recorded so far, by the editor's clock.
  static int recordedSeconds(DvrRecording recording) {
    final elapsed = recording.elapsedSeconds;
    if (elapsed != null) return elapsed;
    final start = recording.actualStart;
    if (start == null) return 0;
    final end = recording.actualEnd ?? clock.now();
    final seconds = end.difference(start).inSeconds;
    return seconds < 0 ? 0 : seconds;
  }

  final String streamUrl;
  final String title;
  final String type; // 'live' | 'vod' | 'series' | 'catchup'
  final int? streamId;
  final int? seriesId;
  final int? seasonNumber;
  final double? startPosition;
  final String? epgChannelId;
  final String? sportsFixtureKey;

  /// Channel logo, for the live TV OSD. Null for VOD/series.
  final String? logoUrl;
  final String? videoCodec;
  final String? audioCodec;
  final String? userAgent;
  final Map<String, String> headers;
  final Map<String, Object?> metadata;

  /// The stream goes through an explicit editor transcoding profile (not
  /// direct proxy). Transcoded output can't be seeked, so the player hides
  /// seeking for VOD/series instead of offering a seek that silently fails.
  final bool transcoded;

  /// The DVR recording's id, which its watch progress is saved under. Kept
  /// apart from [streamId]: the two number different things, so a recording
  /// would pick up the sync offsets and progress of an unrelated title.
  final int? dvrRecordingId;

  /// Set while the recording is unfinished.
  final DvrWindow? dvrWindow;

  PlayerArgs copyWith({
    String? streamUrl,
    double? startPosition,
    bool? transcoded,
  }) {
    return PlayerArgs(
      streamUrl: streamUrl ?? this.streamUrl,
      title: title,
      type: type,
      streamId: streamId,
      seriesId: seriesId,
      seasonNumber: seasonNumber,
      startPosition: startPosition ?? this.startPosition,
      epgChannelId: epgChannelId,
      sportsFixtureKey: sportsFixtureKey,
      logoUrl: logoUrl,
      videoCodec: videoCodec,
      audioCodec: audioCodec,
      userAgent: userAgent,
      headers: headers,
      metadata: metadata,
      transcoded: transcoded ?? this.transcoded,
      dvrRecordingId: dvrRecordingId,
      dvrWindow: dvrWindow,
    );
  }

  Duration get _sourceStart {
    final start = Duration(seconds: (startPosition ?? 0).round());
    // ExoPlayer can't tell an explicit zero from "no position" and would join
    // an unfinished playlist at its live edge.
    return dvrWindow != null && start == Duration.zero
        ? const Duration(milliseconds: 1)
        : start;
  }

  PlaybackSource toPlaybackSource({bool includeStartPosition = true}) {
    return PlaybackSource(
      uri: streamUrl,
      title: title,
      startPosition: includeStartPosition ? _sourceStart : Duration.zero,
      isLive: type == 'live',
      isCatchup: type == 'catchup',
      isGrowing: dvrWindow != null,
      videoCodec: videoCodec,
      audioCodec: audioCodec,
      userAgent: userAgent,
      headers: headers,
      metadata: <String, Object?>{
        ...metadata,
        if (epgChannelId != null) 'epg_channel_id': epgChannelId,
      },
    );
  }
}

/// Details route arguments for VOD items.
class DetailsArgs {
  const DetailsArgs({required this.vodId, required this.vodName, this.item});

  final int vodId;
  final String vodName;
  final VodItem? item;
}

/// Series details route arguments.
class SeriesDetailsArgs {
  const SeriesDetailsArgs({required this.seriesId, required this.seriesName});

  final int seriesId;
  final String seriesName;
}

/// [playerId] keys the Android Media3 and Apple AVKit native players. The
/// full-screen player uses their default; the EPG preview passes its own so
/// a preview still tearing down can never release a full-screen player that
/// has just started under the same id.
PlaybackOrchestrator buildPlaybackOrchestrator({
  PlaybackStreamSessionGateway? streamSessionGateway,
  String? playerId,
}) {
  final platform = _playbackPlatformForCurrentTarget();
  final adapters = <PlaybackBackend, PlayerAdapter>{};

  if (platform == PlaybackPlatform.android) {
    // `AndroidPlaybackAdapter` (Media3/ExoPlayer rendering into a real
    // `SurfaceView`, needed for HDR output) is primary: `PlaybackCapabilities
    // .forPlatform` lists it first, and `PlaybackOrchestrator` tries backends
    // in that order. Native mpv (`AndroidMpvBackend`, a PlatformView hosting a
    // `SurfaceView`) is the automatic fallback; ExoPlayer was made primary to
    // avoid mpv GPU/Tegra issues (e.g. Shield), where mpv also tone-maps HDR
    // to SDR. `PlaybackSource.preferMpv` swaps the two for one source (the
    // viewer's VOD player setting). Registration order in this map doesn't
    // decide priority. Do not wrap either in `FallbackPlayerAdapter`, see the
    // desktop branch below for why.
    adapters[PlaybackBackend.androidMpv] = AndroidMpvBackend();
    adapters[PlaybackBackend.androidExoPlayer] = AndroidPlaybackAdapter(
      playerId: playerId ?? AndroidPlaybackAdapter.defaultPlayerId,
      probe: const AndroidPlaybackProbe(
        hardwareCodecs: <VideoCodec>{VideoCodec.h264},
        passthroughAudioCodecs: <AudioCodec>{AudioCodec.aac, AudioCodec.mp3},
        serverTranscodeAvailable: false,
      ),
    );
  } else if (platform == PlaybackPlatform.apple) {
    // Native mpv via a Flutter PlatformView (`vo=avfoundation` +
    // `hwdec=videotoolbox`, rendering straight to an
    // `AVSampleBufferDisplayLayer`), registered as primary on both iOS and
    // tvOS -- same architecture as the macOS `MacMpvNativeBackend` above,
    // modeled on the open-source Plezy player. `AppleAvKitBackend` (iOS +
    // tvOS) stays registered as an automatic fallback via
    // `PlaybackOrchestrator`'s own native multi-backend fallback -- do not
    // wrap it in `FallbackPlayerAdapter`, see the desktop branch below for
    // why. `AppleAvKitBackend` is the sole automatic fallback; `media_kit`
    // is not a dependency of this project at all (see the desktop branch
    // below for why).
    adapters[PlaybackBackend.appleMpvNative] = AppleMpvNativeBackend();
    adapters[PlaybackBackend.appleAvKit] = AppleAvKitBackend(
      playerId: playerId ?? AppleAvKitBackend.defaultPlayerId,
    );
  } else if (platform == PlaybackPlatform.desktop) {
    // `media_kit`/`media_kit_video`/`media_kit_libs_*` are not a dependency
    // of this project at all -- removed entirely (not just left
    // unregistered) after it turned out to be dead weight on every
    // platform: each vendored its own independently-versioned ffmpeg/libmpv
    // build, which collided with this project's own native mpv builds
    // (MPVKit on Apple, the fetched gpu-next/D3D11 build on Windows) at
    // link time or, on Windows, by silently overwriting the fetched DLL at
    // build time since both builds used the same output filename (see
    // windows/runner/desktop_libmpv_backend.cpp's `kMpvDllNames` comment).
    // No adapter anywhere ever actually registered a MediaKit backend as an
    // automatic fallback in the shipped orchestrator wiring, so nothing
    // here changed behavior -- it only removed a build-time hazard.
    // `PlaybackOrchestrator._nativeBackends()` walks
    // `PlaybackCapabilities.forPlatform` in order and falls through to the
    // next registered backend on a recoverable `PlaybackException`, so no
    // wrapper adapter is needed for any backend registered here -- and none
    // should be added: wrapping these in `FallbackPlayerAdapter` would break
    // rendering, since it does not forward
    // `PlatformViewProvider`/`VideoTextureProvider`, so
    // `PlaybackOrchestrator`'s `is` checks against `_activeAdapter` need the
    // literal registered instance.
    //
    // macOS registers `MacMpvNativeBackend` (native mpv via a Flutter
    // PlatformView, `vo=gpu-next` + `gpu-context=moltenvk` +
    // `hwdec=videotoolbox`, bypassing the texture bridge entirely --
    // modeled on the open-source Plezy player) with no automatic fallback:
    // a recoverable load failure surfaces directly to the user via
    // `_openServerTranscode`'s `lastFailure` path in
    // playback_orchestrator.dart, since no server-transcode adapter is
    // registered either.
    //
    // Linux/Windows use the in-process C++ libmpv backend
    // (`linux/desktop_libmpv_backend.cc`,
    // `windows/runner/desktop_libmpv_backend.cpp`) instead of `media_kit`'s
    // H/W render path, which requires a current EGL context on the
    // platform thread; starting with Flutter 3.38 the EGL context lives
    // exclusively on the raster thread, so `eglGetCurrentDisplay()` returns
    // `EGL_NO_DISPLAY` and playback would fall back to software texture
    // upload (media-kit/media-kit#1404) even if it were still a dependency.
    // The in-process libmpv backend uses `MPV_RENDER_API_TYPE_SW` with
    // `FlPixelBufferTexture` and `hwdec=auto-safe` on the software path (and
    // a native GPU window on Windows), sidestepping the EGL dependency
    // entirely while keeping hardware video decode. macOS never hits #1404
    // (it renders through Metal, not EGL), so that specific bug never
    // applied there.
    if (HostPlatform.isMacOS) {
      adapters[PlaybackBackend.macMpvNative] = MacMpvNativeBackend();
    } else {
      adapters[PlaybackBackend.desktopLibmpv] = DesktopLibmpvBackend();
    }
  } else if (platform == PlaybackPlatform.server) {
    // Flutter web (kIsWeb) is the only target mapped to
    // PlaybackPlatform.server. Registered directly as the primary backend
    // for its platform, the same way the branches above register theirs --
    // not through the serverTranscode/PlaybackTranscodeGateway fallback
    // path other platforms reach only when every native backend fails (see
    // PlaybackCapabilities.webVideo's doc comment).
    adapters[PlaybackBackend.webVideo] = createWebVideoBackend();
  }

  return PlaybackOrchestrator(
    platform: platform,
    adapters: adapters,
    transcodeGateway: const _UnavailableTranscodeGateway(),
    streamSessionGateway: streamSessionGateway,
    retryDelay: Duration.zero,
  );
}

/// CarPlay's player (iPhone): mpv decoding audio only, which needs no phone
/// screen to play.
PlaybackOrchestrator buildCarPlayAudioOrchestrator({
  PlaybackStreamSessionGateway? streamSessionGateway,
}) {
  return PlaybackOrchestrator(
    platform: PlaybackPlatform.apple,
    adapters: <PlaybackBackend, PlayerAdapter>{
      PlaybackBackend.appleMpvNative: AppleMpvAudioBackend(),
    },
    transcodeGateway: const _UnavailableTranscodeGateway(),
    streamSessionGateway: streamSessionGateway,
    retryDelay: Duration.zero,
  );
}

/// Builds one Multiview grid tile's player: an isolated [MultiviewBackend]
/// instance wrapped in its own orchestrator, so each tile gets independent
/// retry/error handling for free. Only offered on platforms whose native
/// backend can host several concurrent players (see `multiviewSupported`
/// in `multiview_controller.dart`): tvOS, iOS, and Android key native player state
/// by [playerId] to multiplex over their one channel pair; macOS
/// (`MacMpvNativeBackend`, keyed by its own internally-generated `_viewId`)
/// and Linux/Windows (the in-process libmpv backend) are multi-instance by
/// design already, so `playerId` is unused there.
({PlaybackOrchestrator orchestrator, MultiviewBackend backend})
buildMultiviewTilePlayer(
  String playerId, {
  PlaybackStreamSessionGateway? streamSessionGateway,
}) {
  final platform = _playbackPlatformForCurrentTarget();
  final MultiviewBackend backend;
  final PlaybackBackend backendKind;
  switch (platform) {
    case PlaybackPlatform.apple:
      backend = AppleAvKitBackend(playerId: playerId);
      backendKind = PlaybackBackend.appleAvKit;
    case PlaybackPlatform.android:
      backend = AndroidPlaybackAdapter(
        playerId: playerId,
        // Multiview runs several concurrent ExoPlayer instances and manages
        // per-tile audio itself via setVolume; Media3's default audio-focus
        // handling would otherwise auto-pause every tile except whichever one
        // most recently called play() and won system audio focus.
        handleAudioFocus: false,
        probe: const AndroidPlaybackProbe(
          hardwareCodecs: <VideoCodec>{VideoCodec.h264},
          passthroughAudioCodecs: <AudioCodec>{
            AudioCodec.aac,
            AudioCodec.mp3,
          },
          serverTranscodeAvailable: false,
        ),
      );
      backendKind = PlaybackBackend.androidExoPlayer;
    case PlaybackPlatform.desktop:
      if (HostPlatform.isMacOS) {
        backend = MacMpvNativeBackend();
        backendKind = PlaybackBackend.macMpvNative;
      } else {
        backend = DesktopLibmpvBackend();
        backendKind = PlaybackBackend.desktopLibmpv;
      }
    case PlaybackPlatform.server:
      throw UnsupportedError('Multiview is not supported on this platform');
  }
  final orchestrator = PlaybackOrchestrator(
    platform: platform,
    adapters: <PlaybackBackend, PlayerAdapter>{backendKind: backend},
    transcodeGateway: const _UnavailableTranscodeGateway(),
    streamSessionGateway: streamSessionGateway,
    retryDelay: Duration.zero,
  );
  return (orchestrator: orchestrator, backend: backend);
}

PlaybackPlatform _playbackPlatformForCurrentTarget() {
  if (kIsWeb) return PlaybackPlatform.server;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => PlaybackPlatform.android,
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => PlaybackPlatform.desktop,
    TargetPlatform.iOS => PlaybackPlatform.apple,
    TargetPlatform.fuchsia => PlaybackPlatform.server,
  };
}

class _UnavailableTranscodeGateway implements PlaybackTranscodeGateway {
  const _UnavailableTranscodeGateway();

  @override
  Future<TranscodeResponse> startServerTranscode(StreamRequest request) {
    throw const TranscodeUnavailableException(
      'Server transcode is not configured for this client session.',
    );
  }

  @override
  Future<BroadcastSession?> startBroadcast(StreamRequest request) {
    throw const TranscodeUnavailableException(
      'Broadcast relay is not configured for this client session.',
    );
  }

  @override
  Future<void> stopBroadcast(String networkId) async {}

  @override
  Future<void> stopServerTranscode({
    required String streamId,
    required String? sessionId,
  }) async {}
}
