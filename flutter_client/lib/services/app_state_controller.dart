import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/widgets.dart' show Locale;
import 'package:m3u_tv/navigation/route_names.dart';
import 'package:m3u_tv/services/aiostreams_api_service.dart';
import 'package:m3u_tv/services/aiostreams_favorites_service.dart';
import 'package:m3u_tv/services/app_log_buffer.dart';
import 'package:m3u_tv/services/app_version_service.dart';
import 'package:m3u_tv/services/async_lifecycle.dart';
import 'package:m3u_tv/services/auth_notifier.dart';
import 'package:m3u_tv/services/cache_service.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/client_config.dart';
import 'package:m3u_tv/services/comskip_settings.dart';
import 'package:m3u_tv/services/device_identity_service.dart';
import 'package:m3u_tv/services/device_pairing_service.dart';
import 'package:m3u_tv/services/diagnostics_report.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/dvr_coordinator.dart';
import 'package:m3u_tv/services/epg_coordinator.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/favorites_service.dart';
import 'package:m3u_tv/services/introdb_settings.dart';
import 'package:m3u_tv/services/mdblist_service.dart';
import 'package:m3u_tv/services/notification_coordinator.dart';
import 'package:m3u_tv/services/online_subtitle_service.dart';
import 'package:m3u_tv/services/online_subtitle_settings.dart';
import 'package:m3u_tv/services/parental_controls.dart';
import 'package:m3u_tv/services/persistent_store.dart';
import 'package:m3u_tv/services/proxy_playback_settings.dart';
import 'package:m3u_tv/services/push_notification_service.dart';
import 'package:m3u_tv/services/requests_coordinator.dart';
import 'package:m3u_tv/services/resume_service.dart';
import 'package:m3u_tv/services/reverb_service.dart';
import 'package:m3u_tv/services/saved_multiviews_service.dart';
import 'package:m3u_tv/services/saved_playlists_service.dart';
import 'package:m3u_tv/services/secure_storage.dart';
import 'package:m3u_tv/services/simkl_service.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/services/sports_settings.dart';
import 'package:m3u_tv/services/storage_usage.dart';
import 'package:m3u_tv/services/sync_offset_store.dart';
import 'package:m3u_tv/services/trakt_service.dart';
import 'package:m3u_tv/services/tv_notification_service.dart';
import 'package:m3u_tv/services/tv_notification_store.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/services/viewer_service.dart';
import 'package:m3u_tv/services/xtream_service.dart';
import 'package:m3u_tv/shared/media_image_cache_manager.dart';

export 'package:m3u_tv/services/dvr_coordinator.dart'
    show DvrAiringScheduleResult;

enum AppSourceType { none, xtream }

typedef MediaRequestOwner = ({
  int sourceGeneration,
  int notificationGeneration,
  AppSourceType sourceType,
  UserCredentials? credentials,
});

/// What a playlist stored on this device paints before its server answers.
typedef _StoredSession = ({
  List<Category> liveCategories,
  List<Category> vodCategories,
  List<Category> seriesCategories,
  List<Viewer> viewers,
});

class AppStateController extends ChangeNotifier {
  factory AppStateController({
    AuthNotifier? authNotifier,
    XtreamService? xtreamService,
    SecureStorage? secureStorage,
    CacheService? cacheService,
    CatalogRepository? catalogRepository,
    FavoritesService? favoritesService,
    FavoritesService? vodFavoritesService,
    FavoritesService? seriesFavoritesService,
    ResumeService? resumeService,
    ViewerService? viewerService,
    EpgService? epgService,
    PersistentJsonStore? persistentStore,
    PersistentJsonStore? cacheStore,
    TvNotificationService? tvNotificationService,
    TvNotificationStore? tvNotificationStore,
    ReverbService? reverbService,
    AIOStreamsFavoritesService? aioFavoritesService,
    ProxyPlaybackSettings? proxyPlaybackSettings,
    ComskipSettings? comskipSettings,
    ParentalControls? parentalControls,
    SyncOffsetStore? syncOffsetStore,
    SavedMultiviewsService? savedMultiviews,
    SportsSettings? sportsSettings,
    IntroDbSettings? introDbSettings,
    PushNotificationService? pushNotificationService,
    DevicePairingService? devicePairingService,
    DeviceIdentityService? deviceIdentityService,
    ViewSettingsService? viewSettingsService,
    SavedPlaylistsService? savedPlaylistsService,
  }) {
    final store = persistentStore ?? PersistentJsonStore();
    final resolvedSecureStorage =
        secureStorage ?? FileSecureStorage(store: store);
    // The content cache (whole channel/VOD/series catalog) lives in its own
    // file on the production path so a small single-key write elsewhere -
    // e.g. the resume tracker every ~10s during playback - never has to
    // re-serialize it. When a caller supplies its own store or cacheService
    // (tests), keep everything in the one file so their assertions hold.
    final resolvedCacheStore =
        cacheStore ??
        (persistentStore == null && cacheService == null
            ? PersistentJsonStore(fileName: 'cache.json')
            : store);
    // The catalog is always SQLite-backed. Production passes the on-disk repo;
    // when a caller (chiefly tests) omits it, fall back to a private in-memory
    // database so there is exactly one catalog code path - never a JSON one.
    final resolvedCatalogRepository =
        catalogRepository ??
        cacheService?.catalogRepository ??
        CatalogRepository(CatalogDatabase.memory());
    final resolvedCacheService =
        cacheService ??
        CacheService(
          store: resolvedCacheStore,
          catalogRepository: resolvedCatalogRepository,
        );
    final resolvedXtreamService =
        xtreamService ??
        authNotifier?.xtreamService ??
        XtreamService(cache: resolvedCacheService);
    final resolvedDeviceIdentityService =
        deviceIdentityService ??
        DeviceIdentityService(storage: resolvedSecureStorage);
    return AppStateController._(
      authNotifier:
          authNotifier ??
          AuthNotifier(
            xtreamService: resolvedXtreamService,
            secureStorage: resolvedSecureStorage,
          ),
      xtreamService: resolvedXtreamService,
      secureStorage: resolvedSecureStorage,
      cacheService: resolvedCacheService,
      catalogRepository: resolvedCatalogRepository,
      appStateStore: store,
      cacheStore: resolvedCacheStore,
      favoritesService: favoritesService ?? FavoritesService(store: store),
      vodFavoritesService:
          vodFavoritesService ??
          FavoritesService(store: store, namespace: 'vod'),
      seriesFavoritesService:
          seriesFavoritesService ??
          FavoritesService(store: store, namespace: 'series'),
      resumeService: resumeService ?? ResumeService(store: store),
      viewerService: viewerService ?? ViewerService(store: store),
      epgService: epgService ?? EpgService(),
      traktService: TraktService(storage: resolvedSecureStorage),
      simklService: SimklService(storage: resolvedSecureStorage),
      mdblistService: MdblistService(storage: resolvedSecureStorage),
      onlineSubtitleService: OnlineSubtitleService(),
      onlineSubtitleSettings: OnlineSubtitleSettings(store: store),
      devicePairingService: devicePairingService ?? DevicePairingService(),
      deviceIdentityService: resolvedDeviceIdentityService,
      tvNotificationService:
          tvNotificationService ??
          TvNotificationService(deviceIdentity: resolvedDeviceIdentityService),
      notificationStore:
          tvNotificationStore ?? TvNotificationStore(store: store),
      reverbService: reverbService ?? ReverbService(),
      aioFavoritesService:
          aioFavoritesService ?? AIOStreamsFavoritesService(store: store),
      proxyPlaybackSettings:
          proxyPlaybackSettings ?? ProxyPlaybackSettings(store: store),
      comskipSettings: comskipSettings ?? ComskipSettings(store: store),
      parentalControls:
          parentalControls ?? ParentalControls(storage: resolvedSecureStorage),
      syncOffsetStore: syncOffsetStore ?? SyncOffsetStore(store: store),
      savedMultiviews: savedMultiviews ?? SavedMultiviewsService(store: store),
      sportsSettings: sportsSettings ?? SportsSettings(store: store),
      introDbSettings: introDbSettings ?? IntroDbSettings(store: store),
      pushNotificationService:
          pushNotificationService ?? PushNotificationService(),
      viewSettingsService:
          viewSettingsService ?? ViewSettingsService(store: store),
      clientConfigStore: ClientConfigStore(store: store),
      savedPlaylists:
          savedPlaylistsService ??
          SavedPlaylistsService(storage: resolvedSecureStorage),
    );
  }

  AppStateController._({
    required this.authNotifier,
    required this.xtreamService,
    required this.secureStorage,
    required this.cacheService,
    required this._catalogRepository,
    required this._appStateStore,
    required this._cacheStore,
    required this.favoritesService,
    required this.vodFavoritesService,
    required this.seriesFavoritesService,
    required this.resumeService,
    required this.viewerService,
    required this.epgService,
    required this.traktService,
    required this.simklService,
    required this.mdblistService,
    required this.onlineSubtitleService,
    required this.onlineSubtitleSettings,
    required this.devicePairingService,
    required this.deviceIdentityService,
    required this._tvNotificationService,
    required this.notificationStore,
    required this._reverbService,
    required this.aioFavoritesService,
    required this.proxyPlaybackSettings,
    required this.comskipSettings,
    required this.parentalControls,
    required this.syncOffsetStore,
    required this.savedMultiviews,
    required this.sportsSettings,
    required this.introDbSettings,
    required this._pushNotificationService,
    required this.viewSettingsService,
    required this.clientConfigStore,
    required this.savedPlaylists,
  }) {
    _reverbService.onClientConfigUpdated = () =>
        _runBackgroundPersistence(_syncClientConfig(refetch: true));
    epgService
      ..cacheTtl = cacheService.refreshInterval
      // SQLite is the guide's store of record; memory keeps now/next for
      // every channel and full schedules only for recently viewed ones.
      ..attachStore(_catalogRepository);
    favoritesService.onChanged = (streamId, {required favorited}) =>
        _pushFavoriteChange('live', streamId, favorited: favorited);
    vodFavoritesService.onChanged = (streamId, {required favorited}) =>
        _pushFavoriteChange('vod', streamId, favorited: favorited);
    seriesFavoritesService.onChanged = (streamId, {required favorited}) =>
        _pushFavoriteChange('series', streamId, favorited: favorited);
    sportsSettings.onFollowChanged = _pushSportsFollow;
    // A tracker signed in on this device takes over from M3U Editor's own
    // account for that provider: the server skips what the device scrobbles.
    xtreamService.clientScrobblers = () => [
      if (traktService.isConnected) 'trakt',
      if (simklService.isConnected) 'simkl',
      if (mdblistService.isConnected) 'mdblist',
    ];
    favoritesService.captureMutationOwnership =
        _captureFavoriteMutationOwnership;
    vodFavoritesService.captureMutationOwnership =
        _captureFavoriteMutationOwnership;
    seriesFavoritesService.captureMutationOwnership =
        _captureFavoriteMutationOwnership;
    aioFavoritesService.captureMutationOwnership =
        _captureAioFavoriteMutationOwnership;
    aioFavoritesService.onAdded = _pushAioFavoriteAdded;
    aioFavoritesService.onRemoved = _pushAioFavoriteRemoved;
    favoritesService.playlistScope = _playlistScope;
    vodFavoritesService.playlistScope = _playlistScope;
    seriesFavoritesService.playlistScope = _playlistScope;
    aioFavoritesService.playlistScope = _playlistScope;
    proxyPlaybackSettings.playlistScope = _playlistScope;
    syncOffsetStore.playlistScope = _playlistScope;
    savedMultiviews.playlistScope = _playlistScope;
    parentalControls.addListener(_onParentalControlsChanged);
    authNotifier.addListener(_registerLogSecrets);
    _registerLogSecrets();
  }

  /// The login whose content is on screen. Unlike `authNotifier.credentials`
  /// it only moves when a session is published, so mid-switch (the incoming
  /// login authenticated, its catalog still loading) the outgoing playlist's
  /// favorites and proxy preferences stay in effect.
  UserCredentials? _publishedLogin;

  /// The scope the shown playlist's local state is stored under.
  String? _playlistScope() => savedPlaylists.scopeFor(_publishedLogin);

  /// The catalog rows of the playlist with [scope] are kept under it.
  static String _catalogSource(String? scope) =>
      scope ?? CatalogRepository.defaultSource;

  /// Identifies the playlist on screen; changes once a switch is shown.
  String? get shownPlaylistKey {
    final login = _publishedLogin;
    return login == null ? null : _loginKeyFor(login, _playlistScope());
  }

  /// [proxy] is the incoming playlist's proxy preferences when the caller
  /// read them ahead, so they are in place the moment it is shown.
  void _publishLogin(
    UserCredentials? credentials, {
    ProxyPlaybackValues? proxy,
  }) {
    final previousScope = _playlistScope();
    _publishedLogin = credentials;
    final scope = _playlistScope();
    _catalogRepository.shownSource = _catalogSource(scope);
    // Locks are kept per playlist: the incoming one's apply from here on.
    _applyParentalControls();
    // Proxy preferences are held in memory: put the shown playlist's there.
    if (proxy != null) {
      proxyPlaybackSettings.useFor(scope, proxy);
    } else if (!proxyPlaybackSettings.isLoadedFor(scope)) {
      unawaited(proxyPlaybackSettings.load());
    }
    _showStoredClientConfig(credentials == null ? null : scope);
    if (scope == previousScope) return;
    favoritesService.notifyPlaylistChanged();
    vodFavoritesService.notifyPlaylistChanged();
    seriesFavoritesService.notifyPlaylistChanged();
    aioFavoritesService.notifyPlaylistChanged();
  }

  /// The scope whose stored [ClientConfig] is applied ([_noClientConfig]:
  /// none, signed out). Unset until the first publish: until then the config
  /// [ViewSettingsService.loadManagedSettings] restored at launch stands.
  Object? _clientConfigScope = _clientConfigUnset;
  static const _clientConfigUnset = Object();
  static const _noClientConfig = Object();

  /// Puts the shown playlist's stored config in place (none when signed
  /// out), ahead of [_syncClientConfig] checking it with the server.
  void _showStoredClientConfig(String? scope) {
    final target = _publishedLogin == null ? _noClientConfig : scope;
    if (target == _clientConfigScope) return;
    final firstPublish = _clientConfigScope == _clientConfigUnset;
    _clientConfigScope = target;
    if (target == _noClientConfig) {
      unawaited(viewSettingsService.applyClientConfig(null));
      return;
    }
    // The launch config is this playlist's: keep it unless the playlist has
    // its own stored (it always has, once a sync has run).
    unawaited(() async {
      final stored = await clientConfigStore.readFor(scope);
      if (_clientConfigScope != target) return;
      if (stored == null && firstPublish) return;
      await viewSettingsService.applyClientConfig(stored);
    }());
  }

  /// Brings the shown playlist's managed settings in line with the editor:
  /// fetches them when the handshake's revision differs from the stored one
  /// (or [refetch], on a push), and drops them when the editor no longer
  /// advertises any. A failed fetch keeps the last known config.
  Future<void> _syncClientConfig({bool refetch = false}) async {
    final login = _publishedLogin;
    final response = authNotifier.authResponse;
    if (_disposed || login == null || response == null) return;
    if (!sameCredentials(authNotifier.credentials, login)) return;
    final scope = _playlistScope();
    bool isCurrent() =>
        !_disposed &&
        sameCredentials(_publishedLogin, login) &&
        _clientConfigScope == scope;

    final capability = response.clientConfig;
    if (capability == null) {
      if (await clientConfigStore.readFor(scope) != null) {
        await clientConfigStore.clearPlaylistState(scope);
      }
      if (isCurrent()) await viewSettingsService.applyClientConfig(null);
      return;
    }
    final stored = await clientConfigStore.readFor(scope);
    if (!refetch && stored != null && stored.revision == capability.revision) {
      if (isCurrent()) await viewSettingsService.applyClientConfig(stored);
      return;
    }
    final ClientConfig config;
    try {
      config = await xtreamService.getClientConfig(capability);
    } on Object catch (error) {
      debugPrint('Client config fetch failed: $error');
      return;
    }
    if (!isCurrent()) return;
    await clientConfigStore.writeFor(scope, config);
    if (isCurrent()) await viewSettingsService.applyClientConfig(config);
  }

  /// Scrubs the active username/password from every captured log line, on
  /// top of the buffer's generic URL patterns, so an uploaded report can
  /// never carry them.
  void _registerLogSecrets() {
    final credentials = authNotifier.credentials;
    AppLogBuffer.instance
      ..registerSecret(credentials?.username)
      ..registerSecret(credentials?.password);
  }

  static const _sourceKey = 'm3ue_tv_source';
  static const _epgIntervalKey = 'm3ue_tv_epg_interval_minutes';
  static const _cachedPlaylistsKey = 'm3ue_tv_cached_playlists';

  /// The choices for [cachedPlaylistLimit].
  static const List<int> cachedPlaylistLimitOptions = <int>[1, 2, 3, 5];
  static const int _defaultCachedPlaylistLimit = 3;
  int _cachedPlaylistLimit = _defaultCachedPlaylistLimit;

  /// How many playlists keep their catalog on this device (most recently
  /// used first, always including the shown one).
  int get cachedPlaylistLimit => _cachedPlaylistLimit;
  static const _localeKey = 'm3ue_tv_locale';
  static const _favoritesMigratedKey = 'm3ue_tv_favorites_migrated_viewers';

  static const List<Duration> epgRefreshOptions = <Duration>[
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 6),
  ];

  final AuthNotifier authNotifier;
  final XtreamService xtreamService;
  final DeviceIdentityService deviceIdentityService;

  /// The app-state file (credentials, settings, favorites, resume progress)
  /// and the content-cache file. Equal when a test forces a single store; a
  /// one-time key migration between them runs in [boot].
  final PersistentJsonStore _appStateStore;
  final PersistentJsonStore _cacheStore;
  final SecureStorage secureStorage;
  final CacheService cacheService;

  /// SQLite-backed catalog store. Always present - production opens it on disk,
  /// tests get a private in-memory database. Owned here so [dispose] can close
  /// it.
  final CatalogRepository _catalogRepository;
  final FavoritesService favoritesService;
  final FavoritesService vodFavoritesService;
  final FavoritesService seriesFavoritesService;
  final ResumeService resumeService;
  final AIOStreamsFavoritesService aioFavoritesService;
  final ProxyPlaybackSettings proxyPlaybackSettings;

  /// Each saved playlist's managed settings (Settings Profile).
  final ClientConfigStore clientConfigStore;
  final ComskipSettings comskipSettings;

  /// Locks chosen categories behind a PIN on this device.
  final ParentalControls parentalControls;
  final SyncOffsetStore syncOffsetStore;
  final SavedMultiviewsService savedMultiviews;
  final SportsSettings sportsSettings;
  final IntroDbSettings introDbSettings;
  final ViewSettingsService viewSettingsService;

  /// The playlists (editor logins) saved on this device.
  final SavedPlaylistsService savedPlaylists;
  final TvNotificationService _tvNotificationService;
  final TvNotificationStore notificationStore;
  final ReverbService _reverbService;
  final PushNotificationService _pushNotificationService;
  final Generation _sourceOperationGeneration = Generation();
  final Generation _sourceRollbackGeneration = Generation();
  final Generation _viewerOperationGeneration = Generation();
  final SerialQueue _sourceReplacementQueue = SerialQueue();
  final Set<Future<void>> _backgroundPersistence = <Future<void>>{};
  int _sourceReplacementOwners = 0;

  /// Stream of incoming TV push notifications (from Reverb WebSocket or
  /// unread notifications fetched on boot). Listen to this in the UI to
  /// show snackbars or banners.
  Stream<TvNotificationItem> get tvNotifications =>
      _notifications.notifications;

  Stream<TvNotificationDestination> get notificationActivations =>
      _notifications.activations;

  int get unreadNotificationCount =>
      _notifications.unreadCount +
      (_appUpdateNotice != null && !_appUpdateNotice!.isRead ? 1 : 0);

  /// A newer app release, shown pinned at the top of Notifications. Kept
  /// apart from the notification store, which mirrors the server's list.
  AppUpdateNotice? get appUpdateNotice => _appUpdateNotice;
  AppUpdateNotice? _appUpdateNotice;
  final AppVersionService _appVersionService = AppVersionService();

  Future<void> markNotificationRead(String id) => _notifications.markRead(id);

  Future<void> markAllNotificationsRead() async {
    await markAppUpdateRead();
    await _notifications.markAllRead();
  }

  Future<void> setNotificationChannels(Set<String> channels) =>
      _notifications.setChannels(channels);

  Future<List<TvNotificationItem>> fetchUnreadNotifications() =>
      _notifications.fetchUnread();

  Future<void> reconcileNotifications() => _notifications.reconcile();

  Future<void> suspendNotifications() => _notifications.suspend();

  Future<void> resumeNotifications() => _notifications.resume();

  Future<void> initPushNotifications() => _notifications.initPush();

  Future<void> setPushToken(String token) => _notifications.setPushToken(token);

  Future<void> handleForegroundPush(PushMessage message) =>
      _notifications.handleForegroundPush(message);

  Future<void> handlePushActivation(PushMessage message) =>
      _notifications.handlePushActivation(message);

  Future<void> handleNotificationActivation(String? notificationId) =>
      _notifications.handleActivation(notificationId);

  Future<void> receiveTvNotification(
    TvNotificationItem item, {
    bool Function()? shouldCommit,
  }) => _notifications.receive(item, shouldCommit: shouldCommit);

  /// Progress ticks for the background EPG sweep (`_sweepXtreamEpgInBackground`)
  /// - a `null` event means the sweep finished (or was superseded/disposed)
  /// and any progress UI should dismiss. This is separate from
  /// [tvNotifications] because sweep ticks are frequent, purely informational,
  /// and must never reach the desktop-notification dispatcher (which would
  /// spam OS notifications); the UI should only ever show them as an in-app
  /// toast.
  Stream<EpgSweepProgress?> get epgSweepProgress => _epg.sweepProgress;

  void _runBackgroundPersistence(Future<Object?> operation) {
    late final Future<void> tracked;
    tracked = operation
        .then<void>((_) {})
        .whenComplete(
          () => _backgroundPersistence.remove(tracked),
        );
    _backgroundPersistence.add(tracked);
    unawaited(tracked);
  }

  Future<void> drainBackgroundPersistence() async {
    while (_backgroundPersistence.isNotEmpty) {
      await Future.wait(_backgroundPersistence.toList(growable: false));
    }
  }

  /// Device header for the Logs & Diagnostics screen and its uploads.
  Future<String> diagnosticsHeader({required String layout}) async {
    DeviceIdentity? identity;
    try {
      identity = await deviceIdentityService.resolve();
    } on Object catch (_) {
      identity = null;
    }
    final server = authNotifier.credentials?.server;
    return buildDiagnosticsHeader(
      layout: layout,
      identity: identity,
      serverHost: server == null
          ? null
          : Uri.tryParse(normalizeServerUrl(server))?.host,
    );
  }

  /// Uploads a Logs & Diagnostics report to the connected editor. Returns the
  /// stored upload's id, shown to the user so they can point an admin at it.
  Future<int> uploadDiagnosticLogs(String report) {
    final credentials = authNotifier.credentials;
    if (credentials == null) {
      throw StateError('Not connected');
    }
    return _tvNotificationService.uploadLogs(credentials, report);
  }

  /// Applies the per-device proxy playback preferences (enable proxy +
  /// live/VOD transcoding profile) to a backend stream URL. External URLs
  /// (e.g. AIOStreams sources) pass through unchanged. Every player of an
  /// editor stream (full-screen, the EPG preview) must go through this, so
  /// they request the same proxy stream and can share it.
  String applyProxyPlayback(String streamUrl, {required String type}) {
    final proxy = authNotifier.authResponse?.proxy;
    final server = xtreamService.credentials?.server;
    if (proxy == null || server == null) return streamUrl;
    return proxyPlaybackSettings.apply(
      streamUrl,
      type: type,
      forced: proxy.forced,
      serverBase: server,
    );
  }

  /// Whether [applyProxyPlayback] sends [streamUrl] through an explicit
  /// transcoding profile (see [ProxyPlaybackSettings.isTranscoding]).
  bool isTranscodedPlayback(String streamUrl, {required String type}) {
    final proxy = authNotifier.authResponse?.proxy;
    final server = xtreamService.credentials?.server;
    if (proxy == null || server == null) return false;
    return proxyPlaybackSettings.isTranscoding(
      streamUrl,
      type: type,
      forced: proxy.forced,
      serverBase: server,
    );
  }

  /// Stops the editor proxy stream a player session opened as [clientId]
  /// (see `EditorStreamSessionGateway`). No-op when not connected.
  Future<void> stopPlayerStream({
    required String type,
    required int streamId,
    required String clientId,
  }) async {
    final credentials = authNotifier.credentials;
    if (credentials == null) return;
    await _tvNotificationService.stopPlayerStream(
      credentials,
      type: type,
      streamId: streamId,
      clientId: clientId,
    );
  }

  final ViewerService viewerService;
  final EpgService epgService;
  final TraktService traktService;
  final SimklService simklService;
  final MdblistService mdblistService;
  final OnlineSubtitleService onlineSubtitleService;
  final OnlineSubtitleSettings onlineSubtitleSettings;
  final DevicePairingService devicePairingService;

  AppSourceType _sourceType = AppSourceType.none;
  bool _isBootstrapping = false;
  bool _isLoadingContent = false;
  String? _error;
  Locale? _locale;
  Viewer? _activeViewer;
  List<Viewer> _viewers = const <Viewer>[];
  List<Category> _liveCategories = const <Category>[];
  List<Category> _vodCategories = const <Category>[];
  List<Category> _seriesCategories = const <Category>[];
  List<Category> _visibleLiveCategories = const <Category>[];
  List<Category> _visibleVodCategories = const <Category>[];
  List<Category> _visibleSeriesCategories = const <Category>[];
  List<Progress> _progressList = const <Progress>[];
  Future<List<Progress>>? _recentlyWatchedRefresh;
  String? _recentlyWatchedRefreshViewerId;
  int? _recentlyWatchedRefreshSourceGeneration;
  int? _recentlyWatchedRefreshViewerGeneration;
  // Cancelling the debounce timer in [dispose] only helps if it hasn't fired
  // yet. Once [_flushDvrContentRefresh] is in flight its awaits can outlive
  // us, and it runs from a fire-and-forget Timer callback, so a
  // notifyListeners() on a disposed notifier would surface as an unhandled
  // async error rather than being caught anywhere.
  bool _disposed = false;

  /// Owns TV notifications, the Reverb WebSocket and push-token lifecycle.
  late final NotificationCoordinator _notifications = NotificationCoordinator(
    service: _tvNotificationService,
    store: notificationStore,
    reverbService: _reverbService,
    pushService: _pushNotificationService,
    deviceIdentityService: deviceIdentityService,
    credentials: () => authNotifier.credentials,
    captureAppOwnership: _captureAppOwnership,
    sessionHandlers: _notificationSessionHandlers,
    signOut: signOutDevice,
    runInBackground: _runBackgroundPersistence,
    notifyListeners: notifyListeners,
  );

  /// Owns the guest's media requests list and its server calls.
  late final RequestsCoordinator _requests = RequestsCoordinator(
    xtreamService: xtreamService,
    credentials: () => authNotifier.credentials,
    captureOwnership: _captureMediaRequestOwnership,
    hasRequestsFeature: () => hasRequestsFeature,
    notifyListeners: notifyListeners,
  );

  /// Owns the DVR recordings/rules/storage state and its server calls.
  late final DvrCoordinator _dvr = DvrCoordinator(
    xtreamService: xtreamService,
    catalogRepository: _catalogRepository,
    credentials: () => authNotifier.credentials,
    captureOwnership: _captureDvrOwnership,
    hasDvrFeature: () => hasDvrFeature,
    notifyListeners: notifyListeners,
  );

  /// Owns the guide's fetch, sweep, persist and restore lifecycle.
  late final EpgCoordinator _epg = EpgCoordinator(
    epgService: epgService,
    xtreamService: xtreamService,
    cacheService: cacheService,
    sourceOperationGeneration: _sourceOperationGeneration,
    isXtreamSource: () => _sourceType == AppSourceType.xtream,
    channelPage: (offset, limit) => _catalogRepository.pageActiveItems<Channel>(
      kind: kCatalogKindLive,
      offset: offset,
      limit: limit,
    ),
    channelCount: () =>
        _catalogRepository.countActiveItems(kind: kCatalogKindLive),
    isLoadingContent: () => _isLoadingContent,
    notifyListeners: notifyListeners,
  );

  AppSourceType get sourceType => _sourceType;
  bool get isBootstrapping => _isBootstrapping;
  bool get isLoadingContent => _isLoadingContent;
  Locale? get locale => _locale;
  bool get isConfigured => _sourceType != AppSourceType.none;
  String? get error => _error ?? authNotifier.error;
  Viewer? get activeViewer => _activeViewer;
  List<Viewer> get viewers => _viewers;

  /// The shown playlist's categories, less any parental controls hide.
  List<Category> get liveCategories => _visibleLiveCategories;
  List<Category> get vodCategories => _visibleVodCategories;
  List<Category> get seriesCategories => _visibleSeriesCategories;

  /// Every category of catalog [kind] in the shown playlist, locked ones
  /// included: what Settings > Parental controls lists.
  List<Category> allCategoriesOf(String kind) => switch (kind) {
    kCatalogKindLive => _liveCategories,
    kCatalogKindVod => _vodCategories,
    _ => _seriesCategories,
  };

  /// The source the shown playlist's parental-controls locks are kept under.
  String get parentalControlsSource => _catalogRepository.shownSource;

  void _setCategories({
    required List<Category> live,
    required List<Category> vod,
    required List<Category> series,
  }) {
    _liveCategories = live;
    _vodCategories = vod;
    _seriesCategories = series;
    _applyParentalControls();
  }

  /// Hides the shown playlist's locked categories - their category lists
  /// here, their rows in every catalog read - while parental controls are
  /// locked, and shows them again once unlocked.
  void _applyParentalControls() {
    final source = _catalogRepository.shownSource;
    final locked = parentalControls.isLocked;
    Set<String> hidden(String kind, List<Category> all) => locked
        ? parentalControls.lockedCategoryIds(
            source: source,
            kind: kind,
            categories: all,
          )
        : const <String>{};
    List<Category> visible(List<Category> all, Set<String> hidden) =>
        hidden.isEmpty
        ? all
        : all.where((c) => !hidden.contains(c.id)).toList(growable: false);

    final hiddenLive = hidden(kCatalogKindLive, _liveCategories);
    final hiddenVod = hidden(kCatalogKindVod, _vodCategories);
    final hiddenSeries = hidden(kCatalogKindSeries, _seriesCategories);
    _catalogRepository.hiddenCategoryIds = {
      kCatalogKindLive: hiddenLive,
      kCatalogKindVod: hiddenVod,
      kCatalogKindSeries: hiddenSeries,
    };
    _visibleLiveCategories = visible(_liveCategories, hiddenLive);
    _visibleVodCategories = visible(_vodCategories, hiddenVod);
    _visibleSeriesCategories = visible(_seriesCategories, hiddenSeries);
    _refreshHiddenLiveChannelIds(hiddenLive.isNotEmpty);
  }

  void _onParentalControlsChanged() {
    if (_disposed) return;
    _applyParentalControls();
    // A fresh list makes Continue Watching and the Android TV home screen
    // rows resolve their cards again, against what is visible now.
    _progressList = List<Progress>.unmodifiable(_progressList);
    notifyListeners();
  }

  /// The live channels parental controls hide right now. DVR recordings and
  /// rules carry their own server-side titles and only a channel id, so this
  /// is how the ones on a locked channel are told apart. Null while the
  /// lookup is running: everything tied to a channel stays hidden until then.
  Set<int>? _hiddenLiveChannelIds = const <int>{};
  int _hiddenLiveChannelIdsGeneration = 0;

  void _refreshHiddenLiveChannelIds(bool anyHidden) {
    final generation = ++_hiddenLiveChannelIdsGeneration;
    if (!anyHidden) {
      _hiddenLiveChannelIds = const <int>{};
      return;
    }
    _hiddenLiveChannelIds = null;
    unawaited(
      _catalogRepository
          .hiddenActiveItemIds(kCatalogKindLive)
          .then((ids) {
            if (_disposed || generation != _hiddenLiveChannelIdsGeneration) {
              return;
            }
            _hiddenLiveChannelIds = ids;
            notifyListeners();
          })
          .catchError((Object error) {
            // Stays null: recordings on any channel stay hidden.
            debugPrint(
              'Parental controls: hidden channel lookup failed: $error',
            );
          }),
    );
  }

  bool _isChannelHidden(int? channelId) {
    if (channelId == null) return false;
    final hidden = _hiddenLiveChannelIds;
    return hidden == null || hidden.contains(channelId);
  }

  List<DvrRecording>? _visibleDvrRecordingsFrom;
  Set<int>? _visibleDvrRecordingsHidden;
  List<DvrRecording> _visibleDvrRecordings = const <DvrRecording>[];

  List<DvrSeriesRule>? _visibleDvrRulesFrom;
  Set<int>? _visibleDvrRulesHidden;
  List<DvrSeriesRule> _visibleDvrRules = const <DvrSeriesRule>[];

  /// Live channels parental controls hide right now, looked up afresh: for
  /// results fetched from the server, like the DVR show search.
  Future<Set<int>> hiddenLiveChannelIds() =>
      _catalogRepository.hiddenActiveItemIds(kCatalogKindLive);

  /// SQLite catalog store (always present). Channels, movies and series live
  /// here exclusively; screens page or look up rows rather than hold lists.
  CatalogRepository get catalogRepository => _catalogRepository;

  /// DVR recordings, less those on a channel parental controls hide.
  /// Memoized so a provider watching it sees the same list until either input
  /// changes.
  List<DvrRecording> get dvrRecordings {
    final all = _dvr.recordings;
    final hidden = _hiddenLiveChannelIds;
    if (hidden != null && hidden.isEmpty) return all;
    if (!identical(all, _visibleDvrRecordingsFrom) ||
        !identical(hidden, _visibleDvrRecordingsHidden)) {
      _visibleDvrRecordingsFrom = all;
      _visibleDvrRecordingsHidden = hidden;
      _visibleDvrRecordings = all
          .where((r) => !_isChannelHidden(r.channelId))
          .toList(growable: false);
    }
    return _visibleDvrRecordings;
  }

  /// Every DVR recording, including those on a hidden channel: for matching
  /// the channel that is playing to its recording, which must not miss one.
  List<DvrRecording> get allDvrRecordings => _dvr.recordings;
  DvrRecordingsLoadState get dvrRecordingsLoadState => _dvr.recordingsLoadState;
  DvrStorageInfo? get dvrStorageInfo => _dvr.storageInfo;
  Set<int> get recordingChannelIds => _dvr.recordingChannelIds;

  /// See [DvrCoordinator.contentRevision].
  int get dvrContentRevision => _dvr.contentRevision;

  /// DVR series rules, less those tied to a channel parental controls hide.
  List<DvrSeriesRule> get dvrSeriesRules {
    final all = _dvr.seriesRules;
    final hidden = _hiddenLiveChannelIds;
    if (hidden != null && hidden.isEmpty) return all;
    if (!identical(all, _visibleDvrRulesFrom) ||
        !identical(hidden, _visibleDvrRulesHidden)) {
      _visibleDvrRulesFrom = all;
      _visibleDvrRulesHidden = hidden;
      _visibleDvrRules = all
          .where((r) => !_isChannelHidden(r.channelId))
          .toList(growable: false);
    }
    return _visibleDvrRules;
  }

  List<Progress> get progressList => _progressList;
  List<MediaRequestSummary> get mediaRequests => _requests.requests;
  bool get hasDvrFeature =>
      authNotifier.authResponse?.hasFeature('dvr') ?? false;
  bool get hasRequestsFeature =>
      authNotifier.authResponse?.hasFeature('requests') ?? false;
  RequestsCapability? get requestsCapability =>
      authNotifier.authResponse?.requests;
  bool get hasSportsFeature => authNotifier.authResponse?.hasSports ?? false;
  SportsCapability? get sportsCapability =>
      hasSportsFeature ? authNotifier.authResponse?.sports : null;
  MediaRequestOwner get mediaRequestOwner => (
    sourceGeneration: _sourceOperationGeneration.current,
    notificationGeneration: _notifications.sessionGeneration.current,
    sourceType: _sourceType,
    credentials: authNotifier.credentials,
  );
  bool get hasAioStreams => authNotifier.authResponse?.hasAioStreams ?? false;

  /// The main destinations this playlist offers, whether or not the user's
  /// nav layout lists them: one hidden from the nav still opens from its Home
  /// row or a notification.
  List<String> get availableMainRoutes => RouteNames.mainRoutes
      .where(
        (route) => switch (route) {
          RouteNames.aiostreams => hasAioStreams,
          RouteNames.dvr => hasDvrFeature,
          RouteNames.requests => hasRequestsFeature,
          RouteNames.sports => hasSportsFeature,
          _ => true,
        },
      )
      .toList(growable: false);
  List<AIOStreamsIntegration> get aiostreamsIntegrations =>
      authNotifier.authResponse?.aiostreamsIntegrations ?? const [];
  late final AIOStreamsApiService aiostreamsApiService = AIOStreamsApiService(
    xtreamService: xtreamService,
    actionsFor: (integrationId) {
      for (final integration in aiostreamsIntegrations) {
        if (integration.id == integrationId) return integration.actions;
      }
      return null;
    },
  );
  String get sourceLabel => switch (_sourceType) {
    AppSourceType.xtream => 'Xtream',
    AppSourceType.none => 'Not connected',
  };

  String? get serverTimezone =>
      _sourceType == AppSourceType.xtream ? xtreamService.serverTimezone : null;

  Future<void>? _ensureBootFuture;

  /// Set before boot for a start with no UI to show (the Android TV home
  /// screen refresh, `HomeScreenRefreshWorker.kt`): boot paints from the
  /// cache as usual but holds the server refresh (the whole catalog, the
  /// guide sweep, notifications) until [resumeDeferredRefresh], since that
  /// start only reads a few rows and ends again within a minute.
  bool deferServerRefresh = false;
  Future<void> Function()? _deferredRefresh;

  /// Runs the server refresh a [deferServerRefresh] boot held back, now that
  /// the app is shown; later boots refresh as usual.
  void resumeDeferredRefresh() {
    deferServerRefresh = false;
    final refresh = _deferredRefresh;
    _deferredRefresh = null;
    if (refresh != null) _runBackgroundPersistence(refresh());
  }

  /// The server handshake on its own, for a [deferServerRefresh] start that
  /// needs what the server says it offers (Sports): the cached boot skips it
  /// along with the rest of the refresh. True once connected.
  Future<bool> ensureServerHandshake() async {
    if (authNotifier.authResponse != null) return true;
    final credentials = authNotifier.credentials;
    if (credentials == null) return false;
    final generation = _sourceOperationGeneration.current;
    final connected = await authNotifier.connect(
      credentials,
      isCurrent: () => !_sourceOperationGeneration.isStale(generation),
    );
    if (connected) notifyListeners();
    return connected;
  }

  /// Boots once if no source is configured yet, sharing an in-flight boot
  /// between callers: the phone's shell and the CarPlay screens (which can
  /// start the app with no phone window, where the shell never builds).
  Future<void> ensureBooted() {
    if (isConfigured) return Future<void>.value();
    return _ensureBootFuture ??= boot().whenComplete(
      () => _ensureBootFuture = null,
    );
  }

  Future<void> boot() async {
    final sourceGeneration = _sourceOperationGeneration.advance();
    _isBootstrapping = true;
    _error = null;
    notifyListeners();
    unawaited(traktService.init());
    unawaited(simklService.init());
    unawaited(mdblistService.init());
    unawaited(comskipSettings.load());
    // Awaited, unlike the other preferences: locked categories must be
    // hidden before any stored content is shown.
    await parentalControls.load();
    unawaited(sportsSettings.ensureLoaded());
    unawaited(introDbSettings.load());
    unawaited(onlineSubtitleSettings.load());

    // One-time move of the content cache into its own file for installs that
    // predate the split. No-op once done, or when a single store is in use.
    // Best-effort: an IO failure here just defers the split to a later boot,
    // it must not block startup.
    if (!identical(_cacheStore, _appStateStore)) {
      try {
        await _cacheStore.adoptKeysFrom(
          _appStateStore,
          (key) => key.startsWith('m3ue_cache_'),
        );
      } on Object catch (error) {
        debugPrint('Content cache migration deferred: $error');
      }
    }

    final savedLocale = await secureStorage.read(_localeKey);
    if (savedLocale != null) _locale = Locale(savedLocale);

    final savedIntervalRaw = await secureStorage.read(_epgIntervalKey);
    if (savedIntervalRaw != null) {
      final minutes = int.tryParse(savedIntervalRaw);
      if (minutes != null && minutes > 0) {
        final interval = Duration(minutes: minutes);
        cacheService.refreshInterval = interval;
        epgService.cacheTtl = interval;
      }
    }

    final savedLimit = int.tryParse(
      await secureStorage.read(_cachedPlaylistsKey) ?? '',
    );
    if (savedLimit != null && cachedPlaylistLimitOptions.contains(savedLimit)) {
      _cachedPlaylistLimit = savedLimit;
    }

    final playlistsLoaded = savedPlaylists.load();
    final savedSource = await _readSavedSourceType();
    // Read saved credentials off disk without a network handshake so cached
    // content can be painted before the live credential check completes.
    final credentials = await authNotifier.loadSavedCredentialsOffline();
    // The active playlist decides which favorites and proxy preferences are
    // read from here on, so the saved list has to be in first.
    await playlistsLoaded;
    // A login from before multiple playlists existed is saved here, its
    // state then moved off the unscoped keys like every other playlist's.
    if (credentials != null) await _rememberPlaylist(credentials);
    await _scopeUnscopedPlaylists();
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    _publishLogin(credentials);
    _runBackgroundPersistence(_trimCachedCatalogs());

    if (credentials != null) {
      _epg.resetSession();
      final notificationGeneration = _notifications.sessionGeneration.advance();
      final hydrated = await _hydrateCachedXtreamContent(
        sourceGeneration: sourceGeneration,
      );
      if (_sourceOperationGeneration.isStale(sourceGeneration)) return;

      if (hydrated) {
        // Paint the cached grids now; validate the credentials and refresh
        // from the server in the background.
        _isBootstrapping = false;
        notifyListeners();
        Future<void> refresh() => _validateCredentialsAndRefresh(
          credentials,
          sourceGeneration: sourceGeneration,
          notificationGeneration: notificationGeneration,
        );
        if (deferServerRefresh) {
          _deferredRefresh = refresh;
          return;
        }
        _runBackgroundPersistence(refresh());
        return;
      }

      // Nothing cached to paint - block on the handshake and first load.
      final connected = await authNotifier.connect(
        credentials,
        isCurrent: () => !_sourceOperationGeneration.isStale(sourceGeneration),
      );
      if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
      if (connected) {
        final loaded = await _replaceWithXtreamContent(
          clearCache: false,
          sourceGeneration: sourceGeneration,
        );
        if (loaded) {
          _notifications.resumePushRegistration();
          _runBackgroundPersistence(
            _notifications.connect(credentials, notificationGeneration),
          );
          unawaited(_notifications.registerPushToken(credentials));
        }
      } else if (savedSource == AppSourceType.xtream &&
          authNotifier.error != null) {
        _sourceType = AppSourceType.xtream;
        _error = authNotifier.error;
      }
    }

    _isBootstrapping = false;
    notifyListeners();
  }

  /// Runs the live credential handshake after cached content has already been
  /// painted by [boot]. On success it refreshes every list from the server
  /// and wires up notifications/push. On failure it leaves the stale cached
  /// content in place and surfaces the error as a banner rather than tearing
  /// the grids down - a transient network drop should not blank a working
  /// screen on a TV.
  Future<void> _validateCredentialsAndRefresh(
    UserCredentials credentials, {
    required int sourceGeneration,
    required int notificationGeneration,
  }) async {
    final connected = await authNotifier.connect(
      credentials,
      isCurrent: () => !_sourceOperationGeneration.isStale(sourceGeneration),
    );
    if (_disposed || _sourceOperationGeneration.isStale(sourceGeneration)) {
      return;
    }
    if (!connected) {
      _error = authNotifier.error;
      notifyListeners();
      return;
    }

    final activeViewer = _activeViewer;
    final viewerGeneration = _viewerOperationGeneration.current;
    if (activeViewer != null) {
      _runBackgroundPersistence(
        _syncFavoritesForActiveViewer(
          activeViewer,
          sourceGeneration: sourceGeneration,
          viewerGeneration: viewerGeneration,
          scope: _playlistScope(),
        ),
      );
      _runBackgroundPersistence(
        _refreshRecentlyWatchedForActiveViewer(
          activeViewer,
          sourceGeneration: sourceGeneration,
          viewerGeneration: viewerGeneration,
        ),
      );
    }
    _runBackgroundPersistence(
      _replaceWithXtreamContent(
        clearCache: false,
        sourceGeneration: sourceGeneration,
      ),
    );
    _notifications.resumePushRegistration();
    _runBackgroundPersistence(
      _notifications.connect(credentials, notificationGeneration),
    );
    unawaited(_notifications.registerPushToken(credentials));
  }

  Future<bool> connectXtream(UserCredentials credentials) {
    // Resolve a bare host (scheme loosened on the connect form) to an absolute
    // URL up front so the notification/Reverb path downstream keys off the same
    // value the Xtream client normalizes to internally.
    final normalized = credentials.normalized();
    final sourceGeneration = _sourceOperationGeneration.advance();
    final rollbackGeneration = _sourceRollbackGeneration.current;
    if (_sourceReplacementOwners == 0) {
      return _connectXtream(
        normalized,
        sourceGeneration,
        rollbackGeneration: rollbackGeneration,
        ownsQueue: false,
      );
    }
    return _sourceReplacementQueue.run(() async {
      _sourceReplacementOwners += 1;
      try {
        return await _connectXtream(
          normalized,
          sourceGeneration,
          rollbackGeneration: rollbackGeneration,
          ownsQueue: true,
        );
      } finally {
        _sourceReplacementOwners -= 1;
      }
    });
  }

  Future<bool> _connectXtream(
    UserCredentials credentials,
    int sourceGeneration, {
    required int rollbackGeneration,
    required bool ownsQueue,
  }) async {
    final notificationGeneration = _notifications.sessionGeneration.advance();
    _isLoadingContent = true;
    _error = null;
    notifyListeners();
    // Where the incoming playlist's state goes depends on the saved list.
    await savedPlaylists.load();

    final previousCredentials = authNotifier.credentials;
    final previousAuthSession = authNotifier.snapshotSession();
    final previousCache = await cacheService.snapshot();
    final previousSource = await secureStorage.read(_sourceKey);
    final replacingNotificationSession =
        previousCredentials != null &&
        !sameCredentials(previousCredentials, credentials);
    var restoredPreviousSource = false;
    Future<void> restorePreviousSource({required bool allowStaleSource}) async {
      if (_sourceRollbackGeneration.isStale(rollbackGeneration)) {
        // A sign-out or a switch took over while this connect was writing.
        // Drop what it stored for a login that was never saved (every saved
        // playlist keeps its own), and after a sign-out the shared keys.
        if (_sourceType == AppSourceType.none) {
          await _bestEffort(cacheService.clearShared);
        }
        await _discardPendingPlaylist(credentials);
        return;
      }
      if (restoredPreviousSource) return;
      restoredPreviousSource = true;
      await _bestEffort(() async {
        if (_sourceRollbackGeneration.isStale(rollbackGeneration)) return;
        await authNotifier.restoreSession(previousAuthSession);
      });
      await _bestEffort(() async {
        if (_sourceRollbackGeneration.isStale(rollbackGeneration)) return;
        await cacheService.restore(previousCache);
      });
      await _bestEffort(() async {
        if (_sourceRollbackGeneration.isStale(rollbackGeneration)) return;
        await _restoreSource(previousSource);
      });
      if (replacingNotificationSession) {
        await _bestEffort(
          () async {
            if (_sourceRollbackGeneration.isStale(rollbackGeneration)) return;
            await _restoreNotificationSession(
              previousCredentials,
              sourceGeneration: sourceGeneration,
              notificationGeneration: notificationGeneration,
              allowStaleSource: allowStaleSource,
            );
          },
        );
      }
    }

    if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;
    if (replacingNotificationSession) {
      _notifications.endSession();
      await _notifications.disconnectReverb();
      if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;
      await _notifications.unregisterPushToken();
      if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;
    }

    final connected = await authNotifier.connect(
      credentials,
      isCurrent: () => !_sourceOperationGeneration.isStale(sourceGeneration),
      persistCredentials: false,
      publishSession: false,
    );
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;
    if (!connected) {
      if (replacingNotificationSession) {
        await _restoreNotificationSession(
          previousCredentials,
          sourceGeneration: sourceGeneration,
          notificationGeneration: notificationGeneration,
        );
      }
      _isLoadingContent = false;
      _error = _redact(
        authNotifier.error ?? 'Authentication failed',
        credentials,
      );
      notifyListeners();
      return false;
    }
    // Credentials are authenticated as of here, so the transition this flag
    // was guarding is over — clear it even if content fails to load below,
    // otherwise a load failure leaves push registration stuck suspended
    // until some future connect attempt happens to fully succeed.
    _notifications.resumePushRegistration();

    final loaded = await _replaceWithXtreamContent(
      clearCache: true,
      sourceGeneration: sourceGeneration,
      invalidateEpgFreshness:
          _sourceType != AppSourceType.xtream ||
          !sameCredentials(previousCredentials, credentials),
      persistSession: authNotifier.persistSession,
      ownsSourceReplacementQueue: ownsQueue,
      rollbackSource: () => restorePreviousSource(allowStaleSource: true),
    );
    final isCurrent = !_sourceOperationGeneration.isStale(sourceGeneration);
    if (!loaded && isCurrent) {
      await restorePreviousSource(allowStaleSource: false);
      await _discardPendingPlaylist(credentials);
    } else {
      if (loaded && isCurrent) authNotifier.publishSession();
    }
    if (isCurrent) {
      _isLoadingContent = false;
      notifyListeners();
    }
    if (loaded && isCurrent) {
      await _rememberPlaylist(credentials);
      _runBackgroundPersistence(_trimCachedCatalogs());
      _runBackgroundPersistence(
        _notifications.connect(credentials, notificationGeneration),
      );
      await _notifications.registerPushToken(credentials);
    }
    return loaded && isCurrent;
  }

  /// A login that failed to connect stays unsaved, so drop the id its state
  /// was staged under while connecting and whatever was written there.
  Future<void> _discardPendingPlaylist(UserCredentials credentials) async {
    // Still shown (the rollback could not restore the previous login): that
    // state is in use.
    if (sameCredentials(_publishedLogin, credentials)) return;
    final scope = savedPlaylists.takePendingScope(credentials);
    if (scope == null) return;
    await _bestEffort(() => _clearPlaylistState(credentials, scope));
  }

  Future<void> _rememberPlaylist(UserCredentials credentials) async {
    try {
      await savedPlaylists.remember(credentials);
    } on Object catch (error) {
      debugPrint('Saved playlists: could not save the login: $error');
    }
  }

  Future<void> _restoreSource(String? source) async {
    if (source == null) {
      await secureStorage.delete(_sourceKey);
    } else {
      await secureStorage.write(_sourceKey, source);
    }
  }

  Future<void> _bestEffort(Future<void> Function() operation) async {
    try {
      await operation();
    } on Object catch (_) {}
  }

  Future<void> _restoreNotificationSession(
    UserCredentials credentials, {
    required int sourceGeneration,
    required int notificationGeneration,
    bool allowStaleSource = false,
  }) async {
    if (!allowStaleSource &&
        _sourceOperationGeneration.isStale(sourceGeneration)) {
      return;
    }
    _notifications.resumePushRegistration();
    await _notifications.connect(credentials, notificationGeneration);
    if ((!allowStaleSource &&
            _sourceOperationGeneration.isStale(sourceGeneration)) ||
        _notifications.sessionGeneration.isStale(notificationGeneration)) {
      return;
    }
    await _notifications.registerPushToken(credentials);
  }

  /// The non-notification half of a notification ownership check: the same
  /// login, source and viewer as when the work started.
  bool Function() _captureAppOwnership(UserCredentials ownedCredentials) {
    final sourceGeneration = _sourceOperationGeneration.current;
    final viewerGeneration = _viewerOperationGeneration.current;
    final sourceType = _sourceType;
    final viewerUlid = _activeViewer?.ulid;
    return () =>
        !_sourceOperationGeneration.isStale(sourceGeneration) &&
        !_viewerOperationGeneration.isStale(viewerGeneration) &&
        sameCredentials(authNotifier.credentials, ownedCredentials) &&
        _sourceType == sourceType &&
        _activeViewer?.ulid == viewerUlid;
  }

  NotificationSessionHandlers _notificationSessionHandlers(
    UserCredentials credentials,
    int notificationGeneration,
  ) {
    final ownsDvr = _captureDvrOwnership(
      credentials,
      notificationGeneration: notificationGeneration,
    );
    final ownsRequests = _captureMediaRequestOwnership(
      credentials,
      notificationGeneration: notificationGeneration,
    );
    return (
      onDvrStatus: (recording) =>
          _dvr.onStatusPush(recording, credentials, ownsDvr),
      onRequestStatus: (request) =>
          _requests.onStatusPush(request, ownsRequests),
      onFavoriteToggled: _onFavoriteTogglePush,
      onConnected: () => unawaited(
        _dvr.refreshActiveWith(credentials, ownsDvr),
      ),
    );
  }

  bool Function() _captureDvrOwnership(
    UserCredentials credentials, {
    int? notificationGeneration,
  }) {
    final ownedNotificationGeneration =
        notificationGeneration ?? _notifications.sessionGeneration.current;
    final sourceGeneration = _sourceOperationGeneration.current;
    final viewerGeneration = _viewerOperationGeneration.current;
    final viewerUlid = _activeViewer?.ulid;
    return () =>
        !_notifications.sessionGeneration.isStale(
          ownedNotificationGeneration,
        ) &&
        !_sourceOperationGeneration.isStale(sourceGeneration) &&
        !_viewerOperationGeneration.isStale(viewerGeneration) &&
        _sourceType == AppSourceType.xtream &&
        sameCredentials(authNotifier.credentials, credentials) &&
        sameCredentials(xtreamService.credentials, credentials) &&
        _activeViewer?.ulid == viewerUlid;
  }

  bool Function() _captureMediaRequestOwnership(
    UserCredentials credentials, {
    int? notificationGeneration,
    MediaRequestOwner? owner,
  }) {
    final owned =
        owner ??
        (
          sourceGeneration: _sourceOperationGeneration.current,
          notificationGeneration:
              notificationGeneration ??
              _notifications.sessionGeneration.current,
          sourceType: _sourceType,
          credentials: credentials,
        );
    return () =>
        owned.credentials != null &&
        !_notifications.sessionGeneration.isStale(
          owned.notificationGeneration,
        ) &&
        !_sourceOperationGeneration.isStale(owned.sourceGeneration) &&
        owned.sourceType == AppSourceType.xtream &&
        _sourceType == owned.sourceType &&
        sameCredentials(owned.credentials, credentials) &&
        sameCredentials(authNotifier.credentials, owned.credentials) &&
        sameCredentials(xtreamService.credentials, owned.credentials);
  }

  /// Pushes a local Live/VOD/Series favorite change to the server. No-op
  /// when not connected (nothing to sync to) — mirrors the same
  /// `sourceType == xtream` gate used for progress pushes in app_shell.dart.
  void _pushFavoriteChange(
    String contentType,
    int streamId, {
    required bool favorited,
  }) {
    if (_sourceType != AppSourceType.xtream) return;
    final viewer = _activeViewer;
    if (viewer == null) return;
    unawaited(
      xtreamService
          .toggleFavorite(
            viewerId: viewer.ulid,
            contentType: contentType,
            streamId: streamId,
            favorited: favorited,
          )
          .catchError((Object error) {
            debugPrint('Favorites: push $contentType/$streamId failed: $error');
          }),
    );
  }

  /// Pushes a local AIOStreams favorite add to the server, carrying its full
  /// metadata — the server has no other way to learn an addon item's
  /// title/poster/type, and other devices need that to render the favorite
  /// without a live re-fetch from the addon.
  void _pushAioFavoriteAdded(AIOStreamsFavoriteItem item) {
    if (_sourceType != AppSourceType.xtream) return;
    final viewer = _activeViewer;
    if (viewer == null) return;
    unawaited(
      xtreamService
          .toggleFavorite(
            viewerId: viewer.ulid,
            contentType: 'aiostreams',
            aioItemId: item.id,
            favorited: true,
            title: item.name,
            thumbnailUrl: item.poster,
            itemType: item.type,
            aioIntegrationId: item.integrationId,
          )
          .catchError((Object error) {
            debugPrint('Favorites: push aiostreams/${item.id} failed: $error');
          }),
    );
  }

  AIOStreamsMutationOwnership _captureAioFavoriteMutationOwnership() {
    final sourceGeneration = _sourceOperationGeneration.current;
    final viewerGeneration = _viewerOperationGeneration.current;
    final sourceType = _sourceType;
    final viewerUlid = _activeViewer?.ulid;
    return () =>
        !_sourceOperationGeneration.isStale(sourceGeneration) &&
        !_viewerOperationGeneration.isStale(viewerGeneration) &&
        _sourceType == sourceType &&
        _activeViewer?.ulid == viewerUlid;
  }

  FavoritesMutationOwnership _captureFavoriteMutationOwnership() {
    final sourceGeneration = _sourceOperationGeneration.current;
    final viewerGeneration = _viewerOperationGeneration.current;
    final sourceType = _sourceType;
    final viewerUlid = _activeViewer?.ulid;
    return () =>
        !_sourceOperationGeneration.isStale(sourceGeneration) &&
        !_viewerOperationGeneration.isStale(viewerGeneration) &&
        _sourceType == sourceType &&
        _activeViewer?.ulid == viewerUlid;
  }

  void _pushAioFavoriteRemoved(String itemId) {
    if (_sourceType != AppSourceType.xtream) return;
    final viewer = _activeViewer;
    if (viewer == null) return;
    unawaited(
      xtreamService
          .toggleFavorite(
            viewerId: viewer.ulid,
            contentType: 'aiostreams',
            aioItemId: itemId,
            favorited: false,
          )
          .catchError((Object error) {
            debugPrint(
              'Favorites: push aiostreams/$itemId removal failed: $error',
            );
          }),
    );
  }

  /// Applies a favorite/unfavorite pushed from another device signed into the
  /// same viewer. Ignores events for a viewer other than the currently
  /// active one.
  void _onFavoriteTogglePush(FavoriteToggleEvent event) {
    final viewer = _activeViewer;
    if (viewer == null || viewer.ulid != event.viewerId) return;
    final ownsMutation = _captureFavoriteMutationOwnership();

    if (event.contentType == 'aiostreams') {
      final aioItemId = event.aioItemId;
      if (aioItemId == null) return;
      unawaited(
        aioFavoritesService.applyRemote(
          aioItemId,
          favorited: event.favorited,
          item: event.favorited ? _aioItemFromEvent(event) : null,
        ),
      );
      return;
    }

    final streamId = event.streamId;
    if (streamId == null) return;
    final service = switch (event.contentType) {
      'live' => favoritesService,
      'vod' => vodFavoritesService,
      'series' => seriesFavoritesService,
      _ => null,
    };
    unawaited(
      service?.applyRemote(
        streamId,
        favorited: event.favorited,
        shouldCommit: ownsMutation,
      ),
    );
  }

  AIOStreamsFavoriteItem? _aioItemFromEvent(FavoriteToggleEvent event) {
    final aioItemId = event.aioItemId;
    if (aioItemId == null) return null;
    return AIOStreamsFavoriteItem(
      id: aioItemId,
      type: event.itemType ?? '',
      name: event.title ?? '',
      integrationId: event.aioIntegrationId ?? 0,
      poster: event.thumbnailUrl,
    );
  }

  /// Reconciles Live/VOD/Series/AIOStreams favorites for the active viewer
  /// with the server. The first time a given viewer is seen, pre-existing
  /// local-only favorites are unioned into the account via `sync_favorites`
  /// (never deletes) rather than overwritten — except for a non-admin (child)
  /// viewer, which never had its own local favorites (there was only ever
  /// one shared local list before server sync existed) and so just pulls.
  /// After that one-time reconciliation, the server is authoritative and
  /// every call here simply replaces the local cache with `get_favorites`.
  /// [scope] is the playlist whose local favorites are synced: the shown one,
  /// or the incoming one while a switch stages it.
  Future<bool> _syncFavoritesForActiveViewer(
    Viewer viewer, {
    required int sourceGeneration,
    required int viewerGeneration,
    required String? scope,
    bool Function()? ownsWork,
  }) async {
    bool isCurrent() =>
        ownsWork?.call() ??
        _ownsXtreamViewer(
          viewer,
          sourceGeneration: sourceGeneration,
          viewerGeneration: viewerGeneration,
        );
    if (!isCurrent()) return false;
    // My Teams follows sync on the same viewer changes as favorites, under
    // the same ownership guard, but never decide this sync's outcome.
    _runBackgroundPersistence(_syncSportsFollows(viewer, isCurrent: isCurrent));
    try {
      final migrated = await _readMigratedFavoriteViewers();
      if (!isCurrent()) return false;
      if (!migrated.contains(viewer.ulid)) {
        final synchronized = viewer.isAdmin && migrated.isEmpty
            ? await _pushLocalFavoritesOnce(
                viewer,
                isCurrent: isCurrent,
                scope: scope,
              )
            : await _pullFavorites(viewer, isCurrent: isCurrent, scope: scope);
        if (!synchronized || !isCurrent()) return false;
        await _markFavoritesMigrated(viewer.ulid, isCurrent: isCurrent);
        return isCurrent();
      }
      return await _pullFavorites(viewer, isCurrent: isCurrent, scope: scope);
    } on Object catch (error) {
      debugPrint('Favorites: sync failed for viewer ${viewer.ulid}: $error');
      return false;
    }
  }

  /// Reconciles My Teams follows for [viewer] with the server, when the
  /// editor syncs them. The first time any viewer is synced on this device,
  /// an admin viewer unions the device's own follows into the account
  /// (`sync_sports_follows`, never deletes); every other time, including a
  /// child viewer's first, just pulls. The server is then authoritative.
  Future<void> _syncSportsFollows(
    Viewer viewer, {
    required bool Function() isCurrent,
  }) async {
    final sports = sportsCapability;
    if (sports == null || !sports.syncsFollows) return;
    try {
      await sportsSettings.ensureLoaded();
      if (!isCurrent()) return;
      final follows =
          viewer.isAdmin &&
              !sportsSettings.hasSynced(viewer.ulid) &&
              !sportsSettings.hasSyncedAnyViewer
          ? await xtreamService.syncSportsFollows(
              sports,
              viewerId: viewer.ulid,
              follows: sportsSettings.followedTeams,
            )
          : await xtreamService.getSportsFollows(sports, viewer.ulid);
      if (!isCurrent()) return;
      await sportsSettings.replaceFollows(follows, viewerUlid: viewer.ulid);
    } on Object catch (error) {
      debugPrint(
        '[Sports] follows sync failed for viewer ${viewer.ulid}: $error',
      );
    }
  }

  /// Pushes a local follow change for the active viewer to the editor.
  void _pushSportsFollow(FollowedSportsTeam team, {required bool followed}) {
    if (_sourceType != AppSourceType.xtream) return;
    final viewer = _activeViewer;
    final sports = sportsCapability;
    if (viewer == null || sports == null || !sports.syncsFollows) return;
    unawaited(
      xtreamService
          .toggleSportsFollow(
            sports,
            viewerId: viewer.ulid,
            team: team,
            followed: followed,
          )
          .catchError((Object error) {
            debugPrint('[Sports] follow push ${team.key} failed: $error');
            return const <FollowedSportsTeam>[];
          }),
    );
  }

  Future<bool> _pushLocalFavoritesOnce(
    Viewer viewer, {
    required bool Function() isCurrent,
    required String? scope,
  }) async {
    final live = await favoritesService.allIn(scope);
    if (!isCurrent()) return false;
    final vod = await vodFavoritesService.allIn(scope);
    if (!isCurrent()) return false;
    final series = await seriesFavoritesService.allIn(scope);
    if (!isCurrent()) return false;
    final aio = await aioFavoritesService.allIn(scope);
    if (!isCurrent()) return false;
    final payload = <Map<String, Object?>>[
      for (final id in live) {'content_type': 'live', 'stream_id': id},
      for (final id in vod) {'content_type': 'vod', 'stream_id': id},
      for (final id in series) {'content_type': 'series', 'stream_id': id},
      for (final item in aio)
        {
          'content_type': 'aiostreams',
          'aio_item_id': item.id,
          'title': item.name,
          'thumbnail_url': item.poster,
          'item_type': item.type,
          'aio_integration_id': item.integrationId,
        },
    ];
    if (!isCurrent()) return false;
    final merged = await xtreamService.syncFavorites(viewer.ulid, payload);
    if (!isCurrent()) return false;
    return _applyServerFavorites(merged, isCurrent: isCurrent, scope: scope);
  }

  Future<bool> _pullFavorites(
    Viewer viewer, {
    required bool Function() isCurrent,
    required String? scope,
  }) async {
    if (!isCurrent()) return false;
    final favorites = await xtreamService.getFavorites(viewer.ulid);
    if (!isCurrent()) return false;
    return _applyServerFavorites(favorites, isCurrent: isCurrent, scope: scope);
  }

  Future<bool> _applyServerFavorites(
    List<Map<String, Object?>> favorites, {
    required bool Function() isCurrent,
    required String? scope,
  }) async {
    final live = <int>{};
    final vod = <int>{};
    final series = <int>{};
    final aio = <AIOStreamsFavoriteItem>[];
    for (final item in favorites) {
      final contentType = item['content_type'];
      if (contentType == 'aiostreams') {
        final aioItemId = item['aio_item_id'];
        if (aioItemId is! String || aioItemId.isEmpty) continue;
        aio.add(
          AIOStreamsFavoriteItem(
            id: aioItemId,
            type: '${item['item_type'] ?? ''}',
            name: '${item['title'] ?? ''}',
            integrationId: (item['aio_integration_id'] as num?)?.toInt() ?? 0,
            poster: item['thumbnail_url'] as String?,
          ),
        );
        continue;
      }
      final streamId = item['stream_id'];
      final id = streamId is int ? streamId : int.tryParse('$streamId');
      if (id == null) continue;
      switch (contentType) {
        case 'live':
          live.add(id);
        case 'vod':
          vod.add(id);
        case 'series':
          series.add(id);
      }
    }
    if (!isCurrent()) return false;
    if (!await favoritesService.replaceAllIn(
      scope,
      live,
      shouldCommit: isCurrent,
    )) {
      return false;
    }
    if (!await vodFavoritesService.replaceAllIn(
      scope,
      vod,
      shouldCommit: isCurrent,
    )) {
      return false;
    }
    if (!await seriesFavoritesService.replaceAllIn(
      scope,
      series,
      shouldCommit: isCurrent,
    )) {
      return false;
    }
    return aioFavoritesService.replaceAllIn(
      scope,
      aio,
      shouldCommit: isCurrent,
    );
  }

  Future<Set<String>> _readMigratedFavoriteViewers() async {
    final raw = await secureStorage.read(_favoritesMigratedKey);
    if (raw == null) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.map((e) => '$e').toSet();
    } on Object catch (_) {}
    return <String>{};
  }

  Future<bool> _markFavoritesMigrated(
    String viewerUlid, {
    required bool Function() isCurrent,
  }) async {
    final viewers = await _readMigratedFavoriteViewers()
      ..add(viewerUlid);
    if (!isCurrent()) return false;
    return secureStorage.writeIfCurrent(
      _favoritesMigratedKey,
      jsonEncode(viewers.toList()),
      isCurrent,
    );
  }

  /// Signs out of the active playlist and removes it from this device. Any
  /// other saved playlists stay available on the connect screen.
  Future<void> disconnect() => _signOut(forgetEditor: false);

  /// Signs this device out after its editor revoked it. The revoke applies
  /// to the device on that editor, not to one playlist, so every playlist
  /// saved there is forgotten; those on other editors stay.
  Future<void> signOutDevice() => _signOut(forgetEditor: true);

  Future<void> _signOut({required bool forgetEditor}) async {
    // The playlist on screen: mid-connect the auth session already holds the
    // incoming login.
    final signedOutLogin = _publishedLogin;
    final signedOutPlaylist = savedPlaylists.find(signedOutLogin);
    final signedOutSource = _catalogRepository.shownSource;
    final sourceGeneration = _sourceOperationGeneration.advance();
    _sourceRollbackGeneration.advance();
    _isLoadingContent = false;
    _notifications.sessionGeneration.advance();
    _notifications.endSession();
    await _notifications.unregisterPushToken();
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    await _notifications.disconnectReverb();
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    await authNotifier.disconnect();
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    // Drop the guide held in memory and any write not yet stored, and wait
    // out one in flight, so none lands after the playlist's storage goes.
    _epg.resetSession();
    await epgService.flushStore();
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    // Other saved playlists keep what they stored; the forgotten ones' goes
    // below, with the rest of their state.
    await cacheService.clearShared();
    if (signedOutPlaylist == null) {
      await cacheService.dropCatalog(signedOutSource);
    }
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    await _bestEffort(emptyMediaImageCacheIfAvailable);
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    await secureStorage.delete(_sourceKey);
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    _publishLogin(null);
    // Before the final notify, so the connect screen never lists a playlist
    // that was just signed out of.
    if (forgetEditor && signedOutLogin != null) {
      await _forgetPlaylists([
        for (final playlist in savedPlaylists.playlists)
          if (sameServer(playlist.credentials.server, signedOutLogin.server))
            playlist,
      ]);
    } else if (signedOutPlaylist != null) {
      await _forgetPlaylists([signedOutPlaylist]);
    }
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    _sourceType = AppSourceType.none;
    _viewers = const <Viewer>[];
    _viewerOperationGeneration.advance();
    _activeViewer = null;
    _setCategories(
      live: const <Category>[],
      vod: const <Category>[],
      series: const <Category>[],
    );
    _dvr.reset();
    _requests.reset();
    _progressList = const <Progress>[];
    _error = null;
    notifyListeners();
  }

  /// Switches to the playlist for [credentials], saving it if it is new.
  /// Returns null once it is active, else the error to show. A failed switch
  /// leaves the current playlist running, without the failed attempt's error
  /// left on it.
  Future<String?> switchToPlaylist(UserCredentials credentials) async {
    final normalized = credentials.normalized();
    if (isConfigured && sameCredentials(authNotifier.credentials, normalized)) {
      return null;
    }
    switch (await _switchToStoredPlaylist(normalized)) {
      case true:
        return null;
      case false:
        // Another switch or sign-out took over.
        return '';
      case null:
        break;
    }
    final hadSession = isConfigured;
    final previousError = _error;
    final switching = connectXtream(normalized);
    // connectXtream advances the generation before its first await.
    final sourceGeneration = _sourceOperationGeneration.current;
    if (await switching) return null;
    final message = error ?? '';
    if (hadSession &&
        !_disposed &&
        !_sourceOperationGeneration.isStale(sourceGeneration)) {
      _error = previousError;
      authNotifier.clearError();
      notifyListeners();
    }
    return message;
  }

  /// Shows the saved playlist [credentials] straight from what this device
  /// stored for it, then signs in and refreshes it in the background, as a
  /// cold start does: a failed sign-in leaves it on screen with the error.
  /// Also used from the connect screen, where no playlist is shown.
  /// Null (nothing changed) when it has nothing stored; false when another
  /// operation took over while reading it.
  Future<bool?> _switchToStoredPlaylist(UserCredentials credentials) async {
    final startGeneration = _sourceOperationGeneration.current;
    await savedPlaylists.load();
    final playlist = savedPlaylists.find(credentials);
    if (playlist == null) return null;
    final stored = await _readStoredSession(_catalogSource(playlist.scope));
    if (stored == null) return null;
    final activeViewer = await viewerService.resolveActiveViewer(
      stored.viewers,
      loginKey: _loginKeyFor(credentials, playlist.scope),
    );
    final progress = activeViewer == null
        ? const <Progress>[]
        : await _storedRecentlyWatched(activeViewer.ulid);
    final proxy = await proxyPlaybackSettings.readFor(playlist.scope);
    if (_disposed || _sourceOperationGeneration.isStale(startGeneration)) {
      return false;
    }

    // From here to the notify nothing awaits, so no other switch, refresh or
    // sign-out can interleave with the swap.
    final sourceGeneration = _sourceOperationGeneration.advance();
    // A connect this supersedes must not roll back over it.
    _sourceRollbackGeneration.advance();
    _viewerOperationGeneration.advance();
    final notificationGeneration = _notifications.sessionGeneration.advance();
    _notifications.endSession();
    final sessionSaved = authNotifier.beginOfflineSession(credentials);
    // The outgoing guide stays stored under its playlist; only memory goes.
    _epg.resetSession();
    _sourceType = AppSourceType.xtream;
    _publishLogin(credentials, proxy: proxy);
    _setCategories(
      live: stored.liveCategories,
      vod: stored.vodCategories,
      series: stored.seriesCategories,
    );
    _dvr.reset();
    _requests.reset();
    aiostreamsApiService.clearCache();
    _viewers = stored.viewers;
    _activeViewer = activeViewer;
    _progressList = progress;
    _isLoadingContent = false;
    _error = null;
    notifyListeners();

    unawaited(_epg.restoreCachedGuide());
    _runBackgroundPersistence(
      _confirmSwitchedPlaylist(
        credentials,
        sessionSaved,
        sourceGeneration: sourceGeneration,
        notificationGeneration: notificationGeneration,
      ),
    );
    // Picked on the connect screen, after a sign-out cleared them: the next
    // start has to know there is a session to restore.
    await _bestEffort(() async {
      await secureStorage.write(
        _sourceKey,
        jsonEncode(<String, Object?>{'type': 'xtream'}),
      );
      await cacheService.set<String>('sourceType', 'xtream');
    });
    await _rememberPlaylist(credentials);
    _runBackgroundPersistence(_trimCachedCatalogs());
    return true;
  }

  /// The background half of [_switchToStoredPlaylist]: leaves the outgoing
  /// playlist's notification session, then signs in and refreshes.
  Future<void> _confirmSwitchedPlaylist(
    UserCredentials credentials,
    Future<void> sessionSaved, {
    required int sourceGeneration,
    required int notificationGeneration,
  }) async {
    try {
      await sessionSaved;
      await _notifications.disconnectReverb();
      if (_disposed || _sourceOperationGeneration.isStale(sourceGeneration)) {
        return;
      }
      await _notifications.unregisterPushToken();
      if (_disposed || _sourceOperationGeneration.isStale(sourceGeneration)) {
        return;
      }
      await _validateCredentialsAndRefresh(
        credentials,
        sourceGeneration: sourceGeneration,
        notificationGeneration: notificationGeneration,
      );
    } on Object catch (error) {
      debugPrint('Saved playlists: could not refresh after switching: $error');
    }
  }

  /// Removes a saved playlist. Removing the active one signs out of it, the
  /// same as [disconnect].
  Future<void> removePlaylist(String id) async {
    final playlist = savedPlaylists.byId(id);
    if (playlist == null) return;
    if (savedPlaylists.find(_publishedLogin)?.id == id) {
      await disconnect();
      return;
    }
    await _forgetPlaylists([playlist]);
  }

  /// Sets a saved playlist's label; null or blank restores the default.
  Future<void> renamePlaylist(String id, String? name) =>
      savedPlaylists.rename(id, name);

  /// Removes [playlists] from this device along with their local state.
  Future<void> _forgetPlaylists(List<SavedPlaylist> playlists) async {
    try {
      for (final playlist in playlists) {
        await savedPlaylists.remove(playlist.id);
        await _clearPlaylistState(playlist.credentials, playlist.scope);
      }
    } on Object catch (error) {
      debugPrint('Saved playlists: could not remove a playlist: $error');
    }
  }

  Future<void> _clearPlaylistState(
    UserCredentials credentials,
    String? scope,
  ) async {
    await Future.wait(<Future<void>>[
      favoritesService.clearPlaylistState(scope),
      vodFavoritesService.clearPlaylistState(scope),
      seriesFavoritesService.clearPlaylistState(scope),
      aioFavoritesService.clearPlaylistState(scope),
      proxyPlaybackSettings.clearPlaylistState(scope),
      clientConfigStore.clearPlaylistState(scope),
      savedMultiviews.clearPlaylistState(scope),
      viewerService.forgetActiveViewer(
        loginKey: _loginKeyFor(credentials, scope),
      ),
      cacheService.dropCatalog(_catalogSource(scope)),
    ]);
  }

  /// Moves the local state of a login saved from before multiple playlists
  /// (kept on the unscoped keys) to its own, so every playlist is stored the
  /// same way and nothing carries over to the next login.
  Future<void> _scopeUnscopedPlaylists() async {
    for (final playlist in savedPlaylists.playlists) {
      if (!playlist.usesBaseKeys) continue;
      final scope = playlist.id;
      try {
        await Future.wait(<Future<void>>[
          favoritesService.adoptUnscoped(scope),
          vodFavoritesService.adoptUnscoped(scope),
          seriesFavoritesService.adoptUnscoped(scope),
          aioFavoritesService.adoptUnscoped(scope),
          proxyPlaybackSettings.adoptUnscoped(scope),
          viewerService.moveActiveViewer(
            from: _loginKeyFor(playlist.credentials, null),
            to: _loginKeyFor(playlist.credentials, scope),
          ),
        ]);
        // The single catalog and viewers list kept before each playlist had
        // its own are this login's too.
        await cacheService.moveCatalog(CatalogRepository.defaultSource, scope);
        await cacheService.adoptSharedViewers(scope);
        await savedPlaylists.markScoped(playlist.id);
      } on Object catch (error) {
        // Stays on the unscoped keys, where it still works; retried next boot.
        debugPrint('Saved playlists: could not move a playlist: $error');
      }
    }
  }

  /// Keeps the catalogs of the [cachedPlaylistLimit] most recently used
  /// playlists (always the shown one) and drops every other stored catalog,
  /// including any left by a removed playlist or a failed connect.
  /// Whether it dropped anything.
  Future<bool> _trimCachedCatalogs() async {
    final keep = <String>{
      _catalogRepository.shownSource,
      ...savedPlaylists.pendingScopes,
      for (final playlist in savedPlaylists.recentFirst.take(
        _cachedPlaylistLimit,
      ))
        _catalogSource(playlist.scope),
    };
    var dropped = false;
    try {
      for (final source in await cacheService.storedCatalogSources()) {
        if (_disposed) return dropped;
        if (keep.contains(source)) continue;
        await cacheService.dropCatalog(source);
        dropped = true;
      }
    } on Object catch (error) {
      // Housekeeping: whatever is left is trimmed after the next connect.
      debugPrint('Saved playlists: could not trim cached catalogs: $error');
    }
    return dropped;
  }

  /// Drops every stored catalog but the shown playlist's, and gives the space
  /// back to the device.
  Future<void> _dropOtherCatalogs() async {
    for (final source in await cacheService.storedCatalogSources()) {
      if (source != _catalogRepository.shownSource) {
        await cacheService.dropCatalog(source);
      }
    }
    await _catalogRepository.compact();
  }

  Future<void> setCachedPlaylistLimit(int limit) async {
    if (!cachedPlaylistLimitOptions.contains(limit)) return;
    _cachedPlaylistLimit = limit;
    notifyListeners();
    await secureStorage.write(_cachedPlaylistsKey, '$limit');
    // A VACUUM rewrites the whole file: only worth it when space was freed.
    if (await _trimCachedCatalogs()) {
      await _bestEffort(_catalogRepository.compact);
    }
  }

  /// Frees the catalog stored for the saved playlist [id]. The shown
  /// playlist's is downloaded again right away; another's when it is next
  /// used.
  Future<void> clearPlaylistCache(String id) async {
    final playlist = savedPlaylists.byId(id);
    if (playlist == null) return;
    final source = _catalogSource(playlist.scope);
    if (source == _catalogRepository.shownSource) {
      await clearAndRefresh(scope: CacheClearScope.content);
      return;
    }
    await cacheService.dropCatalog(source);
    await _bestEffort(_catalogRepository.compact);
  }

  /// What the app is storing, for Settings > Storage.
  Future<StorageUsage> storageUsage() async {
    final catalog = await _catalogRepository.storageUsage();
    final shown = catalog.sources[_catalogRepository.shownSource];
    final playlists = <PlaylistStorage>[];
    for (final playlist in savedPlaylists.playlists) {
      final source = _catalogSource(playlist.scope);
      final usage = catalog.sources[source];
      playlists.add(
        PlaylistStorage(
          playlist: playlist,
          usage: usage,
          updatedAt: await cacheService.catalogUpdatedAt(source),
          isShown: source == _catalogRepository.shownSource,
          bytesOnDisk: catalog.onDisk(
            (usage?.bytes ?? 0) + (usage?.guideBytes ?? 0),
          ),
        ),
      );
    }
    return StorageUsage(
      playlists: playlists,
      guideProgrammes: shown?.programmes ?? 0,
      guideBytes: catalog.onDisk(shown?.guideBytes ?? 0),
      catalogBytes: catalog.usedBytes,
      artworkBytes: await mediaImageCacheBytes(),
    );
  }

  Duration get epgRefreshInterval => epgService.cacheTtl;

  Future<void> setEpgRefreshInterval(Duration interval) async {
    cacheService.refreshInterval = interval;
    epgService.cacheTtl = interval;
    await secureStorage.write(
      _epgIntervalKey,
      '${interval.inMinutes}',
    );
    notifyListeners();
  }

  /// Checks for a newer app release and, if there is one, surfaces it in
  /// Notifications (and the bell's unread count). Returns the version when
  /// it was seen for the first time on this install, so the caller can toast
  /// it once. Best-effort: any failure just skips the notice this launch.
  Future<String?> checkForAppUpdate() async {
    final AppUpdateNotice? notice;
    try {
      notice = await _appVersionService.updateNotice(secureStorage);
    } on Object {
      return null;
    }
    if (notice == null) return null;
    _appUpdateNotice = notice;
    notifyListeners();
    return notice.isNew ? notice.version : null;
  }

  Future<void> markAppUpdateRead() async {
    final notice = _appUpdateNotice;
    if (notice == null || notice.isRead) return;
    _appUpdateNotice = notice.markedRead();
    notifyListeners();
    await _appVersionService.markNoticeRead(secureStorage, notice.version);
  }

  Future<void> setLocale(Locale? locale) async {
    _locale = locale;
    if (locale == null) {
      await secureStorage.delete(_localeKey);
    } else {
      await secureStorage.write(_localeKey, locale.languageCode);
    }
    notifyListeners();
  }

  /// See [DvrCoordinator.refreshDvrSeriesRules].
  Future<void> refreshDvrSeriesRules() => _dvr.refreshDvrSeriesRules();

  /// See [DvrCoordinator.refreshDvrRecordings].
  Future<void> refreshDvrRecordings() => _dvr.refreshDvrRecordings();

  /// See [DvrCoordinator.scheduleDvrAiring].
  Future<DvrRecording?> scheduleDvrAiring({
    required int channelId,
    required String title,
    required DateTime startTime,
    required DateTime endTime,
  }) => _dvr.scheduleDvrAiring(
    channelId: channelId,
    title: title,
    startTime: startTime,
    endTime: endTime,
  );

  /// See [DvrCoordinator.scheduleDvrAirings].
  Future<List<DvrAiringScheduleResult>> scheduleDvrAirings(
    List<EpgShowEpisode> episodes,
  ) => _dvr.scheduleDvrAirings(episodes);

  /// See [DvrCoordinator.cancelDvrRecording].
  Future<void> cancelDvrRecording(String uuid) => _dvr.cancelDvrRecording(uuid);

  /// See [DvrCoordinator.deleteDvrRecording].
  Future<void> deleteDvrRecording(String uuid) => _dvr.deleteDvrRecording(uuid);

  /// See [DvrCoordinator.refreshActiveDvrRecordings].
  Future<void> refreshActiveDvrRecordings() =>
      _dvr.refreshActiveDvrRecordings();

  /// See [DvrCoordinator.refreshDvrStorage].
  Future<void> refreshDvrStorage() => _dvr.refreshDvrStorage();

  Future<void> clearAndRefresh({
    CacheClearScope scope = CacheClearScope.all,
  }) async {
    switch (scope) {
      case CacheClearScope.images:
        await _bestEffort(emptyMediaImageCacheIfAvailable);
        return;
      case CacheClearScope.epg:
        _epg.refreshGuide();
        return;
      case CacheClearScope.all:
      case CacheClearScope.content:
        break;
    }
    final sourceGeneration = _sourceOperationGeneration.advance();
    if (scope == CacheClearScope.all) _epg.resetSession(clearGuide: false);
    _isLoadingContent = true;
    _error = null;
    notifyListeners();
    aiostreamsApiService.clearCache();
    if (scope == CacheClearScope.all) {
      unawaited(_bestEffort(emptyMediaImageCacheIfAvailable));
      await _bestEffort(_dropOtherCatalogs);
    }
    if (_sourceType == AppSourceType.xtream && !authNotifier.isConfigured) {
      _isLoadingContent = false;
      await boot();
      return;
    }
    await _replaceWithXtreamContent(
      clearCache: true,
      sourceGeneration: sourceGeneration,
    );
    if (_sourceOperationGeneration.isStale(sourceGeneration)) return;
    _isLoadingContent = false;
    notifyListeners();
  }

  Future<void> switchViewer(Viewer viewer) async {
    final sourceGeneration = _sourceOperationGeneration.current;
    final viewerGeneration = _viewerOperationGeneration.advance();
    await viewerService.setActiveViewer(viewer, loginKey: _currentLoginKey());
    if (_sourceOperationGeneration.isStale(sourceGeneration) ||
        _viewerOperationGeneration.isStale(viewerGeneration)) {
      return;
    }
    _activeViewer = viewer;
    bool isCurrent() => _ownsXtreamViewer(
      viewer,
      sourceGeneration: sourceGeneration,
      viewerGeneration: viewerGeneration,
    );
    final progress = await _loadRecentlyWatched(
      viewer.ulid,
      isCurrent: isCurrent,
    );
    if (!isCurrent()) return;
    _progressList = progress;
    notifyListeners();
    _runBackgroundPersistence(
      _syncFavoritesForActiveViewer(
        viewer,
        sourceGeneration: sourceGeneration,
        viewerGeneration: viewerGeneration,
        scope: _playlistScope(),
      ),
    );
  }

  Future<Viewer?> createViewer(String name) async {
    try {
      final credentials = authNotifier.credentials;
      if (credentials == null) return null;
      final ownsWork = _captureMediaRequestOwnership(credentials);
      if (!ownsWork()) return null;
      final viewer = await xtreamService.createViewerFor(credentials, name);
      if (!ownsWork()) return null;
      _viewers = [..._viewers, viewer];
      await switchViewer(viewer);
      return viewer;
    } on Object catch (_) {
      return null;
    }
  }

  Future<void> refreshLocalState() async {
    final viewer = _activeViewer;
    if (viewer != null) {
      _progressList = await resumeService.all(viewer.ulid);
    }
    notifyListeners();
  }

  /// See [RequestsCoordinator.searchContentRequests].
  Future<List<ContentRequestSearchResult>> searchContentRequests(
    String query, {
    String? type,
  }) => _requests.searchContentRequests(query, type: type);

  /// See [RequestsCoordinator.submitContentRequest].
  Future<MediaRequestSummary> submitContentRequest({
    required String type,
    required int integrationId,
    required String externalId,
    List<int>? seasons,
    MediaRequestOwner? requestOwner,
  }) => _requests.submitContentRequest(
    type: type,
    integrationId: integrationId,
    externalId: externalId,
    seasons: seasons,
    requestOwner: requestOwner,
  );

  /// See [RequestsCoordinator.dismissMediaRequest].
  Future<void> dismissMediaRequest(int requestId) =>
      _requests.dismissMediaRequest(requestId);

  /// See [RequestsCoordinator.refreshMediaRequests].
  Future<void> refreshMediaRequests() => _requests.refreshMediaRequests();

  void updateProgressEntry(Progress updated) {
    bool sameItem(Progress p) {
      if (p.contentType != updated.contentType) return false;
      if (updated.contentType == ContentType.aiostreams) {
        return p.aioItemId == updated.aioItemId;
      }
      return p.streamId == updated.streamId;
    }

    // Whatever's playing is now the most-recently-watched item, so it moves to
    // the front - matching the order a fresh launch gets from the server's
    // recently-watched list. Updating an existing entry in place left it
    // wherever it was (often down in the "See All" overflow) until the next
    // hard reload re-sorted it.
    final alreadyFirst =
        _progressList.isNotEmpty && sameItem(_progressList.first);
    _progressList = [
      updated,
      for (final p in _progressList)
        if (!sameItem(p)) p,
    ];
    notifyListeners();
    // Playback reports every few seconds; positions already reach the resume
    // store (and ResumeService.recent overlays them), so only a change in
    // order needs a snapshot write.
    if (!alreadyFirst) _persistRecentlyWatched();
  }

  /// Drops a Continue Watching entry that no longer resolves to any catalog
  /// item (e.g. its stream_id went stale after a media-server library flush),
  /// so the dead card doesn't keep reappearing after a failed tap.
  void removeProgressEntry(Progress stale) {
    bool sameItem(Progress p) {
      if (p.contentType != stale.contentType) return false;
      if (stale.contentType == ContentType.aiostreams) {
        return p.aioItemId == stale.aioItemId;
      }
      return p.streamId == stale.streamId;
    }

    final next = [
      for (final p in _progressList)
        if (!sameItem(p)) p,
    ];
    if (next.length == _progressList.length) return;
    _progressList = next;
    notifyListeners();
    _runBackgroundPersistence(resumeService.remove(stale));
    _persistRecentlyWatched();
  }

  /// Stores the in-memory Continue Watching list as the cold-start snapshot,
  /// so a local change (an item played, a dead entry dropped) survives a
  /// relaunch that happens before the next server sync.
  void _persistRecentlyWatched() {
    final viewer = _activeViewer;
    if (viewer == null) return;
    _runBackgroundPersistence(
      resumeService.saveRecent(viewer.ulid, _progressList),
    );
  }

  /// The Continue Watching list last stored for [viewerId], falling back to
  /// every saved resume entry when nothing has been stored yet (first launch
  /// after upgrading).
  Future<List<Progress>> _storedRecentlyWatched(String viewerId) async =>
      await resumeService.recent(viewerId) ?? await resumeService.all(viewerId);

  Future<bool> _replaceWithXtreamContent({
    required bool clearCache,
    required int sourceGeneration,
    bool invalidateEpgFreshness = false,
    Future<void> Function()? persistSession,
    bool ownsSourceReplacementQueue = false,
    Future<void> Function()? rollbackSource,
  }) async {
    try {
      final liveCategoriesFuture = xtreamService.getLiveCategoriesUncached();
      final vodCategoriesFuture = xtreamService.getVodCategories();
      final seriesCategoriesFuture = xtreamService.getSeriesCategories();
      final channelsFuture = xtreamService.getLiveStreams();
      final vodItemsFuture = xtreamService.getVodStreams();
      final seriesFuture = xtreamService.getSeries();
      final recordingsFuture = hasDvrFeature
          ? xtreamService.getAllDvrRecordings()
          : Future<DvrRecordingsFetch>.value(
              const DvrRecordingsFetch(<DvrRecording>[]),
            );
      final seriesRulesFuture = hasDvrFeature
          ? xtreamService.listDvrSeriesRules().catchError(
              (Object _) => const <DvrSeriesRule>[],
            )
          : Future<List<DvrSeriesRule>>.value(const <DvrSeriesRule>[]);
      final mediaRequestsFuture = hasRequestsFeature
          ? xtreamService.getMediaRequests().catchError(
              (Object _) => const <MediaRequestSummary>[],
            )
          : Future<List<MediaRequestSummary>>.value(
              const <MediaRequestSummary>[],
            );
      final viewersFuture = xtreamService.getViewers();

      // Only the browsing catalog and viewers gate the first paint. DVR
      // recordings/rules and media requests are fired in parallel above but
      // joined off the critical path in [_applyDvrAndRequestExtras] so a cold
      // cache does not make Movies wait on endpoints the grids never render.
      final results = await Future.wait<Object>(<Future<Object>>[
        liveCategoriesFuture,
        vodCategoriesFuture,
        seriesCategoriesFuture,
        channelsFuture,
        vodItemsFuture,
        seriesFuture,
        viewersFuture,
      ]);
      if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;

      final liveCategories = results[0] as List<Category>;
      final vodCategories = results[1] as List<Category>;
      final seriesCategories = results[2] as List<Category>;
      final channels = results[3] as List<Channel>;
      final vodItems = results[4] as List<VodItem>;
      final seriesList = results[5] as List<Series>;
      final viewers = results[6] as List<Viewer>;

      final activeViewer = await viewerService.resolveActiveViewer(
        viewers,
        loginKey: _currentLoginKey(),
        persist: false,
      );
      if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;
      final fetched = activeViewer == null
          ? const <Progress>[]
          : await _loadRecentlyWatched(
              activeViewer.ulid,
              persist: false,
              isCurrent: () =>
                  !_sourceOperationGeneration.isStale(sourceGeneration),
            );
      if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;
      // Keep local progress if the server returned nothing (e.g. sync lag),
      // but only this viewer's: another playlist has its own viewer, so a
      // switch falls back to what this device stored for that one.
      var progress = fetched;
      if (fetched.isEmpty && activeViewer != null) {
        if (activeViewer.ulid == _activeViewer?.ulid) {
          if (_progressList.isNotEmpty) progress = _progressList;
        } else {
          progress = await _storedRecentlyWatched(activeViewer.ulid);
          if (_sourceOperationGeneration.isStale(sourceGeneration)) {
            return false;
          }
        }
      }

      // The playlist being loaded: the shown one on a refresh, the incoming
      // one on a switch, whose favorites are staged before it is shown.
      final targetScope = savedPlaylists.scopeFor(authNotifier.credentials);
      // On a switch, read the incoming playlist's proxy preferences while the
      // catalog is stored, to put them in place as it is shown. Not awaited:
      // if the read hasn't landed by then, they load just after instead.
      ProxyPlaybackValues? proxy;
      if (targetScope != _playlistScope()) {
        unawaited(
          proxyPlaybackSettings
              .readFor(targetScope)
              .then<void>((values) {
                proxy = values;
              })
              .catchError((Object _) {}),
        );
      }

      Future<bool> commit() async {
        if (_sourceOperationGeneration.isStale(sourceGeneration)) return false;
        try {
          // The incoming playlist's rows go under its own source, so the
          // shown one's stay on screen (and intact if this fails) until the
          // publish below.
          await cacheService.replace(<String, Object?>{
            'sourceType': 'xtream',
            'liveCategories': liveCategories,
            'vodCategories': vodCategories,
            'seriesCategories': seriesCategories,
            'liveStreams': channels,
            'vodStreams': vodItems,
            'seriesStreams': seriesList,
            'viewers': viewers,
            // replace() wipes every cache key not in this map. EpgService
            // writes each playlist's guide through itself.
            'epgGuide': CacheService.keepExisting,
          }, sourceKey: _catalogSource(targetScope));
          if (_sourceOperationGeneration.isStale(sourceGeneration)) {
            await rollbackSource?.call();
            return false;
          }
          await secureStorage.write(
            _sourceKey,
            jsonEncode(<String, Object?>{'type': 'xtream'}),
          );
          if (_sourceOperationGeneration.isStale(sourceGeneration)) {
            await rollbackSource?.call();
            return false;
          }
          await persistSession?.call();
          if (_sourceOperationGeneration.isStale(sourceGeneration)) {
            await rollbackSource?.call();
            return false;
          }
          if (activeViewer != null) {
            await viewerService.setActiveViewer(
              activeViewer,
              loginKey: _currentLoginKey(),
            );
            if (_sourceOperationGeneration.isStale(sourceGeneration)) {
              await rollbackSource?.call();
              return false;
            }
          }

          final viewerGeneration = _viewerOperationGeneration.advance();
          final replacingXtreamSource =
              invalidateEpgFreshness && _sourceType == AppSourceType.xtream;
          if (replacingXtreamSource) {
            bool ownsReplacement() =>
                !_sourceOperationGeneration.isStale(sourceGeneration) &&
                !_viewerOperationGeneration.isStale(viewerGeneration);
            final synchronized =
                activeViewer != null &&
                await _syncFavoritesForActiveViewer(
                  activeViewer,
                  sourceGeneration: sourceGeneration,
                  viewerGeneration: viewerGeneration,
                  scope: targetScope,
                  ownsWork: ownsReplacement,
                );
            if (!ownsReplacement()) {
              await rollbackSource?.call();
              return false;
            }
            // When the sync fails, what the incoming playlist has stored is
            // its own and the next sync reconciles it. Only storage it would
            // share with the outgoing playlist must not carry over.
            if (!synchronized &&
                targetScope == _playlistScope() &&
                !await _applyServerFavorites(
                  const <Map<String, Object?>>[],
                  isCurrent: ownsReplacement,
                  scope: targetScope,
                )) {
              await rollbackSource?.call();
              return false;
            }
          }

          if (invalidateEpgFreshness) {
            // The outgoing guide stays stored under its own playlist; only
            // memory (and any write not yet stored) goes.
            _epg.resetSession(clearGuide: _sourceType != AppSourceType.none);
          }
          _sourceType = AppSourceType.xtream;
          _publishLogin(authNotifier.credentials, proxy: proxy);
          _setCategories(
            live: liveCategories,
            vod: vodCategories,
            series: seriesCategories,
          );
          // DVR recordings/rules and media requests land via
          // [_applyDvrAndRequestExtras] after this commit. On a fresh
          // connection drop the previous account's values now; on a
          // same-account refresh keep them until the refetch resolves so the
          // Home/DVR screens do not flicker to empty.
          if (clearCache) {
            _dvr.reset(clearStorage: false);
            _requests.reset();
          }
          _viewers = viewers;
          _activeViewer = activeViewer;
          _progressList = progress;
          _error = null;
          if (clearCache) aiostreamsApiService.clearCache();
          notifyListeners();
          unawaited(refreshDvrStorage());
          _runBackgroundPersistence(_syncClientConfig());
          if (activeViewer != null) {
            if (!replacingXtreamSource) {
              _runBackgroundPersistence(
                _syncFavoritesForActiveViewer(
                  activeViewer,
                  sourceGeneration: sourceGeneration,
                  viewerGeneration: viewerGeneration,
                  scope: targetScope,
                ),
              );
            }
            _runBackgroundPersistence(
              _refreshRecentlyWatchedForActiveViewer(
                activeViewer,
                sourceGeneration: sourceGeneration,
                viewerGeneration: viewerGeneration,
              ),
            );
          }

          // Prime EPG for the first screen's worth of channels, then sweep the
          // rest in the background so scrolling a large playlist lands on
          // already-loaded EPG. [ensureEpgForChannels] still fills any gaps the
          // sweep has not reached yet as rows scroll into view.
          unawaited(_epg.primeAndSweep(lineup: channels));
          return true;
        } on Object {
          await rollbackSource?.call();
          rethrow;
        }
      }

      final bool loaded;
      if (ownsSourceReplacementQueue) {
        loaded = await commit();
      } else {
        _sourceReplacementOwners += 1;
        try {
          loaded = await _sourceReplacementQueue.run(commit);
        } finally {
          _sourceReplacementOwners -= 1;
        }
      }
      if (loaded && !_sourceOperationGeneration.isStale(sourceGeneration)) {
        _runBackgroundPersistence(
          _applyDvrAndRequestExtras(
            recordingsFuture,
            seriesRulesFuture,
            mediaRequestsFuture,
            sourceGeneration: sourceGeneration,
          ),
        );
      }
      return loaded;
    } on Object catch (error) {
      if (!_sourceOperationGeneration.isStale(sourceGeneration)) {
        _error = _redact(
          userFacingXtreamError(error),
          xtreamService.credentials,
        );
      }
      return false;
    }
  }

  /// Joins the DVR recordings/rules and media-request fetches started by
  /// [_replaceWithXtreamContent] after its content commit, so the browsing
  /// grids are never gated on endpoints they do not render. Each future
  /// already resolves to an empty list on failure (catchError at the call
  /// site), so [Future.wait] here never throws.
  Future<void> _applyDvrAndRequestExtras(
    Future<DvrRecordingsFetch> recordingsFuture,
    Future<List<DvrSeriesRule>> seriesRulesFuture,
    Future<List<MediaRequestSummary>> mediaRequestsFuture, {
    required int sourceGeneration,
  }) async {
    final results = await Future.wait<Object>(<Future<Object>>[
      recordingsFuture,
      seriesRulesFuture,
      mediaRequestsFuture,
    ]);
    if (_disposed || _sourceOperationGeneration.isStale(sourceGeneration)) {
      return;
    }
    _dvr.applyFetched(
      results[0] as DvrRecordingsFetch,
      results[1] as List<DvrSeriesRule>,
    );
    _requests.applyFetched(results[2] as List<MediaRequestSummary>);
    notifyListeners();
  }

  /// What the playlist stored under [sourceKey] needs to be painted before
  /// its server answers, or null when nothing is stored.
  Future<_StoredSession?> _readStoredSession(String sourceKey) async {
    // A new list even when none is stored: screens tell a reload by the
    // list's identity, which a shared const list would hide.
    Future<List<Category>> categories(String key) async =>
        (await cacheService.get<List<Category>>(
          key,
          sourceKey: sourceKey,
        ))?.data ??
        <Category>[];
    final liveCategories = await categories('liveCategories');
    final vodCategories = await categories('vodCategories');
    final seriesCategories = await categories('seriesCategories');
    // Counts only: the screens page their rows from SQLite, so decoding
    // whole catalogs here just to test for content cost seconds of a cold
    // start on a large library.
    final itemCounts = await Future.wait([
      for (final key in const ['liveStreams', 'vodStreams', 'seriesStreams'])
        cacheService.itemCount(key, sourceKey: sourceKey),
    ]);
    final hasContent =
        liveCategories.isNotEmpty ||
        vodCategories.isNotEmpty ||
        seriesCategories.isNotEmpty ||
        itemCounts.any((count) => (count ?? 0) > 0);
    if (!hasContent) return null;
    final viewers =
        (await cacheService.get<List<Viewer>>(
          'viewers',
          sourceKey: sourceKey,
        ))?.data ??
        const <Viewer>[];
    return (
      liveCategories: liveCategories,
      vodCategories: vodCategories,
      seriesCategories: seriesCategories,
      viewers: viewers,
    );
  }

  Future<bool> _hydrateCachedXtreamContent({
    required int sourceGeneration,
  }) async {
    final source = await cacheService.get<String>('sourceType');
    if (source?.data != 'xtream') return false;
    final stored = await _readStoredSession(_catalogRepository.shownSource);
    if (stored == null) return false;

    final viewerGeneration = _viewerOperationGeneration.advance();
    final activeViewer = await viewerService.resolveActiveViewer(
      stored.viewers,
      loginKey: _currentLoginKey(),
    );
    if (_sourceOperationGeneration.isStale(sourceGeneration) ||
        _viewerOperationGeneration.isStale(viewerGeneration)) {
      return false;
    }
    final progress = activeViewer == null
        ? const <Progress>[]
        : await _storedRecentlyWatched(activeViewer.ulid);
    if (_sourceOperationGeneration.isStale(sourceGeneration) ||
        _viewerOperationGeneration.isStale(viewerGeneration)) {
      return false;
    }
    await _epg.restoreCachedGuide();
    if (_sourceOperationGeneration.isStale(sourceGeneration) ||
        _viewerOperationGeneration.isStale(viewerGeneration)) {
      return false;
    }
    _sourceType = AppSourceType.xtream;
    _setCategories(
      live: stored.liveCategories,
      vod: stored.vodCategories,
      series: stored.seriesCategories,
    );
    _dvr.reset();
    _requests.reset();
    _viewers = stored.viewers;
    _activeViewer = activeViewer;
    _progressList = progress;
    _error = null;
    final currentViewer = _activeViewer;
    if (currentViewer != null) {
      _runBackgroundPersistence(
        _syncFavoritesForActiveViewer(
          currentViewer,
          sourceGeneration: _sourceOperationGeneration.current,
          viewerGeneration: _viewerOperationGeneration.current,
          scope: _playlistScope(),
        ),
      );
    }
    unawaited(refreshDvrStorage());
    return true;
  }

  bool _recentlyWatchedRefreshRunning = false;
  bool _recentlyWatchedRefreshAgain = false;

  /// Re-reads Continue Watching from the server after something changed
  /// what it should hold: playback closed, or an item was marked watched or
  /// unwatched. The server works out "up next" (the episode after a finished
  /// one), so without this the finished episode lingered until a relaunch.
  /// Waits for pending playback reports first; a call made while one is
  /// running queues a single follow-up instead of piling up requests (a
  /// season mark fires one per episode).
  Future<void> refreshRecentlyWatched() async {
    if (_recentlyWatchedRefreshRunning) {
      _recentlyWatchedRefreshAgain = true;
      return;
    }
    _recentlyWatchedRefreshRunning = true;
    try {
      do {
        _recentlyWatchedRefreshAgain = false;
        final viewer = _activeViewer;
        if (viewer == null || _sourceType != AppSourceType.xtream) return;
        final sourceGeneration = _sourceOperationGeneration.current;
        final viewerGeneration = _viewerOperationGeneration.current;
        await xtreamService.playbackProgressSettled().timeout(
          const Duration(seconds: 10),
          onTimeout: () {},
        );
        await _refreshRecentlyWatchedForActiveViewer(
          viewer,
          sourceGeneration: sourceGeneration,
          viewerGeneration: viewerGeneration,
        );
      } while (_recentlyWatchedRefreshAgain);
    } finally {
      _recentlyWatchedRefreshRunning = false;
    }
  }

  Future<void> _refreshRecentlyWatchedForActiveViewer(
    Viewer viewer, {
    required int sourceGeneration,
    required int viewerGeneration,
  }) async {
    bool isCurrent() => _ownsXtreamViewer(
      viewer,
      sourceGeneration: sourceGeneration,
      viewerGeneration: viewerGeneration,
    );
    if (!isCurrent()) return;
    try {
      final progress = await _loadRecentlyWatchedDeduped(
        viewer.ulid,
        sourceGeneration: sourceGeneration,
        viewerGeneration: viewerGeneration,
        isCurrent: isCurrent,
      );
      if (!isCurrent()) return;
      if (progress.isEmpty && _progressList.isNotEmpty) return;
      _progressList = progress;
      notifyListeners();
    } on Object catch (_) {}
  }

  Future<List<Progress>> _loadRecentlyWatchedDeduped(
    String viewerId, {
    required int sourceGeneration,
    required int viewerGeneration,
    required bool Function() isCurrent,
  }) {
    final inFlight = _recentlyWatchedRefresh;
    if (inFlight != null &&
        _recentlyWatchedRefreshViewerId == viewerId &&
        _recentlyWatchedRefreshSourceGeneration == sourceGeneration &&
        _recentlyWatchedRefreshViewerGeneration == viewerGeneration) {
      return inFlight;
    }
    late final Future<List<Progress>> future;
    _recentlyWatchedRefreshViewerId = viewerId;
    _recentlyWatchedRefreshSourceGeneration = sourceGeneration;
    _recentlyWatchedRefreshViewerGeneration = viewerGeneration;
    future = _loadRecentlyWatched(viewerId, isCurrent: isCurrent).whenComplete(
      () {
        if (identical(_recentlyWatchedRefresh, future)) {
          _recentlyWatchedRefresh = null;
          _recentlyWatchedRefreshViewerId = null;
          _recentlyWatchedRefreshSourceGeneration = null;
          _recentlyWatchedRefreshViewerGeneration = null;
        }
      },
    );
    _recentlyWatchedRefresh = future;
    return future;
  }

  Future<List<Progress>> _loadRecentlyWatched(
    String viewerId, {
    bool persist = true,
    bool Function()? isCurrent,
  }) async {
    bool ownsWork() => isCurrent?.call() ?? true;
    if (!ownsWork()) return const <Progress>[];
    final remote = await xtreamService.getRecentlyWatched(viewerId);
    if (!ownsWork()) return const <Progress>[];
    final local = await resumeService.all(viewerId);
    if (!ownsWork()) return const <Progress>[];

    // First time this viewer has anything server-side (e.g. a fresh per-auth
    // viewer created after upgrading from before per-auth viewer isolation
    // was enforced, so old progress is sitting under the admin viewer
    // instead): treat the device's local cache as the source of truth and
    // seed the server from it via the existing single-item write path. Safe
    // because it only ever fires while the server has nothing at all for
    // this viewer, and is naturally self-limiting — once seeded, remote is
    // no longer empty, so this never runs again for this viewer.
    if (persist && remote.isEmpty && local.isNotEmpty) {
      for (final p in local) {
        if (!ownsWork()) return const <Progress>[];
        try {
          await xtreamService.updateProgress(p);
          if (!ownsWork()) return const <Progress>[];
        } on Object catch (error) {
          debugPrint('Progress: seed push failed for viewer $viewerId: $error');
        }
        if (!ownsWork()) return const <Progress>[];
      }
      return ownsWork() ? local : const <Progress>[];
    }

    // Regular items: keyed by (contentType, streamId).
    // AIO items: keyed separately by aioItemId — all AIO items share streamId=0
    // so a single map would collapse them.
    final localMap = {
      for (final p in local)
        if (p.contentType != ContentType.aiostreams)
          (p.contentType, p.streamId): p,
    };
    final localAioMap = {
      for (final p in local)
        if (p.contentType == ContentType.aiostreams && p.aioItemId != null)
          p.aioItemId!: p,
    };

    // For each remote entry, prefer the local copy when it has richer metadata
    // (thumbnail, title, etc. captured at playback time). Always adopt the
    // server's position and completion flag as authoritative. For AIO items the
    // server already stores all metadata, so server values win for those fields.
    final result = <Progress>[
      for (final r in remote)
        () {
          // Synthetic "up next" rows carry no progress of their own. A stale
          // local resume entry for the same episode must never shadow them,
          // so pass them straight through unmerged (and see the persist loop
          // below - they are never written to the resume store).
          if (r.upNext) return r;
          final l = r.contentType == ContentType.aiostreams
              ? localAioMap[r.aioItemId]
              : localMap[(r.contentType, r.streamId)];
          if (l != null && l.title != null && l.title!.isNotEmpty) {
            return Progress(
              viewerId: l.viewerId,
              contentType: l.contentType,
              streamId: l.streamId,
              positionSeconds: r.positionSeconds,
              durationSeconds: r.durationSeconds ?? l.durationSeconds,
              completed: r.completed,
              seriesId: l.seriesId ?? r.seriesId,
              seasonNumber: l.seasonNumber ?? r.seasonNumber,
              episodeNumber: l.episodeNumber ?? r.episodeNumber,
              title: l.title,
              // Prefer server value for episodeTitle — it may have been backfilled
              // after the local entry was cached.
              episodeTitle: r.episodeTitle ?? l.episodeTitle,
              seriesName: l.seriesName ?? r.seriesName,
              // Prefer server value for thumbnail/backdrop — like
              // episodeTitle below, the image URL may have been backfilled
              // or regenerated after the local entry was cached, and unlike
              // title/seriesName a stale image URL can silently 404 forever
              // since nothing else ever re-syncs it.
              thumbnailUrl: r.thumbnailUrl ?? l.thumbnailUrl,
              backdropUrl: r.backdropUrl ?? l.backdropUrl,
              rating: r.rating ?? l.rating,
              runtime: r.runtime ?? l.runtime,
              plot: r.plot ?? l.plot,
              genre: r.genre ?? l.genre,
              year: r.year ?? l.year,
              aioItemId: l.aioItemId ?? r.aioItemId,
              aioIntegrationId: l.aioIntegrationId ?? r.aioIntegrationId,
              // Defensive: r.upNext is already false here (handled above), but
              // keep the flag flowing so a future refactor can't silently drop
              // it in the merge.
              upNext: r.upNext,
            );
          }
          return r;
        }(),
    ];

    // Remote is authoritative for all content types. Items absent from the
    // server response were either cleared or are beyond the top-20 window -
    // either way, don't show them. Persist the list as the next cold start's
    // snapshot and prune local entries it no longer contains (e.g. copies
    // left under an old stream_id after a media-server library flush), so a
    // relaunch never paints those stale cards again. saveRecent never stores
    // synthetic "up next" rows as resume entries - a later load would read
    // them back as plain 0-position episodes and drop the flag.
    if (persist &&
        !await resumeService.saveRecent(
          viewerId,
          result,
          prune: true,
          shouldCommit: ownsWork,
        )) {
      return const <Progress>[];
    }

    return ownsWork() ? result : const <Progress>[];
  }

  bool _ownsXtreamViewer(
    Viewer viewer, {
    required int sourceGeneration,
    required int viewerGeneration,
  }) =>
      !_sourceOperationGeneration.isStale(sourceGeneration) &&
      !_viewerOperationGeneration.isStale(viewerGeneration) &&
      _sourceType == AppSourceType.xtream &&
      _activeViewer?.ulid == viewer.ulid;

  /// Queues [channels] for a lazy, debounced EPG fetch - only channels
  /// without fresh cached data are requested. Call this from a screen's
  /// `itemBuilder` (list/grid) so only currently visible channels get fetched
  /// as the user scrolls. See [EpgCoordinator.ensureEpgForChannels].
  void ensureEpgForChannels(
    List<Channel> channels, {
    DateTime? startDate,
    DateTime? endDate,
  }) => _epg.ensureEpgForChannels(
    channels,
    startDate: startDate,
    endDate: endDate,
  );

  /// Fetches the full catchup retention window of EPG programs for
  /// [channel]. See [EpgCoordinator.ensureCatchupEpgForChannel].
  Future<void> ensureCatchupEpgForChannel(Channel channel) =>
      _epg.ensureCatchupEpgForChannel(channel);

  /// Re-primes the guide on resume when it has outlived
  /// [EpgService.cacheTtl]. See [EpgCoordinator.refreshEpgGuideIfStale].
  void refreshEpgGuideIfStale({bool retryOnFailure = true}) =>
      _epg.refreshEpgGuideIfStale(retryOnFailure: retryOnFailure);

  Future<AppSourceType> _readSavedSourceType() async {
    final raw = await secureStorage.read(_sourceKey);
    if (raw == null) return AppSourceType.none;
    try {
      jsonDecode(raw);
      return AppSourceType.xtream;
    } on Object catch (_) {
      return AppSourceType.none;
    }
  }

  String _redact(String message, UserCredentials? credentials) {
    if (credentials == null) return message;
    var redacted = message;
    if (credentials.password.isNotEmpty) {
      redacted = redacted.replaceAll(credentials.password, '[redacted]');
    }
    if (credentials.username.length > 2) {
      redacted = redacted.replaceAll(credentials.username, '[redacted]');
    }
    return redacted;
  }

  String? _currentLoginKey() {
    final credentials = authNotifier.credentials;
    if (credentials == null) return null;
    return _loginKeyFor(credentials, savedPlaylists.scopeFor(credentials));
  }

  // Scopes ViewerService's saved active-viewer ulid to one playlist so
  // switching can never reuse a viewer ulid saved under another. Owner
  // default logins share a username across playlists, so server+login alone
  // is not enough; the first playlist on a device keeps that original key.
  static String _loginKeyFor(UserCredentials credentials, String? scope) =>
      scope == null
      ? '${credentials.server}|${credentials.username}'
      : 'playlist_$scope';

  @override
  void dispose() {
    _disposed = true;
    authNotifier.removeListener(_registerLogSecrets);
    parentalControls.removeListener(_onParentalControlsChanged);
    _epg.dispose();
    _dvr.dispose();
    _notifications.dispose();
    unawaited(_catalogRepository.close());
    super.dispose();
  }
}
