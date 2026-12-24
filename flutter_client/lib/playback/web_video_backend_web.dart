import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:http/http.dart' as http;
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';
import 'package:m3u_tv/playback/web_stream_kind.dart';
import 'package:web/web.dart' as web;

PlayerAdapter createWebVideoBackend() => WebVideoBackend();

// --- M3U Web interop (github.com/m3ue/m3u-web, web/m3u-web/) -------------

@JS('M3uWeb.attachKind')
external _JsAttached _attachKind(
  String kind,
  web.HTMLVideoElement video,
  JSAny options,
  JSObject callbacks,
);

@JS()
extension type _JsAttached._(JSObject _) implements JSObject {
  external void destroy();
  external void setAudioTrack(String id);
  external void setSubtitleTrack(String? id);
}

/// The stream's tracks and the picked ones, from M3U Web's `onTracks` (each
/// call is the whole set). A null [subtitleId] is subtitles off.
@JS()
extension type _JsTracks._(JSObject _) implements JSObject {
  external JSArray<_JsTrack> get audio;
  external JSArray<_JsTrack> get subtitles;
  external String? get audioId;
  external String? get subtitleId;
}

@JS()
extension type _JsTrack._(JSObject _) implements JSObject {
  external String get id;
  external String get label;
  external String? get language;
}

@JS()
extension type _JsPlaybackError._(JSObject _) implements JSObject {
  external String get code;
  external String? get detail;
}

/// What M3U Web has learned about the stream so far (each call names only
/// what's new). Codec names are display names (`H.264`, `E-AC-3`).
@JS()
extension type _JsStreamDetails._(JSObject _) implements JSObject {
  external String? get engine;
  external bool? get audioConverted;
  external String? get videoCodec;
  external String? get audioCodec;
}

/// Renders through a browser `<video>` element, played by M3U Web, the
/// engine M3U Editor's in-app player shares: hls.js for HLS manifests,
/// mpegts.js for raw MPEG-TS (converting AC-3 audio to AAC when the browser
/// turns it down), Mediabunny for an MKV the server passed through, and the
/// browser's own native playback for everything else (direct-proxied VOD in a
/// browser-playable container, or Safari's built-in HLS).
///
/// Every load appends `proxy=true&player=true` to the stream URL so the
/// editor routes it through `M3uProxyApiController::channelPlayer`/
/// `episodePlayer`, applying the admin's In-App Player Transcoding profile
/// (Settings > Proxy) instead of the playlist-level profile meant for
/// external clients (VLC, Kodi, etc.) -- a browser can't decode everything
/// those profiles output, so it needs the same compatibility-first path the
/// editor's own player uses. The resolved format isn't known until the
/// server redirects, so each load first probes the URL's `Content-Type`
/// (reading only the response headers, then cancelling the body) before
/// picking which of the playback paths above to use.
class WebVideoBackend
    implements PlayerAdapter, HtmlViewProvider, SubtitleStyleProvider {
  WebVideoBackend() : platformViewType = 'm3u_tv/web_video_view-$_nextViewId' {
    _nextViewId += 1;
    _video
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'contain'
      ..style.backgroundColor = 'transparent'
      ..playsInline = true
      ..controls = false;
    _attachVideoListeners();
    ui_web.platformViewRegistry.registerViewFactory(
      platformViewType,
      (int viewId) => _video,
    );
  }

  static int _nextViewId = 0;

  static const String _transcodeHint =
      'An In-App Player Transcoding profile (Settings > Proxy in M3U '
      'Editor) can convert it.';

  @override
  final String platformViewType;

  final web.HTMLVideoElement _video =
      web.document.createElement('video') as web.HTMLVideoElement;
  final http.Client _probeClient = http.Client();

  _JsAttached? _attached;
  _StreamDetails _details = const _StreamDetails();

  /// The audio track M3U Web plays, and whether the picker turned audio off
  /// (muted, see [setAudioTrack]).
  String? _audioTrackId;
  bool _audioOff = false;

  /// Pending while [load] waits for an MKV to open, so its first error
  /// fails the load (as [_pendingNativeLoad] does for a direct source).
  Completer<_JsPlaybackError?>? _pendingReady;

  /// Pending while [load] waits on a direct `<video>` source, so its first
  /// `loadedmetadata`/`error` resolves the load instead of reaching
  /// [onError]. An error there would start the orchestrator's mid-playback
  /// retry, whose own repeat of the error is dropped while it's still
  /// inside load(), leaving a stopped player with no message.
  Completer<web.MediaError?>? _pendingNativeLoad;

  /// How long [load] waits for a direct source's metadata before handing
  /// over to the normal buffering/error events.
  static const Duration _nativeLoadTimeout = Duration(seconds: 30);
  final List<({String type, JSFunction listener})> _videoListeners =
      <({String type, JSFunction listener})>[];

  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();
  final StreamController<PlaybackError> _errorController =
      StreamController<PlaybackError>.broadcast();

  PlaybackState _state = const PlaybackState.idle(
    backend: PlaybackBackend.webVideo,
  );
  int _generation = 0;

  @override
  PlaybackCapabilities get capabilities => PlaybackCapabilities.webVideo;

  @override
  Stream<PlaybackState> get onState => _stateController.stream;

  @override
  Stream<PlaybackError> get onError => _errorController.stream;

  @override
  Future<void> load(PlaybackSource source) async {
    final generation = ++_generation;
    _emit(
      _state.copyWith(
        backend: PlaybackBackend.webVideo,
        status: PlaybackStatus.loading,
        engine: null,
        source: source,
        position: source.startPosition,
        audioTracks: const <PlaybackTrack>[],
        subtitleTracks: const <PlaybackTrack>[],
        selectedAudioTrackId: null,
        selectedSubtitleTrackId: null,
        isAudioTrackSelectionKnown: false,
        isSubtitleTrackSelectionKnown: false,
      ),
    );
    _audioTrackId = null;
    _audioOff = false;
    _video.muted = false;

    _teardownActivePlayer();

    final uri = _withInAppPlayerParams(source.uri);
    final kind = await _probeStreamKind(uri, isLive: source.isLive);
    if (generation != _generation) return; // superseded by a newer load()

    try {
      await _attach(kind, uri, source, generation);
    } on PlaybackException {
      rethrow;
    } on Object catch (error) {
      throw PlaybackException(
        message: 'Web video load failed: $error',
        backend: PlaybackBackend.webVideo,
        code: 'web_video_load_failed',
        recoverable: true,
      );
    }
    if (generation != _generation) return;

    // Every other backend autoplays once loaded (mpv/ExoPlayer default to
    // playing on load) -- PlayerScreen only calls orchestrator.play() from
    // its own manual play/pause toggle, never after a load completes, so
    // this backend has to start itself the same way. Safe to call this
    // unprompted: load() only ever runs as a result of the user picking
    // something to watch, so the browser's autoplay gesture requirement is
    // already satisfied. Not awaited: the promise stays pending until frames
    // arrive, and a load() stuck on it makes the orchestrator drop the error
    // when its retry fails too, leaving an endless spinner.
    unawaited(play());
  }

  @override
  Future<void> play() async {
    try {
      await _video.play().toDart;
    } on Object {
      // Autoplay can be rejected (no user gesture yet); the player screen's
      // own play/pause control is the user gesture that normally follows.
    }
  }

  @override
  Future<void> pause() async => _video.pause();

  @override
  Future<void> seek(Duration position) async {
    _video.currentTime = position.inMilliseconds / 1000;
    _emit(_state.copyWith(position: position));
  }

  @override
  Future<void> stop() async {
    ++_generation;
    _settlePendingNativeLoad();
    _teardownActivePlayer();
    _video.removeAttribute('src');
    _emit(_state.copyWith(status: PlaybackStatus.stopped));
  }

  /// A null [trackId] is the picker's "Audio off": the browser can't turn
  /// a stream's audio off, so it mutes until a track is picked again.
  @override
  Future<void> setAudioTrack(String? trackId) async {
    _audioOff = trackId == null;
    _video.muted = _audioOff;
    // M3U Web reports the switch through onTracks
    if (trackId != null) _attached?.setAudioTrack(trackId);
    _emit(
      _state.copyWith(
        selectedAudioTrackId: _audioOff ? null : _audioTrackId,
        isAudioTrackSelectionKnown: _audioSelectionKnown,
      ),
    );
  }

  @override
  Future<void> setSubtitleTrack(String? trackId) async {
    _attached?.setSubtitleTrack(trackId);
  }

  static const String _subtitleStyleElementId = 'm3u-tv-subtitle-style';

  /// One stylesheet for the page: the browser draws the cues, and a `::cue`
  /// rule is the only way to style them.
  @override
  Future<void> setSubtitleStyle(SubtitleStyle? style) async {
    final existing = web.document.getElementById(_subtitleStyleElementId);
    if (style == null) {
      existing?.remove();
      return;
    }
    final element =
        (existing ??
              (web.document.createElement('style')
                ..id = _subtitleStyleElementId))
          ..textContent = SubtitleStyle.cueCss(style);
    if (existing == null) web.document.head?.append(element);
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    _video.playbackRate = speed;
    _emit(_state.copyWith(playbackSpeed: speed));
  }

  @override
  Future<void> dispose() async {
    ++_generation;
    _settlePendingNativeLoad();
    _teardownActivePlayer();
    for (final entry in _videoListeners) {
      _video.removeEventListener(entry.type, entry.listener);
    }
    _videoListeners.clear();
    _probeClient.close();
    await _stateController.close();
    await _errorController.close();
  }

  /// Waits for the direct source just assigned to [_video] to either load
  /// its metadata or fail, and turns a failure into a [PlaybackException]
  /// like the native backends throw for a file they can't open (e.g. an MKV
  /// the In-App Player Transcoding profile didn't convert).
  Future<void> _awaitNativeLoad(int generation) async {
    final pending = Completer<web.MediaError?>();
    _pendingNativeLoad = pending;
    final web.MediaError? error;
    try {
      error = await pending.future.timeout(
        _nativeLoadTimeout,
        onTimeout: () => null,
      );
    } finally {
      if (identical(_pendingNativeLoad, pending)) _pendingNativeLoad = null;
    }
    if (error == null || generation != _generation) return;
    final isNetworkError = error.code == web.MediaError.MEDIA_ERR_NETWORK;
    throw PlaybackException(
      message: isNetworkError
          ? "The video couldn't be loaded from the server."
          : "This browser can't play this video format. $_transcodeHint",
      backend: PlaybackBackend.webVideo,
      code: isNetworkError ? 'web_video_network' : 'web_video_unsupported',
      recoverable: true,
    );
  }

  void _settlePendingNativeLoad([web.MediaError? error]) {
    final pending = _pendingNativeLoad;
    if (pending == null || pending.isCompleted) return;
    _pendingNativeLoad = null;
    pending.complete(error);
  }

  // --- Format probing -----------------------------------------------------

  /// Resolves [uri]'s format by reading only the response headers, then
  /// cancelling the body -- avoids buffering a live stream's unbounded body
  /// just to learn its format. A failed request falls back to [uri]'s
  /// extension; the chosen player surfaces its own error if the URL genuinely
  /// doesn't work.
  Future<WebStreamKind> _probeStreamKind(
    Uri uri, {
    required bool isLive,
  }) async {
    var contentType = '';
    Uri? resolvedUri;
    try {
      final streamed = await _probeClient.send(http.Request('GET', uri));
      contentType = streamed.headers['content-type'] ?? '';
      if (streamed case http.BaseResponseWithUrl(:final url)) {
        resolvedUri = url;
      }
      unawaited(streamed.stream.listen((_) {}).cancel());
    } on Object {
      // Falls back to the requested URL.
    }
    return webStreamKind(
      contentType: contentType,
      requestedUri: uri,
      resolvedUri: resolvedUri,
      isLive: isLive,
    );
  }

  Uri _withInAppPlayerParams(String rawUri) {
    final parsed = Uri.parse(rawUri);
    if (parsed.scheme != 'http' && parsed.scheme != 'https') return parsed;
    final params = Map<String, String>.from(parsed.queryParameters)
      ..putIfAbsent('proxy', () => 'true')
      ..putIfAbsent('player', () => 'true');
    return parsed.replace(queryParameters: params);
  }

  // --- M3U Web ------------------------------------------------------------

  static String _kindName(WebStreamKind kind) => switch (kind) {
    WebStreamKind.hls => 'hls',
    WebStreamKind.mpegTs => 'mpegts',
    WebStreamKind.matroska => 'mkv',
    WebStreamKind.native => 'native',
  };

  /// Attaches [uri] to [_video] through M3U Web. A direct source waits for
  /// its metadata ([_awaitNativeLoad]) and an MKV for its file to open, so
  /// either failing throws; an HLS or MPEG-TS stream's errors arrive later,
  /// on [onError].
  Future<void> _attach(
    WebStreamKind kind,
    Uri uri,
    PlaybackSource source,
    int generation,
  ) async {
    await _ensureScriptLoaded(
      _m3uWebScriptUrl,
      globalName: 'M3uWeb',
      isModule: true,
    );
    if (generation != _generation) return;
    final isMkv = kind == WebStreamKind.matroska;
    final ready = isMkv ? Completer<_JsPlaybackError?>() : null;
    _pendingReady = ready;
    _details = const _StreamDetails();

    // An error M3U Web reports from inside attachKind (no HLS support at
    // all) fails this load, like a failed MKV open: as an onError while
    // load() runs, the orchestrator would drop its retry's repeat of it.
    var attaching = true;
    _JsPlaybackError? attachError;
    final callbacks = JSObject()
      ..['onReady'] = () {
        if (generation != _generation) return;
        if (ready != null && !ready.isCompleted) ready.complete(null);
      }.toJS
      ..['onError'] = (_JsPlaybackError error) {
        if (generation != _generation) return;
        if (attaching) {
          attachError ??= error;
          return;
        }
        if (ready != null && !ready.isCompleted) {
          ready.complete(error);
          return;
        }
        _errorController.add(_playbackError(error, isMkv: isMkv));
      }.toJS
      ..['onDetails'] = (_JsStreamDetails details) {
        if (generation != _generation) return;
        _details = _details.merge(details);
        _setEngine(_details.label);
      }.toJS
      ..['onTracks'] = (_JsTracks tracks) {
        if (generation != _generation) return;
        _emitTracks(tracks);
      }.toJS;
    try {
      _attached = _attachKind(
        _kindName(kind),
        _video,
        <String, Object?>{
          'url': uri.toString(),
          'live': source.isLive,
          // M3U Web starts a live stream at its live edge, whatever this says
          // (a live source has no start position today).
          'startSeconds': source.startPosition.inMilliseconds / 1000,
          'subtitles': <Map<String, Object?>>[
            for (final subtitle in source.externalSubtitles)
              <String, Object?>{
                'url': subtitle.uri,
                'label': subtitle.title,
                'language': subtitle.language,
              },
          ],
        }.jsify()!,
        callbacks,
      );
    } finally {
      attaching = false;
    }
    final failedToAttach = attachError;
    if (failedToAttach != null) {
      throw _loadFailure(failedToAttach, isMkv: isMkv);
    }

    if (kind == WebStreamKind.native) await _awaitNativeLoad(generation);
    if (ready == null) return;
    final _JsPlaybackError? error;
    try {
      error = await ready.future;
    } finally {
      if (identical(_pendingReady, ready)) _pendingReady = null;
    }
    if (error != null && generation == _generation) {
      throw _loadFailure(error, isMkv: true);
    }
  }

  PlaybackException _loadFailure(
    _JsPlaybackError error, {
    required bool isMkv,
  }) {
    final failure = _playbackError(error, isMkv: isMkv, opening: true);
    return PlaybackException(
      message: failure.message,
      backend: PlaybackBackend.webVideo,
      code: failure.code,
      recoverable: true,
    );
  }

  /// Words M3U Web's error codes the way this backend always has.
  /// [opening] is an MKV that failed to open, rather than one that stopped.
  PlaybackError _playbackError(
    _JsPlaybackError error, {
    required bool isMkv,
    bool opening = false,
  }) {
    final detail = error.detail ?? '';
    final (message, code) = switch (error.code) {
      'unsupported_audio' => (
        "This video's audio ($detail) can't play in this browser. "
            '$_transcodeHint',
        'web_video_unsupported',
      ),
      'unsupported_video' => (
        "This video's format ($detail) can't play in this browser. "
            '$_transcodeHint',
        'web_video_unsupported',
      ),
      'unsupported_format' => (
        "This browser can't play this channel's format. $_transcodeHint",
        'web_video_unsupported',
      ),
      'no_video' => (
        'This MKV file has no video track.',
        'web_video_unsupported',
      ),
      'unreadable' => (
        "The server didn't return a playable video file. The provider may be "
            "down, or this title's link may be broken.",
        'web_video_unreadable',
      ),
      'hls_unsupported' => (
        "This browser can't play HLS streams.",
        'web_video_unsupported',
      ),
      'hls' => ('HLS playback failed: $detail', 'hls_fatal_error'),
      'mpegts' => ('MPEG-TS playback failed: $detail', 'mpegts_error'),
      _ when isMkv => (
        'MKV playback failed: $detail',
        opening ? 'mkv_load_failed' : 'mkv_playback_error',
      ),
      _ => ('Video playback failed: $detail', 'web_video_load_failed'),
    };
    return PlaybackError(
      backend: PlaybackBackend.webVideo,
      message: message,
      code: code,
      recoverable: true,
    );
  }

  /// Known only with a playing track or audio turned off: a known null
  /// would tick "Disable" while the stream plays sound (tracks listed with
  /// none enabled), where an unknown one falls back to the first track.
  bool get _audioSelectionKnown => _audioOff || _audioTrackId != null;

  void _emitTracks(_JsTracks tracks) {
    List<PlaybackTrack> convert(JSArray<_JsTrack> list) => <PlaybackTrack>[
      for (final track in list.toDart)
        PlaybackTrack(
          id: track.id,
          label: track.label,
          language: track.language,
        ),
    ];
    _audioTrackId = tracks.audioId;
    _emit(
      _state.copyWith(
        audioTracks: convert(tracks.audio),
        subtitleTracks: convert(tracks.subtitles),
        selectedAudioTrackId: _audioOff ? null : tracks.audioId,
        selectedSubtitleTrackId: tracks.subtitleId,
        isAudioTrackSelectionKnown: _audioSelectionKnown,
        isSubtitleTrackSelectionKnown: true,
      ),
    );
  }

  void _setEngine(String engine) {
    _emit(_state.copyWith(engine: engine));
  }

  void _teardownActivePlayer() {
    final ready = _pendingReady;
    if (ready != null && !ready.isCompleted) ready.complete(null);
    _pendingReady = null;
    final attached = _attached;
    if (attached == null) return;
    try {
      attached.destroy();
    } on Object {
      // Best effort: the stream may already be torn down.
    }
    _attached = null;
  }

  // --- <video> element events ---------------------------------------------

  void _attachVideoListeners() {
    void add(String type, void Function(web.Event event) handler) {
      final listener = handler.toJS;
      _video.addEventListener(type, listener);
      _videoListeners.add((type: type, listener: listener));
    }

    add('loadedmetadata', (_) {
      _settlePendingNativeLoad();
      _emitFromVideo(PlaybackStatus.ready);
    });
    add('playing', (_) => _emitFromVideo(PlaybackStatus.playing));
    add('pause', (_) => _emitFromVideo(PlaybackStatus.paused));
    add('waiting', (_) => _emitFromVideo(PlaybackStatus.buffering));
    add('timeupdate', (_) => _emitFromVideo(_state.status));
    add('ended', (_) => _emitFromVideo(PlaybackStatus.completed));
    add('error', (_) {
      final error = _video.error;
      if (_pendingNativeLoad != null) {
        _settlePendingNativeLoad(error);
        return;
      }
      _errorController.add(
        PlaybackError(
          backend: PlaybackBackend.webVideo,
          message: error?.message.isNotEmpty == true
              ? error!.message
              : 'Video playback failed',
          code: 'video_element_error',
          recoverable: true,
        ),
      );
    });
  }

  void _emitFromVideo(PlaybackStatus status) {
    final durationSeconds = _video.duration;
    _emit(
      _state.copyWith(
        status: status,
        position: Duration(
          milliseconds: (_video.currentTime * 1000).round(),
        ),
        duration: durationSeconds.isFinite
            ? Duration(milliseconds: (durationSeconds * 1000).round())
            : null,
      ),
    );
  }

  void _emit(PlaybackState state) {
    _state = state;
    _stateController.add(state);
  }
}

String get _m3uWebScriptUrl => _assetUrl('m3u-web/standalone.js');

String _assetUrl(String name) =>
    Uri.parse(web.document.baseURI).resolve(name).toString();

final Map<String, Future<void>> _scriptLoads = <String, Future<void>>{};

/// Injects `<script src=[url]>` once per [url] and waits for it to finish
/// executing, so [globalName] (`M3uWeb`) is defined
/// before the caller touches it. [isModule] loads it as an ES module (its
/// `load` event fires after its imports have run too). Cached per URL:
/// concurrent/repeated loads share one `<script>` tag and one wait.
Future<void> _ensureScriptLoaded(
  String url, {
  required String globalName,
  bool isModule = false,
}) {
  if (globalContext.has(globalName)) return Future<void>.value();
  return _scriptLoads.putIfAbsent(url, () async {
    final completer = Completer<void>();
    final script = web.document.createElement('script') as web.HTMLScriptElement
      ..src = url
      ..type = isModule ? 'module' : ''
      ..async = false
      ..addEventListener(
        'load',
        (JSAny? _) {
          if (!completer.isCompleted) completer.complete();
        }.toJS,
      )
      ..addEventListener(
        'error',
        (JSAny? _) {
          if (!completer.isCompleted) {
            completer.completeError(
              StateError(
                'Failed to load $url -- run scripts/fetch-web-assets.sh.',
              ),
            );
          }
        }.toJS,
      );
    web.document.head!.appendChild(script);
    return completer.future;
  });
}

/// What M3U Web reported about the current stream, for the diagnostics
/// panel's engine label.
class _StreamDetails {
  const _StreamDetails({
    this.engine,
    this.audioConverted = false,
    this.videoCodec,
    this.audioCodec,
  });

  final String? engine;
  final bool audioConverted;
  final String? videoCodec;
  final String? audioCodec;

  _StreamDetails merge(_JsStreamDetails details) => _StreamDetails(
    engine: details.engine ?? engine,
    audioConverted: details.audioConverted ?? audioConverted,
    videoCodec: details.videoCodec ?? videoCodec,
    audioCodec: details.audioCodec ?? audioCodec,
  );

  /// "Mediabunny MKV: H.264, E-AC-3 to AAC", "mpegts.js: AC-3 to AAC".
  String get label => switch (engine) {
    'hls' => 'hls.js',
    'hls-native' => 'native HLS',
    'mpegts' => audioConverted ? 'mpegts.js: AC-3 to AAC' : 'mpegts.js',
    'mkv' when videoCodec == null => 'Mediabunny MKV',
    'mkv' => 'Mediabunny MKV: $videoCodec, ${_mkvAudio()}',
    _ => 'native <video>',
  };

  String _mkvAudio() {
    final codec = audioCodec;
    if (codec == null) return 'no audio';
    return audioConverted ? '$codec to AAC' : codec;
  }
}
