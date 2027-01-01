import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter/foundation.dart' show ValueListenable, setEquals;
import 'package:flutter/services.dart' show SystemSound, SystemSoundType;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3u_tv/features/epg/epg_preview_player.dart';
import 'package:m3u_tv/features/epg/epg_recording_index.dart';
import 'package:m3u_tv/features/epg/timeline_epg_view.dart';
import 'package:m3u_tv/features/live_tv/catchup_shows_dialog.dart';
import 'package:m3u_tv/features/multiview/multiview_controller.dart';
import 'package:m3u_tv/features/multiview/multiview_manage_dialog.dart';
import 'package:m3u_tv/features/multiview/multiview_screen.dart';
import 'package:m3u_tv/features/multiview/saved_multiview_dialogs.dart';
import 'package:m3u_tv/features/player/player_source_settings.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart'
    show PlayerArgs, buildPlaybackOrchestrator;
import 'package:m3u_tv/navigation/route_names.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/favorites_service.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/services/xtream_service.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_loading_indicator.dart';
import 'package:m3u_tv/shared/app_menu_dialog.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/app_page_route.dart';
import 'package:m3u_tv/shared/catalog_window.dart';
import 'package:m3u_tv/shared/category_open_request.dart';
import 'package:m3u_tv/shared/channel_context.dart';
import 'package:m3u_tv/shared/channel_grid_tile.dart';
import 'package:m3u_tv/shared/channel_rows.dart';
import 'package:m3u_tv/shared/channel_sort.dart';
import 'package:m3u_tv/shared/channel_sort_dialog.dart';
import 'package:m3u_tv/shared/dpad_ink_well.dart';
import 'package:m3u_tv/shared/dvr_action_dialogs.dart';
import 'package:m3u_tv/shared/epg_show_results.dart';
import 'package:m3u_tv/shared/epg_show_search_controller.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:m3u_tv/shared/media_category_nav.dart';
import 'package:m3u_tv/shared/recording_dot.dart';
import 'package:m3u_tv/shared/show_search_results_view.dart';
import 'package:material_ui/material_ui.dart';

enum _ViewMode { list, logoGrid, epgGrid }

/// The catalog is re-queried only once typing pauses this long (VOD/Series
/// use the same delay).
const _searchDebounceDelay = Duration(milliseconds: 200);

/// Live TV screen with category filtering, EPG info, and favorites.
///
/// Mirrors the RN LiveTVScreen behavior:
/// - All Channels + ★ Favorites pseudo-category + real categories
/// - List view with EPG current/next info and progress bars
/// - Toggle between list and grid view modes
/// - Long-press context menu for favorites and recording actions
/// - Lazy EPG loading for visible channels
class LiveTvScreen extends ConsumerStatefulWidget {
  const LiveTvScreen({
    super.key,
    required this.favoritesService,
    required this.onChannelSelect,
    required this.useSidebarLayout,
    this.viewSettingsService,
    this.onChannelContextChanged,
    this.onCatchupProgramSelect,
    this.onSidebarActivate,
    this.onScheduleProgram,
    this.onEnsureEpg,
    this.onCatchupEpgRequested,
    this.onCancelRecording,
    this.onCancelAndDeleteRecording,
    this.onRecordSeries,
    this.onEnterFullScreenDetail,
    this.onExitFullScreenDetail,
    this.onEntryFocusScopeReady,
    this.onBackHandlerReady,
    this.onSearchShows,
    this.onShowSelect,
    this.onPreviewHandoff,
  });

  final FavoritesService favoritesService;
  final ViewSettingsService? viewSettingsService;
  final void Function(Channel) onChannelSelect;

  /// TV/desktop (`true`): search+category render as a vertical strip beside
  /// the channel list/grid. Mobile (`false`): stacked at the top with a
  /// Filter button.
  final bool useSidebarLayout;

  /// TV/desktop only: forwarded to [MediaCategoryNav.onEntryFocusScopeReady]
  /// so AppShell can always re-enter this screen's strip first when the
  /// sidebar deactivates.
  final ValueChanged<FocusScopeNode>? onEntryFocusScopeReady;

  /// TV/desktop only: called once with a handler that intercepts the Back
  /// key. Returning `true` means this screen handled it itself (moves focus
  /// to the EPG's Channels column instead of AppShell's default sidebar
  /// activation); `false` lets AppShell fall through to its usual behavior.
  final ValueChanged<bool Function()>? onBackHandlerReady;

  /// Called with the filtered channel list (category/favorites/search) right
  /// before [onChannelSelect], so the player's skip-previous/skip-next stays
  /// within this view instead of the full unfiltered channel list.
  final void Function(ChannelContext)? onChannelContextChanged;
  final CatchupProgramSelect? onCatchupProgramSelect;
  final VoidCallback? onSidebarActivate;
  final void Function(Channel, EpgProgram)? onScheduleProgram;
  final Future<void> Function(String uuid)? onCancelRecording;
  final Future<void> Function(String uuid)? onCancelAndDeleteRecording;

  /// Wired by AppShell against `XtreamService.createDvrSeriesRule`. Receives
  /// the long-pressed channel and the program whose title should be matched
  /// by the new series rule. Returns the outcome so the caller can
  /// distinguish created / duplicate / failed instead of collapsing every
  /// non-success into a generic failure SnackBar.
  final Future<CreateDvrSeriesRuleOutcome> Function(
    Channel channel,
    EpgProgram program,
  )?
  onRecordSeries;

  /// Requests EPG data for the given channels be fetched (lazily, debounced)
  /// if not already fresh. Called per-item as the visible list/grid builds,
  /// so only channels actually scrolled into view get fetched.
  final EnsureEpg? onEnsureEpg;

  /// Fetches the full catchup-retention window of EPG programs for a channel
  /// when the user opens the catchup dialog. The default-guide fetch driven by
  /// [onEnsureEpg] only asks for today+tomorrow, so without this the dialog
  /// would only ever show history that happened to land in the cache. Nullable
  /// so the screen works unwired - the dialog falls back to cache-only when
  /// the callback is null.
  final Future<void> Function(Channel)? onCatchupEpgRequested;

  /// Wired from AppShell to `AppShell._enterFullScreenDetail`/
  /// `_exitFullScreenDetail`. Multiview opens via a plain `Navigator.push`
  /// (see `dvr_recordings_screen.dart` for the same pattern), so it needs
  /// these to hide the sidebar/bottom nav itself. Completes once a
  /// floating player is closed, since Multiview starts its own players.
  final Future<void> Function()? onEnterFullScreenDetail;
  final VoidCallback? onExitFullScreenDetail;

  /// Wired by AppShell against `XtreamService.searchEpgShows`. Returns EPG
  /// shows whose titles match the query for the search results view that
  /// replaces the channel list. Null hides that view entirely (the screen
  /// works unwired, same convention as [onEnsureEpg]). VOD/Series matches
  /// are not surfaced here - they have their own dedicated search screens.
  final Future<List<EpgShow>> Function(String query)? onSearchShows;

  /// Tap handler for a search-result row (both "On Now" and "Upcoming"
  /// rows navigate to the show detail screen except On Now, which tunes the
  /// channel directly). Wired by AppShell against `_openShow` so the row
  /// uses the same immersive full-screen push as Home's previews instead of
  /// the bare `context.push` fallback that loses the sidebar-hide chrome
  /// and focus restoration. Nullable so the screen works unwired - a tap is
  /// a no-op when the callback is null.
  final void Function(EpgShow)? onShowSelect;

  /// Opens the guide preview's playing channel full screen by taking over
  /// its player, so playback carries on instead of restarting. Wired by
  /// AppShell; when null, [onChannelSelect] opens a new player instead.
  final EpgPreviewHandoff? onPreviewHandoff;

  @override
  ConsumerState<LiveTvScreen> createState() => _LiveTvScreenState();
}

class _LiveTvScreenState extends ConsumerState<LiveTvScreen>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        CategoryOpenRequestListener {
  static const _favoritesCategoryId = '__FAVORITES__';
  String? _selectedCategory;

  /// Another screen opened this one on a category, which the stored last
  /// category (restored asynchronously) must not then replace.
  bool _categoryRequested = false;
  String _query = '';
  Set<int> _favoriteIds = {};

  // The visible slice is paged from the SQLite catalog: category, Favorites,
  // search and sort all run in the query rather than over a list in memory.
  late final CatalogRepository _repo = ref.read(catalogRepositoryProvider);
  // Reads [_windowQuery] at fetch time, so a refresh after a reorder (a
  // favorite toggled under favorites-first) runs the current query.
  late final CatalogWindow<Channel> _window = CatalogWindow<Channel>(
    fetchPage: (offset, limit) => _windowQuery.page(_repo, offset, limit),
    fetchCount: () => _windowQuery.count(_repo),
  );
  LiveChannelQuery _windowQuery = const LiveChannelQuery();
  int _windowMaxCatchupDays = 0;
  late ChannelRows _windowRows = WindowChannelRows(_window, maxCatchupDays: 0);
  // Set once the remembered category has loaded, so the first page isn't
  // fetched for "All channels" only to be replaced a moment later.
  bool _windowReady = false;
  int _windowGeneration = 0;
  String _appliedQuery = '';
  Timer? _searchDebounce;
  final ShowResultChannelLookup _showResultChannels = ShowResultChannelLookup();

  /// Whether nothing covers this screen. A link can open the Multiview grid
  /// before the channels have loaded, and a first card taking the focus then
  /// would take it out of the grid.
  bool _isCurrentRoute = true;

  _ViewMode _viewMode = _ViewMode.list;
  ChannelSortOption _sortOption = ChannelSortOption.playlistOrder;
  bool _favoritesFirst = true;
  EpgStartView _epgStartView = EpgStartView.currentTime;
  ChannelColumnLayout _channelColumnLayout = ChannelColumnLayout.logoOnly;
  EpgPreviewPlayback _epgPreviewPlayback = EpgPreviewPlayback.off;
  Duration _epgPreviewDelay = const Duration(
    seconds: ViewSettingsService.defaultEpgPreviewDelaySeconds,
  );
  int _viewSettingsGeneration = 0;

  // The guide's preview player; null unless EPG preview playback is on.
  // Offered exactly where Multiview is, the platforms whose native backends
  // run several players.
  EpgPreviewPlayerController? _previewPlayer;
  int _previewPlayerSeq = 0;

  // The live channel last opened full-screen from the guide, resumed in the
  // preview once that player closes. Shared with AppShell, which keeps that
  // channel's proxy stream warm on close for the preview to rejoin.
  Channel? get _resumePreviewChannel => ref.read(epgPreviewHandoffProvider);
  set _resumePreviewChannel(Channel? channel) =>
      ref.read(epgPreviewHandoffProvider.notifier).state = channel;
  ValueListenable<TickerModeData>? _tickerModeNotifier;
  // Shared across all three view modes since only one is ever mounted at a
  // time (see the `switch (_viewMode)` in build()).
  final FocusScopeNode _gridFocusNode = FocusScopeNode();
  // MediaCategoryNav's strip hands focus off to whichever scope is passed
  // as gridFocusScopeNode on its right edge - _gridFocusNode has no
  // focusable descendants while search results have replaced the channel
  // grid, so the search results get their own scope and build() passes
  // whichever one is actually live.
  final FocusScopeNode _searchResultsFocusNode = FocusScopeNode();
  final GlobalKey<MediaCategoryNavState> _navKey =
      GlobalKey<MediaCategoryNavState>();

  // Lets LiveTvScreen reach the guide's cursor-aware focusChannelColumn /
  // handleBack directly (see _handleBackFromEpg and the nav strip's
  // onGridEdgeEnter below) instead of a plain FocusScopeNode.requestFocus(),
  // which would only restore whatever focus-history last landed on.
  final GlobalKey<TimelineEpgViewState> _timelineEpgViewKey =
      GlobalKey<TimelineEpgViewState>();
  final _showSearchController = EpgShowSearchController();

  @override
  void initState() {
    super.initState();
    widget.favoritesService.addListener(_onFavoritesChanged);
    _attachViewSettingsListener();
    _sortOption = _initialSortOption();
    _favoritesFirst = _initialFavoritesFirst();
    unawaited(_initCategory());
    widget.onBackHandlerReady?.call(_handleBackFromEpg);
    _showSearchController.addListener(_onShowSearchChanged);
    WidgetsBinding.instance.addObserver(this);
    _window.addListener(_onWindowChanged);
    listenForCategoryRequests();
    _listenForMultiviewRequests();
  }

  @override
  String get categoryRoute => RouteNames.liveTv;

  /// Home's View all on a category row: that category, with no search
  /// narrowing it further.
  @override
  void openRequestedCategory(String categoryId) {
    if (isCategorySelectionGone(
      categoryId,
      ref.read(liveCategoriesProvider),
      favoritesId: _favoritesCategoryId,
    )) {
      return;
    }
    _categoryRequested = true;
    _searchDebounce?.cancel();
    _query = '';
    _appliedQuery = '';
    _showSearchController.onQueryChanged('', widget.onSearchShows);
    _selectCategory(categoryId);
  }

  void _selectCategory(String id) {
    setState(() => _selectedCategory = id);
    _reconfigureWindow();
    // The list/grid views reset via the ValueKey below, but
    // TimelineEpgView is addressed by a fixed GlobalKey (see
    // _timelineEpgViewKey) so its state - and vertical scroll offset -
    // survives the switch; reset it explicitly.
    _timelineEpgViewKey.currentState?.resetVerticalScroll();
  }

  // A plain observer rather than AppLifecycleListener, which asserts on
  // state jumps (paused -> resumed) that some platforms and tests deliver.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _stopPreview();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // go_router disables tickers on inactive shell branches (and the Overlay
    // does for routes covered by an opaque one), while this screen stays
    // mounted in its IndexedStack - so this is the "left Live TV" signal.
    final notifier = TickerMode.getValuesNotifier(context);
    if (!identical(notifier, _tickerModeNotifier)) {
      _tickerModeNotifier?.removeListener(_onTickerModeChanged);
      _tickerModeNotifier = notifier..addListener(_onTickerModeChanged);
    }
  }

  void _onTickerModeChanged() {
    if (!_isTabVisible) _stopPreview();
  }

  bool get _isTabVisible => _tickerModeNotifier?.value.enabled ?? true;

  void _stopPreview() {
    _resumePreviewChannel = null;
    final player = _previewPlayer;
    if (player != null) unawaited(player.stop());
  }

  /// Creates or drops the preview player to match the loaded settings.
  Future<void> _syncPreviewPlayer() async {
    final wanted =
        multiviewSupported &&
        widget.useSidebarLayout &&
        _epgPreviewPlayback != EpgPreviewPlayback.off;
    final current = _previewPlayer;
    if (wanted && current == null) {
      setState(() {
        final applyProxyPlayback = ref.read(applyProxyPlaybackProvider);
        final settings = widget.viewSettingsService;
        // The full-screen player's own orchestrator and source, since a
        // preview going full screen is handed over as-is.
        _previewPlayer = EpgPreviewPlayerController(
          buildPlayer: () => buildPlaybackOrchestrator(
            streamSessionGateway: ref.read(streamSessionGatewayProvider),
            playerId: 'epg-preview-${_previewPlayerSeq++}',
          ),
          sourceFor: (channel) {
            final args = PlayerArgs.liveChannel(channel);
            return applyPlayerSourceSettings(
              args
                  .copyWith(
                    streamUrl: applyProxyPlayback(args.streamUrl, type: 'live'),
                  )
                  .toPlaybackSource(),
              settings,
            );
          },
          onOpened: (orchestrator) => applyPlayerOpenedSettings(
            orchestrator,
            hdrEnabled: settings?.hdrEnabledSync ?? true,
            volume: settings?.volumeSync ?? 1.0,
          ),
        );
      });
    } else if (!wanted && current != null) {
      _resumePreviewChannel = null;
      // Native teardown first, then the surface leaves the tree.
      await current.stop();
      if (!mounted || !identical(_previewPlayer, current)) return;
      setState(() => _previewPlayer = null);
      current.dispose();
    }
  }

  /// Opens [channel] full-screen from the guide. When the preview is
  /// playing it, its player is handed to the full-screen player and back
  /// again on close, so playback never restarts. Otherwise the preview
  /// player is torn down first so two native players are never alive at
  /// once, and remembered so Back from the player resumes it in the
  /// preview; when the preview was already on this channel its proxy stream
  /// is left running, so the full-screen player joins it rather than
  /// restarting it.
  Future<void> _watchLiveFromGuide(Channel channel) async {
    final player = _previewPlayer;
    final handoff = widget.onPreviewHandoff;
    if (player != null && handoff != null && player.isPlaying(channel)) {
      // Lent and opened in one synchronous step: the native view moves to
      // the full-screen player in the same frame it leaves the guide.
      final lease = player.lend();
      if (lease != null) {
        _resumePreviewChannel = null;
        widget.onChannelContextChanged?.call(
          _channelContext(
            index: _window.indexWhere((row) => row.id == channel.id),
          ),
        );
        handoff(lease, _adoptPreviewBack);
        return;
      }
    }
    if (player != null) {
      await player.stop(keepStreamWarm: player.isPlaying(channel));
      _resumePreviewChannel = channel;
    }
    if (!mounted) return;
    widget.onChannelContextChanged?.call(
      _channelContext(
        index: _window.indexWhere((row) => row.id == channel.id),
      ),
    );
    widget.onChannelSelect(channel);
  }

  /// Takes back a player the full-screen player borrowed through
  /// [LiveTvScreen.onPreviewHandoff], when the guide is still where it can
  /// show it.
  bool _adoptPreviewBack(EpgPreviewLease lease) {
    final player = _previewPlayer;
    if (!mounted ||
        player == null ||
        _viewMode != _ViewMode.epgGrid ||
        !_isTabVisible ||
        _timelineEpgViewKey.currentState?.previewPanelShown != true) {
      return false;
    }
    return player.adoptBack(lease);
  }

  Future<void> _watchReplayFromGuide(
    Channel channel,
    EpgProgram program,
  ) async {
    _resumePreviewChannel = null;
    await _previewPlayer?.stop();
    if (!mounted) return;
    widget.onCatchupProgramSelect?.call(channel, program);
  }

  void _onPlayerOverlayChanged(bool? wasActive, bool isActive) {
    if (wasActive != true || isActive) return;
    final channel = _resumePreviewChannel;
    final player = _previewPlayer;
    // A player handed back has already been adopted; one that wasn't is
    // gone, and the preview may play again.
    player?.forgetLent();
    _resumePreviewChannel = null;
    if (channel == null ||
        player == null ||
        _viewMode != _ViewMode.epgGrid ||
        !_isTabVisible) {
      return;
    }
    unawaited(player.play(channel));
  }

  void _onShowSearchChanged() {
    if (mounted) setState(() {});
  }

  /// The sort to open with: the persisted Live TV sort when the user has
  /// opted in via Settings -> View -> Filter Persistence, otherwise
  /// [ChannelSortOption.playlistOrder]. Mirrors VOD/Series'
  /// `_initialSortOption` - reads the sync getter rather than awaiting the
  /// async one so the very first build already uses the right sort;
  /// `main.dart` preloads it into the service's in-memory cache during
  /// bootstrap, so by the time this screen mounts it's warm.
  ChannelSortOption _initialSortOption() {
    return widget.viewSettingsService?.liveTvBrowseOrder.sort ??
        ChannelSortOption.playlistOrder;
  }

  /// Favorites First's starting state: the persisted Live TV choice under
  /// Filter Persistence, otherwise on. Sync for the same reason as
  /// [_initialSortOption].
  bool _initialFavoritesFirst() {
    return widget.viewSettingsService?.liveTvBrowseOrder.favoritesFirst ?? true;
  }

  /// Back on a guide programme returns to its channel cell; from the
  /// channel cell (or the day toolbar) it falls through to the shell.
  bool _handleBackFromEpg() {
    if (_viewMode != _ViewMode.epgGrid) return false;
    if (!_gridFocusNode.hasFocus) return false;
    return _timelineEpgViewKey.currentState?.handleBack() ?? false;
  }

  @override
  void didUpdateWidget(covariant LiveTvScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewSettingsService != widget.viewSettingsService) {
      _viewSettingsGeneration++;
      _detachViewSettingsListener(oldWidget.viewSettingsService);
      _attachViewSettingsListener();
      unawaited(_reloadViewSettings());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tickerModeNotifier?.removeListener(_onTickerModeChanged);
    _previewPlayer?.dispose();
    widget.favoritesService.removeListener(_onFavoritesChanged);
    _detachViewSettingsListener(widget.viewSettingsService);
    _gridFocusNode.dispose();
    _searchResultsFocusNode.dispose();
    _showSearchController
      ..removeListener(_onShowSearchChanged)
      ..dispose();
    _searchDebounce?.cancel();
    _window
      ..removeListener(_onWindowChanged)
      ..dispose();
    super.dispose();
  }

  void _attachViewSettingsListener() {
    widget.viewSettingsService?.addListener(_onViewSettingsChanged);
  }

  void _detachViewSettingsListener(ViewSettingsService? service) {
    service?.removeListener(_onViewSettingsChanged);
  }

  void _onViewSettingsChanged() {
    _viewSettingsGeneration++;
    unawaited(_reloadViewSettings());
  }

  Future<void> _reloadViewSettings() async {
    final generation = _viewSettingsGeneration;
    final loaded = await _loadViewSettings();
    if (loaded == null || !mounted || generation != _viewSettingsGeneration) {
      return;
    }
    setState(() {
      _viewMode = _layoutToViewMode(loaded.layout);
      _epgStartView = loaded.epgStartView;
      _channelColumnLayout = loaded.channelColumnLayout;
      _epgPreviewPlayback = loaded.epgPreviewPlayback;
      _epgPreviewDelay = loaded.epgPreviewDelay;
    });
    await _syncPreviewPlayer();
  }

  Future<
    ({
      LiveTvLayout layout,
      EpgStartView epgStartView,
      ChannelColumnLayout channelColumnLayout,
      EpgPreviewPlayback epgPreviewPlayback,
      Duration epgPreviewDelay,
    })?
  >
  _loadViewSettings() async {
    final viewSettings = widget.viewSettingsService;
    if (viewSettings == null) return null;
    final results = await Future.wait([
      viewSettings.liveTvLayout(),
      viewSettings.epgStartView(),
      viewSettings.channelColumnLayout(),
      viewSettings.epgPreviewPlayback(),
      viewSettings.epgPreviewDelay(),
    ]);
    return (
      layout: results[0] as LiveTvLayout,
      epgStartView: results[1] as EpgStartView,
      channelColumnLayout: results[2] as ChannelColumnLayout,
      epgPreviewPlayback: results[3] as EpgPreviewPlayback,
      epgPreviewDelay: results[4] as Duration,
    );
  }

  void _onFavoritesChanged() {
    unawaited(_loadFavorites());
  }

  Future<void> _initCategory() async {
    try {
      await _restoreCategoryAndLayout();
    } finally {
      // Even if a stored setting failed to load: the window must still open,
      // or the screen would spin on its first count forever.
      if (mounted) {
        _windowReady = true;
        _reconfigureWindow();
      }
    }
  }

  Future<void> _restoreCategoryAndLayout() async {
    final lastCat = await widget.favoritesService.getLastCategory();
    final viewSettings = widget.viewSettingsService;
    if (viewSettings != null) {
      if (!await viewSettings.hasLiveTvLayout()) {
        final legacyMode = await widget.favoritesService.getLastViewMode();
        if (legacyMode != null) {
          final legacyViewMode = _ViewMode.values.firstWhere(
            (m) => m.name == legacyMode,
            orElse: () => _ViewMode.list,
          );
          await viewSettings.setLiveTvLayout(_viewModeToLayout(legacyViewMode));
        }
      }
      final generation = _viewSettingsGeneration;
      final loaded = await _loadViewSettings();
      if (mounted && generation == _viewSettingsGeneration) {
        setState(() {
          if (!_categoryRequested) _selectedCategory = lastCat;
          if (loaded != null) {
            _viewMode = _layoutToViewMode(loaded.layout);
            _epgStartView = loaded.epgStartView;
            _channelColumnLayout = loaded.channelColumnLayout;
            _epgPreviewPlayback = loaded.epgPreviewPlayback;
            _epgPreviewDelay = loaded.epgPreviewDelay;
          }
        });
        await _syncPreviewPlayer();
      }
    } else {
      final lastMode = await widget.favoritesService.getLastViewMode();
      if (mounted) {
        setState(() {
          if (!_categoryRequested) _selectedCategory = lastCat;
          if (lastMode != null) {
            _viewMode = _ViewMode.values.firstWhere(
              (m) => m.name == lastMode,
              orElse: () => _ViewMode.list,
            );
          }
        });
      }
    }
    await _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final ids = await widget.favoritesService.all();
    if (!mounted) return;
    final changed = !setEquals(ids, _favoriteIds);
    setState(() {
      _favoriteIds = ids;
    });
    if (!changed || !_windowReady) return;
    if (_selectedCategory == _favoritesCategoryId) {
      _reconfigureWindow();
    } else if (_favoritesFirst) {
      // Same slice, new order: keep the rows on screen while they reorder.
      _windowQuery = _currentWindowQuery();
      unawaited(_window.refresh());
    }
  }

  /// The catalog query for the current category, search and sort.
  LiveChannelQuery _currentWindowQuery() {
    final category = _selectedCategory;
    final search = _appliedQuery.trim();
    final favoritesTab = category == _favoritesCategoryId;
    return LiveChannelQuery(
      categoryId: category == null || category.isEmpty || favoritesTab
          ? null
          : category,
      search: search.isEmpty ? null : search,
      ids: favoritesTab ? _favoriteIds : null,
      sort: catalogSortForChannels(_sortOption),
      favoritesFirst: _favoritesFirst && !favoritesTab
          ? _favoriteIds
          : const <int>{},
    );
  }

  /// Re-points the window at [_currentWindowQuery] and reloads it.
  void _reconfigureWindow() {
    if (!_windowReady) return;
    final query = _windowQuery = _currentWindowQuery();
    final generation = ++_windowGeneration;
    unawaited(_window.load());
    unawaited(
      query.maxCatchupDays(_repo).then((days) {
        if (!mounted || generation != _windowGeneration) return;
        _windowMaxCatchupDays = days;
        _onWindowChanged();
      }),
    );
  }

  /// Hands the views a fresh [ChannelRows] snapshot (see [WindowChannelRows]).
  void _onWindowChanged() {
    if (!mounted) return;
    setState(() {
      _windowRows = WindowChannelRows(
        _window,
        maxCatchupDays: _windowMaxCatchupDays,
      );
    });
  }

  /// A catalog refresh landed: re-read the slice in place.
  void _onCatalogReloaded(List<Category>? previous, List<Category> next) {
    if (!_windowReady || identical(previous, next)) return;
    // After a switch to another playlist the selected category may not
    // exist any more; fall back to All rather than an empty slice.
    if (isCategorySelectionGone(
      _selectedCategory,
      next,
      favoritesId: _favoritesCategoryId,
    )) {
      setState(() => _selectedCategory = null);
      _reconfigureWindow();
      return;
    }
    unawaited(_window.refresh());
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _showSearchController.onQueryChanged(value, widget.onSearchShows);
    _searchDebounce?.cancel();
    // Like VOD/Series: apply a cleared query or the first character of a
    // fresh one at once, and only throttle keystrokes while a filtered
    // result is already on screen.
    if (value.trim().isEmpty || _appliedQuery.trim().isEmpty) {
      _appliedQuery = value;
      _reconfigureWindow();
      return;
    }
    _searchDebounce = Timer(_searchDebounceDelay, () {
      if (!mounted || value == _appliedQuery) return;
      _appliedQuery = value;
      _reconfigureWindow();
    });
  }

  static _ViewMode _layoutToViewMode(LiveTvLayout layout) => switch (layout) {
    LiveTvLayout.list => _ViewMode.list,
    LiveTvLayout.grid => _ViewMode.logoGrid,
    LiveTvLayout.timeline => _ViewMode.epgGrid,
  };

  static LiveTvLayout _viewModeToLayout(_ViewMode mode) => switch (mode) {
    _ViewMode.list => LiveTvLayout.list,
    _ViewMode.logoGrid => LiveTvLayout.grid,
    _ViewMode.epgGrid => LiveTvLayout.timeline,
  };

  List<CategoryTabData> _categoryTabs(List<Category> categories) {
    return [
      CategoryTabData(
        id: '',
        name: AppLocalizations.of(context).liveTvAllChannels,
      ),
      CategoryTabData(
        id: _favoritesCategoryId,
        name: AppLocalizations.of(context).liveTvFavorites,
      ),
      ...categories.map((c) => CategoryTabData(id: c.id, name: c.name)),
    ];
  }

  /// What the player's channel up/down moves through after a channel is
  /// opened from this screen: the slice currently on screen. [index] is the
  /// opened row's position, when known.
  ChannelContext _channelContext({int? index}) => CatalogChannelContext(
    repository: _repo,
    query: _windowQuery,
    length: _window.totalCount,
    indexHint: index,
  );

  Future<void> _toggleFavorite(Channel channel) async {
    await widget.favoritesService.toggle(channel.id);
    await _loadFavorites();
  }

  Future<void> _openChannelContextMenu(
    BuildContext context,
    Channel channel,
    // The program "Record" would act on if tapped - the channel's current
    // program from the list/grid views, or whichever block was long-pressed
    // in the EPG timeline (which may be a future program, schedulable ahead
    // of time same as the editor supports; a past program is not, so callers
    // pass null for those).
    EpgProgram? pressedProgram,
  ) async {
    DvrRecording? activeRecording;
    for (final recording in ref.read(dvrRecordingsProvider)) {
      if (recording.channelId == channel.id && recording.isInProgress) {
        activeRecording = recording;
        break;
      }
    }
    final recordableProgram =
        pressedProgram != null &&
            pressedProgram.end.isAfter(ref.read(epgServiceProvider).now)
        ? pressedProgram
        : null;
    final hasRecord = activeRecording != null
        ? widget.onCancelRecording != null
        : recordableProgram != null && widget.onScheduleProgram != null;
    final hasSeriesRule =
        recordableProgram != null && widget.onRecordSeries != null;
    final isFavorite = _favoriteIds.contains(channel.id);
    final multiview = ref.read(multiviewControllerProvider);
    final isInMultiview = multiview.contains(channel.id);

    final action = await showAppDialog<_ChannelContextAction>(
      context: context,
      builder: (dialogContext) {
        final scale = FontSizeScope.scaleOf(dialogContext);
        return AppMenuDialog(
          title: Row(
            children: [
              AppIcon(Icons.tv, size: 18 * scale),
              SizedBox(width: 8 * scale),
              Expanded(
                child: Text(
                  channel.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          children: [
            DpadRegion(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasRecord)
                    _ContextMenuOption(
                      icon: activeRecording != null
                          ? Icons.stop_circle
                          : Icons.fiber_manual_record,
                      label: activeRecording != null
                          ? AppLocalizations.of(
                              dialogContext,
                            ).liveTvStopRecording
                          : AppLocalizations.of(dialogContext).liveTvRecord,
                      subtitle: activeRecording != null
                          ? null
                          : recordableProgram?.displayTitle,
                      autofocus: true,
                      onTap: () => Navigator.of(
                        dialogContext,
                      ).pop(_ChannelContextAction.record),
                    ),
                  if (hasSeriesRule)
                    _ContextMenuOption(
                      icon: Icons.fiber_new,
                      label: AppLocalizations.of(dialogContext).epgRecordSeries,
                      subtitle: recordableProgram.title,
                      autofocus: !hasRecord,
                      onTap: () => Navigator.of(
                        dialogContext,
                      ).pop(_ChannelContextAction.recordSeries),
                    ),
                  _ContextMenuOption(
                    icon: isFavorite ? Icons.star : Icons.star_border,
                    label: isFavorite
                        ? AppLocalizations.of(
                            dialogContext,
                          ).liveTvRemoveFavorite
                        : AppLocalizations.of(dialogContext).liveTvFavorite,
                    autofocus: !hasRecord && !hasSeriesRule,
                    onTap: () => Navigator.of(
                      dialogContext,
                    ).pop(_ChannelContextAction.toggleFavorite),
                  ),
                  if (channel.catchupSupported)
                    _ContextMenuOption(
                      icon: Icons.video_library,
                      label: AppLocalizations.of(
                        dialogContext,
                      ).liveTvCatchupShows,
                      onTap: () => Navigator.of(
                        dialogContext,
                      ).pop(_ChannelContextAction.catchupShows),
                    ),
                  if (multiviewSupported)
                    _ContextMenuOption(
                      icon: isInMultiview
                          ? Icons.grid_view
                          : Icons.grid_view_outlined,
                      label: isInMultiview
                          ? AppLocalizations.of(
                              dialogContext,
                            ).liveTvRemoveMultiview
                          : AppLocalizations.of(
                              dialogContext,
                            ).liveTvAddMultiview,
                      onTap: () => Navigator.of(
                        dialogContext,
                      ).pop(_ChannelContextAction.toggleMultiview),
                    ),
                  if (multiviewSupported)
                    _ContextMenuOption(
                      icon: Icons.playlist_add,
                      label: AppLocalizations.of(
                        dialogContext,
                      ).multiviewSaveTo,
                      onTap: () => Navigator.of(
                        dialogContext,
                      ).pop(_ChannelContextAction.saveToMultiview),
                    ),
                  _ContextMenuOption(
                    icon: Icons.close,
                    label: AppLocalizations.of(dialogContext).cancel,
                    onTap: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );

    if (!context.mounted) return;
    switch (action) {
      case _ChannelContextAction.record:
        if (activeRecording != null) {
          if (widget.onCancelRecording == null) return;
          await confirmStopOrDeleteRecording(
            context,
            recording: activeRecording,
            onCancel: widget.onCancelRecording!,
            onCancelAndDelete: widget.onCancelAndDeleteRecording,
          );
        } else {
          final program = recordableProgram;
          if (program != null) {
            widget.onScheduleProgram?.call(channel, program);
          }
        }
      case _ChannelContextAction.recordSeries:
        final program = recordableProgram;
        if (program == null || widget.onRecordSeries == null) return;
        final messenger = ScaffoldMessenger.of(context);
        final l10n = AppLocalizations.of(context);
        try {
          final outcome = await widget.onRecordSeries!(channel, program);
          if (!context.mounted) return;
          final message = switch (outcome) {
            CreateDvrSeriesRuleOutcome.created => l10n.epgRecordSeriesSuccess(
              program.title,
            ),
            CreateDvrSeriesRuleOutcome.duplicate =>
              l10n.epgRecordSeriesDuplicate,
            CreateDvrSeriesRuleOutcome.failed => l10n.epgRecordSeriesFailed,
          };
          messenger.showSnackBar(SnackBar(content: Text(message)));
        } on Object catch (_) {
          if (!context.mounted) return;
          messenger.showSnackBar(
            SnackBar(content: Text(l10n.epgRecordSeriesFailed)),
          );
        }
      case _ChannelContextAction.toggleFavorite:
        await _toggleFavorite(channel);
      case _ChannelContextAction.catchupShows:
        final epgService = ref.read(epgServiceProvider);
        final epgLoad = widget.onCatchupEpgRequested?.call(channel);
        final program = await showCatchupShowsDialog(
          context,
          channel: channel,
          epgService: epgService,
          epgLoad: epgLoad,
        );
        if (program != null) {
          await _watchReplayFromGuide(channel, program);
        }
      case _ChannelContextAction.toggleMultiview:
        final added = ref.read(multiviewControllerProvider).toggle(channel);
        if (!added && !isInMultiview) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).liveTvMultiviewFull),
            ),
          );
        }
      case _ChannelContextAction.saveToMultiview:
        await showSaveToMultiviewDialog(context, channel);
      case null:
        break;
    }
  }

  void _listenForMultiviewRequests() {
    ref.listenManual<MultiviewOpenRequest?>(
      multiviewOpenRequestProvider,
      (_, request) {
        if (request == null) return;
        // After the frame: this screen may still be mounting.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final pending = ref.read(multiviewOpenRequestProvider.notifier);
          if (pending.state != request) return;
          pending.state = null;
          unawaited(
            _openMultiview(context, (
              title: request.title,
              channels: request.channels,
            )),
          );
        });
      },
      fireImmediately: true,
    );
  }

  /// The Multiview button: asks which one when there are saved ones.
  Future<void> _chooseMultiview() async {
    final choice = await chooseMultiview(context, ref);
    if (choice == null || !mounted) return;
    await _openMultiview(context, choice);
  }

  Future<void> _openMultiview(
    BuildContext context,
    MultiviewChoice choice,
  ) async {
    // Multiview's tiles must not start while the preview's player (or a
    // floating one, closed by onEnterFullScreenDetail) is still alive (see
    // EpgPreviewPlayerController).
    _resumePreviewChannel = null;
    await _previewPlayer?.stop();
    if (!context.mounted) return;
    try {
      await widget.onEnterFullScreenDetail?.call();
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        appPageRoute<void>(
          builder: (context) =>
              MultiviewScreen(channels: choice.channels, title: choice.title),
        ),
      );
    } finally {
      widget.onExitFullScreenDetail?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    _isCurrentRoute = ModalRoute.isCurrentOf(context) ?? true;
    final isBootstrapping = ref.watch(isBootstrappingProvider);
    final isConfigured = ref.watch(isConfiguredProvider);
    final isLoading = ref.watch(isLoadingContentProvider);
    final categories = ref.watch(liveCategoriesProvider);
    ref.listen<List<Category>>(liveCategoriesProvider, _onCatalogReloaded);
    final epgService = ref.watch(epgServiceProvider);
    final recordingChannelIds = ref.watch(recordingChannelIdsProvider);
    ref.listen<bool>(playerOverlayActiveProvider, _onPlayerOverlayChanged);

    if (isBootstrapping) {
      return const Scaffold(body: Center(child: AppLoadingIndicator()));
    }

    if (!isConfigured) {
      return Scaffold(
        body: Center(
          child: Text(
            AppLocalizations.of(context).appNotConfigured,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
    }

    final filtered = _windowRows;
    // Nothing to show until the first count lands (a failed read falls
    // through to the empty state rather than spinning forever).
    final awaitingWindow = !_window.hasLoadedOnce && _window.error == null;
    final l = AppLocalizations.of(context);
    // Search results replace the channel list/grid entirely (rather than
    // stacking above it) once a qualifying show search is active - mirrors
    // SearchScreen's DpadTabBar + Expanded(TabBarView) structure, which
    // keeps the results in one direct DpadRegion-per-tab instead of nested
    // regions competing with a separate FocusScope for the channel grid.
    // A channel number keeps the channels, unless none match it: a show can
    // be called "1923" too.
    final numberSearch = searchedChannelNumber(_query) != null;
    final showSearchActive =
        widget.onSearchShows != null &&
        _query.trim().length >= 2 &&
        !(numberSearch && (awaitingWindow || filtered.length > 0));
    final nav = MediaCategoryNav(
      key: _navKey,
      useSidebarLayout: widget.useSidebarLayout,
      query: _query,
      onQueryChanged: _onQueryChanged,
      searchHint: l.liveTvSearchHint,
      tabs: _categoryTabs(categories),
      selectedId: _selectedCategory ?? '',
      onSelected: _selectCategory,
      filterButtonLabel: l.mediaCategoryFilterButton,
      filterScreenTitle: l.mediaCategoryFilterScreenTitle,
      leading: _buildViewModeToggle(),
      trailing: _buildMultiviewButton(),
      extraActions: [_buildSortButton(context)],
      onSidebarActivate: widget.onSidebarActivate,
      // The strip's right edge hands focus to whichever of these actually
      // has live focusable descendants - _gridFocusNode is empty while
      // search results have replaced the channel grid.
      gridFocusScopeNode: showSearchActive
          ? _searchResultsFocusNode
          : _gridFocusNode,
      // In the EPG view, always land on the Channels column row that last
      // held focus rather than whatever _gridFocusNode's own focus-history
      // last remembered - once any program block has ever been focused,
      // that plain FocusScopeNode.requestFocus() would otherwise skip the
      // Channels column entirely and jump straight back into the grid.
      onGridEdgeEnter: (!showSearchActive && _viewMode == _ViewMode.epgGrid)
          ? _focusEpgChannelColumn
          : null,
      memoryKeyPrefix: 'live-tv',
      onEntryFocusScopeReady: widget.onEntryFocusScopeReady,
    );
    final content = Expanded(
      child: Column(
        children: [
          if (showSearchActive)
            Expanded(
              child: FocusScope(
                node: _searchResultsFocusNode,
                child: ShowSearchResultsView(
                  shows: _showSearchController.results,
                  isLoading: _showSearchController.isLoading,
                  error: _showSearchController.error,
                  channelsById: _showResultChannels.channelsFor(
                    _showSearchController.results,
                    _repo,
                    onResolved: () {
                      if (mounted) setState(() {});
                    },
                  ),
                  onChannelSelect: widget.onChannelSelect,
                  onChannelContextChanged: widget.onChannelContextChanged,
                  onShowSelect: widget.onShowSelect,
                  memoryKeyPrefix: 'live-tv/search-results',
                  onEdge: _handleGridLeftEdge,
                  resetTabsToken: _showSearchController.searchSessionId,
                ),
              ),
            )
          else
            Expanded(
              // Only show the spinner when there is nothing to display yet.
              // During a background refresh the populated list stays visible.
              child: awaitingWindow || (isLoading && filtered.length == 0)
                  ? const Center(child: AppLoadingIndicator())
                  : filtered.length == 0
                  ? Center(
                      child: Text(
                        AppLocalizations.of(context).liveTvNoChannels,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    )
                  : FocusScope(
                      node: _gridFocusNode,
                      child: switch (_viewMode) {
                        _ViewMode.epgGrid => _buildEpgGrid(
                          filtered,
                          epgService,
                          recordingChannelIds,
                          ref.watch(epgRecordingIndexProvider),
                        ),
                        _ViewMode.logoGrid => _buildGridView(
                          filtered,
                          epgService,
                          recordingChannelIds,
                        ),
                        _ViewMode.list => _buildListView(
                          filtered,
                          epgService,
                          recordingChannelIds,
                        ),
                      },
                    ),
            ),
        ],
      ),
    );

    return Scaffold(
      body: widget.useSidebarLayout
          ? Row(children: [nav, content])
          : Column(children: [nav, content]),
    );
  }

  /// Extracted: the All/On-Now/Upcoming sub-tab rendering, the row widget,
  /// and the (airingNow + recentEpisodes) -> entries combiner now live in
  /// `lib/shared/show_search_results_view.dart` and
  /// `lib/shared/epg_show_results.dart`. Only the parent
  /// `FocusScope`/`_searchResultsFocusNode` and the `_handleGridLeftEdge`
  /// binding stay on this screen - both are LiveTvScreen-specific chrome
  /// for its sidebar-nav integration.

  void _handleGridLeftEdge(TraversalDirection direction) {
    if (direction != TraversalDirection.left) return;
    _activateSidebarNav();
  }

  void _activateSidebarNav() {
    if (widget.useSidebarLayout) {
      _navKey.currentState?.requestFocus();
    } else {
      widget.onSidebarActivate?.call();
    }
  }

  // The guide moves a cursor within one focus node, so it doesn't trip the
  // app-wide focus-change click (main.dart); play the same sound, under the
  // same setting, for its cursor moves.
  void _playNavigationSound() {
    if (widget.viewSettingsService?.navigationSoundEnabledSync ?? true) {
      unawaited(SystemSound.play(SystemSoundType.click));
    }
  }

  // Lands on the channel cell of whichever guide row the cursor was last on.
  void _focusEpgChannelColumn() {
    _timelineEpgViewKey.currentState?.focusChannelColumn();
  }

  Widget? _buildMultiviewButton() {
    final multiviewCount = ref.watch(multiviewChannelsProvider).length;
    final saved = ref.watch(savedMultiviewsProvider).value ?? const [];
    if (!multiviewSupported || (multiviewCount == 0 && saved.isEmpty)) {
      return null;
    }
    return AppButton(
      icon: Icons.grid_view,
      badgeCount: multiviewCount == 0 ? null : multiviewCount,
      label: AppLocalizations.of(context).multiviewTitle,
      onPressed: () => unawaited(_chooseMultiview()),
      onLongPress: multiviewCount == 0
          ? null
          : () => unawaited(showMultiviewManageDialog(context)),
    );
  }

  // A tooltip alone doesn't work on TV (hover-only, no mouse), so the
  // current mode gets an explicit text label alongside its icon rather than
  // relying on IconButton's tooltip - this also gives the mobile stacked
  // layout a button matching the Filter button's AppButton styling instead
  // of a bare IconButton.
  Widget _buildViewModeToggle() {
    final l = AppLocalizations.of(context);
    final (icon, label) = switch (_viewMode) {
      _ViewMode.list => (Icons.view_list, l.liveTvViewModeList),
      _ViewMode.logoGrid => (Icons.grid_view, l.liveTvViewModeGrid),
      _ViewMode.epgGrid => (Icons.view_timeline, l.liveTvViewModeEpg),
    };
    return AppButton(
      icon: icon,
      label: label,
      onPressed: () async {
        final next = switch (_viewMode) {
          _ViewMode.list => _ViewMode.logoGrid,
          _ViewMode.logoGrid => _ViewMode.epgGrid,
          _ViewMode.epgGrid => _ViewMode.list,
        };
        // Leaving the guide unmounts the preview's surface; stop its native
        // player before that happens.
        _resumePreviewChannel = null;
        await _previewPlayer?.stop();
        if (!mounted) return;
        setState(() => _viewMode = next);
        final viewSettings = widget.viewSettingsService;
        if (viewSettings != null) {
          unawaited(viewSettings.setLiveTvLayout(_viewModeToLayout(next)));
        } else {
          unawaited(widget.favoritesService.setLastViewMode(next.name));
        }
      },
    );
  }

  /// The label doubles as a status indicator - see [channelSortButtonLabel].
  Widget _buildSortButton(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AppButton(
      icon: Icons.sort,
      label: channelSortButtonLabel(l, _sortOption),
      onPressed: () => unawaited(_showSortMenu(context)),
    );
  }

  /// Opens the shared Live TV "Sort By" modal. Mirrors VOD/Series'
  /// `_showSortMenu`: always updates the local [_sortOption]/
  /// [_favoritesFirst]; only writes back to the service when persistence is
  /// currently on.
  Future<void> _showSortMenu(BuildContext context) async {
    final service = widget.viewSettingsService;
    var remember = false;
    if (service != null) remember = await service.rememberMediaSort();
    if (!mounted || !context.mounted) return;

    var favoritesFirst = _favoritesFirst;
    final selected = await showChannelSortDialog(
      context,
      current: _sortOption,
      favoritesFirst: favoritesFirst,
      // Applied once the dialog closes, same as VOD/Series, so the list never
      // rebuilds behind the open dialog.
      onFavoritesFirstChanged: (value) => favoritesFirst = value,
    );
    if (!mounted) return;
    final favoritesFirstChanged = favoritesFirst != _favoritesFirst;
    if (selected == null && !favoritesFirstChanged) return;
    setState(() {
      _sortOption = selected ?? _sortOption;
      _favoritesFirst = favoritesFirst;
    });
    _reconfigureWindow();
    service?.setLiveTvBrowseOrder((
      sort: _sortOption,
      favoritesFirst: _favoritesFirst,
    ));
    if (!remember) return;
    if (selected != null) unawaited(service!.setLiveTvSortOption(selected));
    if (favoritesFirstChanged) {
      unawaited(service!.setLiveTvFavoritesFirst(favoritesFirst));
    }
  }

  Widget _buildListView(
    ChannelRows channels,
    EpgService epgService,
    Set<int> recordingChannelIds,
  ) {
    return DpadRegion(
      memoryKey: 'live-tv/list',
      horizontalEdge: DpadEdgeBehavior.stop,
      onEdge: _handleGridLeftEdge,
      child: ScrollbarListView(
        key: ValueKey(_selectedCategory),
        itemCount: channels.length,
        itemBuilder: (context, index) {
          channels.ensureLoaded(index, 1);
          final channel = channels[index];
          if (channel == null) return const _ChannelRowPlaceholder();
          widget.onEnsureEpg?.call([channel]);
          final epg = epgService.lookupForChannel(channel);
          final isFav = _favoriteIds.contains(channel.id);
          return _ChannelRow(
            channel: channel,
            showNumber: searchedChannelNumber(_query) != null,
            epg: epg,
            isFavorite: isFav,
            isRecording: recordingChannelIds.contains(channel.id),
            autofocus: index == 0 && _isCurrentRoute,
            onTap: () {
              widget.onChannelContextChanged?.call(
                _channelContext(index: index),
              );
              widget.onChannelSelect(channel);
            },
            onLongPress: () => unawaited(
              _openChannelContextMenu(context, channel, epg?.current),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEpgGrid(
    ChannelRows channels,
    EpgService epgService,
    Set<int> recordingChannelIds,
    EpgRecordingIndex recordingIndex,
  ) {
    return DpadRegion(
      memoryKey: 'live-tv/epg',
      horizontalEdge: DpadEdgeBehavior.stop,
      onEdge: _handleGridLeftEdge,
      child: TimelineEpgView(
        key: _timelineEpgViewKey,
        autofocus: _isCurrentRoute,
        channels: channels,
        epgService: epgService,
        channelColumnLayout: _channelColumnLayout,
        // TV/desktop get the focused-programme preview panel; touch devices
        // have no focus to preview, so a tap opens a details sheet instead.
        showPreview: widget.useSidebarLayout,
        tapOpensDetails: !widget.useSidebarLayout,
        onCursorMove: widget.useSidebarLayout ? _playNavigationSound : null,
        recordingChannelIds: recordingChannelIds,
        recordingStateFor: (channel, program) => recordingIndex.stateFor(
          channelId: channel.id,
          programStart: program.start,
          programEnd: program.end,
        ),
        epgStartView: _epgStartView,
        previewPlayer: _previewPlayer,
        // A floating player is already the one native player allowed.
        previewPlayback: ref.watch(playerMinimizedProvider)
            ? EpgPreviewPlayback.off
            : _epgPreviewPlayback,
        previewDelay: _epgPreviewDelay,
        onChannelSelect: (channel) => unawaited(_watchLiveFromGuide(channel)),
        onCatchupProgramSelect: widget.onCatchupProgramSelect == null
            ? null
            : (channel, program) =>
                  unawaited(_watchReplayFromGuide(channel, program)),
        onEnsureEpg: widget.onEnsureEpg,
        onChannelLongPress: (channel, program) => unawaited(
          // Pass the exact programme that was selected - schedulable for
          // both the currently-airing and future programs, same as the
          // editor supports; _openChannelContextMenu withholds "Record"
          // itself if this program has already ended.
          _openChannelContextMenu(context, channel, program),
        ),
        onChannelColumnLongPress: (channel) =>
            unawaited(_openChannelContextMenu(context, channel, null)),
      ),
    );
  }

  Widget _buildGridView(
    ChannelRows channels,
    EpgService epgService,
    Set<int> recordingChannelIds,
  ) {
    return DpadRegion(
      memoryKey: 'live-tv/grid',
      horizontalEdge: DpadEdgeBehavior.stop,
      onEdge: _handleGridLeftEdge,
      child: ScrollbarGridView(
        key: ValueKey(_selectedCategory),
        // Zero top inset only, to match the List and EPG views' flush top
        // edge - ScrollbarGridView's own default padding is symmetric,
        // which otherwise leaves Grid visibly lower than its siblings.
        padding: const EdgeInsets.fromLTRB(
          MediaBrowsingMetrics.contentPadding,
          0,
          MediaBrowsingMetrics.contentPadding,
          MediaBrowsingMetrics.contentPadding,
        ),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent:
              ChannelGridTile.baseWidth * FontSizeScope.scaleOf(context),
          mainAxisExtent:
              ChannelGridTile.baseHeight * FontSizeScope.scaleOf(context),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: channels.length,
        itemBuilder: (context, index) {
          channels.ensureLoaded(index, 1);
          final channel = channels[index];
          if (channel == null) return const CatalogGridPlaceholder();
          widget.onEnsureEpg?.call([channel]);
          final epg = epgService.lookupForChannel(channel);
          final isFav = _favoriteIds.contains(channel.id);
          return ChannelGridTile(
            channel: channel,
            showNumber: searchedChannelNumber(_query) != null,
            epg: epg,
            isFavorite: isFav,
            isRecording: recordingChannelIds.contains(channel.id),
            autofocus: index == 0 && _isCurrentRoute,
            onTap: () {
              widget.onChannelContextChanged?.call(
                _channelContext(index: index),
              );
              widget.onChannelSelect(channel);
            },
            onLongPress: () => unawaited(
              _openChannelContextMenu(context, channel, epg?.current),
            ),
          );
        },
      ),
    );
  }
}

enum _ChannelContextAction {
  record,
  recordSeries,
  toggleFavorite,
  catchupShows,
  toggleMultiview,
  saveToMultiview,
}

class _ContextMenuOption extends StatelessWidget {
  const _ContextMenuOption({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.autofocus = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? subtitle;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => AppMenuOption(
    icon: icon,
    label: label,
    subtitle: subtitle,
    autofocus: autofocus,
    onTap: onTap,
  );
}

/// A list row whose channel is still loading, at a real row's geometry.
class _ChannelRowPlaceholder extends StatelessWidget {
  const _ChannelRowPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SizedBox(
        height: 72 * FontSizeScope.scaleOf(context),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.channel,
    required this.showNumber,
    this.epg,
    required this.isFavorite,
    required this.isRecording,
    required this.autofocus,
    required this.onTap,
    required this.onLongPress,
  });

  final Channel channel;

  /// Puts the channel number before the name, for a search by number.
  final bool showNumber;
  final EpgCurrentNext? epg;
  final bool isFavorite;
  final bool isRecording;
  final bool autofocus;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scale = FontSizeScope.scaleOf(context);
    final logoSize = MediaBrowsingMetrics.logoSize * scale;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: DpadInkWell(
        autofocus: autofocus,
        onTap: onTap,
        onLongTap: onLongPress,
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 72 * scale,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                // Channel logo
                ResilientMediaImage(
                  imageUrl: channel.logoUrl,
                  fallbackIcon: Icons.tv,
                  width: logoSize,
                  height: logoSize,
                  fit: BoxFit.contain,
                  oversample: 2,
                ),
                const SizedBox(width: 14),
                // Channel info
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (isRecording) ...[
                            RecordingDot(color: colorScheme.error),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              showNumber && channel.channelNumber != null
                                  ? '${channel.channelNumber}  ${channel.name}'
                                  : channel.name,
                              style: Theme.of(context).textTheme.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (epg != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          epg!.current.displayTitle,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        LinearProgressIndicator(
                          value: epg!.progress,
                          backgroundColor: colorScheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation(
                            colorScheme.primary,
                          ),
                        ),
                      ] else
                        Text(
                          AppLocalizations.of(context).liveTvNoProgram,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontStyle: FontStyle.italic,
                              ),
                        ),
                    ],
                  ),
                ),
                // Favorite star
                if (isFavorite)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: AppIcon(
                      Icons.star,
                      color: colorScheme.tertiary,
                      size: 20 * scale,
                    ),
                  ),
                // Next program
                if (epg?.next != null)
                  SizedBox(
                    width: 160 * scale,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppLocalizations.of(context).liveTvNext,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        Text(
                          epg!.next!.displayTitle,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                        ),
                      ],
                    ),
                  ),
              ],
            ), // Row
          ), // inner Padding
        ), // SizedBox
      ), // DpadInkWell
    ); // outer Padding
  }
}
