enum PlaybackPlatform { android, apple, desktop, server }

enum PlaybackBackend {
  androidExoPlayer,
  androidMpv,
  appleAvKit,
  appleMpvNative,
  desktopLibmpv,
  macMpvNative,
  serverTranscode,
  webVideo,
}

class PlaybackCapabilities {
  const PlaybackCapabilities({
    required this.platform,
    required this.backend,
    required this.displayName,
    required this.supportsDirectStreams,
    required this.supportsServerTranscodeFallback,
    required this.supportsHls,
    required this.supportsMpegTs,
    required this.supportsMp4,
    required this.supportsAdvancedCodecs,
    required this.supportsAudioTrackSelection,
    required this.supportsSubtitleTrackSelection,
    required this.supportsEmbeddedSubtitles,
    required this.supportsExternalSubtitles,
    required this.supportsAdvancedSubtitleFormats,
    required this.supportsPlaybackSpeed,
    required this.supportsSeek,
    required this.supportsLiveSeek,
    this.requiresNetworkTranscode = false,
  });

  final PlaybackPlatform platform;
  final PlaybackBackend backend;
  final String displayName;
  final bool supportsDirectStreams;
  final bool supportsServerTranscodeFallback;
  final bool supportsHls;
  final bool supportsMpegTs;
  final bool supportsMp4;
  final bool supportsAdvancedCodecs;
  final bool supportsAudioTrackSelection;
  final bool supportsSubtitleTrackSelection;
  final bool supportsEmbeddedSubtitles;
  final bool supportsExternalSubtitles;
  final bool supportsAdvancedSubtitleFormats;
  final bool supportsPlaybackSpeed;
  final bool supportsSeek;
  final bool supportsLiveSeek;
  final bool requiresNetworkTranscode;

  static const PlaybackCapabilities androidExoPlayer = PlaybackCapabilities(
    platform: PlaybackPlatform.android,
    backend: PlaybackBackend.androidExoPlayer,
    displayName: 'Android ExoPlayer',
    supportsDirectStreams: true,
    supportsServerTranscodeFallback: true,
    supportsHls: true,
    supportsMpegTs: true,
    supportsMp4: true,
    supportsAdvancedCodecs: false,
    supportsAudioTrackSelection: true,
    supportsSubtitleTrackSelection: true,
    supportsEmbeddedSubtitles: true,
    supportsExternalSubtitles: true,
    supportsAdvancedSubtitleFormats: false,
    supportsPlaybackSpeed: true,
    supportsSeek: true,
    supportsLiveSeek: false,
  );

  static const PlaybackCapabilities androidMpv = PlaybackCapabilities(
    platform: PlaybackPlatform.android,
    backend: PlaybackBackend.androidMpv,
    displayName: 'Android MPV fallback',
    supportsDirectStreams: true,
    supportsServerTranscodeFallback: true,
    supportsHls: true,
    supportsMpegTs: true,
    supportsMp4: true,
    supportsAdvancedCodecs: true,
    supportsAudioTrackSelection: true,
    supportsSubtitleTrackSelection: true,
    supportsEmbeddedSubtitles: true,
    supportsExternalSubtitles: true,
    supportsAdvancedSubtitleFormats: true,
    supportsPlaybackSpeed: true,
    supportsSeek: true,
    supportsLiveSeek: false,
  );

  static const PlaybackCapabilities appleMpvNative = PlaybackCapabilities(
    platform: PlaybackPlatform.apple,
    backend: PlaybackBackend.appleMpvNative,
    displayName: 'Apple native mpv',
    supportsDirectStreams: true,
    supportsServerTranscodeFallback: true,
    supportsHls: true,
    supportsMpegTs: true,
    supportsMp4: true,
    supportsAdvancedCodecs: true,
    supportsAudioTrackSelection: true,
    supportsSubtitleTrackSelection: true,
    supportsEmbeddedSubtitles: true,
    supportsExternalSubtitles: true,
    supportsAdvancedSubtitleFormats: true,
    supportsPlaybackSpeed: true,
    supportsSeek: true,
    supportsLiveSeek: false,
  );

  static const PlaybackCapabilities appleAvKit = PlaybackCapabilities(
    platform: PlaybackPlatform.apple,
    backend: PlaybackBackend.appleAvKit,
    displayName: 'Apple AVKit fallback',
    supportsDirectStreams: true,
    supportsServerTranscodeFallback: true,
    supportsHls: true,
    supportsMpegTs: false,
    supportsMp4: true,
    supportsAdvancedCodecs: false,
    supportsAudioTrackSelection: true,
    supportsSubtitleTrackSelection: true,
    supportsEmbeddedSubtitles: true,
    supportsExternalSubtitles: false,
    supportsAdvancedSubtitleFormats: false,
    supportsPlaybackSpeed: true,
    supportsSeek: true,
    supportsLiveSeek: false,
  );

  static const PlaybackCapabilities desktopLibmpv = PlaybackCapabilities(
    platform: PlaybackPlatform.desktop,
    backend: PlaybackBackend.desktopLibmpv,
    displayName: 'Desktop libmpv',
    supportsDirectStreams: true,
    supportsServerTranscodeFallback: true,
    supportsHls: true,
    supportsMpegTs: true,
    supportsMp4: true,
    supportsAdvancedCodecs: true,
    supportsAudioTrackSelection: true,
    supportsSubtitleTrackSelection: true,
    supportsEmbeddedSubtitles: true,
    supportsExternalSubtitles: true,
    supportsAdvancedSubtitleFormats: true,
    supportsPlaybackSpeed: true,
    supportsSeek: true,
    supportsLiveSeek: false,
  );

  static const PlaybackCapabilities macMpvNative = PlaybackCapabilities(
    platform: PlaybackPlatform.desktop,
    backend: PlaybackBackend.macMpvNative,
    displayName: 'macOS native mpv',
    supportsDirectStreams: true,
    supportsServerTranscodeFallback: true,
    supportsHls: true,
    supportsMpegTs: true,
    supportsMp4: true,
    supportsAdvancedCodecs: true,
    supportsAudioTrackSelection: true,
    supportsSubtitleTrackSelection: true,
    supportsEmbeddedSubtitles: true,
    supportsExternalSubtitles: true,
    supportsAdvancedSubtitleFormats: true,
    supportsPlaybackSpeed: true,
    supportsSeek: true,
    supportsLiveSeek: false,
  );

  static const PlaybackCapabilities serverTranscode = PlaybackCapabilities(
    platform: PlaybackPlatform.server,
    backend: PlaybackBackend.serverTranscode,
    displayName: 'Server transcode fallback',
    supportsDirectStreams: false,
    supportsServerTranscodeFallback: false,
    supportsHls: true,
    supportsMpegTs: false,
    supportsMp4: false,
    supportsAdvancedCodecs: false,
    supportsAudioTrackSelection: false,
    supportsSubtitleTrackSelection: false,
    supportsEmbeddedSubtitles: false,
    supportsExternalSubtitles: false,
    supportsAdvancedSubtitleFormats: false,
    supportsPlaybackSpeed: false,
    // Transcoded output can't be seeked (only direct proxy can); see #98.
    supportsSeek: false,
    supportsLiveSeek: false,
    requiresNetworkTranscode: true,
  );

  /// The browser `<video>` backend (hls.js / mpegts.js / native playback),
  /// registered for [PlaybackPlatform.server] (`kIsWeb`). Unlike
  /// [serverTranscode] -- a fallback other platforms reach only through
  /// `PlaybackTranscodeGateway` when every native backend fails -- this is
  /// the web target's own primary backend, loaded directly like
  /// `androidExoPlayer`/`appleMpvNative` are on their platforms. Direct
  /// streams are supported in the sense that the browser plays whatever the
  /// resolved URL serves (HLS, MPEG-TS, or a native-playable container); a
  /// web build always requests the editor's in-app-player transcoding path
  /// (`proxy=true&player=true`) first, so a stream the browser can't
  /// otherwise decode still gets a server-transcoded HLS rendition.
  static const PlaybackCapabilities webVideo = PlaybackCapabilities(
    platform: PlaybackPlatform.server,
    backend: PlaybackBackend.webVideo,
    displayName: 'Web browser video',
    supportsDirectStreams: true,
    supportsServerTranscodeFallback: false,
    supportsHls: true,
    supportsMpegTs: true,
    supportsMp4: true,
    supportsAdvancedCodecs: false,
    // Through M3U Web: HLS renditions, an MKV's audio tracks, the element's
    // own tracks, and SRT or WebVTT files. Subtitles inside a container (an
    // MKV's) aren't read.
    supportsAudioTrackSelection: true,
    supportsSubtitleTrackSelection: true,
    supportsEmbeddedSubtitles: false,
    supportsExternalSubtitles: true,
    supportsAdvancedSubtitleFormats: false,
    supportsPlaybackSpeed: true,
    supportsSeek: true,
    supportsLiveSeek: false,
  );

  static const List<PlaybackCapabilities> matrix = <PlaybackCapabilities>[
    androidExoPlayer,
    androidMpv,
    appleMpvNative,
    appleAvKit,
    desktopLibmpv,
    macMpvNative,
    serverTranscode,
    webVideo,
  ];

  /// The declared capability rows for [platform], in fallback order.
  /// `PlaybackOrchestrator._nativeBackends()` walks this list filtered by
  /// which backends actually have an adapter registered
  /// (`_adapters.containsKey`) -- this list is the full theoretical catalog
  /// for the platform, not a claim that every row is currently wired up in
  /// `buildPlaybackOrchestrator()` (lib/navigation/app_router.dart) -- see
  /// `apple_backend_feasibility.dart` for what is actually registered per
  /// Apple target.
  static List<PlaybackCapabilities> forPlatform(PlaybackPlatform platform) {
    return switch (platform) {
      PlaybackPlatform.android => const <PlaybackCapabilities>[
        androidExoPlayer,
        androidMpv,
        serverTranscode,
      ],
      PlaybackPlatform.apple => const <PlaybackCapabilities>[
        appleMpvNative,
        appleAvKit,
        serverTranscode,
      ],
      PlaybackPlatform.desktop => const <PlaybackCapabilities>[
        macMpvNative,
        desktopLibmpv,
        serverTranscode,
      ],
      PlaybackPlatform.server => const <PlaybackCapabilities>[webVideo],
    };
  }

  List<String> get unsupportedFeatures {
    final features = <String>[];
    if (!supportsDirectStreams) features.add('direct-streams');
    if (!supportsHls) features.add('hls');
    if (!supportsMpegTs) features.add('mpeg-ts');
    if (!supportsMp4) features.add('mp4');
    if (!supportsAdvancedCodecs) features.add('advanced-codecs');
    if (!supportsAudioTrackSelection) features.add('audio-track-selection');
    if (!supportsSubtitleTrackSelection) {
      features.add('subtitle-track-selection');
    }
    if (!supportsEmbeddedSubtitles) features.add('embedded-subtitles');
    if (!supportsExternalSubtitles) features.add('external-subtitles');
    if (!supportsAdvancedSubtitleFormats) {
      features.add('advanced-subtitle-formats');
    }
    if (!supportsPlaybackSpeed) features.add('playback-speed');
    if (!supportsSeek) features.add('seek');
    if (!supportsLiveSeek) features.add('live-seek');
    return List<String>.unmodifiable(features);
  }
}
