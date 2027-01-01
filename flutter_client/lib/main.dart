import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:dpad/dpad.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:m3u_tv/app/app_locales.dart';
import 'package:m3u_tv/app/app_shell.dart'
    show DeviceType, isTouchDeviceType, shouldUseSidebar;
import 'package:m3u_tv/app/device_type_resolver.dart';
import 'package:m3u_tv/app/floating_player_host.dart';
import 'package:m3u_tv/app/launch_splash.dart';
import 'package:m3u_tv/app/system_ui_policy.dart';
import 'package:m3u_tv/app/text_input_reporting_binding.dart';
import 'package:m3u_tv/features/android_auto/android_auto_bridge.dart';
import 'package:m3u_tv/features/android_home_screen/android_home_screen_bridge.dart';
import 'package:m3u_tv/features/carplay/car_catalog.dart';
import 'package:m3u_tv/features/carplay/carplay_controller.dart';
import 'package:m3u_tv/navigation/go_router_config.dart';
import 'package:m3u_tv/navigation/route_names.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/app_log_buffer.dart';
import 'package:m3u_tv/services/app_state_controller.dart';
import 'package:m3u_tv/services/cache_service.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/desktop_fullscreen_service.dart';
import 'package:m3u_tv/services/desktop_window.dart';
import 'package:m3u_tv/services/device_performance.dart';
import 'package:m3u_tv/services/persistent_store.dart';
import 'package:m3u_tv/services/production_storage.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/services/window_state_service.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:m3u_tv/shared/desktop_back_key.dart';
import 'package:m3u_tv/shared/gradient_border_effect.dart';
import 'package:m3u_tv/shared/host_platform.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/media_image_cache_manager.dart';
import 'package:m3u_tv/shared/notification_toast.dart';
import 'package:m3u_tv/shared/touch_input_scope.dart';
import 'package:m3u_tv/shared/tv_remote_input_governor_scope.dart';
import 'package:m3u_tv/shared/tvos_scroll_semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:window_manager/window_manager.dart';

/// Passed by `HomeScreenRefreshWorker.kt` when it starts the app only to
/// refresh the Android TV home screen rows.
const _homeScreenRefreshArg = '--home-screen-refresh';

Future<void> main([List<String> args = const []]) async {
  // Reports text field focus to Android so the TV keyboard keeps its input
  // session (#309) - see TextInputReportingBinding.
  TextInputReportingBinding.ensureInitialized();
  // First, so everything after (including startup failures) lands in the
  // Logs & Diagnostics screen.
  AppLogBuffer.instance.install();
  if (HostPlatform.isAndroid) {
    // Native decisions worth seeing in an uploaded log (Auto Frame Rate's
    // mode choice, see NativeLogChannel.kt) - debugPrint tees them into the
    // buffer, where android.util.Log output never reaches.
    const EventChannel('m3u_tv/native_log').receiveBroadcastStream().listen(
      (line) => debugPrint('$line'),
      onError: (Object _) {},
    );
  }
  if (HostPlatform.isTvOS) {
    final dispatcher = WidgetsBinding.instance.platformDispatcher;
    dispatcher.onSemanticsActionEvent = ignoreNativeScrollToOffset(
      dispatcher.onSemanticsActionEvent,
    );
  }
  // Synchronous (parses the whole tz database), so it runs while the static
  // native splash is still up rather than stalling the animated one.
  tz_data.initializeTimeZones();
  // Mobile and TV launch behind a static native splash; replace it with the
  // animated LaunchSplash right away so the startup work below and the first
  // boot() play out behind it instead of a frozen logo. Desktop has no native
  // splash and only opens its window once startup is done, so it keeps
  // starting straight into the app.
  final launchSplash = _isDesktop ? null : await showLaunchSplash();
  await DevicePerformance.ensureDetected();
  debugPrint(DevicePerformance.describe());
  final systemUiPolicy = SystemUiPolicy();
  await systemUiPolicy.applyBrowsing();
  final appState = await _buildAppState();
  if (args.contains(_homeScreenRefreshArg)) {
    appState.deferServerRefresh = true;
  }
  if (HostPlatform.isIOS) {
    // Before the UI: the car can open the app without a phone window.
    final carPlay = CarPlayController(appState);
    CarPlayController.instance = carPlay;
    unawaited(carPlay.start());
  } else if (HostPlatform.isAndroid) {
    // Before the UI, likewise: Android Auto can start the app with no
    // activity (CarMediaService.kt).
    final androidAuto = AndroidAutoBridge(CarCatalog(appState));
    AndroidAutoBridge.instance = androidAuto;
    androidAuto.start();
    // Likewise: the home screen refresh starts the app with no activity
    // (HomeScreenRefreshWorker.kt) and asks this for the rows.
    final homeScreen = AndroidHomeScreenBridge(CarCatalog(appState));
    AndroidHomeScreenBridge.instance = homeScreen;
    homeScreen.start();
  }
  _configureImageCache(await appState.viewSettingsService.optimizeFor());
  DesktopFullscreenService? desktopFullscreen;
  if (_isDesktop) {
    desktopFullscreen = await _configureDesktopWindow(appState);
  }
  final nativeTelevisionHint = await resolveNativeTelevisionHint();
  if (_isMobilePushCapable(nativeTelevisionHint)) {
    unawaited(_initPushNotifications(appState));
  }
  // Pre-load persisted view settings into the in-memory cache so the
  // synchronous getters (fontSizeSync, optimizeForSync, rememberMediaSortSync,
  // vodSortOptionSync, seriesSortOptionSync, the *FavoritesFirstSync trio,
  // navigationSoundEnabledSync,
  // volumeSync) return the correct values on the very first build - without
  // this, fontSizeSync defaults to AppFontSize.normal and the user's saved
  // choice is ignored until the settings screen opens and triggers an async
  // refresh. VodScreen/SeriesScreen rely on the sort ones specifically to
  // seed their initial sort in a single pass instead of reconfiguring their
  // windowed grid twice. navigationSoundEnabledSync defaults to true, so
  // without this a disabled click sound would still play on every D-pad
  // focus change until Settings was opened once; volumeSync defaults to
  // full volume, so a custom desktop volume would similarly be ignored by
  // the very first stream opened in a session. The player reads
  // hdrEnabledSync, matchRefreshRateSync, deinterlaceSync, prebufferLiveSync,
  // vodPlayerSync, showPlaybackDiagnosticsSync, hideOverlayOnStartSync,
  // backMinimizesPlayerSync and liveUpDownKeysSync, so without these an
  // Android/Windows user's Auto Frame Rate stayed off (and a tvOS user's
  // opt-out, or anyone's HDR opt-out, was undone) after every cold start
  // until Settings was opened (issue #314).
  // Settings the editor manages (Settings Profile) as last fetched, so the
  // reads below and the start page already reflect them.
  await appState.viewSettingsService.loadManagedSettings();
  await appState.viewSettingsService.fontSize();
  await appState.viewSettingsService.colorPalette();
  await Future.wait([
    appState.viewSettingsService.rememberMediaSort(),
    appState.viewSettingsService.vodSortOption(),
    appState.viewSettingsService.seriesSortOption(),
    appState.viewSettingsService.liveTvSortOption(),
    appState.viewSettingsService.vodFavoritesFirst(),
    appState.viewSettingsService.seriesFavoritesFirst(),
    appState.viewSettingsService.liveTvFavoritesFirst(),
    appState.viewSettingsService.hdrEnabled(),
    appState.viewSettingsService.matchRefreshRate(),
    appState.viewSettingsService.deinterlace(),
    appState.viewSettingsService.hideOverlayOnStart(),
    appState.viewSettingsService.backMinimizesPlayer(),
    appState.viewSettingsService.liveUpDownKeys(),
    appState.viewSettingsService.subtitleStyle(),
    appState.viewSettingsService.prebufferLive(),
    appState.viewSettingsService.backgroundAudio(),
    appState.viewSettingsService.vodPlayer(),
    appState.viewSettingsService.showPlaybackDiagnostics(),
    appState.viewSettingsService.navigationSoundEnabled(),
    // Read by AppShell when the first guide sync tick arrives.
    appState.viewSettingsService.guideSyncIndicator(),
    appState.viewSettingsService.volume(),
    // Home picks its layout synchronously on first build; reading the style
    // later swapped Simplified for Rich a frame in (a flash, and a full row
    // remount that lost the initial focus).
    appState.viewSettingsService.homeScreenStyle(),
    appState.viewSettingsService.mobileHomeSpotlight(),
    appState.viewSettingsService.mediaBrowseLayout(),
    appState.viewSettingsService.posterSize(),
    // Same for the nav and Home row order, read synchronously from here on.
    appState.viewSettingsService.navLayout(),
    appState.viewSettingsService.loadHiddenHomeRows(),
  ]);
  // Resolve the user's preferred start page before the router is built so a
  // cold launch opens there instead of always on Home.
  final startPage = await appState.viewSettingsService.defaultStartPage();
  Widget app = ProviderScope(
    overrides: [overrideAppState(appState)],
    child: MyApp(
      nativeTelevisionHint: nativeTelevisionHint,
      appState: appState,
      systemUiPolicy: systemUiPolicy,
      initialLocation: startPage.route,
    ),
  );
  if (desktopFullscreen != null) {
    app = DesktopFullscreenScope(service: desktopFullscreen, child: app);
  }
  if (launchSplash != null) {
    launchSplash.attach(
      app,
      bootState: appState,
      isBooting: () => appState.isBootstrapping,
    );
  } else {
    runApp(app);
  }
}

/// Raises Flutter's decoded-image memory cache above the 100 MB / 1000 entry
/// default. Posters and channel logos are disk-cached via
/// [MediaImageCacheManager], but the decoded bitmaps live in this in-memory
/// [ImageCache]; on a 4K TV a single poster grid can't fit one screenful in
/// 100 MB, so browsing (and every trip in and out of a detail screen) evicts
/// entries and forces a visible re-decode from disk. A larger ceiling keeps
/// recently browsed art resident so revisiting a screen is instant.
///
/// Sized per platform: Android TV boxes and sticks can sit on ~1 GB of RAM
/// with an aggressive low-memory killer, so they get the smallest ceiling;
/// tvOS has more headroom but still hard-caps per-app memory; desktop is
/// effectively unconstrained.
///
/// Speed mode caps the result at 50MB/200 images to prevent memory
/// accumulation during long browsing sessions on low-RAM devices; it never
/// raises a platform budget that is already lower.
void _configureImageCache(OptimizeFor? optimizeFor) {
  int maximumSizeBytes;
  int maximumSize;
  if (_isDesktop) {
    maximumSizeBytes = 384 * 1024 * 1024;
    maximumSize = 1500;
  } else if (HostPlatform.isIOS) {
    // tvOS
    maximumSizeBytes = 256 * 1024 * 1024;
    maximumSize = 1200;
  } else {
    // Android TV - tightest RAM budget. Decoded images live in GPU memory,
    // which the box shares with the launcher and video decode. Plezy caps TV
    // at 64MB; this sits between that and the previous 224MB, with the
    // fling-aware decode throttle in ScrollbarGridView doing the actual
    // burst control.
    maximumSizeBytes = 144 * 1024 * 1024;
    maximumSize = 800;
  }
  // Low-end Android hardware (32-bit, low-RAM flag, <= ~2.2 GiB): halve the
  // ceiling so a poster-grid decode burst can't push RSS into LMK range
  // before the watchdog samples. The watchdog is the backstop, this is the
  // budget.
  if (DevicePerformance.isReduced) {
    maximumSizeBytes = (maximumSizeBytes * 0.5).round();
    maximumSize = (maximumSize * 0.6).round();
  }
  if (optimizeFor == OptimizeFor.speed) {
    maximumSizeBytes = math.min(maximumSizeBytes, 50 * 1024 * 1024);
    maximumSize = math.min(maximumSize, 200);
  }
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = maximumSizeBytes
    ..maximumSize = maximumSize;
}

bool get _isDesktop => HostPlatform.isDesktop;

/// Initializes the desktop window: restores the size/position the user left it
/// at last run, then keeps it in sync via a [WindowStateService] listener.
///
/// On macOS this also hides the native titlebar and lets app content extend
/// under the traffic lights (the "hidden inline titlebar" look). AppShell
/// paints the active palette's background color into a DragToMoveArea + top
/// inset for macOS desktop so the window stays draggable, the titlebar reads
/// as a solid bar, and the sidebar logo doesn't sit under the traffic lights.
///
/// Returns the installed [DesktopFullscreenService] (F11 / Alt+Enter /
/// Escape, and state for the titlebar insets and the player toggle).
Future<DesktopFullscreenService> _configureDesktopWindow(
  AppStateController appState,
) async {
  final window = currentDesktopWindow();
  if (window != null) {
    if (HostPlatform.isMacOS) {
      window
        ..titleBarStyle = TitleBarStyle.hidden
        ..isWindowControlButtonsVisible = true
        ..title = '';
    }
    final windowState = WindowStateService(appState.viewSettingsService);
    await windowState.restore(window);
    window
      ..show()
      ..focus();
    windowState.attach(window);
  }
  final fullscreen = DesktopFullscreenService();
  await fullscreen.install();
  return fullscreen;
}

/// Push is mobile-only: TV builds (Android TV, tvOS) rely on the existing
/// Reverb pipeline instead. tvOS reports `Platform.operatingSystem == 'tvos'`
/// (not 'ios'), so `Platform.isIOS` alone already excludes it.
bool _isMobilePushCapable(bool nativeTelevisionHint) =>
    (HostPlatform.isAndroid && !nativeTelevisionHint) || HostPlatform.isIOS;

Future<void> _initPushNotifications(AppStateController appState) async {
  try {
    await appState.initPushNotifications();
  } on Object catch (_) {
    // Best-effort: e.g. Firebase config not yet installed on this build.
    debugPrint('Push notification init failed');
  }
}

Future<AppStateController> _buildAppState() async {
  final operatingSystem = HostPlatform.operatingSystem;
  final (store, cacheStore, dataDir) = await _createAppStateStores(
    operatingSystem,
  );
  final storage = createProductionStorage(
    operatingSystem: operatingSystem,
    persistentStore: store,
  );
  if (shouldMigrateLegacyCredentials(operatingSystem)) {
    await migrateLegacyCredentials(
      appStateStore: storage.appStateStore,
      credentialStorage: storage.credentialStorage,
    );
  }
  final catalogRepository = dataDir == null
      ? await _openBrowserCatalogRepository()
      : await _openCatalogRepository(dataDir);
  // The catalog is a disposable cache - it's re-fetched from the source on
  // every load - so there is nothing to migrate. Drop only the pre-SQLite
  // catalog blobs (`m3ue_cache_liveStreams`, ...) from the JSON stores;
  // SQLite fills itself on the next source load. The other `m3ue_cache_*`
  // keys (`sourceType`, `viewers`) still live in the JSON store and must be
  // left alone or the cached-content fast path in boot() never fires. Best
  // effort: a failure here only leaves dead bytes behind.
  final legacyCatalogKeys = <String>{
    for (final key in CacheService.catalogKeys) 'm3ue_cache_$key',
  };
  for (final legacyStore in {storage.appStateStore, cacheStore}) {
    try {
      await legacyStore.removeWhere(legacyCatalogKeys.contains);
    } on Object catch (error) {
      debugPrint('[Catalog] legacy cache purge deferred: $error');
    }
  }
  return AppStateController(
    persistentStore: storage.appStateStore,
    cacheStore: cacheStore,
    catalogRepository: catalogRepository,
    secureStorage: storage.credentialStorage,
  );
}

/// Opens the SQLite catalog database in [dataDir] and probes it with a trivial
/// query. There is no JSON fallback - the catalog is always a `CatalogRepository`.
///
/// The catalog is a disposable cache (it refills from the source on every
/// load), so a file that won't open or answer - corruption, a schema mismatch -
/// is recoverable: delete the file and reopen once. If even a fresh file can't
/// be opened (the platform has no usable sqlite3), fall back to an in-memory
/// database: still the same code path, just not persisted, so the app runs and
/// rebuilds the catalog each launch instead of failing to start.
Future<CatalogRepository> _openCatalogRepository(Directory dataDir) async {
  await dataDir.create(recursive: true);
  try {
    return await _openAndProbeCatalog(dataDir);
  } on Object catch (error, stackTrace) {
    debugPrint('[Catalog] discarding unusable catalog database: $error');
    if (kDebugMode) debugPrintStack(stackTrace: stackTrace);
    for (final name in CatalogDatabase.databaseFileNames) {
      final file = File('${dataDir.path}/$name');
      try {
        if (file.existsSync()) await file.delete();
      } on Object {
        // Best effort - a leftover sidecar is harmless once the main file is gone.
      }
    }
    try {
      return await _openAndProbeCatalog(dataDir);
    } on Object catch (error, stackTrace) {
      debugPrint(
        '[Catalog] on-disk catalog unavailable, using in-memory: $error',
      );
      if (kDebugMode) debugPrintStack(stackTrace: stackTrace);
      return CatalogRepository(CatalogDatabase.memory());
    }
  }
}

/// Web builds: the same catalog in browser storage, and in memory if the
/// browser can't host it (e.g. storage disabled). No timeout on the probe:
/// drift's own open already falls back between storage backends, and probing
/// its shared worker can take several seconds on a cold start.
Future<CatalogRepository> _openBrowserCatalogRepository() async {
  final repository = CatalogRepository(CatalogDatabase.browser());
  try {
    await repository.isEmpty();
    return repository;
  } on Object catch (error) {
    debugPrint(
      '[Catalog] browser storage unavailable, using in-memory: $error',
    );
    await repository.close().catchError((_) {});
    return CatalogRepository(CatalogDatabase.memory());
  }
}

Future<CatalogRepository> _openAndProbeCatalog(Directory dataDir) async {
  final repository = CatalogRepository(CatalogDatabase.open(dataDir));
  try {
    await repository.isEmpty().timeout(const Duration(seconds: 5));
    return repository;
  } on Object {
    await repository.close().catchError((_) {});
    rethrow;
  }
}

/// Returns the app-state store, the content-cache store, and the directory
/// both live in (none on the web). The cache (whole channel/VOD/series catalog) is a sibling
/// `cache.json` so a small single-key write to `app_state.json` - e.g. the
/// resume tracker every ~10s during playback - never has to re-serialize the
/// catalog.
Future<(PersistentJsonStore, PersistentJsonStore, Directory?)>
_createAppStateStores(String operatingSystem) async {
  if (HostPlatform.isWeb) {
    // Both stores live in browser storage and the catalog in drift's web
    // database, so there is no directory.
    return (
      PersistentJsonStore(),
      PersistentJsonStore(fileName: 'cache.json'),
      null,
    );
  }
  if (operatingSystem == 'tvos') {
    // Documents exists but is read-only on a physical Apple TV; only
    // Library/Caches and tmp are writable there. See path_provider_tvos's
    // PathProviderPlugin.swift for the on-device sandbox measurements.
    final dir = await getApplicationCacheDirectory();
    // MediaImageCacheManager's flutter_cache_manager Config has no explicit
    // `repo`, so on tvOS (not Android/iOS/macOS by flutter_cache_manager's
    // own platform check) it defaults to JsonCacheInfoRepository, which
    // lazily resolves its storage directory via getApplicationSupportDirectory
    // - a directory that cannot be created on a physical Apple TV. That threw
    // on every image cache write, so posters/logos silently failed to load on
    // device while working fine in the simulator. Resolving Caches here,
    // before any image widget builds, lets the manager use a writable
    // directory instead.
    MediaImageCacheManager.tvosCacheDirectory = dir;
    return (
      PersistentJsonStore(file: File('${dir.path}/app_state.json')),
      PersistentJsonStore(file: File('${dir.path}/cache.json')),
      dir,
    );
  }
  if (operatingSystem == 'android' || operatingSystem == 'ios') {
    final dir = await getApplicationDocumentsDirectory();
    return (
      PersistentJsonStore(file: File('${dir.path}/app_state.json')),
      PersistentJsonStore(file: File('${dir.path}/cache.json')),
      dir,
    );
  }
  return (
    PersistentJsonStore(),
    PersistentJsonStore(fileName: 'cache.json'),
    Directory(PersistentJsonStore.defaultDirectoryPath()),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.nativeTelevisionHint = false,
    this.appState,
    this.systemUiPolicy,
    this.initialLocation = RouteNames.home,
  });

  final bool nativeTelevisionHint;
  final AppStateController? appState;
  final SystemUiPolicy? systemUiPolicy;
  final String initialLocation;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final GoRouter _router = createGoRouter(
    appState: widget.appState ?? AppStateController(),
    nativeTelevisionHint: widget.nativeTelevisionHint,
    systemUiPolicy: widget.systemUiPolicy,
    initialLocation: widget.initialLocation,
  );
  OptimizeFor? _lastOptimizeFor;

  @override
  void initState() {
    super.initState();
    widget.appState?.addListener(_onAppStateChanged);
    widget.appState?.viewSettingsService.addListener(_onAppStateChanged);
  }

  @override
  void didUpdateWidget(MyApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appState != widget.appState) {
      oldWidget.appState?.removeListener(_onAppStateChanged);
      oldWidget.appState?.viewSettingsService.removeListener(
        _onAppStateChanged,
      );
      widget.appState?.addListener(_onAppStateChanged);
      widget.appState?.viewSettingsService.addListener(_onAppStateChanged);
    }
  }

  @override
  void dispose() {
    widget.appState?.viewSettingsService.removeListener(_onAppStateChanged);
    widget.appState?.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    // Update the image cache cap only when the optimize-for setting actually
    // changes -- this listener also fires on unrelated AppStateController
    // notifications (e.g. the 30s DVR poll), and clearing the cache on every
    // one of those would force live logos/posters to re-decode constantly.
    final optimizeFor = widget.appState?.viewSettingsService.optimizeForSync;
    if (optimizeFor != _lastOptimizeFor) {
      final previous = _lastOptimizeFor;
      _lastOptimizeFor = optimizeFor;
      // Recompute from the per-platform budget rather than a fixed figure:
      // this listener's first call (boot) used to overwrite every platform's
      // budget with 100MB/1000, so desktop/tvOS/Android TV values and the
      // low-RAM halving never took effect.
      _configureImageCache(optimizeFor);
      // Clear cached images so they re-decode at the new oversample/filter
      // quality - stale entries from the previous mode waste GPU memory.
      // Nothing to re-decode on the first (boot) notification.
      if (previous != null) PaintingBinding.instance.imageCache.clear();
    }
    // boot() calls notifyListeners() synchronously from AppShellState.initState,
    // which fires mid-build. Deferring to post-frame avoids the setState-during-
    // build assertion in all phases (idle mount, persistent-callbacks frame, etc.)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette =
        widget.appState?.viewSettingsService.colorPaletteSync ?? AppPalette.tv;
    final primary = palette.primary;
    final secondary = palette.secondary;
    final background = palette.background;
    final card = palette.card;
    final elevated = palette.elevated;
    final locale = widget.appState?.locale;

    return MaterialApp.router(
      title: 'M3U TV',
      // Only redundant when analyzed without
      // --dart-define=HIDE_DEBUG_BANNER=true; that's a real build flag.
      // ignore: avoid_redundant_argument_values
      debugShowCheckedModeBanner: !const bool.fromEnvironment(
        'HIDE_DEBUG_BANNER',
      ),
      routerConfig: _router,
      // Closes dialogs and menus, which sit outside the shell's Back handling.
      shortcuts: <ShortcutActivator, Intent>{
        ...WidgetsApp.defaultShortcuts,
        const DesktopBackspaceActivator(): const DismissIntent(),
      },
      scrollBehavior: HostPlatform.isTvOS ? const TvosScrollBehavior() : null,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: appSupportedLocales,
      locale: locale == null ? null : qualifiedAppLocale(locale),
      builder: (context, child) {
        final deviceType = resolveDeviceType(
          context,
          nativeTelevisionHint: widget.nativeTelevisionHint,
        );
        final isTvOrDesktop = shouldUseSidebar(deviceType);
        final viewSettings = widget.appState?.viewSettingsService;
        final optimizeFor =
            viewSettings?.optimizeForSync ?? OptimizeFor.quality;
        final fontSize = AppFontSize.resolveDefault(
          stored: viewSettings?.fontSizeSyncOrNull,
          isTv: deviceType == DeviceType.tv,
        );
        // The floating player's layer sits above the whole Navigator, so
        // pages pushed over the shell (VOD/Series details) don't cover it.
        final routerChild = FloatingPlayerHost(
          child: child ?? const SizedBox.shrink(),
        );
        return Dpad(
          theme: const DpadThemeData(
            effects: [
              GradientBorderEffect(
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ],
            // The package default (220ms animateTo) drives a Ticker that
            // calls ScrollPosition.forcePixels() every animation frame.
            // DpadFocusable's autoScroll, the directional-traversal
            // fallback, and Dpad.ensureVisible() all funnel through this
            // same animated path, including when Dpad's restoreFocus
            // (see below) re-focuses a nearby widget after a fast-scrolled
            // item's FocusNode is disposed by a lazy list — landing that
            // reentrant animateTo() squarely inside the list's own
            // semantics pass and throwing
            // '!attached || !owner!._debugDoingSemantics' on every tick
            // until the animation finishes (see feedback_scroll_sync_
            // jumpto memory). Duration.zero makes every one of those calls
            // a single non-repeating jumpTo() instead, so there's no
            // ticker left to keep re-triggering the assertion.
            scrollDuration: Duration.zero,
          ),
          // restoreFocus keeps focus alive on TV/desktop (needed for D-pad).
          // On phone/tablet it actively harms scroll: when focus drifts to a
          // FocusScopeNode during a fling, _scheduleRestore fires, calls
          // requestFocus(lastFocused), and DpadScroll.ensureVisible kills the
          // fling mid-scroll with an animateTo() counter-animation.
          restoreFocus: isTvOrDesktop,
          // Click sound is D-pad navigation feedback, not wanted on touch.
          onFocusChange: isTvOrDesktop
              ? (node) {
                  if (node != null &&
                      (viewSettings?.navigationSoundEnabledSync ?? true)) {
                    unawaited(SystemSound.play(SystemSoundType.click));
                  }
                }
              : null,
          child: TvRemoteInputGovernorScope(
            enabled: HostPlatform.isTvOS,
            child: ImageQualityScope(
              optimizeFor: optimizeFor,
              child: FontSizeScope(
                fontSize: fontSize,
                child: PosterSizeScope(
                  posterSize: viewSettings?.posterSizeSync ?? PosterSize.large,
                  child: TouchInputScope(
                    isTouch: isTouchDeviceType(deviceType),
                    child: Builder(
                      builder: (context) {
                        final scale = FontSizeScope.scaleOf(context);
                        // Floating snackbars span the screen by default; on wide
                        // screens cap them to the push toasts' width.
                        final theme = Theme.of(context);
                        final themedChild =
                            MediaQuery.sizeOf(context).width >= 720
                            ? Theme(
                                data: theme.copyWith(
                                  snackBarTheme: theme.snackBarTheme.copyWith(
                                    width: 480 * scale,
                                  ),
                                ),
                                child: routerChild,
                              )
                            : routerChild;
                        final messengerChild = SnackBarTrackingMessenger(
                          child: themedChild,
                        );
                        if (scale == 1) return messengerChild;
                        return MediaQuery(
                          data: MediaQuery.of(
                            context,
                          ).copyWith(textScaler: TextScaler.linear(scale)),
                          child: messengerChild,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: primary),
        useMaterial3: true,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        scaffoldBackgroundColor: Colors.transparent,
        extensions: [AppPaletteTheme(palette)],
        colorScheme:
            ColorScheme.fromSeed(
              seedColor: primary,
              brightness: Brightness.dark,
            ).copyWith(
              primary: primary,
              error: const Color(0xFFff0033),
              onError: Colors.white,
              onPrimary: palette.onPrimary,
              primaryContainer: palette.primaryContainer,
              onPrimaryContainer: palette.onPrimaryContainer,
              secondary: secondary,
              surface: background,
              surfaceContainerLowest: background,
              surfaceContainerLow: card,
              surfaceContainer: card,
              surfaceContainerHigh: card,
              surfaceContainerHighest: elevated,
            ),
        tabBarTheme: TabBarThemeData(
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return Colors.white.withValues(alpha: 0.16);
            }
            if (states.contains(WidgetState.focused) ||
                states.contains(WidgetState.hovered)) {
              return Colors.white.withValues(alpha: 0.10);
            }
            return null;
          }),
        ),
        // Neutral card, text first, matching the push toasts in
        // shared/notification_toast.dart
        snackBarTheme: SnackBarThemeData(
          backgroundColor: card,
          contentTextStyle: const TextStyle(
            color: Color(0xFFEDEDED),
            fontSize: 15,
          ),
          actionTextColor: const Color(0xFFEDEDED),
          elevation: 6,
          behavior: SnackBarBehavior.floating,
          insetPadding: const EdgeInsets.all(16),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      themeMode: ThemeMode.dark,
    );
  }
}
