// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:m3u_tv/playback/decoder_failure.dart';
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/playback/stream_probe_failure.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';
import 'package:m3u_tv/transcoding/transcoding.dart';

abstract class PlaybackTranscodeGateway {
  Future<TranscodeResponse> startServerTranscode(StreamRequest request);
  Future<BroadcastSession?> startBroadcast(StreamRequest request);
  Future<void> stopBroadcast(String networkId);
  Future<void> stopServerTranscode({
    required String streamId,
    required String? sessionId,
  });
}

/// Ties each opened source to a per-session client id the server can use to
/// end that session's stream as soon as it's over (channel change, close)
/// rather than waiting out its idle timeout. See [PlaybackOrchestrator.open].
abstract class PlaybackStreamSessionGateway {
  /// [source] carrying [clientId] (e.g. as a `client_id` query param), or
  /// [source] itself when the server doesn't track sessions for it.
  PlaybackSource attachClientId(PlaybackSource source, String clientId);

  /// Tells the server the session that opened [source] as [clientId] has
  /// ended. Best effort.
  Future<void> releaseStream(PlaybackSource source, String clientId);
}

class TranscodeUnavailableException implements Exception {
  const TranscodeUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PlaybackOrchestrator {
  PlaybackOrchestrator({
    required PlaybackPlatform platform,
    required Map<PlaybackBackend, PlayerAdapter> adapters,
    required PlaybackTranscodeGateway transcodeGateway,
    PlaybackStreamSessionGateway? streamSessionGateway,
    Duration bufferingTimeout = const Duration(seconds: 15),
    Duration retryDelay = const Duration(milliseconds: 250),
  }) : _platform = platform,
       _adapters = Map<PlaybackBackend, PlayerAdapter>.unmodifiable(adapters),
       _transcodeGateway = transcodeGateway,
       _streamSessionGateway = streamSessionGateway,
       _bufferingTimeout = bufferingTimeout,
       _retryDelay = retryDelay;

  /// How many extra attempts to give the same backend when a live source's
  /// initial load fails with the "stream probe failure" shape (see
  /// [looksLikeStreamProbeFailure]) before falling through to the next
  /// backend/server-transcode fallback. This is specifically for upstream
  /// IPTV provider failures (e.g. a transient 5xx) that a different local
  /// backend can't route around anyway.
  static const int _streamUnavailableMaxRetries = 2;
  static const Duration _streamUnavailableRetryDelay = Duration(seconds: 3);

  /// Fetch the actual error message from the server when a stream probe
  /// fails. The server now returns JSON errors for stream routes, so we
  /// can read the specific reason (capacity exceeded, provider rejected,
  /// etc.) instead of showing a generic "stream unavailable" message.
  static Future<String?> _fetchStreamError(String url) async {
    try {
      final uri = Uri.parse(url);
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5);
      try {
        final request = await client.getUrl(uri);
        final response = await request.close().timeout(
          const Duration(seconds: 5),
        );
        // 4xx responses are typed by the player backends' own probe
        // (expired_token, stream_not_found); only 5xx (capacity, provider
        // errors) carry the JSON message worth surfacing here.
        if (response.statusCode < 500) {
          client.close(force: true);
          return null;
        }
        final body = await response.transform(utf8.decoder).join();
        client.close(force: true);
        // Server returns JSON like {"message": "...", "status": 503}
        final json = jsonDecode(body) as Map<String, dynamic>;
        return json['message'] as String?;
      } on Object {
        client.close(force: true);
        return null;
      }
    } on Object {
      return null;
    }
  }

  /// Check a live stream URL up front for a server-side rejection (capacity,
  /// auth, provider error). The server returns JSON errors for stream routes,
  /// but the native player surfaces them as a generic "Source error" - so ask
  /// first and surface the server's own message, matching DVR scheduling
  /// errors. Redirects (3xx) and success (2xx) return null so playback
  /// proceeds normally.
  static Future<String?> _preflightLiveStream(String url) async {
    try {
      final uri = Uri.parse(url);
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 4);
      try {
        final request = await client.getUrl(uri);
        request.followRedirects = false;
        final response = await request.close().timeout(
          const Duration(seconds: 4),
        );
        if (response.statusCode < 400) {
          // force:true: a healthy response here is the live stream body
          // itself, which never completes on its own -- close(false) would
          // wait for it and leak the socket (and a server-side stream slot).
          client.close(force: true);
          return null;
        }
        // 403 (auth/token) and 404 (stream gone) are typed by the player
        // backends' own probe (expired_token / stream_not_found) - don't
        // swallow them into the generic rejection path here.
        if (response.statusCode == HttpStatus.forbidden ||
            response.statusCode == HttpStatus.notFound) {
          client.close(force: true);
          return null;
        }
        final body = await response.transform(utf8.decoder).join();
        client.close(force: true);
        final json = jsonDecode(body) as Map<String, dynamic>;
        return json['message'] as String? ??
            'Playback error (${response.statusCode})';
      } on Object {
        client.close(force: true);
        return null;
      }
    } on Object {
      return null;
    }
  }

  /// See the comment at its use in [_fallBackToNextBackend]: a settle
  /// window between releasing one Hybrid Composition platform view and
  /// creating the next, to avoid a Flutter/Android platform-view swap race.
  static const Duration _platformViewSettleDelay = Duration(milliseconds: 300);

  final PlaybackPlatform _platform;
  final Map<PlaybackBackend, PlayerAdapter> _adapters;
  final PlaybackTranscodeGateway _transcodeGateway;
  final PlaybackStreamSessionGateway? _streamSessionGateway;
  final Duration _bufferingTimeout;
  final Duration _retryDelay;
  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();
  final StreamController<PlaybackError> _errorController =
      StreamController<PlaybackError>.broadcast();
  final StreamController<bool> _nativePlaneController =
      StreamController<bool>.broadcast();
  final List<String> _diagnostics = <String>[];
  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];
  final Set<PlayerAdapter> _boundAdapters = <PlayerAdapter>{};

  PlayerAdapter? _activeAdapter;
  PlaybackBackend? _activeBackend;
  PlaybackSource? _activeSource;
  TranscodeResponse? _activeServerTranscode;
  BroadcastSession? _activeBroadcast;
  ({PlaybackSource source, String clientId})? _activeStreamSession;
  Timer? _bufferingTimer;
  int _activeRecoveryAttempts = 0;
  int _playbackGeneration = 0;
  bool _recovering = false;
  bool _disposed = false;
  bool _nativePlaneActive = false;
  PlaybackState? _lastState;
  bool? _allowDisplayModeChanges;

  Stream<PlaybackState> get onState => _stateController.stream;
  Stream<PlaybackError> get onError => _errorController.stream;
  Stream<bool> get onNativePlaneCompositionChanged =>
      _nativePlaneController.stream;
  PlaybackPlatform get platform => _platform;
  PlaybackBackend? get activeBackend => _activeBackend;
  bool get isNativePlaneActive {
    final adapter = _activeAdapter;
    return adapter is NativePlaneProvider &&
        (adapter! as NativePlaneProvider).usesNativePlane;
  }

  int? get activeTextureId {
    final adapter = _activeAdapter;
    if (adapter is! VideoTextureProvider) return null;
    return (adapter! as VideoTextureProvider).textureId;
  }

  PlatformViewProvider? get activePlatformViewProvider {
    final adapter = _activeAdapter;
    if (adapter is! PlatformViewProvider) return null;
    return adapter! as PlatformViewProvider;
  }

  NativePlaneProvider? get activeNativePlaneProvider {
    final adapter = _activeAdapter;
    if (adapter is! NativePlaneProvider) return null;
    return adapter! as NativePlaneProvider;
  }

  HtmlViewProvider? get activeHtmlViewProvider {
    final adapter = _activeAdapter;
    if (adapter is! HtmlViewProvider) return null;
    return adapter! as HtmlViewProvider;
  }

  RuntimeSubtitleProvider? get activeRuntimeSubtitleProvider {
    final adapter = _activeAdapter;
    if (adapter is! RuntimeSubtitleProvider) return null;
    return adapter! as RuntimeSubtitleProvider;
  }

  SyncOffsetProvider? get activeSyncOffsetProvider {
    final adapter = _activeAdapter;
    if (adapter is! SyncOffsetProvider) return null;
    return adapter! as SyncOffsetProvider;
  }

  /// The audio and subtitle offsets for what's playing, applied to the
  /// active backend now and to any backend that loads after it (a fallback
  /// mid-stream), so a switch doesn't lose them. Set before [open] for a new
  /// item; null leaves that offset as it is.
  Future<void> setSyncOffsets({Duration? audio, Duration? subtitle}) async {
    if (audio != null) _audioDelay = audio;
    if (subtitle != null) _subtitleDelay = subtitle;
    final provider = activeSyncOffsetProvider;
    if (provider == null) return;
    if (audio != null) await provider.setAudioDelay(audio);
    if (subtitle != null) await provider.setSubtitleDelay(subtitle);
  }

  Duration _audioDelay = Duration.zero;
  Duration _subtitleDelay = Duration.zero;

  void _applySyncOffsetsTo(PlayerAdapter adapter) {
    if (adapter is! SyncOffsetProvider) return;
    final provider = adapter as SyncOffsetProvider;
    void report(Object error) =>
        _diagnostics.add('sync-offset:apply-failed:$error');
    if (_audioDelay != Duration.zero) {
      unawaited(provider.setAudioDelay(_audioDelay).catchError(report));
    }
    if (_subtitleDelay != Duration.zero) {
      unawaited(provider.setSubtitleDelay(_subtitleDelay).catchError(report));
    }
  }

  /// The subtitle style, applied to the active backend now and to every
  /// backend that loads after it. Null puts back each backend's own look.
  Future<void> setSubtitleStyle(SubtitleStyle? style) async {
    // Null before any style is set: nothing to undo.
    if (_subtitleStyleSet ? style == _subtitleStyle : style == null) return;
    _subtitleStyle = style;
    _subtitleStyleSet = true;
    final adapter = _activeAdapter;
    if (adapter is SubtitleStyleProvider) {
      await (adapter! as SubtitleStyleProvider).setSubtitleStyle(style);
    }
  }

  SubtitleStyle? _subtitleStyle;

  /// Until a style is set, a backend keeps its own look and gets no call.
  bool _subtitleStyleSet = false;

  void _applySubtitleStyleTo(PlayerAdapter adapter) {
    if (!_subtitleStyleSet || adapter is! SubtitleStyleProvider) return;
    unawaited(
      (adapter as SubtitleStyleProvider)
          .setSubtitleStyle(_subtitleStyle)
          .catchError(
            (Object error) =>
                _diagnostics.add('subtitle-style:apply-failed:$error'),
          ),
    );
  }

  SubtitleStyleProvider? get activeSubtitleStyleProvider {
    final adapter = _activeAdapter;
    if (adapter is! SubtitleStyleProvider) return null;
    return adapter! as SubtitleStyleProvider;
  }

  HdrToggleProvider? get activeHdrToggleProvider {
    final adapter = _activeAdapter;
    if (adapter is! HdrToggleProvider) return null;
    return adapter! as HdrToggleProvider;
  }

  SeekWindowProvider? get activeSeekWindowProvider {
    final adapter = _activeAdapter;
    if (adapter is! SeekWindowProvider) return null;
    return adapter! as SeekWindowProvider;
  }

  MultiviewBackend? get activeVolumeProvider {
    final adapter = _activeAdapter;
    if (adapter is! MultiviewBackend) return null;
    return adapter;
  }

  List<String> get diagnostics => List<String>.unmodifiable(_diagnostics);

  /// The most recent state [onState] emitted, which a listener that joins a
  /// session already playing (the full-screen player taking over the EPG
  /// preview's orchestrator) seeds itself from, since [onState] doesn't
  /// replay.
  PlaybackState? get lastState => _lastState;

  /// See [DisplayModeController]. Once set, it overrides
  /// [PlaybackSource.allowDisplayModeChanges] for every later [open] (a
  /// channel change) too.
  Future<void> setAllowDisplayModeChanges(
    bool allowed,
  ) async {
    if (_disposed || _allowDisplayModeChanges == allowed) return;
    _allowDisplayModeChanges = allowed;
    final adapter = _activeAdapter;
    if (adapter is DisplayModeController) {
      await (adapter! as DisplayModeController).setAllowDisplayModeChanges(
        allowed,
      );
    }
  }

  /// [source] with the [setAllowDisplayModeChanges] override applied. Every
  /// load goes through this, not just [open]: a retry or backend fallback
  /// reloads [_activeSource], which still carries the value it was first
  /// opened with (the preview's "off" after it has gone full screen).
  PlaybackSource _withDisplayModePolicy(PlaybackSource source) {
    final allowed = _allowDisplayModeChanges;
    if (allowed == null || source.allowDisplayModeChanges == allowed) {
      return source;
    }
    return source.copyWith(allowDisplayModeChanges: allowed);
  }

  /// Loads [source] on [adapter], then re-sends the display-mode override if
  /// it changed while the load was in flight: the native load applies the
  /// value it was given, overwriting a toggle that reached it first.
  Future<void> _loadWithDisplayModePolicy(
    PlayerAdapter adapter,
    PlaybackSource source,
  ) async {
    await adapter.load(source);
    final allowed = _allowDisplayModeChanges;
    if (_disposed ||
        allowed == null ||
        allowed == source.allowDisplayModeChanges ||
        !identical(adapter, _activeAdapter) ||
        adapter is! DisplayModeController) {
      return;
    }
    await (adapter as DisplayModeController).setAllowDisplayModeChanges(
      allowed,
    );
  }

  Future<void> open(PlaybackSource source) async {
    _ensureNotDisposed();
    // Assigned synchronously, before any await, so this call's generation is
    // guaranteed unique — capturing it *after* an await (as this used to)
    // lets a second concurrent open() call (e.g. a fast second skip-channel
    // press) bump the counter first and land on the same value, so the
    // older call is never recognized as stale. Every subsequent await below
    // re-checks against this value and bails (cleaning up only what *this*
    // call itself started) if a newer open()/stop() has since taken over.
    final generation = _beginGeneration();
    _activeRecoveryAttempts = 0;
    _recovering = false;
    await _stopActiveAdapter();
    if (!_isCurrentGeneration(generation)) return;
    await _cleanupSessions();
    if (!_isCurrentGeneration(generation)) return;
    _clearActiveAdapter();
    final sessionSource = _beginStreamSession(source);

    if (sessionSource.isLive) {
      final rejection = await _preflightLiveStream(sessionSource.uri);
      if (!_isCurrentGeneration(generation)) return;
      if (rejection != null && rejection.isNotEmpty) {
        _emitError(
          PlaybackError(
            backend: _nativeBackends(sessionSource).first,
            message: rejection,
            code: 'stream_rejected',
          ),
        );
        return;
      }
    }

    await _tryBackendsThenTranscode(
      _nativeBackends(sessionSource),
      sessionSource,
      generation,
    );
  }

  /// Tags [source] with a fresh client id via [PlaybackStreamSessionGateway].
  /// Retries and backend fallbacks reuse the returned source, so one session
  /// keeps one id; the next [open] or [stop] releases it (see
  /// [_cleanupSessions]).
  PlaybackSource _beginStreamSession(PlaybackSource source) {
    final gateway = _streamSessionGateway;
    if (gateway == null) return source;
    final clientId = 'm3utv-${_randomHex(8)}';
    final tagged = gateway.attachClientId(source, clientId);
    if (identical(tagged, source)) return source;
    _activeStreamSession = (source: tagged, clientId: clientId);
    return tagged;
  }

  static final Random _random = Random.secure();

  static String _randomHex(int bytes) => List<String>.generate(
    bytes,
    (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  /// Walks [backends] in order via [_tryLoadBackend], falling through to
  /// server transcode if every one of them fails recoverably. Shared by
  /// [open] (walks the full [_nativeBackends] list) and the mid-stream
  /// decoder-failure path in [_handleRecoverableActiveFailure] (walks only
  /// the backends after the one that just failed).
  Future<void> _tryBackendsThenTranscode(
    Iterable<PlaybackBackend> backends,
    PlaybackSource source,
    int generation, {
    PlaybackBackend? previousBackend,
  }) async {
    PlaybackException? lastRecoverableFailure;
    var priorBackend = previousBackend;
    var attempt = priorBackend == null ? 0 : 1;
    for (final backend in backends) {
      if (!_isCurrentGeneration(generation)) return;
      final failure = await _tryLoadBackend(
        backend: backend,
        requestedSource: source,
        successDiagnostic: attempt == 0
            ? 'direct:${backend.name}:ready'
            : 'fallback:${backend.name}:preferred ${priorBackend?.name ?? 'none'} unsupported',
        generation: generation,
      );
      if (!_isCurrentGeneration(generation)) return;
      attempt += 1;
      if (failure == null) return;
      priorBackend = backend;
      if (!failure.recoverable) return;
      lastRecoverableFailure = failure;
    }

    await _openServerTranscode(
      source,
      generation: generation,
      lastFailure: lastRecoverableFailure,
    );
  }

  Future<void> play() => _requireActiveAdapter().play();
  Future<void> pause() => _requireActiveAdapter().pause();
  Future<void> seek(Duration position) =>
      _requireActiveAdapter().seek(position);
  Future<void> setAudioTrack(String? trackId) =>
      _requireActiveAdapter().setAudioTrack(trackId);
  Future<void> setSubtitleTrack(String? trackId) =>
      _requireActiveAdapter().setSubtitleTrack(trackId);
  Future<void> setPlaybackSpeed(double speed) =>
      _requireActiveAdapter().setPlaybackSpeed(speed);

  Future<void> stop() async {
    _beginGeneration();
    await _stopActiveAdapter();
    await _cleanupSessions();
  }

  Future<void> cancel() => stop();

  /// Forgets the active stream session without asking the server to stop
  /// it, so the next [stop]/[dispose] leaves the editor proxy stream (and
  /// any transcode) running on its idle timeout. For handing a live stream
  /// to another player that is about to request the same URL (the EPG
  /// preview <-> full-screen player), which then joins it while it's warm
  /// instead of restarting it.
  void detachStreamSession() {
    final session = _activeStreamSession;
    if (session == null) return;
    _activeStreamSession = null;
    _diagnostics.add('cleanup:stream-session:detached:${session.clientId}');
  }

  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    // Deliberately not awaited: awaiting a subscription's cancel() Future
    // and then later closing the broadcast StreamController it was
    // subscribed to (which every adapter.dispose() below does, for its own
    // onState/onError controllers) can deadlock under Flutter's test zone
    // (confirmed independent of any app code -- a minimal
    // listen()+await cancel()+close() repro hangs under `flutter_test`,
    // while the identical sequence completes instantly under plain `dart
    // run`). cancel() still runs and detaches the listener; just don't
    // block on its Future completing.
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    for (final adapter in _adapters.values.toSet()) {
      // One adapter failing to dispose (its native player already gone:
      // Android, the activity closed while Android Auto kept the app
      // running) must not leave the others undisposed, still listening to
      // their plugin's events: a new plugin then never gets Dart's listen.
      try {
        await adapter.dispose();
      } on Object catch (error) {
        _diagnostics.add(
          'dispose:failed:${adapter.capabilities.backend.name}:$error',
        );
      }
    }
    await _stateController.close();
    await _errorController.close();
    await _nativePlaneController.close();
  }

  /// The registered backends to try for [source], in order.
  List<PlaybackBackend> _nativeBackends(PlaybackSource source) {
    final backends = <PlaybackBackend>[
      for (final capabilities in PlaybackCapabilities.forPlatform(_platform))
        if (capabilities.backend != PlaybackBackend.serverTranscode &&
            _adapters.containsKey(capabilities.backend))
          capabilities.backend,
    ];
    if (source.preferMpv && backends.remove(PlaybackBackend.androidMpv)) {
      backends.insert(0, PlaybackBackend.androidMpv);
    }
    return backends;
  }

  Future<PlaybackException?> _tryLoadBackend({
    required PlaybackBackend backend,
    required PlaybackSource requestedSource,
    required String successDiagnostic,
    required int generation,
  }) async {
    final adapter = _adapters[backend];
    if (adapter == null) return null;
    final source = _withDisplayModePolicy(requestedSource);
    _bind(adapter);
    _setActiveAdapter(adapter, backend, source);
    if (adapter is PlatformViewProvider) {
      // A PlatformView-backed adapter's native side can't finish load()
      // until Flutter actually creates its platform view and the native
      // create() callback runs -- which can't happen without a widget
      // rebuild. Nothing otherwise guarantees a rebuild happens in the gap
      // between selecting this backend and its first real onState event
      // (that event is what a listener like PlayerScreen would normally
      // rebuild on, but the adapter can't emit one yet for exactly this
      // reason). On screens with little incidental UI activity there may be
      // no other rebuild trigger during that window, so without this the
      // platform view never mounts and load() times out waiting for a
      // native side that was never given the chance to attach.
      _addState(
        PlaybackState.idle(
          backend: backend,
        ).copyWith(status: PlaybackStatus.loading, source: source),
      );
    }
    var streamUnavailableAttempt = 0;
    while (true) {
      try {
        await _loadWithDisplayModePolicy(adapter, source);
        _syncNativePlaneComposition();
        _applySyncOffsetsTo(adapter);
        _applySubtitleStyleTo(adapter);
        break;
      } on PlaybackException catch (error) {
        var effectiveError = error;
        final isStreamUnavailable =
            source.isLive && looksLikeStreamProbeFailure(error.message);
        // For live content, ask the server whether it rejected this stream
        // (capacity etc.). The server returns JSON for stream routes, so we
        // surface that message IMMEDIATELY instead of retrying for ~6s and
        // then showing a generic "Source error".
        if (source.isLive) {
          final serverMessage = await _fetchStreamError(source.uri);
          if (serverMessage != null && serverMessage.isNotEmpty) {
            if (identical(_activeAdapter, adapter) &&
                _activeBackend == backend &&
                identical(_activeSource, source)) {
              _clearActiveAdapter();
            }
            effectiveError = PlaybackException(
              message: serverMessage,
              backend: error.backend,
              code: 'stream_unavailable',
              recoverable: error.recoverable,
            );
          }
        }
        if (isStreamUnavailable &&
            streamUnavailableAttempt < _streamUnavailableMaxRetries) {
          streamUnavailableAttempt++;
          _diagnostics.add(
            'stream-unavailable-retry:${backend.name}:$streamUnavailableAttempt',
          );
          _emitError(
            PlaybackError(
              backend: backend,
              message: 'Stream unavailable. Retrying…',
              code: 'stream_unavailable_retrying',
              recoverable: true,
            ),
          );
          if (!_isCurrentGeneration(generation)) return error;
          await adapter.stop();
          await Future<void>.delayed(_streamUnavailableRetryDelay);
          if (!_isCurrentGeneration(generation)) return error;
          continue;
        }
        if (identical(_activeAdapter, adapter) &&
            _activeBackend == backend &&
            identical(_activeSource, source)) {
          _clearActiveAdapter();
        }
        if (adapter is PlatformViewProvider) {
          // This adapter's platform view is about to be unmounted (the
          // caller falls through to a different backend, and PlayerScreen
          // rebuilds without this adapter once activePlatformViewProvider no
          // longer resolves to it). A native platform-view-backed core can
          // hold an unretained pointer into that view's own layer, so it must
          // finish releasing it before the widget tree unmounts the view --
          // otherwise the fallback backend's own rebuild can deallocate the
          // layer while the native core is still attached to it.
          await (adapter as PlatformViewProvider).releaseNativeView();
        }
        // Prefer the real server message (e.g. capacity errors like
        // "Playlist has reached maximum stream limit") fetched above over
        // the generic probe-failure text — otherwise the capacity message
        // this surfaces gets silently discarded in favor of boilerplate.
        final reportedError = effectiveError.code == 'stream_unavailable'
            ? effectiveError
            : (isStreamUnavailable
                  ? PlaybackException(
                      message:
                          "This channel's stream is currently unavailable "
                          'from your provider. Please try again in a '
                          'moment.',
                      backend: error.backend,
                      code: 'stream_unavailable',
                      recoverable: error.recoverable,
                    )
                  : effectiveError);
        _diagnostics.add(
          'load-failed:${backend.name}:${reportedError.code}:${reportedError.message}',
        );
        if (reportedError.recoverable) {
          _diagnostics.add(
            'fallback-reason:${reportedError.code}:${reportedError.message}',
          );
        }
        if (!reportedError.recoverable) {
          _emitError(PlaybackError.fromException(reportedError));
        }
        return reportedError;
      }
    }
    if (!_isCurrentGeneration(generation)) {
      // A newer open()/stop() call has since taken over. This adapter
      // just started playing content nobody asked for anymore — stop it
      // rather than leaving it running unsupervised, but only touch the
      // shared fields if they still point at THIS call's own source. A
      // newer call may reuse the identical adapter+backend (there's only
      // one adapter instance per backend), so checking adapter/backend
      // identity alone can't tell the two calls apart — checking source
      // identity too can, since each call builds its own PlaybackSource.
      if (identical(_activeAdapter, adapter) &&
          _activeBackend == backend &&
          identical(_activeSource, source)) {
        _clearActiveAdapter();
      }
      if (adapter is PlatformViewProvider) {
        // Same use-after-free reasoning as the PlaybackException branch
        // below: this adapter's platform view is about to be unmounted
        // (the current generation's own adapter is what's now mounted),
        // and a native platform-view-backed core can hold an unretained
        // pointer into that view's layer until this finishes.
        await (adapter as PlatformViewProvider).releaseNativeView();
      }
      await adapter.stop();
      return null;
    }
    _activeSource = source;
    _diagnostics
      ..add(successDiagnostic)
      ..add('active-backend:${backend.name}:ready');
    return null;
  }

  Future<void> _openServerTranscode(
    PlaybackSource source, {
    required int generation,
    required PlaybackException? lastFailure,
  }) async {
    final adapter = _adapters[PlaybackBackend.serverTranscode];
    if (adapter == null) {
      // Desktop and web register no server-transcode adapter by design, so
      // the backend's own load failure is the useful message to show.
      if ((_platform == PlaybackPlatform.desktop ||
              _platform == PlaybackPlatform.server) &&
          lastFailure != null) {
        _emitError(PlaybackError.fromException(lastFailure));
        return;
      }
      _emitError(
        PlaybackError(
          backend: lastFailure?.backend ?? PlaybackBackend.serverTranscode,
          message: 'No server transcode playback backend is registered',
          code: 'server_transcode_unavailable',
          recoverable: true,
        ),
      );
      return;
    }

    TranscodeResponse response;
    try {
      response = await _transcodeGateway.startServerTranscode(
        _serverRequestFromSource(source),
      );
    } on TranscodeUnavailableException catch (error) {
      if (!_isCurrentGeneration(generation)) return;
      _emitError(
        PlaybackError(
          backend: PlaybackBackend.serverTranscode,
          message: error.message,
          code: 'server_transcode_unavailable',
          recoverable: true,
        ),
      );
      return;
    } on Object catch (error) {
      if (!_isCurrentGeneration(generation)) return;
      _emitError(
        PlaybackError(
          backend: PlaybackBackend.serverTranscode,
          message: error.toString(),
          code: 'server_transcode_unavailable',
          recoverable: true,
        ),
      );
      return;
    }

    if (!_isCurrentGeneration(generation)) {
      // Superseded while starting the transcode — this call's session was
      // never made active, so tear it down directly rather than through
      // _cleanupSessions(), which would risk stopping a newer call's
      // already-active session instead.
      unawaited(_stopServerTranscode(response));
      return;
    }
    _activeServerTranscode = response;
    if (response.status == BroadcastStatus.stalled.value ||
        response.status == BroadcastStatus.failed.value) {
      await _cleanupSessions();
      _emitError(
        PlaybackError(
          backend: PlaybackBackend.serverTranscode,
          message:
              response.message ?? 'Server transcode did not become playable',
          code: response.errorCode ?? 'transcode_stalled',
          recoverable: true,
        ),
      );
      return;
    }

    _diagnostics.add(
      'server-transcode:${response.streamId}:${response.sessionId}',
    );
    BroadcastSession? broadcast;
    try {
      broadcast = await _startBroadcastIfNeeded(source);
    } on Object catch (error) {
      if (_isCurrentGeneration(generation)) {
        await _cleanupSessions();
      } else {
        unawaited(_abandonServerTranscode(response, null));
      }
      _emitError(
        PlaybackError(
          backend: PlaybackBackend.serverTranscode,
          message: error.toString(),
          code: 'broadcast_start_failed',
          recoverable: true,
        ),
      );
      return;
    }

    if (!_isCurrentGeneration(generation)) {
      unawaited(_abandonServerTranscode(response, broadcast));
      if (identical(_activeServerTranscode, response)) {
        _activeServerTranscode = null;
      }
      return;
    }
    if (broadcast != null) {
      _activeBroadcast = broadcast;
      _diagnostics.add(
        'broadcast:${broadcast.networkId}:${broadcast.status.value}',
      );
    }

    final transcodedSource = _withDisplayModePolicy(
      PlaybackSource(
        uri: broadcast?.playlistUrl ?? response.streamUrl,
        title: source.title,
        startPosition: source.startPosition,
        isLive: source.isLive,
        userAgent: source.userAgent,
        headers: source.headers,
        hdrEnabled: source.hdrEnabled,
        matchDisplayRefreshRate: source.matchDisplayRefreshRate,
        allowDisplayModeChanges: source.allowDisplayModeChanges,
        deinterlace: source.deinterlace,
        prebufferLive: source.prebufferLive,
        metadata: <String, Object?>{
          ...source.metadata,
          'transcode_stream_id': response.streamId,
          if (response.sessionId != null)
            'transcode_session_id': response.sessionId,
        },
      ),
    );

    _bind(adapter);
    _setActiveAdapter(
      adapter,
      PlaybackBackend.serverTranscode,
      transcodedSource,
    );
    try {
      await _loadWithDisplayModePolicy(adapter, transcodedSource);
      if (!_isCurrentGeneration(generation)) {
        // Same reasoning as _tryLoadBackend: the server-transcode adapter is
        // also a single shared instance, so adapter/backend identity alone
        // can't distinguish this call from a newer one that reused it —
        // check source identity too.
        if (identical(_activeAdapter, adapter) &&
            _activeBackend == PlaybackBackend.serverTranscode &&
            identical(_activeSource, transcodedSource)) {
          _clearActiveAdapter();
        }
        await adapter.stop();
        if (identical(_activeBroadcast, broadcast) && broadcast != null) {
          _activeBroadcast = null;
        }
        if (identical(_activeServerTranscode, response)) {
          _activeServerTranscode = null;
        }
        unawaited(_abandonServerTranscode(response, broadcast));
        return;
      }
      _diagnostics.add('active-backend:serverTranscode:ready');
    } on PlaybackException catch (error) {
      if (identical(_activeAdapter, adapter) &&
          _activeBackend == PlaybackBackend.serverTranscode &&
          identical(_activeSource, transcodedSource)) {
        _clearActiveAdapter();
      }
      await _cleanupSessions();
      _emitError(PlaybackError.fromException(error));
    }
  }

  // Tears down a transcode/broadcast pair that a superseded open() call
  // started, without going through _cleanupSessions() (which operates on
  // whatever is *currently* active and could belong to a newer call by now).
  Future<void> _abandonServerTranscode(
    TranscodeResponse response,
    BroadcastSession? broadcast,
  ) async {
    if (broadcast != null) {
      await _transcodeGateway.stopBroadcast(broadcast.networkId);
      _diagnostics.add(
        'cleanup:broadcast:stopped:${broadcast.networkId}:abandoned',
      );
    }
    await _stopServerTranscode(response);
  }

  StreamRequest _serverRequestFromSource(PlaybackSource source) {
    return StreamRequest(
      url: source.uri,
      mode: TranscodeMode.server,
      metadata: <String, Object?>{
        ...source.metadata,
        if (source.startPosition > Duration.zero)
          'resume_seconds': source.startPosition.inSeconds,
      },
      userAgent: source.userAgent,
      headers: source.headers,
      videoCodec: source.videoCodec,
      audioCodec: source.audioCodec,
      sessionId: source.metadata['transcode_session_id'] as String?,
    );
  }

  Future<BroadcastSession?> _startBroadcastIfNeeded(PlaybackSource source) {
    if (source.metadata['broadcast_network_id'] is! String) {
      return Future<BroadcastSession?>.value();
    }
    return _transcodeGateway.startBroadcast(_serverRequestFromSource(source));
  }

  // Does NOT bump _playbackGeneration itself — callers that represent the
  // start of a new logical operation (open(), stop()) must bump exactly
  // once, synchronously, before calling this. If this bumped on every call,
  // open()'s own generation check would immediately see itself as stale
  // right after calling this, even with no concurrent call in sight.
  Future<void> _stopActiveAdapter() async {
    _cancelBufferingTimer();
    final adapter = _activeAdapter;
    if (adapter == null) return;
    _clearActiveAdapter();
    try {
      await adapter.stop();
    } on Object catch (error) {
      // The native player can already be gone (Android: the activity that
      // owned it closed while Android Auto kept the app running). The
      // stream session must still be released after this.
      _diagnostics.add('stop:failed:$error');
    }
  }

  int _beginGeneration() => _playbackGeneration += 1;

  bool _isCurrentGeneration(int generation) =>
      generation == _playbackGeneration;

  Future<void> _cleanupSessions() async {
    final broadcast = _activeBroadcast;
    _activeBroadcast = null;
    if (broadcast != null) {
      await _transcodeGateway.stopBroadcast(broadcast.networkId);
      _diagnostics.add('cleanup:broadcast:stopped:${broadcast.networkId}');
    }
    final serverTranscode = _activeServerTranscode;
    _activeServerTranscode = null;
    if (serverTranscode != null) {
      await _stopServerTranscode(serverTranscode);
    }
    final streamSession = _activeStreamSession;
    _activeStreamSession = null;
    if (streamSession != null) {
      await _releaseStreamSession(streamSession);
    }
  }

  /// Bounded so an unreachable server can't hold up the next [open]; the
  /// server's own idle timeout still cleans up if this doesn't land.
  static const Duration _streamReleaseTimeout = Duration(seconds: 2);

  Future<void> _releaseStreamSession(
    ({PlaybackSource source, String clientId}) session,
  ) async {
    try {
      await _streamSessionGateway!
          .releaseStream(session.source, session.clientId)
          .timeout(_streamReleaseTimeout);
      _diagnostics.add('cleanup:stream-session:released:${session.clientId}');
    } on Object catch (_) {
      _diagnostics.add('cleanup:stream-session:failed:${session.clientId}');
    }
  }

  Future<void> _stopServerTranscode(TranscodeResponse transcode) async {
    await _transcodeGateway.stopServerTranscode(
      streamId: transcode.streamId,
      sessionId: transcode.sessionId,
    );
    _diagnostics.add(
      'cleanup:server-transcode:stopped:${transcode.streamId}:${transcode.sessionId}',
    );
  }

  void _bind(PlayerAdapter adapter) {
    if (!_boundAdapters.add(adapter)) {
      return;
    }
    _subscriptions
      ..add(adapter.onState.listen(_handleAdapterState))
      ..add(
        adapter.onError.listen((error) {
          unawaited(_handleAdapterError(adapter, error));
        }),
      );
  }

  void _handleAdapterState(PlaybackState state) {
    if (_disposed) return;
    _syncNativePlaneComposition();
    _addState(state);
    if (state.status == PlaybackStatus.buffering &&
        state.backend == _activeBackend) {
      _startBufferingTimer(state.backend);
      return;
    }
    if (state.backend == _activeBackend) {
      _cancelBufferingTimer();
    }
  }

  void _startBufferingTimer(PlaybackBackend backend) {
    _cancelBufferingTimer();
    final generation = _playbackGeneration;
    _bufferingTimer = Timer(_bufferingTimeout, () {
      if (_disposed || generation != _playbackGeneration) return;
      unawaited(
        _handleRecoverableActiveFailure(
          PlaybackError(
            backend: backend,
            message:
                'Playback stayed buffering for ${_bufferingTimeout.inSeconds}s',
            code: 'network_unavailable',
            recoverable: true,
            position: _lastState?.position,
          ),
        ),
      );
    });
  }

  Future<void> _handleAdapterError(
    PlayerAdapter adapter,
    PlaybackError error,
  ) async {
    if (_disposed || !identical(adapter, _activeAdapter)) return;
    if (!error.recoverable) {
      _emitError(error);
      return;
    }
    await _handleRecoverableActiveFailure(error);
  }

  Future<void> _handleRecoverableActiveFailure(PlaybackError error) async {
    if (_disposed || _recovering) return;
    final adapter = _activeAdapter;
    final backend = _activeBackend;
    final source = _activeSource;
    final isAudioTiming = looksLikeAudioTimingFailure(error.code);
    final remainingBackends = source == null
        ? const <PlaybackBackend>[]
        : _nativeBackends(
            source,
          ).skipWhile((candidate) => candidate != backend).skip(1).toList();
    // Nothing to move to: leave it playing rather than turn a player that is
    // still trying into an error.
    if (isAudioTiming && remainingBackends.isEmpty) {
      _diagnostics.add('audio-timing:no-fallback:${backend?.name}');
      return;
    }

    _cancelBufferingTimer();
    if (adapter == null || backend == null || source == null) {
      _emitError(error);
      return;
    }

    if ((isAudioTiming || looksLikeDecoderFailure(error.code)) &&
        remainingBackends.isNotEmpty) {
      await _fallBackToNextBackend(
        adapter: adapter,
        backend: backend,
        source: _resumingFrom(source, error.position),
        remainingBackends: remainingBackends,
        error: error,
      );
      return;
    }

    if (_activeRecoveryAttempts >= 1) {
      _beginGeneration();
      await _stopActiveAdapter();
      await _cleanupSessions();
      _emitError(error);
      return;
    }

    _recovering = true;
    _activeRecoveryAttempts += 1;
    final generation = _playbackGeneration;
    _diagnostics.add(
      'active-retry:${error.code}:${backend.name}:$_activeRecoveryAttempts',
    );
    try {
      if (_retryDelay > Duration.zero) {
        await Future<void>.delayed(_retryDelay);
      }
      if (_disposed || generation != _playbackGeneration) return;
      await adapter.stop();
      if (_disposed || generation != _playbackGeneration) return;
      // Retry where playback got to (e.g. after a seek), not where it began.
      final retrySource = _withDisplayModePolicy(
        _resumingFrom(source, error.position),
      );
      _activeSource = retrySource;
      await _loadWithDisplayModePolicy(adapter, retrySource);
    } on PlaybackException catch (retryError) {
      if (_disposed || generation != _playbackGeneration) return;
      _beginGeneration();
      await _stopActiveAdapter();
      await _cleanupSessions();
      _emitError(PlaybackError.fromException(retryError));
    } on Object catch (retryError) {
      if (_disposed || generation != _playbackGeneration) return;
      _beginGeneration();
      await _stopActiveAdapter();
      await _cleanupSessions();
      _emitError(
        PlaybackError(
          backend: backend,
          message: retryError.toString(),
          code: error.code,
          recoverable: error.recoverable,
        ),
      );
    } finally {
      _recovering = false;
    }
  }

  /// [source] picking up at [position], so moving to another backend mid-title
  /// doesn't send the viewer back to where they started. A catch-up stream's
  /// position belongs to its EPG timeline, so that keeps its own start.
  static PlaybackSource _resumingFrom(
    PlaybackSource source,
    Duration? position,
  ) {
    if (source.isLive ||
        source.isCatchup ||
        position == null ||
        position <= Duration.zero) {
      return source;
    }
    return source.copyWith(startPosition: position);
  }

  /// Switches away from [backend] to the first of [remainingBackends] after
  /// a mid-stream decoder failure (e.g. no on-device EAC3 decoder) that
  /// retrying the same backend can never recover from. Unlike the
  /// same-backend retry above, this doesn't count against
  /// [_activeRecoveryAttempts] -- it's a one-time move to a backend that can
  /// actually decode the content, not a retry of one that can't.
  Future<void> _fallBackToNextBackend({
    required PlayerAdapter adapter,
    required PlaybackBackend backend,
    required PlaybackSource source,
    required List<PlaybackBackend> remainingBackends,
    required PlaybackError error,
  }) async {
    _recovering = true;
    final generation = _playbackGeneration;
    _diagnostics.add(
      'decoder-fallback:${error.code}:${backend.name}->'
      '${remainingBackends.first.name}',
    );
    try {
      await adapter.stop();
      if (_disposed || generation != _playbackGeneration) return;
      if (identical(_activeAdapter, adapter) && _activeBackend == backend) {
        _clearActiveAdapter();
      }
      if (adapter is PlatformViewProvider) {
        await (adapter as PlatformViewProvider).releaseNativeView();
        // Give Android's compositor a moment to actually finish tearing
        // down the old Hybrid Composition SurfaceView before the next
        // backend's own platform view tries to attach one right after --
        // chaining stop -> release -> create back-to-back (far tighter
        // than a cold start, which has natural startup delay before its
        // first platform view is ever created) has been observed to throw
        // `UnimplementedError: Not supported for hybrid composition` from
        // Flutter's own RenderAndroidView mid-swap, which corrupts the
        // surface handoff and leaves the new backend's video renderer with
        // no usable Surface (audio keeps playing, video silently drops).
        if (_disposed || generation != _playbackGeneration) return;
        await Future<void>.delayed(_platformViewSettleDelay);
      }
      if (_disposed || generation != _playbackGeneration) return;
      await _tryBackendsThenTranscode(
        remainingBackends,
        source,
        generation,
        previousBackend: backend,
      );
    } finally {
      _recovering = false;
    }
  }

  void _cancelBufferingTimer() {
    _bufferingTimer?.cancel();
    _bufferingTimer = null;
  }

  // Every assignment to _activeAdapter/_activeBackend/_activeSource must be
  // followed by _syncNativePlaneComposition() -- funneling the trio through
  // these two setters means a future call site can't set the fields and
  // forget the sync.
  void _setActiveAdapter(
    PlayerAdapter adapter,
    PlaybackBackend backend,
    PlaybackSource source,
  ) {
    _activeAdapter = adapter;
    _activeBackend = backend;
    _activeSource = source;
    _syncNativePlaneComposition();
  }

  void _clearActiveAdapter() {
    _activeAdapter = null;
    _activeBackend = null;
    _activeSource = null;
    _syncNativePlaneComposition();
  }

  void _syncNativePlaneComposition() {
    final active = isNativePlaneActive;
    if (_nativePlaneActive == active) return;
    _nativePlaneActive = active;
    if (!_disposed && !_nativePlaneController.isClosed) {
      _nativePlaneController.add(active);
    }
  }

  PlayerAdapter _requireActiveAdapter() {
    final adapter = _activeAdapter;
    if (adapter == null) {
      throw StateError('PlaybackOrchestrator has no active backend');
    }
    return adapter;
  }

  void _addState(PlaybackState state) {
    _lastState = state;
    _stateController.add(state);
  }

  void _emitError(PlaybackError error) {
    if (_disposed) return;
    _diagnostics.add('error:${error.code}:${error.message}');
    _errorController.add(error);
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError('PlaybackOrchestrator is disposed');
    }
  }
}
