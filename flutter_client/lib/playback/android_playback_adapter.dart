import 'dart:async';

import 'package:flutter/services.dart';

import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';

enum VideoCodec { h264, h265, av1, mpeg2, unknown }

enum AudioCodec { aac, ac3, eac3, dts, mp3, unknown }

class AndroidPlaybackProbe {
  const AndroidPlaybackProbe({
    required this.hardwareCodecs,
    required this.passthroughAudioCodecs,
    required this.serverTranscodeAvailable,
  });

  final Set<VideoCodec> hardwareCodecs;
  final Set<AudioCodec> passthroughAudioCodecs;
  final bool serverTranscodeAvailable;
}

class AndroidBackendCapabilities {
  const AndroidBackendCapabilities({required this.probe});

  final AndroidPlaybackProbe probe;

  bool get supportsSubtitles => true;
  bool get supportsAudioTracks => true;

  List<PlaybackBackend> get fallbackOrder {
    return <PlaybackBackend>[
      PlaybackBackend.androidExoPlayer,
      if (probe.serverTranscodeAvailable) PlaybackBackend.serverTranscode,
    ];
  }

  bool supportsVideo(VideoCodec codec) => probe.hardwareCodecs.contains(codec);

  bool supportsAudio(AudioCodec codec) {
    return switch (codec) {
      AudioCodec.aac || AudioCodec.mp3 => true,
      AudioCodec.ac3 ||
      AudioCodec.eac3 ||
      AudioCodec.dts => probe.passthroughAudioCodecs.contains(codec),
      AudioCodec.unknown => false,
    };
  }
}

/// ExoPlayer drawing into a real `SurfaceView`, which HDR needs.
class AndroidPlaybackAdapter extends _AndroidExoPlayerAdapter
    implements PlatformViewProvider {
  AndroidPlaybackAdapter({
    required super.probe,
    super.playerId = defaultPlayerId,
    super.media3Host,
  });

  static const String defaultPlayerId = 'primary';
  static const String platformViewTypeId = 'm3u_tv/android_exo_view';

  @override
  String get platformViewType => platformViewTypeId;

  @override
  Map<String, dynamic>? get platformViewCreationParams => <String, dynamic>{
    'playerId': playerId,
  };

  /// Tears down the native ExoPlayer instance without closing [onState]/
  /// [onError], so this adapter is still safe to [load] again later. See
  /// `PlatformViewProvider.releaseNativeView`.
  @override
  Future<void> releaseNativeView() async {
    await _media3Host.dispose(preserveDisplayMode: true);
  }
}

/// ExoPlayer for one Multiview tile, drawing into a Flutter texture (see the
/// native Media3PlaybackPlugin's class doc for why) and silent until
/// [setVolume] says otherwise.
class AndroidMultiviewAdapter extends _AndroidExoPlayerAdapter
    implements VideoTextureProvider {
  AndroidMultiviewAdapter({
    required super.probe,
    required super.playerId,
    super.media3Host,
  });

  int? _textureId;
  bool _loadRequested = false;

  // Every load builds a new native player, including the orchestrator's own
  // retries, so each one is told.
  double _volume = 0;

  @override
  int? get textureId => _textureId;

  @override
  Future<void> _loadNative(PlaybackSource source) {
    _loadRequested = true;
    return _media3Host.load(source, isTile: true, volume: _volume);
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume;
    if (!_loadRequested) return;
    try {
      await super.setVolume(volume);
    } on PlatformException {
      // No native player right now: the next load takes the volume.
    }
  }

  @override
  void _handleNativeEvent(AndroidMedia3Event event) {
    if (event.type == AndroidMedia3EventType.disposed) {
      _textureId = null;
    } else if (event.textureId != null) {
      _textureId = event.textureId;
    }
    super._handleNativeEvent(event);
  }
}

abstract class _AndroidExoPlayerAdapter
    implements
        PlayerAdapter,
        RuntimeSubtitleProvider,
        MultiviewBackend,
        DisplayModeController,
        SyncOffsetProvider,
        SubtitleStyleProvider {
  _AndroidExoPlayerAdapter({
    required AndroidPlaybackProbe probe,
    required this.playerId,
    AndroidMedia3Host? media3Host,
  }) : androidCapabilities = AndroidBackendCapabilities(probe: probe),
       _media3Host =
           media3Host ?? MethodChannelAndroidMedia3Host(playerId: playerId) {
    _eventSubscription = _media3Host.events
        .where((event) => event.playerId == null || event.playerId == playerId)
        .listen(_handleNativeEvent);
  }

  final String playerId;

  final AndroidBackendCapabilities androidCapabilities;
  final AndroidMedia3Host _media3Host;
  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();
  final StreamController<PlaybackError> _errorController =
      StreamController<PlaybackError>.broadcast();
  final List<String> _decisionLog = <String>[];
  StreamSubscription<AndroidMedia3Event>? _eventSubscription;

  PlaybackBackend _activeBackend = PlaybackBackend.androidExoPlayer;

  PlaybackState _state = const PlaybackState.idle(
    backend: PlaybackBackend.androidExoPlayer,
  );

  PlaybackBackend get activeBackend => _activeBackend;

  List<String> get decisionLog => List<String>.unmodifiable(_decisionLog);

  @override
  PlaybackCapabilities get capabilities {
    return switch (_activeBackend) {
      PlaybackBackend.androidExoPlayer => PlaybackCapabilities.androidExoPlayer,
      PlaybackBackend.androidMpv => PlaybackCapabilities.androidMpv,
      PlaybackBackend.serverTranscode => PlaybackCapabilities.serverTranscode,
      PlaybackBackend.appleMpvNative ||
      PlaybackBackend.appleAvKit ||
      PlaybackBackend.desktopLibmpv ||
      PlaybackBackend.macMpvNative ||
      PlaybackBackend.webVideo => PlaybackCapabilities.androidExoPlayer,
    };
  }

  @override
  Stream<PlaybackError> get onError => _errorController.stream;

  @override
  Stream<PlaybackState> get onState => _stateController.stream;

  @override
  Future<void> load(PlaybackSource source) async {
    final fallbackReason = _fallbackReason(source);
    if (fallbackReason == null) {
      _activeBackend = PlaybackBackend.androidExoPlayer;
      _decisionLog.add('direct:exo-player');
      _emit(
        PlaybackState(
          backend: _activeBackend,
          status: PlaybackStatus.loading,
          source: source,
          position: source.startPosition,
        ),
      );
      try {
        await _loadNative(source);
      } on PlatformException catch (error) {
        final exception = PlaybackException(
          message: error.message ?? 'Android Media3 load failed',
          backend: PlaybackBackend.androidExoPlayer,
          code: error.code,
          recoverable: true,
        );
        _errorController.add(PlaybackError.fromException(exception));
        throw exception;
      }
      return;
    }

    if (androidCapabilities.probe.serverTranscodeAvailable) {
      _activeBackend = PlaybackBackend.serverTranscode;
      _decisionLog.add('fallback:server-transcode:$fallbackReason');
    } else {
      final error = PlaybackException.unsupported(
        'Android Media3 cannot handle ${source.uri} and server transcode is unavailable',
        backend: PlaybackBackend.androidExoPlayer,
      );
      _decisionLog.add('error:unsupported:$fallbackReason');
      _errorController.add(PlaybackError.fromException(error));
      throw error;
    }

    _emit(
      PlaybackState(
        backend: _activeBackend,
        status: PlaybackStatus.ready,
        source: source,
        position: source.startPosition,
        audioTracks: const <PlaybackTrack>[
          PlaybackTrack(id: 'primary', label: 'Primary audio'),
        ],
        subtitleTracks: const <PlaybackTrack>[
          PlaybackTrack(id: 'embedded', label: 'Embedded subtitles'),
        ],
      ),
    );
  }

  Future<void> _loadNative(PlaybackSource source) => _media3Host.load(source);

  @override
  Future<void> play() async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.play();
    }
    _emit(_state.copyWith(status: PlaybackStatus.playing));
  }

  @override
  Future<void> pause() async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.pause();
    }
    _emit(_state.copyWith(status: PlaybackStatus.paused));
  }

  @override
  Future<void> seek(Duration position) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.seek(position);
    }
    _emit(_state.copyWith(position: position));
  }

  @override
  Future<void> stop() async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.stop();
    }
    _emit(_state.copyWith(status: PlaybackStatus.stopped));
  }

  @override
  Future<void> setAudioTrack(String? trackId) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setAudioTrack(trackId);
    }
    _emit(
      _state.copyWith(
        selectedAudioTrackId: trackId,
        isAudioTrackSelectionKnown: true,
      ),
    );
  }

  @override
  Future<void> setSubtitleTrack(String? trackId) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setSubtitleTrack(trackId);
    }
    _emit(
      _state.copyWith(
        selectedSubtitleTrackId: trackId,
        isSubtitleTrackSelectionKnown: true,
      ),
    );
  }

  @override
  Future<void> addExternalSubtitle(ExternalSubtitle subtitle) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.addExternalSubtitle(subtitle);
    }
  }

  @override
  Future<void> setAudioDelay(Duration delay) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setSyncOffset(
        property: 'audio-delay',
        milliseconds: delay.inMilliseconds,
      );
    }
  }

  @override
  Future<void> setSubtitleDelay(Duration delay) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setSyncOffset(
        property: 'sub-delay',
        milliseconds: delay.inMilliseconds,
      );
    }
  }

  @override
  Future<void> setSubtitleStyle(SubtitleStyle? style) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setSubtitleStyle(SubtitleStyle.media3Arguments(style));
    }
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    if (!speed.isFinite || speed <= 0) {
      throw ArgumentError.value(
        speed,
        'speed',
        'Playback speed must be finite and greater than zero',
      );
    }
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setPlaybackSpeed(speed);
    }
    _emit(_state.copyWith(playbackSpeed: speed));
  }

  @override
  Future<void> setVolume(double volume) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setVolume(volume);
    }
  }

  @override
  Future<void> setAllowDisplayModeChanges(bool allowed) async {
    if (_activeBackend == PlaybackBackend.androidExoPlayer) {
      await _media3Host.setAllowDisplayModeChanges(allowed);
    }
  }

  @override
  Future<void> dispose() async {
    await _eventSubscription?.cancel();
    await _media3Host.dispose();
    await _stateController.close();
    await _errorController.close();
  }

  String? _fallbackReason(PlaybackSource source) {
    final decoderFailure = source.metadata['decoderFailure'];
    if (decoderFailure == 'black-screen') return 'black-screen';
    if (decoderFailure == 'decoder-failure') return 'decoder-failure';

    final videoCodecName = source.videoCodec;
    if (videoCodecName != null) {
      final videoCodec = _videoCodecFromSource(videoCodecName);
      if (videoCodec == VideoCodec.unknown ||
          !androidCapabilities.supportsVideo(videoCodec)) {
        return 'unsupported-codec';
      }
    }

    final audioCodecName = source.audioCodec;
    if (audioCodecName != null) {
      final audioCodec = _audioCodecFromSource(audioCodecName);
      if (audioCodec == AudioCodec.unknown ||
          !androidCapabilities.supportsAudio(audioCodec)) {
        return 'unsupported-codec';
      }
    }

    return null;
  }

  VideoCodec _videoCodecFromSource(String? value) {
    return switch (value?.toLowerCase()) {
      'h264' || 'avc' => VideoCodec.h264,
      'h265' || 'hevc' => VideoCodec.h265,
      'av1' => VideoCodec.av1,
      'mpeg2' || 'mpeg-2' => VideoCodec.mpeg2,
      _ => VideoCodec.unknown,
    };
  }

  AudioCodec _audioCodecFromSource(String? value) {
    return switch (value?.toLowerCase()) {
      'aac' => AudioCodec.aac,
      'ac3' || 'ac-3' => AudioCodec.ac3,
      'eac3' || 'e-ac-3' => AudioCodec.eac3,
      'dts' => AudioCodec.dts,
      'mp3' => AudioCodec.mp3,
      _ => AudioCodec.unknown,
    };
  }

  void _emit(PlaybackState state) {
    _state = state;
    _stateController.add(state);
  }

  void _handleNativeEvent(AndroidMedia3Event event) {
    if (_state.source == null && event.uri == null) return;
    if (event.type == AndroidMedia3EventType.error) {
      _errorController.add(
        PlaybackError(
          backend: PlaybackBackend.androidExoPlayer,
          message: event.message ?? 'Android Media3 playback failed',
          code: event.code ?? 'android-media3-error',
          recoverable: event.recoverable,
          position: event.position,
        ),
      );
      return;
    }

    final status = switch (event.type) {
      AndroidMedia3EventType.buffering => PlaybackStatus.buffering,
      AndroidMedia3EventType.ready => PlaybackStatus.ready,
      AndroidMedia3EventType.playing => PlaybackStatus.playing,
      AndroidMedia3EventType.end => PlaybackStatus.completed,
      AndroidMedia3EventType.stopped => PlaybackStatus.stopped,
      AndroidMedia3EventType.disposed => PlaybackStatus.stopped,
      AndroidMedia3EventType.error => _state.status,
    };
    var nextState = _state.copyWith(
      backend: PlaybackBackend.androidExoPlayer,
      status: status,
      position: event.position ?? _state.position,
      duration: event.duration,
      audioTracks: event.audioTracks,
      subtitleTracks: event.subtitleTracks,
      videoAspectRatio: event.videoAspectRatio,
    );
    if (event.hasSelectedAudioTrackId) {
      nextState = nextState.copyWith(
        selectedAudioTrackId: event.selectedAudioTrackId,
        isAudioTrackSelectionKnown: true,
      );
    }
    if (event.hasSelectedSubtitleTrackId) {
      nextState = nextState.copyWith(
        selectedSubtitleTrackId: event.selectedSubtitleTrackId,
        isSubtitleTrackSelectionKnown: true,
      );
    }
    _emit(nextState);
  }
}

abstract class AndroidMedia3Host {
  Stream<AndroidMedia3Event> get events;

  /// [isTile]: a Multiview tile, starting at [volume].
  Future<void> load(
    PlaybackSource source, {
    bool isTile = false,
    double volume = 1,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> stop();
  Future<void> setAudioTrack(String? trackId);
  Future<void> setSubtitleTrack(String? trackId);
  Future<void> addExternalSubtitle(ExternalSubtitle subtitle);
  Future<void> setPlaybackSpeed(double speed);

  /// `audio-delay` or `sub-delay`, as mpv names them; positive plays later.
  Future<void> setSyncOffset({
    required String property,
    required int milliseconds,
  });
  Future<void> setVolume(double volume);

  /// [SubtitleStyle.media3Arguments]; null puts back the view's own style.
  Future<void> setSubtitleStyle(Map<String, Object?>? style);

  /// See [DisplayModeController].
  Future<void> setAllowDisplayModeChanges(
    bool allowed,
  );

  /// [preserveDisplayMode]: true when this teardown is a mid-playback
  /// backend handoff (see `PlatformViewProvider.releaseNativeView`) rather
  /// than a genuine stop, so a native Auto Frame Rate switch stays applied
  /// instead of being restored-then-immediately-reapplied by the backend
  /// this hands off to. See `FrameRateManager`'s class doc on Android.
  Future<void> dispose({bool preserveDisplayMode = false});
}

// The plugin exposes exactly one method+event channel pair regardless of how
// many concurrent players are open, so the broadcast event stream must be
// listened to exactly once here and shared -- a second receiveBroadcastStream()
// listener would silently steal events from the first instead of adding a
// second subscriber. Every [AndroidPlaybackAdapter] instance filters this
// shared stream down to its own playerId.
//
// `receiveBroadcastStream()` already returns a broadcast stream, and `.map`
// preserves that -- no extra `.asBroadcastStream()` wrapping is needed (and
// actively breaks resubscription across sequential loads/disposes: its
// default pause/resume semantics leave the upstream subscription paused
// rather than fully cancelled between listeners, so a later listener never
// re-triggers the platform channel's "listen" handshake).
Stream<AndroidMedia3Event>? _sharedMedia3Events;
Stream<AndroidMedia3Event> _media3Events(EventChannel channel) {
  return _sharedMedia3Events ??= channel.receiveBroadcastStream().map((raw) {
    final map = Map<String, Object?>.from(raw! as Map<Object?, Object?>);
    return AndroidMedia3Event.fromMap(map);
  });
}

class MethodChannelAndroidMedia3Host implements AndroidMedia3Host {
  MethodChannelAndroidMedia3Host({
    required this.playerId,
    MethodChannel methodChannel = const MethodChannel(_methodChannelName),
    EventChannel eventChannel = const EventChannel(_eventChannelName),
  }) : _method = methodChannel,
       _event = eventChannel;

  static const String _methodChannelName = 'm3u_tv/android_media3';
  static const String _eventChannelName = 'm3u_tv/android_media3/events';

  final String playerId;
  final MethodChannel _method;
  final EventChannel _event;

  @override
  Stream<AndroidMedia3Event> get events => _media3Events(_event);

  @override
  Future<void> load(
    PlaybackSource source, {
    bool isTile = false,
    double volume = 1,
  }) async {
    await _method.invokeMethod<Object?>('load', <String, Object?>{
      'playerId': playerId,
      if (isTile) ...{'isTile': true, 'volume': volume},
      'source': <String, Object?>{
        'uri': source.uri,
        'title': source.title,
        'startPositionMs': source.startPosition.inMilliseconds,
        'isLive': source.isLive,
        'videoCodec': source.videoCodec,
        'audioCodec': source.audioCodec,
        'userAgent': source.userAgent,
        'headers': source.headers,
        'metadata': source.metadata,
        'matchDisplayRefreshRate': source.matchDisplayRefreshRate,
        'allowDisplayModeChanges': source.allowDisplayModeChanges,
        'externalSubtitles': source.externalSubtitles
            .map(
              (subtitle) => <String, Object?>{
                'uri': subtitle.uri,
                'title': subtitle.title,
                'language': subtitle.language,
              },
            )
            .toList(growable: false),
      },
    });
  }

  @override
  Future<void> play() => _method.invokeMethod<void>('play', <String, Object?>{
    'playerId': playerId,
  });

  @override
  Future<void> pause() => _method.invokeMethod<void>('pause', <String, Object?>{
    'playerId': playerId,
  });

  @override
  Future<void> seek(Duration position) => _method.invokeMethod<void>(
    'seek',
    <String, Object?>{
      'playerId': playerId,
      'positionMs': position.inMilliseconds,
    },
  );

  @override
  Future<void> stop() => _method.invokeMethod<void>('stop', <String, Object?>{
    'playerId': playerId,
  });

  @override
  Future<void> setAudioTrack(String? trackId) =>
      _method.invokeMethod<void>('setAudioTrack', <String, Object?>{
        'playerId': playerId,
        'trackId': trackId,
      });

  @override
  Future<void> setSubtitleTrack(String? trackId) =>
      _method.invokeMethod<void>('setSubtitleTrack', <String, Object?>{
        'playerId': playerId,
        'trackId': trackId,
      });

  @override
  Future<void> addExternalSubtitle(ExternalSubtitle subtitle) =>
      _method.invokeMethod<void>('addExternalSubtitle', <String, Object?>{
        'playerId': playerId,
        'uri': subtitle.uri,
        'title': subtitle.title,
        'language': subtitle.language,
      });

  @override
  Future<void> setPlaybackSpeed(double speed) =>
      _method.invokeMethod<void>('setPlaybackSpeed', <String, Object?>{
        'playerId': playerId,
        'speed': speed,
      });

  @override
  Future<void> setSyncOffset({
    required String property,
    required int milliseconds,
  }) => _method.invokeMethod<void>('setSyncOffset', <String, Object?>{
    'playerId': playerId,
    'property': property,
    'milliseconds': milliseconds,
  });

  @override
  Future<void> setSubtitleStyle(Map<String, Object?>? style) =>
      _method.invokeMethod<void>('setSubtitleStyle', <String, Object?>{
        'playerId': playerId,
        'style': style,
      });

  @override
  Future<void> setVolume(double volume) =>
      _method.invokeMethod<void>('setVolume', <String, Object?>{
        'playerId': playerId,
        'volume': volume,
      });

  @override
  Future<void> setAllowDisplayModeChanges(bool allowed) =>
      _method.invokeMethod<void>(
        'setAllowDisplayModeChanges',
        <String, Object?>{'playerId': playerId, 'allowed': allowed},
      );

  @override
  Future<void> dispose({bool preserveDisplayMode = false}) async {
    try {
      await _method.invokeMethod<void>('dispose', <String, Object?>{
        'playerId': playerId,
        'preserveDisplayMode': preserveDisplayMode,
      });
    } on MissingPluginException {
      return;
    }
  }
}

enum AndroidMedia3EventType {
  buffering,
  ready,
  playing,
  error,
  end,
  stopped,
  disposed,
}

class AndroidMedia3Event {
  const AndroidMedia3Event({
    required this.type,
    this.playerId,
    this.uri,
    this.position,
    this.duration,
    this.textureId,
    this.videoAspectRatio,
    this.audioTracks,
    this.subtitleTracks,
    this.selectedAudioTrackId,
    this.selectedSubtitleTrackId,
    bool? hasSelectedAudioTrackId,
    bool? hasSelectedSubtitleTrackId,
    this.code,
    this.message,
    this.recoverable = false,
  }) : hasSelectedAudioTrackId =
           hasSelectedAudioTrackId ?? selectedAudioTrackId != null,
       hasSelectedSubtitleTrackId =
           hasSelectedSubtitleTrackId ?? selectedSubtitleTrackId != null;

  factory AndroidMedia3Event.fromMap(Map<String, Object?> map) {
    return AndroidMedia3Event(
      type: _typeFromString(map['type'] as String?),
      playerId: map['playerId'] as String?,
      uri: map['uri'] as String?,
      position: map['positionMs'] is num
          ? Duration(milliseconds: (map['positionMs']! as num).round())
          : null,
      duration: map['durationMs'] is num
          ? Duration(milliseconds: (map['durationMs']! as num).round())
          : null,
      textureId: (map['textureId'] as num?)?.toInt(),
      videoAspectRatio: playbackAspectRatioFromValues(
        aspectRatio:
            map['videoAspectRatio'] ??
            map['displayAspectRatio'] ??
            map['aspectRatio'],
        width: map['videoWidth'] ?? map['width'],
        height: map['videoHeight'] ?? map['height'],
      ),
      audioTracks: _tracksFromMap(map['audioTracks']),
      subtitleTracks: _tracksFromMap(map['subtitleTracks']),
      selectedAudioTrackId: map['selectedAudioTrackId'] as String?,
      selectedSubtitleTrackId: map['selectedSubtitleTrackId'] as String?,
      hasSelectedAudioTrackId: map.containsKey('selectedAudioTrackId'),
      hasSelectedSubtitleTrackId: map.containsKey('selectedSubtitleTrackId'),
      code: map['code'] as String?,
      message: map['message'] as String?,
      recoverable: map['recoverable'] == true,
    );
  }

  final AndroidMedia3EventType type;
  final String? playerId;
  final String? uri;
  final Duration? position;
  final Duration? duration;
  final int? textureId;
  final double? videoAspectRatio;
  final List<PlaybackTrack>? audioTracks;
  final List<PlaybackTrack>? subtitleTracks;
  final String? selectedAudioTrackId;
  final String? selectedSubtitleTrackId;
  final bool hasSelectedAudioTrackId;
  final bool hasSelectedSubtitleTrackId;
  final String? code;
  final String? message;
  final bool recoverable;

  static List<PlaybackTrack>? _tracksFromMap(Object? raw) {
    if (raw == null) return null;
    return (raw as List<Object?>)
        .map(
          (item) => Map<String, Object?>.from(item! as Map<Object?, Object?>),
        )
        .map(
          (track) => PlaybackTrack(
            id: track['id']! as String,
            label: track['label']! as String,
            language: track['language'] as String?,
          ),
        )
        .toList(growable: false);
  }

  static AndroidMedia3EventType _typeFromString(String? value) {
    return switch (value) {
      'buffering' => AndroidMedia3EventType.buffering,
      'ready' => AndroidMedia3EventType.ready,
      'playing' => AndroidMedia3EventType.playing,
      'error' => AndroidMedia3EventType.error,
      'end' => AndroidMedia3EventType.end,
      'stopped' => AndroidMedia3EventType.stopped,
      'disposed' => AndroidMedia3EventType.disposed,
      _ => AndroidMedia3EventType.error,
    };
  }
}
