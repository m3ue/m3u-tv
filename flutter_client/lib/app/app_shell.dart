import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:clock/clock.dart';
import 'package:dpad/dpad.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, listEquals, mapEquals;
import 'package:flutter/gestures.dart' show GestureBinding, PointerSignalEvent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:m3u_tv/app/epg_sweep_indicator.dart';
import 'package:m3u_tv/app/floating_player_host.dart';
import 'package:m3u_tv/app/navigation_sidebar.dart';
import 'package:m3u_tv/app/system_ui_policy.dart';
import 'package:m3u_tv/features/aiostreams/aiostreams_catalog_screen.dart';
import 'package:m3u_tv/features/android_auto/android_auto_bridge.dart';
import 'package:m3u_tv/features/android_home_screen/android_home_screen_bridge.dart';
import 'package:m3u_tv/features/carplay/carplay_controller.dart';
import 'package:m3u_tv/features/dvr/dvr_recordings_screen.dart';
import 'package:m3u_tv/features/epg/epg_preview_player.dart';
import 'package:m3u_tv/features/home/home_screen.dart';
import 'package:m3u_tv/features/live_tv/live_tv_screen.dart';
import 'package:m3u_tv/features/multiview/multiview_controller.dart';
import 'package:m3u_tv/features/multiview/saved_multiview_dialogs.dart';
import 'package:m3u_tv/features/notifications/notifications_screen.dart';
import 'package:m3u_tv/features/player/player_screen.dart';
import 'package:m3u_tv/features/player/resume_modal.dart';
import 'package:m3u_tv/features/player/wakelock_controller.dart';
import 'package:m3u_tv/features/requests/request_screen.dart';
import 'package:m3u_tv/features/search/search_screen.dart';
import 'package:m3u_tv/features/series/series_screen.dart';
import 'package:m3u_tv/features/settings/sections/parental_controls_page.dart';
import 'package:m3u_tv/features/settings/sections/playlists_page.dart';
import 'package:m3u_tv/features/settings/sections/storage_page.dart';
import 'package:m3u_tv/features/settings/settings_screen.dart';
import 'package:m3u_tv/features/sports/sports_screen.dart';
import 'package:m3u_tv/features/vod/vod_screen.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/navigation/content_actions.dart';
import 'package:m3u_tv/navigation/route_names.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/aiostreams_api_service.dart';
import 'package:m3u_tv/services/app_state_controller.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart'
    show kCatalogKindLive, kCatalogKindSeries, kCatalogKindVod;
import 'package:m3u_tv/services/deep_link_service.dart';
import 'package:m3u_tv/services/desktop_fullscreen_service.dart';
import 'package:m3u_tv/services/desktop_notification_presenter.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/dvr_actions.dart';
import 'package:m3u_tv/services/live_sports_scores.dart';
import 'package:m3u_tv/services/memory_watchdog.dart';
import 'package:m3u_tv/services/tv_notification_service.dart';
import 'package:m3u_tv/services/xtream_service.dart' show AIOStreamsCatalog;
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_loading_indicator.dart';
import 'package:m3u_tv/shared/app_menu_dialog.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/app_palette_background.dart';
import 'package:m3u_tv/shared/background_frame.dart';
import 'package:m3u_tv/shared/channel_context.dart';
import 'package:m3u_tv/shared/desktop_back_key.dart';
import 'package:m3u_tv/shared/dvr_action_dialogs.dart';
import 'package:m3u_tv/shared/dvr_schedule_feedback.dart';
import 'package:m3u_tv/shared/host_platform.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:m3u_tv/shared/notification_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

/// Height of the hidden-titlebar drag strip on macOS desktop - keeps the
/// window draggable and clears the floating traffic-light buttons, which
/// content would otherwise render underneath (see main.dart's
/// TitleBarStyle.hidden setup). Painted solid with the app's background
/// color rather than transparent.
const double _kMacTitlebarInset = 28;

/// Duration for the sidebar-hide/content-expand transition when a
/// full-screen detail route (VOD/series/AIOStreams item) pushes or pops —
/// matched to _slidePage's default CustomTransitionPage duration in
/// go_router_config.dart so both animations read as one motion.
const Duration _kFullScreenDetailTransition = Duration(milliseconds: 300);

bool get _isMacDesktopWindow => HostPlatform.isMacOS;

/// Device type enum matching the RN useDeviceType hook.
enum DeviceType { tv, desktop, tablet, phone }

/// Whether a device type should use sidebar navigation.
bool shouldUseSidebar(DeviceType deviceType) =>
    deviceType == DeviceType.tv || deviceType == DeviceType.desktop;

/// Whether a device type is touch-primary (phone/tablet), as opposed to
/// D-pad (TV) or mouse (desktop) driven.
bool isTouchDeviceType(DeviceType deviceType) =>
    deviceType == DeviceType.phone || deviceType == DeviceType.tablet;

String notificationRouteFor(
  TvNotificationDestination destination, {
  bool hasDvrFeature = false,
  bool hasRequestsFeature = false,
}) => switch (destination) {
  TvNotificationDestination.dvr when hasDvrFeature => RouteNames.dvr,
  TvNotificationDestination.requests when hasRequestsFeature =>
    RouteNames.requests,
  _ => RouteNames.notifications,
};

/// Root shell with adaptive scaffold: sidebar for TV/desktop, bottom nav for
/// phone/tablet. Includes TV focus traversal, D-pad/keyboard shortcuts, back
/// handling, and focus restoration.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
    required this.deviceType,
    this.appState,
    this.playbackOrchestratorBuilder,
    this.playerRouteBuilder,
    this.systemUiPolicy,
    this.desktopNotificationPresenter,
  });

  final StatefulNavigationShell navigationShell;
  final DeviceType deviceType;
  final AppStateController? appState;
  final PlaybackOrchestrator Function()? playbackOrchestratorBuilder;
  final Widget Function(PlayerArgs args)? playerRouteBuilder;
  final SystemUiPolicy? systemUiPolicy;
  final DesktopNotificationPresenter? desktopNotificationPresenter;

  @override
  ConsumerState<AppShell> createState() => AppShellState();
}

class AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  bool _sidebarActive = false;

  // Counter rather than a bool: nested detail scaffolds (e.g. a Requests
  // detail pushed from within a modal flow) can overlap briefly during a
  // route transition, so "active" is any depth > 0 rather than the last
  // writer winning.
  int _fullScreenDetailDepth = 0;
  bool get _fullScreenDetailActive => _fullScreenDetailDepth > 0;
  late final AppStateController _appState;
  late final DvrActions _dvrActions = DvrActions(_appState);
  late final bool _ownsAppState;
  final MemoryWatchdog _memoryWatchdog = MemoryWatchdog();
  late final SystemUiPolicy _systemUiPolicy;
  int _unreadCount = 0;

  // Snapshot of the sidebar/bottom-nav destinations last painted. The visible
  // set grows after boot as gated features resolve (AIOStreams integrations
  // load, DVR/Requests capability comes back from player_api) - each flips an
  // `_appState` flag and fires `_onAppStateChanged`, but nothing else rebuilds
  // AppShell (`build` only watches `isConfiguredProvider`). Without an explicit
  // diff here the new destinations don't appear until some unrelated setState
  // (a focus/hover on the sidebar) repaints it, which is the "nav items pop in
  // late" behavior.
  List<String> _visibleRoutes = const <String>[];

  DateTime? _lastBackPress;
  Timer? _backExitTimer;

  // A single hardware Back on Android TV is delivered twice: once as a
  // LogicalKeyboardKey.goBack key event (-> _handleShortcutBack) and once as
  // the platform popRoute message (-> _handleSystemBack). The first pops the
  // current detail route; without this guard the near-simultaneous echo from
  // the other path then falls through _handleBackPress to _activateSidebar.
  // Desktop only ever delivers the key-event path (there is no
  // BackButtonListener/popRoute for a desktop Escape), which is why it was
  // never affected. Only a back from the *other* delivery path within this
  // window is treated as an echo - two backs from the same path are a genuine
  // rapid double-press (e.g. double-back-to-exit) and are always handled.
  static const Duration _backEchoWindow = Duration(milliseconds: 250);
  _BackSource? _lastBackSource;
  int _lastBackHandledMs = 0;

  // TV-only: when the app returns to the foreground after having been
  // backgrounded for at least this long, navigate back to the user's
  // configured start page instead of resuming wherever they left off. On the
  // couch, reopening the app is expected to land on your "home base"; on
  // desktop/mobile users task-switch constantly and expect their place kept,
  // so this is gated to DeviceType.tv. The grace period keeps brief
  // interruptions (voice assistant overlay, a permission dialog) from
  // resetting the user.
  static const Duration _tvForegroundResetGrace = Duration(seconds: 5);
  DateTime? _backgroundedAt;
  // Whether the app left the foreground since the last `resumed`, so the
  // return re-checks the guide (see didChangeAppLifecycleState).
  bool _awayFromForeground = false;
  int _lastNavMs = 0;
  String? _lastNavRoute;
  StreamSubscription<TvNotificationItem>? _tvNotificationSub;
  StreamSubscription<TvNotificationDestination>? _notificationActivationSub;
  StreamSubscription<EpgSweepProgress?>? _epgSweepProgressSub;
  static const _epgSweepToastId = 'epg-sweep-progress';
  late final EpgSweepIndicatorController _epgSweepIndicator;
  final _toastKey = GlobalKey<NotificationToastOverlayState>();
  late final DesktopNotificationDispatcher _desktopNotificationDispatcher;

  PlayerArgs? _playerArgs;
  PlaybackOrchestrator? _playerOrchestrator;
  StreamSubscription<bool>? _playerNativePlaneSub;
  bool _playerNativePlaneActive = false;
  bool _playerHasFailed = false;
  // True while any root-navigator modal dialog opened from within the
  // player is on screen (track selector, stop/delete-recording confirm),
  // so back handling dismisses the dialog instead of closing the player.
  bool _playerModalDialogVisible = false;
  FocusNode? _focusBeforePlayer;
  // The open player floats over the app instead of covering it (see
  // _minimizePlayer). Its PlayerScreen stays mounted in the same place in
  // the tree, so the stream carries on without a restart.
  bool _playerMinimized = false;
  // The player's frame, under one key so it moves between AppShell's Stack
  // and the FloatingPlayerHost without a remount (see _buildPlayerLayer).
  final GlobalKey _playerFrameKey = GlobalKey(debugLabel: 'player-frame');
  // Read in initState: dispose uses it, and can't use ref.
  late final FloatingPlayerSlot _floatingSlot;
  // AppShell's own page in the root Navigator, captured in build: the pages
  // above it are the ones a floating player returning full screen closes.
  ModalRoute<Object?>? _shellRoute;
  // The sidebar's Now Playing entry, shown while the player floats.
  final FocusNode _nowPlayingFocusNode = FocusNode(
    debugLabel: 'sidebar-now-playing',
  );

  // Set while the player runs on the EPG preview's own player (see
  // LiveTvScreen.onPreviewHandoff): its native view and the callback that
  // gives it back to the preview on close, plus the live channel playing
  // now (channel up/down changes it), which the preview carries on with.
  EpgPreviewLease? _playerLease;
  bool Function(EpgPreviewLease lease)? _playerLeaseAdoptBack;
  Channel? _playerLiveChannel;
  // The lease's native view key, kept for the whole session: it outlives
  // the lease itself when the player moves on to a movie or episode (see
  // _openPlayerDirect), and changing it would recreate the native view.
  GlobalKey? _playerSurfaceKey;
  // Read by PlayerScreen as it unmounts: false when its orchestrator went
  // back to the preview, which keeps playing it.
  bool _playerReleasesOnDispose = true;

  // Bumped only when a brand-new player session starts (not on in-session
  // source switches, e.g. skip-previous/skip-next), so PlayerScreen's key
  // stays stable across a channel switch and its State survives via
  // didUpdateWidget instead of being torn down and rebuilt. This matters
  // because the Android Media3 and Apple AVKit native plugins each hold a
  // single global player behind their MethodChannel - remounting PlayerScreen
  // per channel would dispose the *previous* orchestrator after the *new*
  // one has already started loading, and that deferred dispose tears down
  // whatever the native side currently has loaded (the new channel).
  int _playerSessionId = 0;

  // How a Back that reaches AppShell (the platform popRoute, or the key path
  // via [_handleShortcutBack]) gets the player's own handling.
  final PlayerBackController _playerBackController = PlayerBackController();

  // Channels the user was browsing when the live player opened (filtered
  // category/favorites/search list), so skip-previous/skip-next in
  // PlaybackControls stays within that view instead of always cycling the
  // full unfiltered live channel list. Set by feature screens right before
  // they invoke onChannelSelect.
  ChannelContext _playerChannelContext = ListChannelContext.empty;
  int _channelSwitchGeneration = 0;
  int _deepLinkGeneration = 0;

  final List<FocusNode> _sidebarFocusNodes = [];
  final FocusScopeNode _contentFocusNode = FocusScopeNode();
  final FocusScopeNode _sidebarScopeNode = FocusScopeNode();

  /// The destinations the sidebar and bottom bar list. A route outside this
  /// but in [AppStateController.availableMainRoutes] is hidden from the nav,
  /// not gone: it still opens from its Home row or a notification, so anything
  /// asking whether a route can be opened checks the available list instead.
  List<String> get _mainRoutes => _appState.viewSettingsService.navLayoutSync
      .navRoutes(_appState.availableMainRoutes);

  int get _currentIndex {
    final route = RouteNames.mainRoutes[widget.navigationShell.currentIndex];
    final visibleIndex = _mainRoutes.indexOf(route);
    return visibleIndex < 0 ? 0 : visibleIndex;
  }

  @override
  void initState() {
    super.initState();
    _floatingSlot = ref.read(floatingPlayerSlotProvider);
    WidgetsBinding.instance.addObserver(this);
    _memoryWatchdog.start();
    _appState = widget.appState ?? AppStateController();
    _ownsAppState = widget.appState == null;
    _systemUiPolicy = widget.systemUiPolicy ?? SystemUiPolicy();
    _desktopNotificationDispatcher = DesktopNotificationDispatcher(
      presenter:
          widget.desktopNotificationPresenter ??
          NativeDesktopNotificationPresenter(),
      onFallback: _enqueueNotificationToast,
    );
    _unreadCount = _appState.unreadNotificationCount;
    _appState.addListener(_onAppStateChanged);
    HardwareKeyboard.instance.addHandler(_noteParentalControlsActivity);
    PlatformWakelockController.isHeld.addListener(_onPlaybackHeldChanged);
    _onPlaybackHeldChanged();
    GestureBinding.instance.pointerRouter.addGlobalRoute(
      _noteParentalControlsPointer,
    );
    _appState.viewSettingsService.addListener(_onAppStateChanged);
    _tvNotificationSub = _appState.tvNotifications.listen(_onTvNotification);
    _epgSweepIndicator = EpgSweepIndicatorController(
      mode: () => _appState.viewSettingsService.guideSyncIndicatorSync,
      showToast: _showEpgSweepToast,
      hideToast: () => _toastKey.currentState?.dismissById(_epgSweepToastId),
    );
    _epgSweepProgressSub = _appState.epgSweepProgress.listen(
      _onEpgSweepProgress,
    );
    _notificationActivationSub = _appState.notificationActivations.listen(
      _onNotificationActivation,
    );
    _resumeDeferredRefreshIfShown();
    unawaited(_appState.ensureBooted());
    CarPlayController.instance?.onPlayChannel = _playCarPlayChannel;
    AndroidAutoBridge.instance?.onPlayChannel = _playCarPlayChannel;
    // After the first frame: a card the app was started from opens the
    // player, which needs the shell's navigator.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AndroidHomeScreenBridge.instance?.onLaunch = _openHomeScreenLaunch;
        unawaited(DeepLinkService.instance.start(_onDeepLink));
      }
    });
    _visibleRoutes = _mainRoutes;
    _initSidebarFocusNodes();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_announceAppUpdate()),
    );
  }

  /// The app may have been started in the background to refresh the home
  /// screen rows (`AppStateController.deferServerRefresh`), which still
  /// builds this shell (the launch splash builds the app beneath it) with no
  /// activity. Once the app is actually in front, refresh from the server
  /// too.
  void _resumeDeferredRefreshIfShown() {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _appState.resumeDeferredRefresh();
    }
  }

  // Settings > General already shows the update status, but only to someone
  // who goes looking; this pins a newer release in Notifications (with an
  // unread badge on the bell) and toasts it once per version. Tapping the
  // toast opens Notifications like any other.
  Future<void> _announceAppUpdate() async {
    final version = await _appState.checkForAppUpdate();
    if (version == null || !mounted) return;
    final l = AppLocalizations.of(context);
    _enqueueNotificationToast(
      TvNotificationItem(
        id: 'app-update-$version',
        channel: 'app_update',
        title: l.settingsAppUpdateNoticeTitle,
        body: l.settingsAppUpdateNoticeBody(version),
        status: 'info',
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(
      _desktopNotificationDispatcher.initialize(
        defaultActionName: AppLocalizations.of(
          context,
        ).notificationsDesktopOpen,
        onActivation: _appState.handleNotificationActivation,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // DVR status arrives via WebSocket push in real time (see
    // AppStateController._onDvrStatusPush) - there is no background poll to
    // fall back on, so refresh once on-demand whenever the user actually
    // opens the DVR tab. The branch navigator keeps DvrRecordingsScreen alive
    // across visits (IndexedStack), so its own initState only fires once;
    // this catches every subsequent re-visit.
    final oldIndex = oldWidget.navigationShell.currentIndex;
    final newIndex = widget.navigationShell.currentIndex;
    if (oldIndex != newIndex &&
        RouteNames.mainRoutes[newIndex] == RouteNames.dvr) {
      unawaited(_appState.refreshActiveDvrRecordings());
    }
  }

  // True when this Back is the echo of one just handled from the other
  // delivery path (see `_backEchoWindow`). Called from both back entry points
  // so the guard also covers their player-modal-dismiss branches, not just
  // `_handleBackPress`.
  bool _isBackEcho(_BackSource source) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final isEcho =
        _lastBackSource != null &&
        _lastBackSource != source &&
        nowMs - _lastBackHandledMs < _backEchoWindow.inMilliseconds;
    _lastBackSource = source;
    _lastBackHandledMs = nowMs;
    return isEcho;
  }

  Future<bool> _handleSystemBack() async {
    if (_isBackEcho(_BackSource.system)) return true;
    if (_playerModalDialogVisible) {
      final popped = await Navigator.of(
        context,
        rootNavigator: true,
      ).maybePop();
      if (popped) return true;
    }
    if (_handleBackPress()) return true;
    if (_usesExplicitBackExit) return _handleRootBack();

    // Double-back to exit: require two back presses within 2 seconds.
    final now = DateTime.now();
    final last = _lastBackPress;
    if (last != null && now.difference(last) < _backExitWindow) {
      return false;
    }
    _armBackExit(now);
    return true;
  }

  /// Android exits explicitly from [_handleRootBack]; every other platform
  /// keeps the original popRoute-only double-back that releases the
  /// [PopScope] for the second press. On Android that version only worked
  /// when the platform popRoute beat the goBack key event: when the key
  /// arrived first it found nothing to pop, and the popRoute that followed
  /// was then dropped by [_isBackEcho], so Back did nothing at the top level
  /// no matter how often it was pressed.
  static bool get _usesExplicitBackExit =>
      defaultTargetPlatform == TargetPlatform.android;

  static const Duration _backExitWindow = Duration(seconds: 2);

  /// Android top-level Back (nothing left to pop, sidebar already open):
  /// first return to the configured start page, then press Back twice
  /// within [_backExitWindow] to exit. Reached from whichever delivery path
  /// arrives first; [_isBackEcho] drops the other one.
  bool _handleRootBack() {
    final startRoute = _appState.viewSettingsService.defaultStartPageSync.route;
    final currentRoute =
        RouteNames.mainRoutes[widget.navigationShell.currentIndex];
    if (currentRoute != startRoute &&
        _appState.availableMainRoutes.contains(startRoute)) {
      _backExitTimer?.cancel();
      _lastBackPress = null;
      _goToStartPage(startRoute);
      return true;
    }

    final now = DateTime.now();
    final last = _lastBackPress;
    if (last != null && now.difference(last) < _backExitWindow) {
      _backExitTimer?.cancel();
      _lastBackPress = null;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      // Finishes the Activity outright rather than handing Back to the OS,
      // which on Android 12+ only moves a root task to the background.
      unawaited(SystemNavigator.pop());
      return true;
    }
    _armBackExit(now);
    return true;
  }

  void _goToStartPage(String startRoute) {
    widget.navigationShell.goBranch(RouteNames.mainRoutes.indexOf(startRoute));
    if (!_sidebarActive) return;
    final visibleIndex = _mainRoutes.indexOf(startRoute);
    if (visibleIndex < 0 || visibleIndex >= _sidebarFocusNodes.length) return;
    final node = _sidebarFocusNodes[visibleIndex];
    unawaited(
      Future.microtask(() {
        if (mounted) node.requestFocus();
      }),
    );
  }

  void _armBackExit(DateTime now) {
    _backExitTimer?.cancel();
    _backExitTimer = Timer(_backExitWindow, () {
      if (mounted) setState(() => _lastBackPress = null);
    });
    if (!mounted) return;
    setState(() => _lastBackPress = now);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).appBackToExit),
        duration: _backExitWindow,
      ),
    );
  }

  // Android never releases the PopScope (see [_usesExplicitBackExit]), so
  // the framework keeps claiming Back and the OS keeps delivering it here.
  bool get _canSystemExit =>
      !_usesExplicitBackExit && _playerArgs == null && _lastBackPress != null;

  bool _handleNavigationNotification(NavigationNotification notification) {
    if (_canSystemExit || notification.canHandlePop) return false;
    const NavigationNotification(canHandlePop: true).dispatch(context);
    return true;
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final newRoutes = _mainRoutes;
    _syncSidebarFocusNodes(newRoutes);
    final route = RouteNames.mainRoutes[widget.navigationShell.currentIndex];
    if (!_appState.availableMainRoutes.contains(route)) {
      widget.navigationShell.goBranch(0, initialLocation: true);
    }
    final newCount = _appState.unreadNotificationCount;
    final routesChanged = !listEquals(_visibleRoutes, newRoutes);
    if (routesChanged || _unreadCount != newCount) {
      setState(() {
        _visibleRoutes = newRoutes;
        _unreadCount = newCount;
      });
    }
  }

  void _initSidebarFocusNodes() {
    _syncSidebarFocusNodes();
  }

  void _syncSidebarFocusNodes([List<String>? routes]) {
    final r = routes ?? _mainRoutes;
    if (_sidebarFocusNodes.length == r.length) return;
    while (_sidebarFocusNodes.length < r.length) {
      _sidebarFocusNodes.add(FocusNode());
    }
    while (_sidebarFocusNodes.length > r.length) {
      _sidebarFocusNodes.removeLast().dispose();
    }
  }

  void _onTvNotification(TvNotificationItem item) {
    unawaited(_desktopNotificationDispatcher.dispatch(item));
  }

  // The EPG background sweep (see AppStateController._sweepXtreamEpgInBackground)
  // runs unawaited after first paint and used to give no indication anything
  // was happening beyond frame drops on weaker hardware. This surfaces it as
  // a sticky, self-dismissing in-app toast - never through the desktop
  // notification dispatcher, which is for discrete push events, not a
  // frequently-ticking progress value.
  void _onEpgSweepProgress(EpgSweepProgress? progress) {
    if (!mounted) return;
    _epgSweepIndicator.onProgress(progress);
  }

  void _showEpgSweepToast(EpgSweepProgress progress) {
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    _toastKey.currentState?.updateItem(
      TvNotificationItem(
        id: _epgSweepToastId,
        channel: 'epg_sweep',
        title: l.epgSweepLoadingTitle,
        body: l.epgSweepLoadingBody(progress.loaded, progress.total),
        status: 'info',
        sticky: true,
        progressValue: progress.fraction,
      ),
    );
  }

  /// A live stream ended unexpectedly (e.g. evicted by a DVR recording). The
  /// push channel may be down, so fetch the persisted notifications directly
  /// and surface them as toasts while the player holds on screen. Returns the
  /// eviction message (if a "DVR recording has taken precedence" notification
  /// exists) so the player can show WHY the stream ended.
  Future<String?> _handleLiveStreamEnded() async {
    // A live stream ending unexpectedly is itself the signal that DVR state
    // may be stale (e.g. an eviction just started a recording) - refresh
    // on-demand rather than waiting on a background poll.
    unawaited(_appState.refreshActiveDvrRecordings());
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final items = await _appState.fetchUnreadNotifications();
        String? evictionMessage;
        for (final item in items) {
          final isEviction =
              item.title.contains('DVR Recording') &&
              (item.body?.contains('taken precedence') ?? false);
          if (isEviction) {
            evictionMessage = item.body ?? item.title;
          }
          if (!mounted) return evictionMessage;
          unawaited(_desktopNotificationDispatcher.dispatch(item));
        }
        return evictionMessage;
      } on Object {
        // The notification endpoint is rate-limited (429) - retry after a
        // brief delay while the player is still holding on screen.
        if (attempt < 2) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
    }
    return null;
  }

  void _enqueueNotificationToast(TvNotificationItem item) {
    if (!mounted) return;
    _toastKey.currentState?.enqueue(item);
  }

  void _onToastTap(TvNotificationItem item) {
    // A progress toast has nothing in Notifications to open; the tap only
    // shrinks it (see _onToastUserDismiss).
    if (item.id == _epgSweepToastId) return;
    _navigateToRoute(RouteNames.notifications);
  }

  void _onToastUserDismiss(TvNotificationItem item) {
    if (item.id == _epgSweepToastId) _epgSweepIndicator.compact();
  }

  void _onNotificationActivation(TvNotificationDestination destination) {
    _navigateToRoute(
      notificationRouteFor(
        destination,
        hasDvrFeature: _appState.hasDvrFeature,
        hasRequestsFeature: _appState.hasRequestsFeature,
      ),
    );
  }

  /// Any key press or touch pushes back parental controls' idle re-lock.
  /// Never handles the event.
  bool _noteParentalControlsActivity(KeyEvent event) {
    _appState.parentalControls.noteActivity();
    return false;
  }

  /// Whether the full-screen player is in picture-in-picture: the app is
  /// still in use then, even in the background.
  bool _playerInPictureInPicture = false;

  void _onPictureInPictureDismissedInBackground() {
    _playerInPictureInPicture = false;
    _appState.parentalControls.lock();
  }

  void _onPlaybackHeldChanged() {
    _appState.parentalControls.setPlaybackActive(
      active: PlatformWakelockController.isHeld.value,
    );
  }

  void _noteParentalControlsPointer(PointerEvent event) {
    if (event is PointerDownEvent || event is PointerSignalEvent) {
      _appState.parentalControls.noteActivity();
    }
  }

  @override
  void dispose() {
    unawaited(_systemUiPolicy.applyBrowsing());
    HardwareKeyboard.instance.removeHandler(_noteParentalControlsActivity);
    PlatformWakelockController.isHeld.removeListener(_onPlaybackHeldChanged);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _noteParentalControlsPointer,
    );
    _backExitTimer?.cancel();
    _tvNotificationSub?.cancel().ignore();
    _epgSweepProgressSub?.cancel().ignore();
    _epgSweepIndicator.dispose();
    _notificationActivationSub?.cancel().ignore();
    _desktopNotificationDispatcher.dispose();
    _memoryWatchdog.stop();
    WidgetsBinding.instance.removeObserver(this);
    _playerOrchestrator?.dispose().ignore();
    _playerNativePlaneSub?.cancel().ignore();
    for (final node in _sidebarFocusNodes) {
      node.dispose();
    }
    _contentFocusNode.dispose();
    _sidebarScopeNode.dispose();
    _nowPlayingFocusNode.dispose();
    _floatingSlot.clearDeferred();
    DeepLinkService.instance.stop(_onDeepLink);
    final carPlay = CarPlayController.instance;
    if (carPlay?.onPlayChannel == _playCarPlayChannel) {
      carPlay!.onPlayChannel = null;
    }
    final androidAuto = AndroidAutoBridge.instance;
    final homeScreen = AndroidHomeScreenBridge.instance;
    if (homeScreen?.onLaunch == _openHomeScreenLaunch) {
      homeScreen!.onLaunch = null;
    }
    if (androidAuto?.onPlayChannel == _playCarPlayChannel) {
      androidAuto!.onPlayChannel = null;
    }
    _appState.removeListener(_onAppStateChanged);
    _appState.viewSettingsService.removeListener(_onAppStateChanged);
    if (_ownsAppState) _appState.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    debugPrint('[Lifecycle] ${state.name}');
    _resumeDeferredRefreshIfShown();
    // What counts as leaving: TV/mobile need a real `paused`, since there
    // `inactive` is a system overlay (the assistant panel, a permission
    // dialog) and `resumed` can arrive at launch, where the content refresh
    // already primes the guide. Desktop never pauses: a minimized window is
    // `hidden`, and one sitting behind other apps is `inactive`, which still
    // means the user went elsewhere and may come back to a stale guide.
    if (state == AppLifecycleState.paused ||
        (widget.deviceType == DeviceType.desktop &&
            (state == AppLifecycleState.hidden ||
                state == AppLifecycleState.inactive))) {
      _awayFromForeground = true;
    }
    if ((state == AppLifecycleState.paused && !_playerInPictureInPicture) ||
        (widget.deviceType == DeviceType.desktop &&
            state == AppLifecycleState.hidden)) {
      // Unlocked parental controls last only while the app is in use.
      // Watching in picture-in-picture still counts, as on Android, where
      // it never reaches `paused`: closing the window without coming back
      // locks then (_onPictureInPictureDismissedInBackground).
      _appState.parentalControls.lock();
    }
    if (state == AppLifecycleState.detached && _playerArgs != null) {
      // Android: the activity closed but the app keeps running (Android
      // Auto is connected, see AppFlutterEngine.kt). Its native players went
      // with it, so close the full-screen player now: that releases its
      // stream, and the app doesn't reopen onto a player with no video.
      unawaited(_closePlayer());
      return;
    }
    if (state == AppLifecycleState.paused) {
      _backgroundedAt = clock.now();
      unawaited(_appState.suspendNotifications());
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    unawaited(_appState.resumeNotifications());
    if (_awayFromForeground) {
      _awayFromForeground = false;
      // A no-op while the guide is younger than the EPG refresh interval, so
      // frequent focus changes on desktop cost nothing.
      _appState.refreshEpgGuideIfStale();
    }
    unawaited(
      _playerArgs == null || _playerHasFailed || _playerMinimized
          ? _systemUiPolicy.applyBrowsing()
          : _systemUiPolicy.applyPlayer(),
    );
    // After the system-UI call above: when this resets to the start page it
    // may close an open player, and _closePlayer restores the browsing
    // system UI itself.
    _maybeResetToStartPageAfterBackground();
  }

  /// TV-only: on returning from a real background (longer than
  /// [_tvForegroundResetGrace]), close any open player and switch to the
  /// user's configured start page so reopening the app lands on their
  /// preferred landing screen rather than wherever they left off. No-op on
  /// desktop/mobile, where keeping the user's place is the expected behavior.
  void _maybeResetToStartPageAfterBackground() {
    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (widget.deviceType != DeviceType.tv) return;
    if (backgroundedAt == null) return;
    if (clock.now().difference(backgroundedAt) < _tvForegroundResetGrace) {
      return;
    }

    final startRoute = _appState.viewSettingsService.defaultStartPageSync.route;
    final branchIndex = RouteNames.mainRoutes.indexOf(startRoute);
    if (branchIndex < 0) return;

    if (_playerArgs != null) unawaited(_closePlayer());

    // Defer the navigation out of the lifecycle callback: this drives a
    // router rebuild, which is not safe to trigger synchronously from
    // didChangeAppLifecycleState. go(startRoute) - rather than
    // navigationShell.goBranch(initialLocation: true) - fully recomputes the
    // match list from the target location, which is what actually clears a
    // top-level detail route (VOD/Series - see go_router_config.dart): those
    // are siblings of the shell in the root Navigator, not nested inside any
    // branch, so goBranch alone never touches them and a movie/show left
    // open would keep covering the reset underneath it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = GoRouter.of(context);
      while (router.canPop()) {
        router.pop();
      }
      router.go(startRoute);
      if (_sidebarActive) setState(() => _sidebarActive = false);
      _contentFocusNode.requestFocus();
    });
  }

  void _navigateTo(int index) {
    final routes = _mainRoutes;
    if (index < 0 || index >= routes.length) return;
    _navigateToRoute(routes[index]);
  }

  void _navigateToRoute(String route) {
    if (!_appState.availableMainRoutes.contains(route)) return;
    final branchIndex = RouteNames.mainRoutes.indexOf(route);
    // Compared by route, not nav index: on a route hidden from the nav, Home
    // shows as current, and tapping it has to leave.
    if (branchIndex < 0 || branchIndex == widget.navigationShell.currentIndex) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (route == _lastNavRoute && now - _lastNavMs < 350) return;
    _lastNavMs = now;
    _lastNavRoute = route;
    widget.navigationShell.goBranch(
      branchIndex,
      initialLocation: branchIndex == widget.navigationShell.currentIndex,
    );
    if (shouldUseSidebar(widget.deviceType)) {
      setState(() => _sidebarActive = false);
      unawaited(
        Future.microtask(() {
          if (mounted) _contentFocusNode.requestFocus();
        }),
      );
    }
  }

  /// Opens [route]'s screen on one category (Home's View all on a server
  /// category row). The screen picks the request up whether it is already
  /// alive in its branch or built by this navigation.
  void _openCategory(String route, String categoryId) {
    if (!_appState.availableMainRoutes.contains(route)) return;
    ref.read(categoryOpenRequestProvider.notifier).state = (
      route: route,
      categoryId: categoryId,
    );
    _navigateToRoute(route);
  }

  void _activateSidebar() {
    if (_fullScreenDetailActive) return;
    setState(() {
      _sidebarActive = true;
    });
    if (_sidebarFocusNodes.isNotEmpty) {
      final node =
          _sidebarFocusNodes[_currentIndex.clamp(
            0,
            _sidebarFocusNodes.length - 1,
          )];
      unawaited(
        Future.microtask(() {
          if (mounted) node.requestFocus();
        }),
      );
    }
  }

  // Screens that render a MediaCategoryNav strip (VOD/Series/Live TV/
  // Requests) register their strip's own FocusScopeNode here, keyed by
  // route, so _deactivateSidebar can always land there first instead of
  // wherever focus happened to be before the sidebar was activated. Flutter's
  // native FocusScopeNode restoration (`_contentFocusNode.requestFocus()`
  // below) always drills down to whichever of a screen's sibling scopes
  // (strip vs. grid) last held actual focus - which, once a screen has both,
  // means it would silently skip the strip and land straight back in the
  // grid whenever the grid was the last thing focused. Keying by route
  // (rather than tracking "the last registered node") avoids clobbering the
  // active tab's registration: go_router's StatefulNavigationShell keeps
  // every visited branch mounted, so a screen registers exactly once, the
  // first time its tab is built, and that registration is never disposed
  // just because another tab becomes active.
  final Map<String, FocusScopeNode> _contentEntryFocusByRoute = {};

  void _registerContentEntryFocus(String routeName, FocusScopeNode node) {
    _contentEntryFocusByRoute[routeName] = node;
  }

  // Lets a screen intercept the Back key itself before AppShell's default
  // handling (sidebar activation) runs - currently only Live TV, to move
  // focus to the EPG's Channels column instead. Same route-keyed,
  // register-once pattern as _contentEntryFocusByRoute above, for the same
  // StatefulNavigationShell branch-retention reason.
  final Map<String, bool Function()> _contentBackHandlerByRoute = {};

  void _registerContentBackHandler(String routeName, bool Function() handler) {
    _contentBackHandlerByRoute[routeName] = handler;
  }

  void _deactivateSidebar() {
    setState(() {
      _sidebarActive = false;
    });
    unawaited(
      Future.microtask(() {
        if (!mounted) return;
        final route =
            RouteNames.mainRoutes[widget.navigationShell.currentIndex];
        final entry = _contentEntryFocusByRoute[route];
        if (entry != null) {
          entry.requestFocus();
        } else {
          _contentFocusNode.requestFocus();
        }
      }),
    );
  }

  // Stable method tearoff passed to ContentActions.onOpenPlayer.
  // Must NOT be a local closure in build() - closures are always new instances,
  // which makes ContentActions.updateShouldNotify return true on every rebuild
  // and cascade unnecessary rebuilds to all feature screens.
  void _openPlayerFromActions(PlayerArgs args) =>
      unawaited(_openPlayer(context, args));

  Future<void> _openPlayer(BuildContext context, PlayerArgs args) async {
    if (args.metadata['dvr_uuid'] != null) return _openDvrRecording(args);
    var resolvedArgs = args;
    final l = AppLocalizations.of(context);
    if ((resolvedArgs.type == 'vod' || resolvedArgs.type == 'series') &&
        resolvedArgs.startPosition == null &&
        resolvedArgs.streamId != null) {
      final target = resolvedArgs.type == 'series'
          ? ContentType.episode
          : ContentType.vod;
      final progress = _appState.progressList.firstWhereOrNull(
        (p) =>
            p.streamId == resolvedArgs.streamId &&
            p.contentType == target &&
            p.positionSeconds >= 30 &&
            !p.completed,
      );
      if (progress != null && context.mounted) {
        final result = await showResumeModal(
          context,
          title: resolvedArgs.title,
          positionSeconds: progress.positionSeconds,
          showManageActions: true,
        );
        if (result == null) return;
        switch (result.action) {
          case ResumeAction.resume:
            resolvedArgs = resolvedArgs.copyWith(
              startPosition: result.startPositionSeconds,
            );
          case ResumeAction.startOver || ResumeAction.watchLive:
            break;
          case ResumeAction.clearProgress:
            await _setWatchState(
              progress,
              watched: false,
              message: l.playerProgressCleared,
            );
            return;
          case ResumeAction.markWatched:
            await _setWatchState(
              progress,
              watched: true,
              message: l.seriesMarkedWatched,
            );
            return;
        }
      }
    }
    _openPlayerDirect(resolvedArgs);
  }

  bool _openingDvrRecording = false;
  static const _dvrOpeningToastId = 'dvr-opening';

  /// Opens a DVR recording after asking where to start: an unfinished one
  /// always offers its beginning and the live end, and any recording offers
  /// the saved position. The recording is looked up again first, since the
  /// one in the list may have grown or finished since it was loaded.
  Future<void> _openDvrRecording(PlayerArgs listed) async {
    if (_openingDvrRecording) return;
    _openingDvrRecording = true;
    // Usually too quick to mention.
    final openingToast = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      _toastKey.currentState?.updateItem(
        TvNotificationItem(
          id: _dvrOpeningToastId,
          channel: 'dvr',
          title: listed.title,
          body: AppLocalizations.of(context).playerLoadingStream,
          status: 'info',
          sticky: true,
        ),
      );
    });
    void endOpeningToast() {
      openingToast.cancel();
      if (mounted) _toastKey.currentState?.dismissById(_dvrOpeningToastId);
    }

    try {
      const timeout = Duration(seconds: 5);
      final service = _appState.xtreamService;
      final uuid = listed.metadata['dvr_uuid']! as String;
      final viewerId = _appState.activeViewer?.ulid;
      final (recording, progressList) = await (
        service
            .getDvrRecording(uuid)
            .timeout(timeout)
            .then<DvrRecording?>((r) => r)
            .catchError((Object _) => null),
        viewerId == null || listed.dvrRecordingId == null
            ? Future.value(const <Progress>[])
            // A position just reported may still be on its way there.
            : service
                  .playbackProgressSettled()
                  .then(
                    (_) => service.getRecentlyWatched(
                      viewerId,
                      type: ContentType.dvrRecording,
                      limit: 100,
                    ),
                  )
                  .timeout(timeout)
                  .catchError((Object _) => const <Progress>[]),
      ).wait;
      endOpeningToast();
      if (!mounted) return;
      final args =
          recording != null && recording.uuid == uuid && recording.isPlayable
          ? PlayerArgs.dvrRecording(recording)
          : listed;
      final saved = progressList
          .firstWhereOrNull(
            (p) =>
                p.contentType == ContentType.dvrRecording &&
                p.streamId == args.dvrRecordingId &&
                p.positionSeconds >= 30 &&
                !p.completed,
          )
          ?.positionSeconds;
      final window = args.dvrWindow;
      if (window == null && saved == null) {
        _openPlayerDirect(args);
        return;
      }
      final result = await showResumeModal(
        context,
        title: args.title,
        positionSeconds: saved,
        showWatchLive: window != null,
      );
      if (result == null || !mounted) return;
      // Already playing (floating): the player carries on rather than opening
      // it again, so move it to what was picked. Resume is where it is.
      final playing = _playerArgs;
      final alreadyOpen =
          !_playerHasFailed &&
          playing != null &&
          playing.streamUrl == args.streamUrl &&
          mapEquals(playing.metadata, args.metadata);
      final orchestrator = _playerOrchestrator;
      _openPlayerDirect(
        switch (result.action) {
          ResumeAction.resume => args.copyWith(
            startPosition: result.startPositionSeconds,
          ),
          ResumeAction.watchLive => args.copyWith(
            startPosition: window!.livePosition.inSeconds.toDouble(),
          ),
          _ => args,
        },
      );
      if (alreadyOpen && orchestrator != null) {
        final target = switch (result.action) {
          ResumeAction.startOver => Duration.zero,
          ResumeAction.watchLive => window?.livePosition,
          _ => null,
        };
        if (target != null) {
          try {
            await orchestrator.seek(target);
          } on Object catch (error) {
            debugPrint('DVR: seek on reopen failed: $error');
          }
        }
      }
    } finally {
      endOpeningToast();
      _openingDvrRecording = false;
    }
  }

  PlayerArgs _applyProxyPlayback(PlayerArgs args) {
    // Recordings are served by the editor's own DVR routes, which take no
    // proxy or transcoding profile.
    if (args.metadata['dvr_uuid'] != null) return args;
    final updated = _appState.applyProxyPlayback(
      args.streamUrl,
      type: args.type,
    );
    final transcoded = _appState.isTranscodedPlayback(
      args.streamUrl,
      type: args.type,
    );
    if (updated == args.streamUrl && transcoded == args.transcoded) {
      return args;
    }
    return args.copyWith(streamUrl: updated, transcoded: transcoded);
  }

  void _openPlayerDirect(PlayerArgs rawArgs) {
    ref.read(playerOverlayActiveProvider.notifier).state = true;
    final args = _applyProxyPlayback(rawArgs);
    unawaited(_systemUiPolicy.applyPlayer());

    if (_playerOrchestrator != null) {
      // A player is already open (skip-previous/skip-next, or the up-next
      // overlay swapping episodes) - reuse its orchestrator/session rather
      // than building a new one. PlayerScreen's key is unchanged, so the
      // framework updates the existing State via didUpdateWidget instead of
      // disposing it, keeping exactly one native player instance alive for
      // the whole session. Deliberately do NOT re-capture _focusBeforePlayer
      // here: primary focus is inside the player now, so it'd null out the
      // real pre-player node (the originating card) and lose the restore
      // target for when the session finally closes.
      // Picked from the app while the player floats: it comes back full
      // screen with the new item, and closing returns to what was picked.
      if (_playerMinimized) _rememberFocusBeforePlayer();
      setState(() {
        if (args.type != 'live') {
          // Picked while a live channel floats: the stream is no longer the
          // guide preview's (nothing to give back to it on close) and no
          // channel is playing (CarPlay and Android Auto compare against it).
          // _openChannel sets the channel before a live pick gets here.
          _playerLease = null;
          _playerLeaseAdoptBack = null;
          _playerLiveChannel = null;
        }
        _playerArgs = args;
        _playerHasFailed = false;
        _playerNativePlaneActive = _playerOrchestrator!.isNativePlaneActive;
        _playerMinimized = false;
      });
      ref.read(playerMinimizedProvider.notifier).state = false;
      _syncFloatingSlot();
      _closePagesAboveShell();
      return;
    }

    // Save the focused node so we can restore it precisely after the player
    // closes. _contentFocusNode.requestFocus() alone is unreliable: when
    // PlayerScreen disposes _screenFocusNode, Flutter's _willDisposeFocusNode
    // calls requestFocusWithin() on the root scope, which finds the FIRST
    // focusable in the tree (often the initial route, not the current one)
    // and corrupts _contentFocusNode._focusedChild before our postFrameCallback
    // gets a chance to run.
    final focus = FocusManager.instance.primaryFocus;
    _focusBeforePlayer = _isInContentScope(focus) ? focus : null;

    _playerSessionId += 1;
    _playerReleasesOnDispose = true;
    final newOrch =
        _playerLease?.orchestrator ??
        widget.playbackOrchestratorBuilder?.call() ??
        buildPlaybackOrchestrator(
          streamSessionGateway: ref.read(streamSessionGatewayProvider),
        );
    setState(() {
      _playerArgs = args;
      _playerOrchestrator = newOrch;
      _playerNativePlaneActive = newOrch.isNativePlaneActive;
      _playerHasFailed = false;
    });
    _playerNativePlaneSub = newOrch.onNativePlaneCompositionChanged.listen((
      active,
    ) {
      if (!mounted || !identical(_playerOrchestrator, newOrch)) return;
      if (_playerNativePlaneActive == active) return;
      setState(() => _playerNativePlaneActive = active);
      _syncFloatingSlot();
    });
  }

  bool _isInContentScope(FocusNode? node) {
    var current = node;
    while (current != null) {
      if (current == _contentFocusNode) return true;
      current = current.parent;
    }
    return false;
  }

  /// Where focus goes back to when a floating player returns full screen and
  /// then closes: the content focused now, or (from the sidebar's Now
  /// Playing entry) the content focused last.
  void _rememberFocusBeforePlayer() {
    final focus = FocusManager.instance.primaryFocus;
    _focusBeforePlayer = _isInContentScope(focus)
        ? focus
        : _contentFocusNode.focusedChild;
  }

  /// iOS/Android phones and tablets (not Android TV or mobile web), which
  /// get no floating player and rely on the system PiP instead.
  bool get _isNativeMobile =>
      !HostPlatform.isWeb && isTouchDeviceType(widget.deviceType);

  /// Shrinks the full-screen player to a floating window over the app, still
  /// playing, and hands focus back to where it was before the player opened.
  void _minimizePlayer() {
    if (_playerArgs == null ||
        _playerOrchestrator == null ||
        _playerMinimized ||
        _playerHasFailed) {
      return;
    }
    final savedFocus = _focusBeforePlayer;
    _focusBeforePlayer = null;
    setState(() => _playerMinimized = true);
    _syncFloatingSlot();
    ref.read(playerMinimizedProvider.notifier).state = true;
    unawaited(_systemUiPolicy.applyBrowsing());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_playerMinimized) return;
      if (savedFocus != null && savedFocus.canRequestFocus) {
        savedFocus.requestFocus();
      } else {
        _contentFocusNode.requestFocus();
      }
    });
  }

  /// Brings the floating player back full screen. PlayerScreen takes focus
  /// itself once it is no longer excluded from it.
  void _expandPlayer() {
    if (!_playerMinimized) return;
    _rememberFocusBeforePlayer();
    // Full screen, the player is back in AppShell's own Stack, beneath any
    // page pushed over the shell, so those go (as Play on them does).
    _closePagesAboveShell();
    setState(() {
      _playerMinimized = false;
      _sidebarActive = false;
    });
    ref.read(playerMinimizedProvider.notifier).state = false;
    _syncFloatingSlot();
    unawaited(_systemUiPolicy.applyPlayer());
  }

  /// Whether the floating player is drawn by the FloatingPlayerHost above
  /// the Navigator rather than in AppShell's own Stack. Not for a native
  /// plane (Linux Wayland): its see-through hole only clears paint in the
  /// layer it's drawn in, which the host's isn't.
  bool get _floatsInHost =>
      _playerMinimized &&
      _playerArgs != null &&
      _floatingSlot.hasHost &&
      !_playerNativePlaneActive;

  /// Hands the floating player to the host, or takes it back. Called right
  /// after the setState that changes [_floatsInHost], so both rebuild in the
  /// same frame and the player moves rather than being remounted.
  void _syncFloatingSlot() {
    _floatingSlot.place(_floatsInHost ? _buildFloatingPlayerLayer : null);
  }

  /// Pops the pages pushed over the shell in the root Navigator (VOD/Series
  /// details and the like).
  void _closePagesAboveShell() {
    final shellRoute = _shellRoute;
    if (shellRoute == null || shellRoute.isCurrent || !shellRoute.isActive) {
      return;
    }
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => identical(route, shellRoute));
  }

  /// Stops the floating player.
  void _closeFloatingPlayer() {
    if (_playerMinimized) unawaited(_closePlayer());
  }

  /// Expand or Close for the floating player, from a long press on it or on
  /// the sidebar's Now Playing entry.
  Future<void> _showFloatingPlayerMenu() async {
    final args = _playerArgs;
    if (!_playerMinimized || args == null) return;
    final l = AppLocalizations.of(context);
    final action = await showAppDialog<_FloatingPlayerAction>(
      context: context,
      builder: (dialogContext) => AppMenuDialog(
        title: Text(args.title.isEmpty ? l.navNowPlaying : args.title),
        children: [
          AppMenuOption(
            icon: Icons.open_in_full_rounded,
            label: l.playerExpand,
            autofocus: true,
            onTap: () => Navigator.of(
              dialogContext,
            ).pop(_FloatingPlayerAction.expand),
          ),
          AppMenuOption(
            icon: Icons.close_rounded,
            label: l.close,
            onTap: () => Navigator.of(
              dialogContext,
            ).pop(_FloatingPlayerAction.close),
          ),
        ],
      ),
    );
    if (!mounted || !_playerMinimized || !identical(args, _playerArgs)) return;
    switch (action) {
      case _FloatingPlayerAction.expand:
        _expandPlayer();
      case _FloatingPlayerAction.close:
        _closeFloatingPlayer();
      case null:
        break;
    }
  }

  Future<void> _closePlayer() async {
    final orch = _playerOrchestrator;
    final args = _playerArgs;
    final lease = _playerLease;
    final adoptBack = _playerLeaseAdoptBack;
    final liveChannel = _playerLiveChannel;
    final nativePlaneSub = _playerNativePlaneSub;
    final savedFocus = _focusBeforePlayer;
    // Floating, focus is already out in the app, wherever the user took it.
    final wasMinimized = _playerMinimized;
    _focusBeforePlayer = null;
    if (args?.type == 'series' || args?.type == 'vod') {
      // A finished episode only turns into its "up next" on the server.
      unawaited(_appState.refreshRecentlyWatched());
    }
    if (!wasMinimized &&
        lease != null &&
        adoptBack != null &&
        orch != null &&
        identical(orch, lease.orchestrator) &&
        args?.type == 'live' &&
        !_playerHasFailed) {
      // Back on the guide the player came from: give it back to the
      // preview, still playing (on whatever channel it zapped to). The
      // preview takes the native view in the same frame the setState in
      // _finishClosePlayer drops it, so nothing awaits in between.
      _playerReleasesOnDispose = false;
      if (adoptBack(lease.withChannel(liveChannel ?? lease.channel))) {
        unawaited(orch.setAllowDisplayModeChanges(false));
        unawaited(_systemUiPolicy.applyBrowsing());
        _finishClosePlayer(
          nativePlaneSub: nativePlaneSub,
          savedFocus: savedFocus,
        );
        return;
      }
      _playerReleasesOnDispose = true;
    }
    // A floating player was stopped on purpose: the guide's preview doesn't
    // pick its channel back up.
    if (!wasMinimized &&
        lease != null &&
        liveChannel != null &&
        !_playerHasFailed) {
      // The preview couldn't take the player back right now: fall back to
      // resuming this channel in it once the player is gone, as for a
      // player that never came from the preview.
      ref.read(epgPreviewHandoffProvider.notifier).state = liveChannel;
    }
    final handoff = ref.read(epgPreviewHandoffProvider);
    if (!wasMinimized &&
        handoff != null &&
        args != null &&
        args.type == 'live' &&
        args.streamId == handoff.id) {
      // The guide's preview is about to reopen this same channel; keep its
      // proxy stream warm for it instead of stopping it.
      orch?.detachStreamSession();
    }
    unawaited(_systemUiPolicy.applyBrowsing());
    // Stop (and fully dispose) the active adapter BEFORE removing
    // PlayerScreen's native view (Texture/PlatformView) from the widget
    // tree, not after. This used to run in a postFrameCallback scheduled
    // *after* the tree-removing setState below, which raced against
    // Flutter tearing down the native platform view -- tvOS's mpv backend
    // hands mpv an unretained pointer to its video layer via `wid`, so a
    // platform view torn down before mpv had actually stopped touching it
    // was a use-after-free that crashed reliably on stop. Bounded with a
    // timeout: a hung backend dispose() must not leave the whole app stuck
    // unable to close the player.
    try {
      await orch?.dispose().timeout(const Duration(seconds: 3));
    } on TimeoutException {
      // Fall through and close anyway -- better to leak a not-fully-disposed
      // adapter than leave the user stuck on a dead player screen.
    } on Object catch (error) {
      // Likewise when the native player is already gone (the activity
      // closed under Android Auto, see didChangeAppLifecycleState).
      debugPrint('Player dispose failed: $error');
    }
    _finishClosePlayer(
      nativePlaneSub: nativePlaneSub,
      savedFocus: savedFocus,
      restoreFocus: !wasMinimized,
    );
  }

  /// The part of [_closePlayer] after its orchestrator is dealt with
  /// (disposed, or handed back to the EPG preview).
  void _finishClosePlayer({
    StreamSubscription<bool>? nativePlaneSub,
    FocusNode? savedFocus,
    bool restoreFocus = true,
  }) {
    // Only after native teardown, so a listener can start its own player
    // (the EPG preview) without two native players alive at once.
    ref.read(playerOverlayActiveProvider.notifier).state = false;
    ref.read(playerMinimizedProvider.notifier).state = false;
    // The sidebar's Now Playing entry is about to go with the player.
    final nowPlayingFocused = _nowPlayingFocusNode.hasFocus;
    nativePlaneSub?.cancel().ignore();
    if (!mounted) return;
    if (_playerInPictureInPicture &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      // Closed while watching in picture-in-picture in the background: the
      // app is no longer in use.
      _appState.parentalControls.lock();
    }
    _playerInPictureInPicture = false;
    setState(() {
      _playerArgs = null;
      _playerOrchestrator = null;
      // Cleared only now, with PlayerScreen leaving the tree: until then its
      // native view must keep the lease's key, or a rebuild mid-dispose
      // would recreate the view under a player still tearing down.
      _playerSurfaceKey = null;
      _playerLease = null;
      _playerLeaseAdoptBack = null;
      _playerLiveChannel = null;
      _playerNativePlaneSub = null;
      _playerNativePlaneActive = false;
      _playerHasFailed = false;
      _playerModalDialogVisible = false;
      _playerMinimized = false;
    });
    _syncFloatingSlot();
    _playerChannelContext = ListChannelContext.empty;
    if (nowPlayingFocused) {
      _activateSidebar();
      return;
    }
    if (!restoreFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (savedFocus != null && savedFocus.canRequestFocus) {
        savedFocus.requestFocus();
      } else {
        _contentFocusNode.requestFocus();
      }
    });
  }

  bool _handleBackPress() {
    if (_playerArgs != null && !_playerMinimized) {
      // The player decides: an open OSD is hidden first, and only a Back
      // with nothing left to dismiss closes it (via its onClose).
      if (!_playerBackController.handleBack()) unawaited(_closePlayer());
      return true;
    }

    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
      return true;
    }

    final route = RouteNames.mainRoutes[widget.navigationShell.currentIndex];
    final screenBackHandler = _contentBackHandlerByRoute[route];
    if (screenBackHandler != null && screenBackHandler()) {
      return true;
    }

    if (shouldUseSidebar(widget.deviceType) && !_sidebarActive) {
      _activateSidebar();
      return true;
    }

    // Nothing left to go back through: rather than leave the app with a
    // floating player still going, bring it back.
    if (_playerMinimized) {
      _expandPlayer();
      return true;
    }

    return false;
  }

  void _setPlayerModalDialogVisible(bool visible) {
    if (!mounted || _playerModalDialogVisible == visible) return;
    setState(() => _playerModalDialogVisible = visible);
  }

  bool _handleShortcutBack() {
    if (_isBackEcho(_BackSource.shortcut)) return true;
    if (_playerModalDialogVisible) {
      Navigator.of(context, rootNavigator: true).maybePop();
      return true;
    }
    if (_handleBackPress()) return true;
    if (_usesExplicitBackExit) return _handleRootBack();
    // Nothing to do here: leave the key unhandled so the platform falls back
    // to popRoute (tvOS sends it on Menu release only when no handler took
    // the key), and clear the echo stamp so that popRoute is not dropped.
    _lastBackSource = null;
    return false;
  }

  void _openChannel(Channel channel) {
    _playerLiveChannel = channel;
    unawaited(_openPlayer(context, PlayerArgs.liveChannel(channel)));
  }

  /// A followed team's live game picked in the player. Channel up and down
  /// then step through every channel, not the list the last one came from.
  void _openSportsChannel(Channel channel) {
    _setChannelContext(_allChannelsContext);
    _openChannel(channel);
  }

  LiveSportsScores _createSportsScores() => LiveSportsScores(
    service: ref.read(sportsServiceProvider),
    repository: ref.read(catalogRepositoryProvider),
    settings: _appState.sportsSettings,
    capability: () => _appState.sportsCapability,
  );

  /// Opens the EPG preview's playing channel full screen on the preview's
  /// own player (see [LiveTvScreen.onPreviewHandoff]). Synchronous: the
  /// preview has just stopped rendering the native view, and the player
  /// must mount it in this same frame.
  void _openPreviewHandoff(
    EpgPreviewLease lease,
    bool Function(EpgPreviewLease lease) adoptBack,
  ) {
    if (_playerOrchestrator != null) {
      // Can't happen from the guide: it's beneath a full-screen player, and
      // its preview is turned off while one floats (see LiveTvScreen). The
      // lease must still go somewhere: back where it came from.
      if (!adoptBack(lease)) unawaited(lease.orchestrator.dispose());
      return;
    }
    _playerLease = lease;
    _playerSurfaceKey = lease.surfaceKey;
    _playerLeaseAdoptBack = adoptBack;
    _playerLiveChannel = lease.channel;
    unawaited(lease.orchestrator.setAllowDisplayModeChanges(true));
    _openPlayerDirect(PlayerArgs.liveChannel(lease.channel));
  }

  // Stable tearoffs passed to PlayerScreen so PlaybackControls can offer
  // channel-up/channel-down without PlayerScreen needing to know about the
  // channel catalog itself.
  /// A channel picked on the CarPlay or Android Auto screen. It may arrive with the app in
  /// the background, where nothing builds until a frame is run.
  void _playCarPlayChannel(Channel channel, ChannelContext context) {
    _setChannelContext(context);
    // Already playing or opening it: Android hands the car's channel over
    // on every resume, and a resume can come twice in a row. A second open
    // while the first is still starting would replace that player.
    if (_playerLiveChannel?.id == channel.id && !_playerHasFailed) return;
    _openChannel(channel);
    runFrameIfBackgrounded();
  }

  /// Opens what an Android TV home screen card was picked for.
  void _openHomeScreenLaunch(HomeScreenLaunch launch) {
    if (!mounted) return;
    switch (launch) {
      case HomeScreenChannelLaunch(:final channel, :final context):
        _playCarPlayChannel(channel, context);
      case HomeScreenProgressLaunch(:final progress):
        // A card picked on the home screen opens over Home while its rows
        // are still loading, and their autofocus would take focus from a
        // resume dialog; Android expects the card to play anyway.
        unawaited(_openProgress(progress, playDirectly: true));
    }
  }

  void _onDeepLink(DeepLink link) => unawaited(_openDeepLink(link));

  /// Opens what an `m3utv://` link names. It may arrive at launch, before
  /// the source has booted, or with the app in the background.
  Future<void> _openDeepLink(DeepLink link) async {
    // Rapid links each resolve asynchronously; only the latest opens.
    final generation = ++_deepLinkGeneration;
    bool superseded() => !mounted || generation != _deepLinkGeneration;

    await _waitWhileAppState(() => _appState.isBootstrapping);
    if (superseded() || !_appState.isConfigured) return;
    var item = await _resolveDeepLink(link);
    if (item == null && !superseded() && _appState.isLoadingContent) {
      // First sync after sign-in: the catalog is still being written.
      await _waitWhileAppState(() => _appState.isLoadingContent);
      if (superseded()) return;
      item = await _resolveDeepLink(link);
    }
    if (!mounted || generation != _deepLinkGeneration) return;
    if (item == null) {
      final l = AppLocalizations.of(context);
      _enqueueNotificationToast(
        TvNotificationItem(
          id: 'deep-link-not-found-$link',
          channel: 'general',
          title: l.appDeepLinkNotFoundTitle,
          body: l.appDeepLinkNotFoundBody,
          status: 'warning',
        ),
      );
      runFrameIfBackgrounded();
      return;
    }

    final playing = _playerArgs;
    if (item is Channel &&
        playing?.type == 'live' &&
        _playerLiveChannel?.id == item.id &&
        !_playerHasFailed) {
      _expandPlayer();
      runFrameIfBackgrounded();
      return;
    }
    // Live to live reuses the open player, like channel up/down. Anything
    // else starts from a closed one.
    if (playing != null && !(item is Channel && playing.type == 'live')) {
      await _closePlayer();
      if (superseded()) return;
    }
    // Its players must not keep running beneath what opens now.
    await ref.read(openMultiviewProvider).close?.call();
    if (!mounted || superseded()) return;
    switch (item) {
      case Channel():
        // The list browsed last needn't hold this channel, and channel up
        // and down do nothing from outside their list.
        _setChannelContext(_allChannelsContext);
        _openChannel(item);
      case VodItem():
        _openPlayerFromActions(
          PlayerArgs(
            streamUrl: item.streamUrl,
            title: item.name,
            type: 'vod',
            streamId: item.id,
            metadata: <String, Object?>{
              'title': item.name,
              'container_extension': item.containerExtension,
              if (item.logoUrl != null) 'poster_url': item.logoUrl,
            },
          ),
        );
      case Series():
        _openSeries(item);
      case (:final String? title, :final List<Channel> channels):
        // Out of any page above the shell, which would cover Live TV.
        Navigator.of(
          context,
          rootNavigator: true,
        ).popUntil((route) => route.isFirst);
        ref.read(multiviewOpenRequestProvider.notifier).state = (
          title: title,
          channels: channels,
        );
        _navigateToRoute(RouteNames.liveTv);
    }
    runFrameIfBackgrounded();
  }

  Future<MultiviewOpenRequest?> _resolveMultiviewLink(
    MultiviewDeepLink link,
  ) async {
    if (!multiviewSupported ||
        !_appState.availableMainRoutes.contains(RouteNames.liveTv)) {
      return null;
    }
    final name = link.name;
    final saved = name == null
        ? null
        : await _appState.savedMultiviews.findByName(name);
    if (!mounted) return null;
    final available = await resolveMultiviewChannels(
      ref,
      saved?.channelIds ?? link.channelIds,
    );
    final channels = available.take(MultiviewController.maxStreams).toList();
    return channels.isEmpty ? null : (title: saved?.name, channels: channels);
  }

  Future<Object?> _resolveDeepLink(DeepLink link) {
    if (link is MultiviewDeepLink) return _resolveMultiviewLink(link);
    link as DeepLinkRequest;
    final catalog = _appState.catalogRepository;
    return switch (link.type) {
      DeepLinkContentType.live => catalog.activeItemById<Channel>(
        kind: kCatalogKindLive,
        id: link.id,
      ),
      DeepLinkContentType.vod => catalog.activeItemById<VodItem>(
        kind: kCatalogKindVod,
        id: link.id,
      ),
      DeepLinkContentType.series => catalog.activeItemById<Series>(
        kind: kCatalogKindSeries,
        id: link.id,
      ),
    };
  }

  /// Completes once [busy] is false, checked on each app state change.
  Future<void> _waitWhileAppState(bool Function() busy) {
    if (!busy()) return Future<void>.value();
    final done = Completer<void>();
    void check() {
      if (!busy() && !done.isCompleted) done.complete();
    }

    _appState.addListener(check);
    return done.future
        .timeout(const Duration(minutes: 2), onTimeout: () {})
        .whenComplete(() => _appState.removeListener(check));
  }

  void _openNextChannel() => unawaited(_switchChannel(1));
  void _openPreviousChannel() => unawaited(_switchChannel(-1));

  // Set by feature screens right before they call onChannelSelect, so
  // skip-previous/skip-next in the player can stay within the filtered view
  // (category, favorites, search) the user was browsing.
  void _setChannelContext(ChannelContext context) {
    _playerChannelContext = context;
  }

  /// Every live channel, for when no narrower context applies. Kept across
  /// presses so its row hint carries over.
  late final ChannelContext _allChannelsContext = CatalogChannelContext(
    repository: ref.read(catalogRepositoryProvider),
    length: 0,
  );

  Future<void> _switchChannel(int direction) async {
    final args = _playerArgs;
    final streamId = args?.streamId;
    if (args == null || args.type != 'live' || streamId == null) return;
    // A context of exactly one channel (e.g. the On Now rail's set of
    // channels airing the searched show) can't skip anywhere - fall back to
    // the full channel list rather than silently no-op.
    final channels = _playerChannelContext.length > 1
        ? _playerChannelContext
        : _allChannelsContext;
    // Rapid presses each resolve asynchronously; only the latest opens.
    final generation = ++_channelSwitchGeneration;
    final next = await channels.neighbour(streamId, direction);
    if (!mounted ||
        next == null ||
        generation != _channelSwitchGeneration ||
        !identical(args, _playerArgs)) {
      return;
    }
    _openChannel(next);
    // Lock screen/notification skips arrive with the app in the background,
    // where the player would only pick the new channel up on return.
    runFrameIfBackgrounded();
  }

  Future<void> _handleRecordButtonTap(EpgProgram program) async {
    final args = _playerArgs;
    final streamId = args?.streamId;
    if (args == null || args.type != 'live' || streamId == null) return;
    final channels = _playerChannelContext.length > 0
        ? _playerChannelContext
        : _allChannelsContext;
    final channel = await channels.byId(streamId);
    if (!mounted || channel == null || !identical(args, _playerArgs)) return;

    final activeRecording = _appState.allDvrRecordings.firstWhereOrNull(
      (r) => r.channelId == channel.id && r.isInProgress,
    );
    if (activeRecording != null) {
      await _confirmStopRecording(context, activeRecording);
      return;
    }
    // The channel's red dot may be showing from a stale or optimistic state
    // while the full recording row hasn't landed locally (missed push, poll
    // not yet ticked). Fetch the authoritative list once - if the server has
    // it in-progress, show the stop options instead of "being scheduled".
    if (_appState.recordingChannelIds.contains(channel.id)) {
      await _appState.refreshDvrRecordings();
      if (!mounted) return;
      final refreshed = _appState.allDvrRecordings.firstWhereOrNull(
        (r) => r.channelId == channel.id && r.isInProgress,
      );
      if (refreshed != null) {
        await _confirmStopRecording(context, refreshed);
        return;
      }
    }
    // The channel may already be in recordingChannelIds (optimistic
    // update) while the full recording object hasn't landed in
    // dvrRecordings yet - don't try to schedule a duplicate.
    if (_appState.recordingChannelIds.contains(channel.id)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).appRecordingScheduling),
        ),
      );
      return;
    }
    await _scheduleDvr(context, channel, program);
  }

  /// Same choice offered on the Recordings screen for an in-progress
  /// recording (see DvrRecordingsScreen._confirmCancel): keep the footage
  /// captured so far, or cancel and delete it outright.
  Future<void> _confirmStopRecording(
    BuildContext context,
    DvrRecording recording,
  ) async {
    _setPlayerModalDialogVisible(true);
    try {
      await confirmStopOrDeleteRecording(
        context,
        recording: recording,
        onCancel: _appState.cancelDvrRecording,
        onCancelAndDelete: _dvrActions.cancelAndDeleteRecording,
      );
    } finally {
      _setPlayerModalDialogVisible(false);
    }
  }

  void _openCatchupProgram(Channel channel, EpgProgram program) {
    if (_appState.sourceType != AppSourceType.xtream) {
      _openChannel(channel);
      return;
    }
    final duration = program.end.difference(program.start);
    final streamUrl = _appState.xtreamService.getCatchupStreamUrl(
      channel.id,
      program.start,
      duration,
    );
    unawaited(
      _openPlayer(
        context,
        PlayerArgs(
          streamUrl: streamUrl,
          title: '${channel.name} - ${program.displayTitle}',
          type: 'catchup',
          streamId: channel.id,
          startPosition: 0,
          epgChannelId: channel.epgChannelId ?? channel.tvgName ?? channel.name,
          headers: channel.headers,
          metadata: <String, Object?>{
            'catchup': true,
            'program_title': program.displayTitle,
            'program_start': program.start.toIso8601String(),
            'program_end': program.end.toIso8601String(),
          },
        ),
      ),
    );
  }

  Future<void> _scheduleDvr(
    BuildContext context,
    Channel channel,
    EpgProgram program,
  ) {
    return scheduleDvrWithFeedback(
      context,
      schedule: () => _appState.scheduleDvrAiring(
        channelId: channel.id,
        title: program.displayTitle,
        startTime: program.start,
        endTime: program.end,
      ),
      title: program.displayTitle,
    );
  }

  /// Pushes a detail route. When [fullScreen] is true, the sidebar-hide
  /// transition is tied directly to this call's own push/pop - flipped
  /// synchronously right before `context.push` and unwound in `finally`
  /// once that same push's route is gone - rather than to the pushed
  /// widget's own init/dispose lifecycle. A widget can only announce itself
  /// after it already exists, which is inherently a frame (or more) behind
  /// the moment navigation was requested; doing it here instead means the
  /// AppShell layout animation and the route's own transition start on the
  /// same frame in both directions, which is what makes it read as one
  /// smooth motion instead of a layout snap partway through the slide.
  Future<void> _pushDetail(
    String path, {
    Object? extra,
    bool fullScreen = false,
  }) async {
    await Future<void>.microtask(() {});
    final savedFocus = FocusManager.instance.primaryFocus;
    if (fullScreen) {
      setState(() => _fullScreenDetailDepth++);
    }
    try {
      // ignore: use_build_context_synchronously
      await context.push(path, extra: extra);
    } finally {
      if (fullScreen && mounted) {
        setState(() => _fullScreenDetailDepth--);
      }
    }
    if (mounted) {
      if (savedFocus != null && savedFocus.canRequestFocus) {
        savedFocus.requestFocus();
      } else {
        _contentFocusNode.requestFocus();
      }
    }
  }

  /// Exposed via a `GlobalKey<AppShellState>` (see go_router_config.dart) to
  /// the top-level VOD/Series detail routes, which push into the root
  /// Navigator rather than the branch Navigator `ContentActions` is scoped
  /// to - the whole point of those routes being top-level is that they cover
  /// the sidebar by painting above AppShell entirely, so AppShell is a
  /// sibling from there, not an ancestor, and InheritedWidget lookup can't
  /// reach it. A fresh instance each call, mirroring [ContentActions]'s own
  /// `updateShouldNotify` contract even though nothing here rebuilds off it.
  AppShellActions get actionsForTopLevelRoutes => AppShellActions(
    appState: _appState,
    onOpenPlayer: _openPlayerFromActions,
    onVodSelect: _openVod,
    onSeriesSelect: _openSeries,
    onMarkEpisodeWatched: _markEpisodeWatched,
    onRecordSeries: _dvrActions.createSeriesRule,
    onDeleteSeriesRule: _dvrActions.deleteSeriesRule,
    onScheduleEpisode: _dvrActions.scheduleAiring,
    onScheduleEpisodes: _dvrActions.scheduleAirings,
  );

  /// Same `GlobalKey` reach-through as [actionsForTopLevelRoutes], for
  /// Escape/GoBack presses on a top-level route. A single Android TV hardware
  /// Back is delivered on two separate paths - a key event, handled via
  /// `Shortcuts`/`Actions` wherever focus is, and the platform `popRoute`
  /// message, always delivered here via [WidgetsBindingObserver] regardless
  /// of focus - and [_isBackEcho] dedupes the pair by tracking which path
  /// handled the *last* one. A top-level route doing its own independent pop
  /// on the key-event path (rather than calling through this) would never
  /// update that shared state, so the platform message's echo goes
  /// undetected and falls through to activating the sidebar as a second,
  /// spurious back press.
  bool handleBackFromTopLevelRoute() => _handleShortcutBack();

  void _openVod(VodItem item) {
    // No `fullScreen: true` - the VOD details route is top-level (see
    // go_router_config.dart), so it already covers the whole screen by
    // painting above AppShell in the root Navigator. Flipping the
    // sidebar-hide flag here would relayout AppShell for nothing visible,
    // since this push already covers it entirely.
    unawaited(_pushDetail(RouteNames.vodDetailsFor(item.id), extra: item));
  }

  void _openRequestResult(ContentRequestSearchResult result) {
    unawaited(
      _pushDetail(
        RouteNames.requestsDetailsFor(
          result.integrationId,
          result.type,
          result.externalId,
        ),
        extra: result,
      ),
    );
  }

  void _openSeries(Series series) {
    // See _openVod - the series details route is top-level too.
    unawaited(
      _pushDetail(RouteNames.seriesDetailsFor(series.id), extra: series),
    );
  }

  void _openAioStreamsItem(AIOStreamsItem item, int integrationId) {
    // See _openVod - the AIOStreams details route is top-level too.
    unawaited(
      _pushDetail(
        RouteNames.aiostreamsDetailsFor(integrationId, item.type, item.id),
        extra: item,
      ),
    );
  }

  /// Marks a single series episode watched / unwatched for the active viewer.
  /// "Unwatched" zeroes the progress row (position 0, not completed) rather
  /// than deleting it - the Xtream API has no delete verb, and a zeroed row
  /// reads as unwatched everywhere (Continue Watching filters it out, the
  /// series detail no longer counts it as finished).
  /// Returns true when the change was fully persisted. The local resume store
  /// and in-memory list are always updated (offline-friendly); the boolean
  /// only reflects whether the server write also landed, so a "mark season"
  /// caller can tell the user if some episodes did not sync.
  Future<bool> _markEpisodeWatched({
    required int streamId,
    required int seriesId,
    required int seasonNumber,
    required int episodeNumber,
    int? durationSeconds,
    String? seriesName,
    String? episodeTitle,
    required bool watched,
  }) async {
    final viewer = _appState.activeViewer;
    if (viewer == null) return false;
    final progress = Progress(
      viewerId: viewer.ulid,
      contentType: ContentType.episode,
      streamId: streamId,
      positionSeconds: watched ? (durationSeconds ?? 0) : 0,
      durationSeconds: durationSeconds,
      completed: watched,
      seriesId: seriesId,
      seasonNumber: seasonNumber,
      episodeNumber: episodeNumber,
      seriesName: seriesName,
      episodeTitle: episodeTitle,
    );
    var serverOk = true;
    if (_appState.sourceType == AppSourceType.xtream) {
      try {
        await _appState.xtreamService.updateProgress(progress);
      } on Object {
        serverOk = false;
      }
    }
    await _appState.resumeService.save(progress);
    if (mounted) {
      _appState.updateProgressEntry(progress);
      unawaited(_appState.refreshRecentlyWatched());
    }
    return serverOk;
  }

  /// Flips an existing Continue Watching entry (VOD or series episode) to
  /// watched or unwatched from the resume dialog. "Unwatched" zeroes the row
  /// (position 0, not completed); "watched" completes it at its full runtime.
  /// Either way the title drops out of Continue Watching, and for a series the
  /// next episode surfaces as "up next" once the refresh below lands. Server write
  /// is best-effort - the local resume store and in-memory list always update,
  /// and a missed server write self-heals on the next successful sync.
  Future<void> _setWatchState(
    Progress progress, {
    required bool watched,
    required String message,
  }) async {
    final updated = Progress(
      viewerId: progress.viewerId,
      contentType: progress.contentType,
      streamId: progress.streamId,
      positionSeconds: watched
          ? (progress.durationSeconds ?? progress.positionSeconds)
          : 0,
      durationSeconds: progress.durationSeconds,
      completed: watched,
      seriesId: progress.seriesId,
      seasonNumber: progress.seasonNumber,
      episodeNumber: progress.episodeNumber,
      title: progress.title,
      episodeTitle: progress.episodeTitle,
      seriesName: progress.seriesName,
      thumbnailUrl: progress.thumbnailUrl,
      backdropUrl: progress.backdropUrl,
      rating: progress.rating,
      runtime: progress.runtime,
      tmdbId: progress.tmdbId,
      plot: progress.plot,
      genre: progress.genre,
      year: progress.year,
      aioItemId: progress.aioItemId,
      aioIntegrationId: progress.aioIntegrationId,
    );
    if (_appState.sourceType == AppSourceType.xtream) {
      try {
        await _appState.xtreamService.updateProgress(updated);
      } on Object {
        // Ignored - local state below still updates.
      }
    }
    await _appState.resumeService.save(updated);
    if (!mounted) return;
    _appState.updateProgressEntry(updated);
    unawaited(_appState.refreshRecentlyWatched());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openAioSearch() {
    unawaited(
      _pushDetail(RouteNames.aiostreamsSearchPath, fullScreen: true),
    );
  }

  void _openAioCatalog(AIOStreamsCatalog catalog, int integrationId) {
    unawaited(
      _pushDetail(
        RouteNames.aiostreamsCatalogFor(
          integrationId,
          catalog.type,
          catalog.id,
        ),
        extra: catalog,
        fullScreen: true,
      ),
    );
  }

  void _openShow(EpgShow show) {
    // No `fullScreen: true` - the show details route is top-level too (see
    // _openVod), so it already covers the whole screen by painting above
    // AppShell in the root Navigator.
    unawaited(
      _pushDetail(RouteNames.showDetailsFor(show.normalizedTitle), extra: show),
    );
  }

  /// Lets a descendant enter/exit the same immersive full-screen state as
  /// `_pushDetail(fullScreen: true)` (sidebar and bottom nav hidden) without
  /// going through a go_router push itself. Live TV and Sports use it around
  /// Multiview, which opens via a plain `Navigator.push`. Multiview starts
  /// its own players, so a floating one is fully torn down before this
  /// completes (see EpgPreviewPlayerController).
  Future<void> _enterFullScreenDetail() async {
    setState(() => _fullScreenDetailDepth++);
    if (_playerMinimized) await _closePlayer();
  }

  void _exitFullScreenDetail() {
    if (mounted) setState(() => _fullScreenDetailDepth--);
  }

  /// Plays a Continue Watching entry. [playDirectly] (a home screen card,
  /// which Android expects to resume) skips the resume and Up Next choices:
  /// a partly watched item resumes where it was left, an Up Next episode
  /// starts.
  Future<void> _openProgress(
    Progress progress, {
    bool playDirectly = false,
  }) async {
    final resumeAt = playDirectly && progress.positionSeconds >= 30
        ? progress.positionSeconds.toDouble()
        : null;
    if (progress.contentType == ContentType.vod) {
      final item = await _appState.catalogRepository.activeItemById<VodItem>(
        kind: kCatalogKindVod,
        id: progress.streamId,
      );
      if (item != null && mounted) {
        unawaited(
          _openPlayer(
            context,
            PlayerArgs(
              streamUrl: item.streamUrl,
              title: progress.title ?? item.name,
              type: 'vod',
              streamId: item.id,
              startPosition: resumeAt,
              metadata: <String, Object?>{
                'container_extension': item.containerExtension,
                if (progress.backdropUrl != null)
                  'backdrop_url': progress.backdropUrl,
                if (progress.thumbnailUrl != null)
                  'thumbnail_url': progress.thumbnailUrl,
                if (item.logoUrl != null) 'poster_url': item.logoUrl,
                if (progress.rating != null) 'rating': progress.rating,
                if (progress.runtime != null) 'duration': progress.runtime,
              },
            ),
          ),
        );
      } else if (mounted) {
        _reportProgressUnavailable(progress);
      }
      return;
    }

    if (progress.contentType == ContentType.episode &&
        progress.seriesId != null) {
      final series = await _appState.catalogRepository.activeItemById<Series>(
        kind: kCatalogKindSeries,
        id: progress.seriesId!,
      );
      if (series != null && mounted) {
        if (progress.upNext && !playDirectly) {
          // Nothing to resume, but the viewer may want to skip this episode:
          // marking it watched surfaces the one after it as "up next".
          final l = AppLocalizations.of(context);
          final season = progress.seasonNumber;
          final episode = progress.episodeNumber;
          final choice = await showUpNextModal(
            context,
            title: season != null && episode != null
                ? '${progress.seriesName ?? series.name} - S${season}E$episode'
                : progress.episodeTitle ?? series.name,
          );
          if (choice == null || !mounted) return;
          if (choice.action == ResumeAction.markWatched) {
            await _setWatchState(
              progress,
              watched: true,
              message: l.seriesMarkedWatched,
            );
            return;
          }
        }
        if (!mounted) return;
        final streamUrl = _appState.xtreamService.getSeriesStreamUrl(
          progress.streamId.toString(),
        );
        unawaited(
          _openPlayer(
            context,
            PlayerArgs(
              streamUrl: streamUrl,
              title: progress.episodeTitle ?? series.name,
              type: 'series',
              streamId: progress.streamId,
              seriesId: progress.seriesId,
              seasonNumber: progress.seasonNumber,
              startPosition: resumeAt,
              metadata: <String, Object?>{
                if (series.tmdbId != null) 'tmdb_id': series.tmdbId,
                if (series.year != null) 'year': series.year,
                if (series.coverUrl != null) 'poster_url': series.coverUrl,
                if (series.backdropUrl != null)
                  'backdrop_url': series.backdropUrl,
                'series_name': progress.seriesName ?? series.name,
                if (progress.episodeNumber != null)
                  'episode_number': progress.episodeNumber,
                if (progress.seasonNumber != null)
                  'season_number': progress.seasonNumber,
                if (progress.episodeTitle != null)
                  'episode_title': progress.episodeTitle,
              },
            ),
          ),
        );
      } else if (mounted) {
        _reportProgressUnavailable(progress);
      }
    }
  }

  /// Surfaces a Continue Watching tap that resolved to nothing (its catalog
  /// entry is gone - e.g. a media-server library flush regenerated ids) and
  /// prunes the dead entry so the card doesn't keep failing silently on every
  /// future tap.
  void _reportProgressUnavailable(Progress progress) {
    _appState.removeProgressEntry(progress);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).continueWatchingItemUnavailable,
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildTabScreen(String routeName) {
    return switch (routeName) {
      RouteNames.home => HomeScreen(
        onChannelSelect: _openChannel,
        onHandleTopLevelBack: handleBackFromTopLevelRoute,
        onChannelContextChanged: _setChannelContext,
        onVodSelect: _openVod,
        onSeriesSelect: _openSeries,
        onProgressSelect: _openProgress,
        onContinueWatchingMore: () => unawaited(
          _pushDetail(RouteNames.continueWatchingPath, fullScreen: true),
        ),
        onLiveTvMore: () => _navigateToRoute(RouteNames.liveTv),
        onSportsMore: () => _navigateToRoute(RouteNames.sports),
        onMoviesMore: () => _navigateToRoute(RouteNames.vod),
        onSeriesMore: () => _navigateToRoute(RouteNames.series),
        onCategoryMore: _openCategory,
        onRecordingsSelect: () => _navigateToRoute(RouteNames.dvr),
        onAioStreamsSelect: () => _navigateToRoute(RouteNames.aiostreams),
        onRequestsSelect: () => _navigateToRoute(RouteNames.requests),
        onAioStreamsItemSelect: _openAioStreamsItem,
        useSidebarLayout: shouldUseSidebar(widget.deviceType),
        onSidebarActivate: _activateSidebar,
        fetchVodInfo: _appState.xtreamService.getVodInfo,
      ),
      RouteNames.search => SearchScreen(
        onChannelSelect: _openChannel,
        onChannelContextChanged: _setChannelContext,
        onVodSelect: _openVod,
        onSeriesSelect: _openSeries,
        onSidebarActivate: _activateSidebar,
        onSearchShows: _dvrActions.searchEpgShows,
        onShowSelect: _openShow,
        onRecordingPlay: _openPlayerFromActions,
        onEnsureEpg: _appState.ensureEpgForChannels,
        useSidebarLayout: shouldUseSidebar(widget.deviceType),
        liveFavoritesService: _appState.favoritesService,
        vodFavoritesService: _appState.vodFavoritesService,
        seriesFavoritesService: _appState.seriesFavoritesService,
      ),
      RouteNames.liveTv => LiveTvScreen(
        favoritesService: _appState.favoritesService,
        viewSettingsService: _appState.viewSettingsService,
        useSidebarLayout: shouldUseSidebar(widget.deviceType),
        onChannelSelect: _openChannel,
        onChannelContextChanged: _setChannelContext,
        onCatchupProgramSelect: _openCatchupProgram,
        onSidebarActivate: _activateSidebar,
        onScheduleProgram: (channel, program) =>
            unawaited(_scheduleDvr(context, channel, program)),
        onEnsureEpg: _appState.ensureEpgForChannels,
        onCatchupEpgRequested: _appState.ensureCatchupEpgForChannel,
        onCancelRecording: (uuid) => _appState.cancelDvrRecording(uuid),
        onCancelAndDeleteRecording: _dvrActions.cancelAndDeleteRecording,
        onRecordSeries: (channel, program) => _dvrActions.createSeriesRule(
          channelId: channel.id,
          title: program.title,
        ),
        onEnterFullScreenDetail: _enterFullScreenDetail,
        onExitFullScreenDetail: _exitFullScreenDetail,
        onEntryFocusScopeReady: (node) =>
            _registerContentEntryFocus(RouteNames.liveTv, node),
        onBackHandlerReady: (handler) =>
            _registerContentBackHandler(RouteNames.liveTv, handler),
        onSearchShows: _dvrActions.searchEpgShows,
        onShowSelect: _openShow,
        onPreviewHandoff: _openPreviewHandoff,
      ),
      RouteNames.sports => SportsScreen(
        onChannelSelect: _openChannel,
        useSidebarLayout: shouldUseSidebar(widget.deviceType),
        onSidebarActivate: _activateSidebar,
        onEntryFocusScopeReady: (node) =>
            _registerContentEntryFocus(RouteNames.sports, node),
        onEnterFullScreenDetail: _enterFullScreenDetail,
        onExitFullScreenDetail: _exitFullScreenDetail,
        onHandleTopLevelBack: handleBackFromTopLevelRoute,
      ),
      RouteNames.vod => VodScreen(
        onVodSelect: _openVod,
        favoritesService: _appState.vodFavoritesService,
        onSidebarActivate: _activateSidebar,
        useSidebarLayout: shouldUseSidebar(widget.deviceType),
        onEntryFocusScopeReady: (node) =>
            _registerContentEntryFocus(RouteNames.vod, node),
        onBackHandlerReady: (handler) =>
            _registerContentBackHandler(RouteNames.vod, handler),
      ),
      RouteNames.series => SeriesScreen(
        onSeriesSelect: _openSeries,
        favoritesService: _appState.seriesFavoritesService,
        onSidebarActivate: _activateSidebar,
        useSidebarLayout: shouldUseSidebar(widget.deviceType),
        onEntryFocusScopeReady: (node) =>
            _registerContentEntryFocus(RouteNames.series, node),
        onBackHandlerReady: (handler) =>
            _registerContentBackHandler(RouteNames.series, handler),
      ),
      RouteNames.aiostreams => ListenableBuilder(
        listenable: _appState,
        builder: (_, _) => AIOStreamsHomeScreen(
          integrations: _appState.aiostreamsIntegrations,
          apiService: _appState.aiostreamsApiService,
          onItemSelect: _openAioStreamsItem,
          onPlay: _openPlayerFromActions,
          onSearchSelect: _openAioSearch,
          onCatalogSelect: _openAioCatalog,
          favoritesService: _appState.aioFavoritesService,
          progressList: _appState.progressList,
          onSidebarActivate: _activateSidebar,
          useSidebarLayout: shouldUseSidebar(widget.deviceType),
          viewSettingsService: _appState.viewSettingsService,
          onSetWatchState: (progress, {required watched}) => _setWatchState(
            progress,
            watched: watched,
            message: watched
                ? AppLocalizations.of(context).seriesMarkedWatched
                : AppLocalizations.of(context).playerProgressCleared,
          ),
        ),
      ),
      RouteNames.dvr => ListenableBuilder(
        listenable: _appState,
        builder: (_, _) {
          if (_appState.isBootstrapping) {
            return const Scaffold(
              body: Center(child: AppLoadingIndicator()),
            );
          }
          return DvrRecordingsScreen(
            recordings: _appState.dvrRecordings,
            isLoading: _appState.isLoadingContent,
            loadState: _appState.dvrRecordingsLoadState,
            onRetry: _appState.refreshDvrRecordings,
            isConfigured: _appState.isConfigured,
            useInlineRowActions: shouldUseSidebar(widget.deviceType),
            storageInfo: ref.watch(dvrStorageInfoProvider),
            onPlay: _openPlayerFromActions,
            onCancelRecording: (uuid) => _appState.cancelDvrRecording(uuid),
            onCancelAndDeleteRecording: _dvrActions.cancelAndDeleteRecording,
            onDeleteRecording: (uuid) => _appState.deleteDvrRecording(uuid),
            seriesRules: ref.watch(dvrSeriesRulesProvider),
            onDeleteSeriesRule: _dvrActions.deleteSeriesRule,
            onUpdateSeriesRule: _dvrActions.updateSeriesRule,
            onSearchShows: _dvrActions.searchEpgShows,
            onOpenShowDetail: _openShow,
            onHandleTopLevelBack: handleBackFromTopLevelRoute,
            onSidebarActivate: _activateSidebar,
          );
        },
      ),
      RouteNames.requests => ListenableBuilder(
        listenable: _appState,
        builder: (_, _) {
          if (_appState.isBootstrapping) {
            return const Scaffold(
              body: Center(child: AppLoadingIndicator()),
            );
          }
          return RequestScreen(
            key: ValueKey(_appState.mediaRequestOwner),
            isConfigured: _appState.isConfigured,
            onSearch: _appState.searchContentRequests,
            onResultSelect: _openRequestResult,
            onDismiss: _appState.dismissMediaRequest,
            onRefreshRequests: _appState.refreshMediaRequests,
            onSidebarActivate: _activateSidebar,
            useSidebarLayout: shouldUseSidebar(widget.deviceType),
            onEntryFocusScopeReady: (node) =>
                _registerContentEntryFocus(RouteNames.requests, node),
          );
        },
      ),
      RouteNames.notifications => NotificationsScreen(
        onMarkRead: _appState.markNotificationRead,
        onMarkAllRead: _appState.markAllNotificationsRead,
        onMarkAppUpdateRead: _appState.markAppUpdateRead,
        onSetChannels: _appState.setNotificationChannels,
      ),
      RouteNames.settings => ListenableBuilder(
        listenable: _appState,
        builder: (_, _) => SettingsScreen(
          authNotifier: _appState.authNotifier,
          deviceType: widget.deviceType,
          activeViewer: _appState.activeViewer,
          viewers: _appState.viewers,
          sourceLabel: _appState.sourceLabel,
          serverTimezone: _appState.serverTimezone,
          sourceError: _appState.error,
          isConfiguredOverride: _appState.isConfigured,
          traktService: _appState.traktService,
          simklService: _appState.simklService,
          mdblistService: _appState.mdblistService,
          onlineSubtitleSettings: _appState.onlineSubtitleSettings,
          devicePairingService: _appState.devicePairingService,
          // A saved playlist that is still stored opens at once, as a
          // switch does.
          onConnect: (credentials) async =>
              await _appState.switchToPlaylist(credentials) == null,
          onDisconnect: () => unawaited(_appState.disconnect()),
          onSwitchViewer: (viewer) => unawaited(_appState.switchViewer(viewer)),
          onCreateViewer: _appState.createViewer,
          onClearCache: (scope) =>
              unawaited(_appState.clearAndRefresh(scope: scope)),
          loadDiagnosticsHeader: () =>
              _appState.diagnosticsHeader(layout: widget.deviceType.name),
          onUploadLogs: _appState.isConfigured
              ? _appState.uploadDiagnosticLogs
              : null,
          onConnected: () => _navigateTo(0),
          locale: _appState.locale,
          onLocaleChanged: (locale) => unawaited(_appState.setLocale(locale)),
          viewSettingsService: _appState.viewSettingsService,
          proxyPlaybackSettings: _appState.proxyPlaybackSettings,
          comskipSettings: _appState.comskipSettings,
          introDbSettings: _appState.introDbSettings,
          onHandleTopLevelBack: handleBackFromTopLevelRoute,
          playlists: PlaylistManagement(
            service: _appState.savedPlaylists,
            onSwitch: _appState.switchToPlaylist,
            onRename: _appState.renamePlaylist,
            onRemove: _appState.removePlaylist,
          ),
          storage: StorageManagement(
            loadUsage: _appState.storageUsage,
            onClearPlaylist: _appState.clearPlaylistCache,
            onClear: (scope) => _appState.clearAndRefresh(scope: scope),
            cachedPlaylistLimit: () => _appState.cachedPlaylistLimit,
            cachedPlaylistLimitOptions:
                AppStateController.cachedPlaylistLimitOptions,
            onCachedPlaylistLimitChanged: _appState.setCachedPlaylistLimit,
            epgRefreshInterval: () => _appState.epgRefreshInterval,
            epgRefreshOptions: AppStateController.epgRefreshOptions,
            onEpgRefreshIntervalChanged: _appState.setEpgRefreshInterval,
          ),
          parentalControls: ParentalControlsManagement(
            controls: _appState.parentalControls,
            source: () => _appState.parentalControlsSource,
            categoriesOf: _appState.allCategoriesOf,
          ),
        ),
      ),
      _ => PlaceholderScreen(title: AppLocalizations.of(context).navHome),
    };
  }

  @override
  Widget build(BuildContext context) {
    // isConfigured triggers route recalculation on connect/disconnect.
    ref.watch(isConfiguredProvider);
    _shellRoute = ModalRoute.of(context);

    final routes = _mainRoutes;
    _syncSidebarFocusNodes(routes);
    final useSidebar = shouldUseSidebar(widget.deviceType);

    final contentShell = ContentActions(
      appState: _appState,
      onOpenPlayer: _openPlayerFromActions,
      onChannelSelect: _openChannel,
      onCatchupSelect: _openCatchupProgram,
      onVodSelect: _openVod,
      onSeriesSelect: _openSeries,
      onProgressSelect: _openProgress,
      onSidebarActivate: _activateSidebar,
      onRecordSeries: _dvrActions.createSeriesRule,
      onDeleteSeriesRule: _dvrActions.deleteSeriesRule,
      onScheduleEpisode: _dvrActions.scheduleAiring,
      onScheduleEpisodes: _dvrActions.scheduleAirings,
      onMarkEpisodeWatched: _markEpisodeWatched,
      onHandleTopLevelBack: handleBackFromTopLevelRoute,
      buildTabScreen: _buildTabScreen,
      child: FocusScope(
        node: _contentFocusNode,
        child: widget.navigationShell,
      ),
    );

    final shell = Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        LogicalKeySet(LogicalKeyboardKey.escape): const _BackIntent(),
        const DesktopBackspaceActivator(): const _BackIntent(),
        LogicalKeySet(LogicalKeyboardKey.goBack): const _BackIntent(),
        LogicalKeySet(LogicalKeyboardKey.contextMenu): const _MenuIntent(),
        LogicalKeySet(LogicalKeyboardKey.f1): const _MenuIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _BackIntent: _BackAction(_handleShortcutBack),
          _MenuIntent: _MenuAction(_activateSidebar),
        },
        child: Focus(
          autofocus: true,
          onKeyEvent: (node, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.arrowLeft &&
                useSidebar &&
                !_fullScreenDetailActive &&
                !_contentFocusNode.hasFocus) {
              _activateSidebar();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: useSidebar
              ? _buildTvLayout(contentShell, routes, _unreadCount)
              : _buildMobileLayout(contentShell, routes, _unreadCount),
        ),
      ),
    );
    final backAwareShell = NotificationListener<NavigationNotification>(
      onNotification: _handleNavigationNotification,
      child: PopScope<Object?>(
        canPop: _canSystemExit,
        child: BackButtonListener(
          onBackButtonPressed: _handleSystemBack,
          child: shell,
        ),
      ),
    );

    final args = _playerArgs;
    final orch = _playerOrchestrator;
    final playerOpen = args != null && orch != null;
    // Read again by _buildPlayerLayer; watched here so a change rebuilds.
    ref.watch(recordingChannelIdsProvider);
    final playerFloating = playerOpen && _playerMinimized;
    final playerLayer = _floatsInHost ? null : _buildPlayerLayer(context);
    if (_floatsInHost) {
      // Whatever rebuilt AppShell may change the floating player too.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _floatsInHost) _floatingSlot.refresh();
      });
    }
    final suppressBrowsingComposition =
        playerOpen &&
        !playerFloating &&
        _playerNativePlaneActive &&
        !_playerHasFailed;

    // The same Stack whether or not the player is open, so the browsing
    // shell is never reparented when it opens or closes: the EPG preview's
    // native video view moves between the shell and the player in that
    // same frame (see EpgPreviewPlayerController.lend).
    return NotificationToastOverlay(
      key: _toastKey,
      onNotificationTap: playerOpen && !playerFloating ? null : _onToastTap,
      onUserDismiss: _onToastUserDismiss,
      swipeToDismiss: isTouchDeviceType(widget.deviceType),
      child: Stack(
        children: [
          IgnorePointer(
            ignoring: suppressBrowsingComposition,
            child: ExcludeSemantics(
              excluding: suppressBrowsingComposition,
              child: Opacity(
                opacity: suppressBrowsingComposition ? 0 : 1,
                child: backAwareShell,
              ),
            ),
          ),
          // Under the player layer, so a floating player covers it rather
          // than the other way round.
          EpgSweepCompactIndicator(
            progress: _epgSweepIndicator.compactProgress,
            touch: isTouchDeviceType(widget.deviceType),
            hidden: playerOpen && !playerFloating,
          ),
          ?playerLayer,
        ],
      ),
    );
  }

  /// The player, full screen or floating: in AppShell's own Stack, or (while
  /// it floats, see [_floatsInHost]) in the FloatingPlayerHost above the
  /// Navigator. The same widgets either way, with [_playerFrameKey] moving
  /// them between the two without a remount.
  Widget? _buildPlayerLayer(BuildContext context) {
    final args = _playerArgs;
    final orch = _playerOrchestrator;
    if (args == null || orch == null) return null;
    final playerFloating = _playerMinimized;
    final useSidebar = shouldUseSidebar(widget.deviceType);
    final viewerId = _appState.activeViewer?.ulid ?? '';
    final recordingChannelIds = ref.read(recordingChannelIdsProvider);
    // Pointer and touch only: a TV remote reaches the floating player
    // through the sidebar's Now Playing entry instead.
    final floatingButtons = widget.deviceType == DeviceType.tv
        ? _FloatingButtons.none
        // Nothing may paint over an Android Hybrid Composition view (it can
        // be left black), so there they sit above the video instead.
        : HostPlatform.isAndroid
        ? _FloatingButtons.above
        : _FloatingButtons.overlay;
    return Positioned.fromRect(
      rect: playerFloating
          ? _floatingPlayerRect(
              MediaQuery.sizeOf(context),
              MediaQuery.paddingOf(context),
              clearBottomNav: !useSidebar && !_fullScreenDetailActive,
              buttonStripHeight: floatingButtons == _FloatingButtons.above
                  ? _PlayerFrame.buttonStripHeight
                  : 0,
            )
          : Offset.zero & MediaQuery.sizeOf(context),
      child: _PlayerFrame(
        key: _playerFrameKey,
        floating: playerFloating,
        buttons: floatingButtons,
        onExpand: _expandPlayer,
        onClose: _closeFloatingPlayer,
        onMenu: _showFloatingPlayerMenu,
        child:
            widget.playerRouteBuilder?.call(args) ??
            PlayerScreen(
              key: ValueKey(_playerSessionId),
              args: args,
              orchestrator: orch,
              adoptsPlayingSession: _playerLease != null,
              surfaceKey: _playerSurfaceKey,
              releasesOrchestratorOnDispose: () => _playerReleasesOnDispose,
              isHandheld:
                  widget.deviceType == DeviceType.phone ||
                  widget.deviceType == DeviceType.tablet,
              epgService: _appState.epgService,
              xtreamService: _appState.xtreamService,
              comskipSettings: _appState.comskipSettings,
              syncOffsetStore: _appState.syncOffsetStore,
              introDbSettings: _appState.introDbSettings,
              hasDvrFeature: _appState.hasDvrFeature,
              viewerId: viewerId,
              viewSettingsService: _appState.viewSettingsService,
              onLiveStreamEnded: args.type == 'live'
                  ? _handleLiveStreamEnded
                  : null,
              onNextChannel: args.type == 'live' ? _openNextChannel : null,
              createSportsScores:
                  args.type == 'live' && _appState.sportsCapability != null
                  ? _createSportsScores
                  : null,
              onSportsChannelSelect: args.type == 'live'
                  ? _openSportsChannel
                  : null,
              onPreviousChannel: args.type == 'live'
                  ? _openPreviousChannel
                  : null,
              onReplaceItem: args.type == 'series' || args.dvrWindow != null
                  ? _openPlayerDirect
                  : null,
              fetchDvrRecording: _appState.xtreamService.getDvrRecording,
              onRecordProgram: args.type == 'live' && _appState.hasDvrFeature
                  ? _handleRecordButtonTap
                  : null,
              onTrackDialogVisibilityChanged: _setPlayerModalDialogVisible,
              onPictureInPictureChanged: (active) =>
                  _playerInPictureInPicture = active,
              onPictureInPictureDismissedInBackground:
                  _onPictureInPictureDismissedInBackground,
              isRecordingCurrentChannel:
                  args.type == 'live' &&
                  recordingChannelIds.contains(args.streamId),
              progressReporter: (progress) {
                // Recordings resume from the DVR screen, not from Continue
                // Watching, so their position is only kept on the editor.
                if (progress.contentType == ContentType.dvrRecording) {
                  unawaited(
                    _appState.xtreamService
                        .reportPlaybackProgress(progress)
                        .catchError((_) => false),
                  );
                  return;
                }
                final aioLookupId = args.metadata['aio_item_id'] as String?;
                final existing = _appState.progressList.firstWhereOrNull(
                  (p) =>
                      p.contentType == progress.contentType &&
                      (p.contentType == ContentType.aiostreams
                          ? p.aioItemId == aioLookupId
                          : p.streamId == progress.streamId),
                );
                final toSave = Progress(
                  viewerId: progress.viewerId,
                  contentType: progress.contentType,
                  streamId: progress.streamId,
                  positionSeconds: progress.positionSeconds,
                  durationSeconds:
                      progress.durationSeconds ?? existing?.durationSeconds,
                  completed: progress.completed,
                  seriesId: progress.seriesId ?? existing?.seriesId,
                  seasonNumber:
                      progress.seasonNumber ??
                      (args.metadata['season_number'] as int?) ??
                      existing?.seasonNumber,
                  episodeNumber:
                      progress.episodeNumber ??
                      (args.metadata['episode_number'] as int?) ??
                      existing?.episodeNumber,
                  title:
                      progress.title ??
                      args.metadata['title'] as String? ??
                      args.title,
                  episodeTitle:
                      progress.episodeTitle ??
                      args.metadata['episode_title'] as String? ??
                      existing?.episodeTitle,
                  seriesName:
                      progress.seriesName ??
                      args.metadata['series_name'] as String? ??
                      existing?.seriesName,
                  thumbnailUrl:
                      progress.thumbnailUrl ??
                      args.metadata['thumbnail_url'] as String? ??
                      existing?.thumbnailUrl,
                  backdropUrl:
                      progress.backdropUrl ??
                      args.metadata['backdrop_url'] as String? ??
                      existing?.backdropUrl,
                  rating:
                      progress.rating ??
                      args.metadata['rating'] as String? ??
                      existing?.rating,
                  runtime:
                      progress.runtime ??
                      args.metadata['duration'] as String? ??
                      existing?.runtime,
                  plot:
                      progress.plot ??
                      args.metadata['plot'] as String? ??
                      existing?.plot,
                  genre: progress.genre ?? existing?.genre,
                  year:
                      progress.year ??
                      args.metadata['year'] as String? ??
                      existing?.year,
                );
                final aioItemId = args.metadata['aio_item_id'] as String?;
                final aioIntegrationId =
                    args.metadata['aio_integration_id'] as int?;
                final aioToSave = aioItemId != null
                    ? Progress(
                        viewerId: toSave.viewerId,
                        contentType: ContentType.aiostreams,
                        streamId: 0,
                        positionSeconds: toSave.positionSeconds,
                        durationSeconds: toSave.durationSeconds,
                        completed: toSave.completed,
                        seasonNumber: toSave.seasonNumber,
                        episodeNumber: toSave.episodeNumber,
                        title: toSave.title,
                        episodeTitle: toSave.episodeTitle,
                        thumbnailUrl: toSave.thumbnailUrl,
                        backdropUrl: toSave.backdropUrl,
                        rating: toSave.rating,
                        runtime: toSave.runtime,
                        plot: toSave.plot,
                        genre: toSave.genre,
                        year: toSave.year,
                        aioItemId: aioItemId,
                        aioIntegrationId: aioIntegrationId,
                      )
                    : null;
                if (aioToSave != null) {
                  if (_appState.sourceType == AppSourceType.xtream) {
                    unawaited(
                      _appState.xtreamService
                          .reportPlaybackProgress(aioToSave)
                          .catchError((_) => false),
                    );
                  }
                  unawaited(
                    _appState.resumeService.save(aioToSave).then((_) {
                      if (mounted) {
                        _appState.updateProgressEntry(aioToSave);
                      }
                    }),
                  );
                } else {
                  if (_appState.sourceType == AppSourceType.xtream) {
                    unawaited(
                      _appState.xtreamService
                          .reportPlaybackProgress(toSave)
                          .catchError((_) => false),
                    );
                  }
                  unawaited(
                    _appState.resumeService.save(toSave).then((_) {
                      if (mounted) {
                        _appState.updateProgressEntry(toSave);
                      }
                    }),
                  );
                }
              },
              watchHistoryServices: [
                _appState.simklService,
                _appState.traktService,
                _appState.mdblistService,
              ],
              onlineSubtitleService: _appState.onlineSubtitleService,
              onlineSubtitleSettings: _appState.onlineSubtitleSettings,
              onPlaybackFailure: () {
                if (!mounted) return;
                // Floating, the error screen isn't shown: just close.
                if (_playerMinimized) {
                  unawaited(_closePlayer());
                  return;
                }
                setState(() => _playerHasFailed = true);
                unawaited(_systemUiPolicy.applyBrowsing());
              },
              onClose: _closePlayer,
              // Phones and tablets use the system PiP instead: the floating
              // window is too small there and blocks auto-PiP while shown.
              onMinimize: _isNativeMobile ? null : _minimizePlayer,
              minimized: playerFloating,
              backController: _playerBackController,
              // Through the shared echo guard: the player handles the key
              // and the platform popRoute that follows it would otherwise
              // close the player right after the key hid its OSD.
              onBackKey: _handleShortcutBack,
            ),
      ),
    );
  }

  /// [_buildPlayerLayer] for the FloatingPlayerHost, which lays it out in a
  /// Stack of its own.
  Widget _buildFloatingPlayerLayer(BuildContext context) {
    if (!_floatsInHost) return const SizedBox.shrink();
    final layer = _buildPlayerLayer(context);
    return layer == null ? const SizedBox.shrink() : Stack(children: [layer]);
  }

  /// Where the floating player sits: the bottom-right corner, clear of the
  /// TV overscan margin, the system insets and (on phones) the bottom nav.
  /// [buttonStripHeight] is added above the video for its buttons.
  static Rect _floatingPlayerRect(
    Size screen,
    EdgeInsets safeArea, {
    required bool clearBottomNav,
    double buttonStripHeight = 0,
  }) {
    final compact = screen.shortestSide < 600;
    final width = (screen.width * (compact ? 0.5 : 0.28)).clamp(200.0, 560.0);
    final height = width * 9 / 16;
    final margin = (screen.width * 0.025).clamp(16.0, 48.0);
    final right = margin + safeArea.right;
    final bottom =
        margin +
        safeArea.bottom +
        (clearBottomNav ? kBottomNavigationBarHeight : 0);
    return Rect.fromLTWH(
      screen.width - right - width,
      screen.height - bottom - height - buttonStripHeight,
      width,
      height + buttonStripHeight,
    );
  }

  Widget _buildTvLayout(
    Widget contentShell,
    List<String> routes,
    int unreadCount,
  ) {
    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      removeBottom: true,
      removeLeft: true,
      removeRight: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 240 || constraints.maxHeight < 120) {
            return Scaffold(body: contentShell);
          }

          // Fullscreen has no titlebar or traffic lights to clear.
          final showMacTitlebar =
              _isMacDesktopWindow &&
              !DesktopFullscreenScope.isFullscreenOf(context);
          final macTitlebarInset = showMacTitlebar ? _kMacTitlebarInset : 0.0;
          final fullScreenDetail = _fullScreenDetailActive;
          final collapsedSidebarWidth =
              kSidebarRailInset * FontSizeScope.scaleOf(context);

          // The sidebar physically slides off-screen to the left and the
          // content pane's left edge animates out to meet it, both on the
          // same AnimatedPositioned duration/curve - timed to start the
          // instant `_pushDetail(..., fullScreen: true)` flips this state
          // (before the route push/pop even begins), so this motion and the
          // detail route's own slide transition (_slidePage in
          // go_router_config.dart) run concurrently as one movement instead
          // of a hard layout snap competing with an already-running page
          // transition.
          final sidebar = AnimatedPositioned(
            duration: _kFullScreenDetailTransition,
            curve: Curves.easeInOut,
            top: macTitlebarInset,
            // Clears the sidebar's widest (expanded, 200px) state regardless
            // of whether it was expanded or collapsed when hidden.
            left: fullScreenDetail ? -220 : 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: fullScreenDetail,
              child: NavigationSidebar(
                currentIndex: _currentIndex,
                routes: routes,
                sidebarActive: _sidebarActive,
                focusNodes: _sidebarFocusNodes,
                scopeNode: _sidebarScopeNode,
                unreadNotificationCount: unreadCount,
                onNavigate: _navigateTo,
                onActivateSidebar: _activateSidebar,
                onDeactivateSidebar: _deactivateSidebar,
                nowPlayingFocusNode: _playerMinimized
                    ? _nowPlayingFocusNode
                    : null,
                onOpenNowPlaying: _playerMinimized ? _expandPlayer : null,
                onNowPlayingMenu: _playerMinimized
                    ? _showFloatingPlayerMenu
                    : null,
              ),
            ),
          );

          final content = AnimatedPositioned(
            duration: _kFullScreenDetailTransition,
            curve: Curves.easeInOut,
            top: macTitlebarInset,
            left: fullScreenDetail ? 0 : collapsedSidebarWidth,
            right: 0,
            bottom: 0,
            child: DpadRegion(
              memoryKey: 'content',
              horizontalEdge: DpadEdgeBehavior.stop,
              onEdge: (direction) {
                if (!fullScreenDetail && direction == TraversalDirection.left) {
                  _activateSidebar();
                }
              },
              child: contentShell,
            ),
          );

          return Scaffold(
            backgroundColor: Theme.of(context).colorScheme.surface,
            body: Stack(
              children: [
                const Positioned.fill(child: AppPaletteBackground()),
                // One background spans the window, sidebar included; pages
                // inside skip their own so it doesn't restart beside it.
                AppPaletteBackgroundScope(child: content),
                sidebar,
                if (showMacTitlebar)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: _kMacTitlebarInset,
                    child: DragToMoveArea(
                      child: ClipRect(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                          child: const ColoredBox(
                            color: Color(0x8009090b),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileLayout(
    Widget contentShell,
    List<String> routes,
    int unreadCount,
  ) {
    final primaryCount = RouteNames.mobilePrimaryCount.clamp(
      0,
      routes.length,
    );
    final overflowRoutes = routes.skip(primaryCount).toList();
    final overflowUnread = overflowRoutes.contains(RouteNames.notifications)
        ? unreadCount
        : 0;
    final moreTabIndex = primaryCount;
    final displayedIndex = _currentIndex < primaryCount
        ? _currentIndex
        : moreTabIndex;

    return Scaffold(
      body: contentShell,
      bottomNavigationBar: _fullScreenDetailActive
          ? null
          : BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              currentIndex: displayedIndex,
              onTap: (index) => index == moreTabIndex
                  ? _showMoreSheet(overflowRoutes, primaryCount, unreadCount)
                  : _navigateTo(index),
              selectedItemColor: Theme.of(context).colorScheme.primary,
              unselectedItemColor: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant,
              items: [
                ...routes.take(primaryCount).map((route) {
                  return BottomNavigationBarItem(
                    icon: AppIcon(_routeIcon(route)),
                    label: navigationRouteLabel(context, route),
                  );
                }),
                if (overflowRoutes.isNotEmpty)
                  BottomNavigationBarItem(
                    icon: Badge(
                      isLabelVisible: overflowUnread > 0,
                      label: Text('$overflowUnread'),
                      child: const AppIcon(Icons.more_vert),
                    ),
                    label: AppLocalizations.of(context).navMore,
                  ),
              ],
            ),
    );
  }

  Future<void> _showMoreSheet(
    List<String> overflowRoutes,
    int primaryCount,
    int unreadCount,
  ) async {
    // Return the chosen index and navigate after the sheet is fully dismissed.
    // Calling _navigateTo synchronously inside ListTile.onTap while the sheet
    // is still in the overlay can cause a double interaction event on some
    // platforms (goBranch fires a route change mid-pop animation).
    final index = await showAppModalSheet<int>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (var i = 0; i < overflowRoutes.length; i++)
              ListTile(
                leading: Badge(
                  isLabelVisible:
                      overflowRoutes[i] == RouteNames.notifications &&
                      unreadCount > 0,
                  label: Text('$unreadCount'),
                  child: AppIcon(_routeIcon(overflowRoutes[i])),
                ),
                title: Text(
                  navigationRouteLabel(sheetContext, overflowRoutes[i]),
                ),
                selected: _currentIndex == primaryCount + i,
                onTap: () => Navigator.of(sheetContext).pop(primaryCount + i),
              ),
          ],
        ),
      ),
    );
    if (index != null && mounted) _navigateTo(index);
  }

  IconData _routeIcon(String route) => switch (route) {
    RouteNames.home => Icons.home,
    RouteNames.search => Icons.search,
    RouteNames.liveTv => Icons.live_tv,
    RouteNames.sports => Icons.stadium,
    RouteNames.vod => Icons.movie,
    RouteNames.series => Icons.tv,
    RouteNames.aiostreams => Icons.subscriptions,
    RouteNames.dvr => Icons.video_library,
    RouteNames.requests => Icons.playlist_add,
    RouteNames.notifications => Icons.notifications,
    RouteNames.settings => Icons.settings,
    _ => Icons.circle,
  };
}

extension _FirstWhereOrNull<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T item) test) {
    for (final item in this) {
      if (test(item)) return item;
    }
    return null;
  }
}

// Which of AppShell's two Back delivery paths a press arrived on, so a
// key-event Back and the platform popRoute it pairs with on Android TV are
// collapsed to one action. See AppShellState._isBackEcho.
enum _BackSource { shortcut, system }

// --- Intent and Action classes for keyboard shortcuts ---

class _BackIntent extends Intent {
  const _BackIntent();
}

class _MenuIntent extends Intent {
  const _MenuIntent();
}

class _BackAction extends Action<_BackIntent> {
  _BackAction(this.onBack);

  final bool Function() onBack;

  @override
  bool invoke(_BackIntent intent) => onBack();

  // An unhandled Back is reported to the platform only on iOS-family
  // platforms: tvOS then sends popRoute on Menu release, which exits to the
  // Home screen from the top level. Android delivers popRoute alongside the
  // key regardless, and an unhandled Escape makes macOS beep.
  @override
  KeyEventResult toKeyEventResult(_BackIntent intent, bool invokeResult) {
    if (!invokeResult && defaultTargetPlatform == TargetPlatform.iOS) {
      return KeyEventResult.skipRemainingHandlers;
    }
    return KeyEventResult.handled;
  }
}

class _MenuAction extends Action<_MenuIntent> {
  _MenuAction(this.onMenu);

  final VoidCallback onMenu;

  @override
  Object? invoke(_MenuIntent intent) {
    onMenu();
    return null;
  }
}

enum _FloatingPlayerAction { expand, close }

/// Where the floating player's Expand and Close go.
enum _FloatingButtons {
  /// None (TV: the sidebar's Now Playing entry stands in).
  none,

  /// In a strip above the video (Android, see [_PlayerFrame.buttonStripHeight]).
  above,

  /// Over the video's top-right corner.
  overlay,
}

/// Holds the player full screen and floating alike, with the same widgets
/// either way: a different structure would remount PlayerScreen and its
/// native video view, restarting the stream. Floating, nothing inside takes
/// focus or pointer input: a tap or click shows or hides Expand and Close
/// (placed by [buttons]; hovering shows them too), and a long press or right
/// click opens [onMenu].
class _PlayerFrame extends StatefulWidget {
  const _PlayerFrame({
    super.key,
    required this.floating,
    required this.buttons,
    required this.onExpand,
    required this.onClose,
    required this.onMenu,
    required this.child,
  });

  final bool floating;
  final _FloatingButtons buttons;
  final VoidCallback onExpand;
  final VoidCallback onClose;
  final VoidCallback onMenu;
  final Widget child;

  /// Room above the video for the buttons in [_FloatingButtons.above].
  static const double buttonStripHeight = 52;

  @override
  State<_PlayerFrame> createState() => _PlayerFrameState();
}

class _PlayerFrameState extends State<_PlayerFrame> {
  static const _radius = BorderRadius.all(Radius.circular(8));

  bool _hovered = false;
  bool _controlsShown = false;

  void _setHovered(bool hovered) {
    if (_hovered != hovered) setState(() => _hovered = hovered);
  }

  @override
  void didUpdateWidget(_PlayerFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Each time it floats again, it starts on just the picture.
    if (!widget.floating) _controlsShown = false;
  }

  @override
  Widget build(BuildContext context) {
    final floating = widget.floating;
    final controlsVisible = floating && (_hovered || _controlsShown);
    final above = controlsVisible && widget.buttons == _FloatingButtons.above;
    final overlay =
        controlsVisible && widget.buttons == _FloatingButtons.overlay;
    // The strip's room stays reserved while it is hidden, so the video
    // doesn't jump when it shows.
    final videoTop = floating && widget.buttons == _FloatingButtons.above
        ? _PlayerFrame.buttonStripHeight
        : 0.0;
    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.only(top: videoTop),
            // Shadow and rounded corners only: nothing paints over the video
            // except the overlay buttons, never used on Android.
            child: DecoratedBox(
              decoration: floating
                  ? BoxDecoration(
                      color: Colors.black,
                      borderRadius: _radius,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    )
                  : const BoxDecoration(),
              child: ClipRRect(
                borderRadius: floating ? _radius : BorderRadius.zero,
                clipBehavior: floating ? Clip.antiAlias : Clip.none,
                child: ExcludeFocus(
                  excluding: floating,
                  child: IgnorePointer(
                    ignoring: floating,
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
          if (floating)
            Positioned.fill(
              top: videoTop,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.buttons == _FloatingButtons.none
                      ? null
                      : () => setState(() => _controlsShown = !_controlsShown),
                  onLongPress: widget.onMenu,
                  onSecondaryTap: widget.onMenu,
                ),
              ),
            ),
          if (overlay)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 64,
              child: IgnorePointer(
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black54, Colors.transparent],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (above || overlay)
            Positioned(
              top: overlay ? 6 : 0,
              right: overlay ? 6 : 0,
              child: _FloatingPlayerButtons(
                onExpand: widget.onExpand,
                onClose: widget.onClose,
              ),
            ),
        ],
      ),
    );
  }
}

/// Expand and Close on a solid, raised pill, so they read over the video
/// and over any screen behind the floating player alike.
class _FloatingPlayerButtons extends StatelessWidget {
  const _FloatingPlayerButtons({
    required this.onExpand,
    required this.onClose,
  });

  final VoidCallback onExpand;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ExcludeFocus(
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        elevation: 6,
        shape: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIconButton(
                icon: Icons.open_in_full_rounded,
                tooltip: l.playerExpand,
                dense: true,
                onPressed: onExpand,
              ),
              const SizedBox(width: 4),
              AppIconButton(
                icon: Icons.close_rounded,
                tooltip: l.close,
                dense: true,
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
