import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/route_names.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart'
    show kCatalogKindVod;
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/favorites_service.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_loading_indicator.dart';
import 'package:m3u_tv/shared/catalog_window.dart';
import 'package:m3u_tv/shared/catalog_window_grid.dart';
import 'package:m3u_tv/shared/category_open_request.dart';
import 'package:m3u_tv/shared/formatters.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:m3u_tv/shared/media_category_nav.dart';
import 'package:m3u_tv/shared/media_rows_layout.dart';
import 'package:m3u_tv/shared/media_sort.dart';
import 'package:m3u_tv/shared/media_sort_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// VOD (Movies) screen with category filtering and poster grid.
///
/// Mirrors the RN HomeScreen Movies row and MovieDetailsScreen behavior:
/// - All Movies + category tabs
/// - Grid layout with poster thumbnails and ratings
/// - Category filtering
///
/// Every tab except Favorites is a [CatalogWindowGrid] paged straight from
/// the SQLite catalog (`CatalogRepository`) - the screen never holds the
/// full VOD catalog in memory. Favorites is a bounded id-list lookup instead
/// (typically a handful of items), not worth a windowed query.
class VodScreen extends ConsumerStatefulWidget {
  const VodScreen({
    super.key,
    required this.onVodSelect,
    required this.useSidebarLayout,
    this.favoritesService,
    this.onSidebarActivate,
    this.onEntryFocusScopeReady,
    this.onBackHandlerReady,
  });

  final void Function(VodItem) onVodSelect;

  /// TV/desktop (`true`): search+category render as a vertical strip beside
  /// the grid. Mobile (`false`): stacked at the top with a Filter button.
  final bool useSidebarLayout;
  final FavoritesService? favoritesService;
  final VoidCallback? onSidebarActivate;

  /// TV/desktop only: forwarded to [MediaCategoryNav.onEntryFocusScopeReady]
  /// so AppShell can always re-enter this screen's strip first when the
  /// sidebar deactivates.
  final ValueChanged<FocusScopeNode>? onEntryFocusScopeReady;

  /// TV/desktop only: called once with a handler AppShell offers Back to
  /// before its own handling. In the rows layout it leaves a category.
  final ValueChanged<bool Function()>? onBackHandlerReady;

  @override
  ConsumerState<VodScreen> createState() => _VodScreenState();
}

class _VodScreenState extends ConsumerState<VodScreen>
    with CategoryOpenRequestListener, MediaRowsLayout {
  static const double _minPosterCardWidth = 120;
  static const double _maxPosterCardWidth = 220;
  static const double _minCompactPosterCardWidth = 90;
  static const double _maxCompactPosterCardWidth = 140;
  static const _kFavoritesCategoryId = '__FAVORITES__';

  static const _searchDebounce = Duration(milliseconds: 200);

  String? _selectedCategory;
  String _query = '';
  // Lags [_query] by up to one debounce; drives the actual filtering so fast
  // typing over a large catalog does not re-scan it on every keystroke.
  String _appliedQuery = '';
  Timer? _debounce;

  Set<int> _favoriteIds = {};
  MediaSortOption _sortOption = MediaSortOption.defaultOrder;
  bool _favoritesFirst = true;
  List<VodItem> _favoriteItems = const [];
  bool _favoritesLoadedOnce = false;

  Map<String, int> _categoryCounts = const {};
  List<Category>? _countsFetchedForCategories;
  int _countsFetchedForFavoritesCount = -1;

  final FocusScopeNode _gridFocusNode = FocusScopeNode();
  final GlobalKey<MediaCategoryNavState> _navKey =
      GlobalKey<MediaCategoryNavState>();

  late final CatalogRepository _repo = ref.read(catalogRepositoryProvider);
  late final CatalogWindow<VodItem> _window = CatalogWindow<VodItem>(
    fetchPage: (offset, limit) async => const <VodItem>[],
    fetchCount: () async => 0,
  );

  @override
  void initState() {
    super.initState();
    initRowsLayout(
      useSidebarLayout: widget.useSidebarLayout,
      onEntryFocusScopeReady: widget.onEntryFocusScopeReady,
      onBackHandlerReady: widget.onBackHandlerReady,
    );
    _sortOption = _initialSortOption();
    _favoritesFirst = _initialFavoritesFirst();
    // Like Live TV and Home: pick up changes made elsewhere (a detail page,
    // a server sync) rather than only after this screen's own toggles.
    widget.favoritesService?.addListener(_onFavoritesChanged);
    unawaited(_loadFavorites());
    _reconfigureWindow();
    listenForCategoryRequests();
  }

  @override
  String? get selectedCategoryId => _selectedCategory;

  @override
  FocusScopeNode get gridFocusNode => _gridFocusNode;

  @override
  void selectCategory(String? id) {
    setState(() => _selectedCategory = id);
    if (id != _kFavoritesCategoryId) _reconfigureWindow();
  }

  @override
  String get categoryRoute => RouteNames.vod;

  /// Home's View all on a category row: that category, with no search
  /// narrowing it further.
  @override
  void openRequestedCategory(String categoryId) {
    if (isCategorySelectionGone(
      categoryId,
      ref.read(vodCategoriesProvider),
      favoritesId: _kFavoritesCategoryId,
    )) {
      return;
    }
    _debounce?.cancel();
    _query = '';
    _appliedQuery = '';
    selectCategory(categoryId);
  }

  /// The sort to open with: the persisted VOD sort when the user has opted
  /// in via Settings -> View -> Filter Persistence, otherwise
  /// [MediaSortOption.defaultOrder]. Reads the sync getters rather than
  /// awaiting the async ones so the very first [_reconfigureWindow] call
  /// already uses the right sort - main.dart preloads both keys into the
  /// service's in-memory cache during bootstrap, so by the time any screen
  /// mounts these are warm. Awaiting here instead would mean the window
  /// reconfigures twice on every cold start (once at the default order,
  /// again once the persisted value resolved) with a visible reorder in
  /// between.
  MediaSortOption _initialSortOption() {
    return ref.read(viewSettingsServiceProvider).vodBrowseOrder.sort;
  }

  /// Favorites First's starting state: the persisted VOD choice under Filter
  /// Persistence, otherwise on. Sync for the same reason as
  /// [_initialSortOption].
  bool _initialFavoritesFirst() {
    return ref.read(viewSettingsServiceProvider).vodBrowseOrder.favoritesFirst;
  }

  @override
  void dispose() {
    widget.favoritesService?.removeListener(_onFavoritesChanged);
    disposeRowsLayout();
    _debounce?.cancel();
    _gridFocusNode.dispose();
    _window.dispose();
    super.dispose();
  }

  void _reconfigureWindow() {
    final category = _selectedCategory;
    final categoryId = (category == null || category.isEmpty) ? null : category;
    final search = _appliedQuery.trim().isEmpty ? null : _appliedQuery.trim();
    unawaited(
      _window.configure(
        fetchPage: (offset, limit) => _repo.pageActiveItems<VodItem>(
          kind: kCatalogKindVod,
          categoryId: categoryId,
          search: search,
          sort: catalogSortFor(_sortOption),
          favoritesFirst: _favoritesFirst ? _favoriteIds : const {},
          offset: offset,
          limit: limit,
        ),
        fetchCount: () => _repo.countActiveItems(
          kind: kCatalogKindVod,
          categoryId: categoryId,
          search: search,
        ),
      ),
    );
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _appliedQuery = '';
      _reconfigureWindow();
      return;
    }
    // Apply the first character of a fresh query immediately; only throttle
    // subsequent keystrokes while a filtered result is already on screen.
    if (_appliedQuery.isEmpty) {
      _appliedQuery = value;
      _reconfigureWindow();
      return;
    }
    _debounce = Timer(_searchDebounce, () {
      if (mounted && value != _appliedQuery) {
        setState(() => _appliedQuery = value);
        _reconfigureWindow();
      }
    });
  }

  /// A catalog load replaced the rows under the window (a refresh, or a
  /// switch to another playlist): re-read them, falling back to All when the
  /// selected category is not in the new catalog.
  void _onCatalogReloaded(List<Category>? previous, List<Category> next) {
    if (identical(previous, next)) return;
    if (isCategorySelectionGone(
      _selectedCategory,
      next,
      favoritesId: _kFavoritesCategoryId,
    )) {
      setState(() => _selectedCategory = null);
      _reconfigureWindow();
    } else {
      unawaited(_window.refresh());
    }
  }

  void _onFavoritesChanged() => unawaited(_loadFavorites());

  Future<void> _loadFavorites() async {
    final service = widget.favoritesService;
    if (service == null) {
      if (mounted) setState(() => _favoritesLoadedOnce = true);
      return;
    }
    final ids = await service.all();
    final items = ids.isEmpty
        ? const <VodItem>[]
        : await _repo.activeItemsByIds<VodItem>(
            kind: kCatalogKindVod,
            ids: ids,
          );
    if (!mounted) return;
    final orderChanged = !setEquals(ids, _favoriteIds);
    // The Favorites tab only shows while there are favorites, so leave it
    // when the last one goes (or another playlist has none).
    final leaveFavoritesTab =
        ids.isEmpty && _selectedCategory == _kFavoritesCategoryId;
    setState(() {
      _favoriteIds = ids;
      _favoriteItems = items;
      _favoritesLoadedOnce = true;
      if (leaveFavoritesTab) _selectedCategory = null;
    });
    if (leaveFavoritesTab) {
      _reconfigureWindow();
    } else if (_favoritesFirst && orderChanged) {
      // Also covers the first load: the grid doesn't wait on the favorites
      // read, so the favorites move up in place once it resolves.
      unawaited(_window.refresh());
    }
  }

  /// Applies [_sortOption] to the (already category/query-filtered)
  /// favorites list - see [sortMediaItems].
  List<VodItem> _sortedFavorites(List<VodItem> items) => sortMediaItems(
    items,
    _sortOption,
    nameOf: (item) => item.name,
    ratingOf: (item) => item.rating,
    yearOf: (item) => int.tryParse(item.year ?? ''),
    recencyOf: (item) => item.addedAt,
  );

  /// Refreshes tab-count labels (total / favorites / per-category) when the
  /// category list changes (a fresh catalog load) or the favorites count
  /// changes. Cheap: one unfiltered count plus one query per category,
  /// versus scanning the whole catalog in Dart.
  void _ensureCounts(List<Category> categories) {
    if (identical(categories, _countsFetchedForCategories) &&
        _favoriteIds.length == _countsFetchedForFavoritesCount) {
      return;
    }
    _countsFetchedForCategories = categories;
    _countsFetchedForFavoritesCount = _favoriteIds.length;
    final favoritesSnapshotCount = _favoriteIds.length;
    unawaited(_computeCounts(categories, favoritesSnapshotCount));
  }

  Future<void> _computeCounts(
    List<Category> categories,
    int favoritesCount,
  ) async {
    final total = await _repo.countActiveItems(kind: kCatalogKindVod);
    final perCategory = await _repo.activeCategoryCounts(
      kind: kCatalogKindVod,
      categoryIds: categories.map((c) => c.id).toList(growable: false),
    );
    if (!mounted) return;
    setState(() {
      _categoryCounts = {
        '': total,
        if (favoritesCount > 0) _kFavoritesCategoryId: favoritesCount,
        ...perCategory,
      };
    });
  }

  List<CategoryTabData> _tabs(List<Category> categories) {
    final l = AppLocalizations.of(context);
    return [
      CategoryTabData(id: '', name: l.vodAllMovies),
      if (_favoriteIds.isNotEmpty)
        CategoryTabData(id: _kFavoritesCategoryId, name: l.liveTvFavorites),
      ...categories.map((c) => CategoryTabData(id: c.id, name: c.name)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isBootstrapping = ref.watch(isBootstrappingProvider);
    final isConfigured = ref.watch(isConfiguredProvider);
    final categories = ref.watch(vodCategoriesProvider);
    ref.listen<List<Category>>(vodCategoriesProvider, _onCatalogReloaded);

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

    _ensureCounts(categories);
    final isFavoritesTab = _selectedCategory == _kFavoritesCategoryId;
    final l = AppLocalizations.of(context);
    if (usesRowsLayout) {
      return Scaffold(
        body: buildRowsLayout(
          tabs: _tabs(categories),
          query: _query,
          onQueryChanged: _onQueryChanged,
          searchHint: l.vodSearchHint,
          sortButton: _buildSortButton(context),
          onSidebarActivate: widget.onSidebarActivate,
          hasCategories: categories.isNotEmpty,
          rowsBuilder: (focusNode, onTopEdge) =>
              _buildCategoryRows(categories, focusNode, onTopEdge),
          gridBuilder: () => isFavoritesTab
              ? _buildFavoritesContent()
              : _buildWindowedContent(_window),
        ),
      );
    }
    final nav = MediaCategoryNav(
      key: _navKey,
      useSidebarLayout: widget.useSidebarLayout,
      query: _query,
      onQueryChanged: _onQueryChanged,
      searchHint: l.vodSearchHint,
      tabs: _tabs(categories),
      selectedId: _selectedCategory ?? '',
      onSelected: selectCategory,
      filterButtonLabel: l.mediaCategoryFilterButton,
      filterScreenTitle: l.mediaCategoryFilterScreenTitle,
      categoryCounts: _categoryCounts,
      onSidebarActivate: widget.onSidebarActivate,
      gridFocusScopeNode: _gridFocusNode,
      memoryKeyPrefix: 'vod',
      onEntryFocusScopeReady: widget.onEntryFocusScopeReady,
      leading: _buildSortButton(context),
    );
    final content = Expanded(
      child: isFavoritesTab
          ? _buildFavoritesContent()
          : _buildWindowedContent(_window),
    );

    return Scaffold(
      body: widget.useSidebarLayout
          ? Row(children: [nav, content])
          : Column(children: [nav, content]),
    );
  }

  Widget _buildCategoryRows(
    List<Category> categories,
    FocusScopeNode focusNode,
    VoidCallback onTopEdge,
  ) {
    final sort = _sortOption;
    final favoritesFirst = _favoritesFirst ? _favoriteIds : const <int>{};
    return MediaCategoryRows<VodItem>(
      categories: categories,
      orderKey: (sort, favoritesFirst),
      fetch: (categoryId, limit) => _repo.pageActiveItems<VodItem>(
        kind: kCatalogKindVod,
        categoryId: categoryId,
        sort: catalogSortFor(sort),
        favoritesFirst: favoritesFirst,
        offset: 0,
        limit: limit,
      ),
      itemBuilder: _previewItem,
      titleIcon: Icons.movie,
      emptyLabel: AppLocalizations.of(context).homeNoMovies,
      onViewAll: openCategoryFromRow,
      focusNode: focusNode,
      onTopEdge: onTopEdge,
      onSidebarActivate: widget.onSidebarActivate,
      autofocus: contentMayAutofocus,
    );
  }

  Widget _buildFavoritesContent() {
    if (!_favoritesLoadedOnce) {
      return const Center(child: AppLoadingIndicator());
    }
    if (_favoriteItems.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context).homeNoMovies,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    return _buildGrid(_sortedFavorites(_favoriteItems));
  }

  /// Each category opens at its top in the rows layout, where it is a page
  /// of its own rather than a filter on the grid beside it.
  Key? get _gridKey =>
      usesRowsLayout ? ValueKey('grid/$_selectedCategory') : null;

  DpadEdgeBehavior? get _gridUpEdge =>
      usesRowsLayout ? DpadEdgeBehavior.stop : null;

  void _onGridEdge(TraversalDirection direction) {
    if (direction == TraversalDirection.up) focusTopNav();
    if (direction != TraversalDirection.left) return;
    if (widget.useSidebarLayout && !usesRowsLayout) {
      _navKey.currentState?.requestFocus();
    } else {
      widget.onSidebarActivate?.call();
    }
  }

  Widget _buildGrid(List<VodItem> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth =
            constraints.maxWidth - MediaBrowsingMetrics.contentPadding * 2;
        final columnCount = _posterColumnCount(
          availableWidth,
          FontSizeScope.scaleOf(context),
        );

        return FocusScope(
          node: _gridFocusNode,
          child: DpadRegion(
            memoryKey: 'vod/grid',
            horizontalEdge: DpadEdgeBehavior.stop,
            upEdge: _gridUpEdge,
            onEdge: _onGridEdge,
            child: ScrollbarGridView(
              key: _gridKey,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columnCount,
                childAspectRatio: usesRowsLayout
                    ? MediaBrowsingMetrics.compactPosterCardWidth /
                          MediaBrowsingMetrics.compactPosterCardHeight
                    : 0.6,
                mainAxisSpacing: MediaBrowsingMetrics.itemGap,
                crossAxisSpacing: MediaBrowsingMetrics.itemGap,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) =>
                  _vodCard(items[index], autofocus: index == 0),
            ),
          ),
        );
      },
    );
  }

  Widget _vodCard(VodItem item, {required bool autofocus}) => MediaPreviewCard(
    posterStyle: true,
    keepAlive: false,
    autofocus: autofocus && contentMayAutofocus,
    item: _previewItem(item),
  );

  MediaPreviewItem _previewItem(VodItem item) => MediaPreviewItem(
    title: item.name,
    imageUrl: item.logoUrl,
    subtitle: item.year,
    ratingLabel: item.rating == null ? null : formatRating(item.rating!),
    fallbackIcon: Icons.movie,
    isFavorite: _favoriteIds.contains(item.id),
    onTap: () => widget.onVodSelect(item),
    onLongTap: widget.favoritesService == null
        ? null
        : () async {
            await widget.favoritesService!.toggle(item.id);
            await _loadFavorites();
          },
  );

  /// Windowed grid: same layout/focus wiring as [_buildGrid], but driven by
  /// [window] (paged from SQLite) instead of an in-memory list, and only
  /// [CatalogWindowGrid.lookAheadRows] worth of items are ever materialized
  /// into [VodItem]s/widgets at once, regardless of catalog size.
  Widget _buildWindowedContent(CatalogWindow<VodItem> window) {
    return AnimatedBuilder(
      animation: window,
      builder: (context, _) {
        if (!window.hasLoadedOnce && window.error == null) {
          return const Center(child: AppLoadingIndicator());
        }
        // A database that never opens must not strand the user on a spinner
        // forever.
        if (window.error != null && !window.hasLoadedOnce) {
          return Center(
            child: Text(
              AppLocalizations.of(context).vodLoadFailed,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          );
        }
        if (window.totalCount == 0) {
          return Center(
            child: Text(
              AppLocalizations.of(context).homeNoMovies,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth =
                constraints.maxWidth - MediaBrowsingMetrics.contentPadding * 2;
            final columnCount = _posterColumnCount(
              availableWidth,
              FontSizeScope.scaleOf(context),
            );
            return FocusScope(
              node: _gridFocusNode,
              child: DpadRegion(
                memoryKey: 'vod/grid',
                horizontalEdge: DpadEdgeBehavior.stop,
                upEdge: _gridUpEdge,
                onEdge: _onGridEdge,
                child: CatalogWindowGrid<VodItem>(
                  key: _gridKey,
                  window: window,
                  crossAxisCount: columnCount,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columnCount,
                    childAspectRatio: usesRowsLayout
                        ? MediaBrowsingMetrics.compactPosterCardWidth /
                              MediaBrowsingMetrics.compactPosterCardHeight
                        : 0.6,
                    mainAxisSpacing: MediaBrowsingMetrics.itemGap,
                    crossAxisSpacing: MediaBrowsingMetrics.itemGap,
                  ),
                  itemBuilder: (context, index, item) =>
                      _vodCard(item, autofocus: index == 0),
                  placeholderBuilder: (context, index) =>
                      const CatalogGridPlaceholder(),
                ),
              ),
            );
          },
        );
      },
    );
  }

  int _posterColumnCount(double availableWidth, double scale) {
    final maxCardWidth =
        (usesRowsLayout ? _maxCompactPosterCardWidth : _maxPosterCardWidth) *
        scale;
    final minCardWidth =
        (usesRowsLayout ? _minCompactPosterCardWidth : _minPosterCardWidth) *
        scale;
    final minimumColumns =
        ((availableWidth + MediaBrowsingMetrics.itemGap) /
                (maxCardWidth + MediaBrowsingMetrics.itemGap))
            .ceil();
    final maximumColumns =
        ((availableWidth + MediaBrowsingMetrics.itemGap) /
                (minCardWidth + MediaBrowsingMetrics.itemGap))
            .floor();
    return minimumColumns.clamp(1, maximumColumns.clamp(1, 100));
  }

  /// Rendered as [MediaCategoryNav.leading] in both layouts - alongside the
  /// vertical category list on TV/desktop, next to the "Filter" button on
  /// mobile - so sorting is discoverable and one press away regardless of
  /// layout, instead of hidden behind a press-and-hold on a category chip
  /// that visually suggested a per-category action it wasn't. The label
  /// doubles as a status indicator - see [mediaSortButtonLabel].
  Widget _buildSortButton(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AppButton(
      icon: Icons.sort,
      label: mediaSortButtonLabel(l, _sortOption),
      onPressed: () => _showSortMenu(context),
    );
  }

  /// Opens the shared "Sort By" modal. Reads [ViewSettingsService
  /// .rememberMediaSort] fresh on each open so a change to the Settings
  /// toggle in another tab is honored on next open, then applies the user's
  /// selection (or no-op on dismiss): always updates the local
  /// [_sortOption]/[_favoritesFirst]; only writes back to the service when
  /// persistence is currently on.
  Future<void> _showSortMenu(BuildContext context) async {
    final service = ref.read(viewSettingsServiceProvider);
    final remember = await service.rememberMediaSort();
    if (!mounted || !context.mounted) return;

    var favoritesFirst = _favoritesFirst;
    final selected = await showMediaSortDialog(
      context,
      title: AppLocalizations.of(context).vodSortDialogTitle,
      current: _sortOption,
      recentOption: MediaSortOption.recentlyAdded,
      favoritesFirst: favoritesFirst,
      // Applied once the dialog closes rather than per flip: reloading the
      // grid behind the open dialog rebuilds its autofocus card, which can
      // pull focus out from under the dialog.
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
    service.setVodBrowseOrder((
      sort: _sortOption,
      favoritesFirst: _favoritesFirst,
    ));
    if (!remember) return;
    if (selected != null) unawaited(service.setVodSortOption(selected));
    if (favoritesFirstChanged) {
      unawaited(service.setVodFavoritesFirst(favoritesFirst));
    }
  }
}
