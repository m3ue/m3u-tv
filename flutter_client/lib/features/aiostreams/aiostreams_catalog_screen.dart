import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:m3u_tv/features/aiostreams/aiostreams_detail_screen.dart';
import 'package:m3u_tv/features/home/home_spotlight.dart';
import 'package:m3u_tv/features/home/home_spotlight_hero.dart';
import 'package:m3u_tv/features/player/resume_modal.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/services/aiostreams_api_service.dart';
import 'package:m3u_tv/services/aiostreams_favorites_service.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/services/xtream_service.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_icons.dart';
import 'package:m3u_tv/shared/app_loading_indicator.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/continue_watching_items.dart';
import 'package:m3u_tv/shared/dpad_ink_well.dart';
import 'package:m3u_tv/shared/formatters.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Returns a display-friendly title for a catalog, appending the media type
/// label when the catalog name doesn't already imply it.
String _catalogDisplayTitle(AppLocalizations l, AIOStreamsCatalog catalog) {
  final name = catalog.name;
  final lower = name.toLowerCase();
  final hasTypeHint =
      lower.contains('movie') ||
      lower.contains('series') ||
      lower.contains('film') ||
      lower.contains('show') ||
      lower.contains(' tv');
  if (hasTypeHint) return name;
  final suffix = catalog.type == 'series' ? l.navSeries : l.navVod;
  return '$name $suffix';
}

/// Row-header icon for a catalog: the series glyph for series catalogs, the
/// movie glyph otherwise - matching the fallback icons used on the cards.
IconData _catalogTypeIcon(AIOStreamsCatalog catalog) =>
    catalog.type == 'series' ? Icons.tv : Icons.movie;

/// Full-screen "View All" browser for a single AIOStreams catalog, opened
/// from the View All card at the end of its row on the AIOStreams tab.
///
/// Pages through the catalog with the Stremio `skip` extra (an item offset)
/// as focus or scroll nears the end of the grid, or on the Load more button,
/// and searches it when the catalog is searchable.
class AIOStreamsCatalogScreen extends StatefulWidget {
  const AIOStreamsCatalogScreen({
    super.key,
    required this.integrationId,
    required this.catalog,
    required this.apiService,
    required this.onItemSelect,
    this.favoritesService,
    this.onSidebarActivate,
  });

  final int integrationId;
  final AIOStreamsCatalog catalog;
  final AIOStreamsApiService apiService;
  final void Function(AIOStreamsItem) onItemSelect;
  final AIOStreamsFavoritesService? favoritesService;
  final VoidCallback? onSidebarActivate;

  @override
  State<AIOStreamsCatalogScreen> createState() =>
      _AIOStreamsCatalogScreenState();
}

class _AIOStreamsCatalogScreenState extends State<AIOStreamsCatalogScreen> {
  /// Focusing a card within this many of the last one fetches the next page,
  /// so D-pad browsing rarely has to wait on the Load more button.
  static const int _prefetchThreshold = 12;

  final List<AIOStreamsItem> _items = [];
  final Set<String> _itemIds = {};
  final ScrollController _scrollController = ScrollController();

  bool _loading = false;
  bool _hasMore = true;

  /// Offset of the next page, counted in items the addon has returned
  /// (before de-duplication), since that is what `skip` pages by.
  int _skip = 0;
  String _search = '';
  Timer? _searchDebounce;

  /// Bumped when the search changes so a page still in flight for the old
  /// query is dropped instead of appended to the new results.
  int _generation = 0;
  Set<String> _favoriteIds = const {};

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    widget.favoritesService?.addListener(_onFavoritesChanged);
    unawaited(_loadFavorites());
    unawaited(_loadPage());
  }

  @override
  void dispose() {
    widget.favoritesService?.removeListener(_onFavoritesChanged);
    _scrollController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onFavoritesChanged() => unawaited(_loadFavorites());

  Future<void> _loadFavorites() async {
    final favorites = await widget.favoritesService?.all() ?? const [];
    if (mounted) {
      setState(() => _favoriteIds = favorites.map((f) => f.id).toSet());
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      unawaited(_loadMore());
    }
  }

  Future<void> _loadPage() async {
    if (_loading) return;
    final generation = _generation;
    setState(() => _loading = true);

    final results = await widget.apiService.getCatalog(
      widget.integrationId,
      widget.catalog.type,
      widget.catalog.id,
      skip: _skip,
      search: _search.isEmpty ? null : _search,
    );

    if (!mounted) return;
    if (generation != _generation) {
      // The search changed while this page was loading; start the new
      // query's first page now that the old request is out of the way.
      setState(() => _loading = false);
      unawaited(_loadPage());
      return;
    }

    // A page that is empty or adds nothing new ends paging. Addon page
    // sizes vary, so a short page alone isn't proof of the end, and a
    // catalog that ignores `skip` would otherwise repeat its first page
    // forever.
    final newItems = results
        .where((item) => _itemIds.add(item.id))
        .toList(growable: false);
    setState(() {
      _items.addAll(newItems);
      _skip += results.length;
      _hasMore = newItems.isNotEmpty;
      _loading = false;
    });
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    await _loadPage();
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted && query != _search) {
        setState(() {
          _search = query;
          _generation++;
          _items.clear();
          _itemIds.clear();
          _skip = 0;
          _hasMore = true;
        });
        unawaited(_loadPage());
      }
    });
  }

  void _onCardFocused(int index) {
    if (index >= _items.length - _prefetchThreshold) {
      unawaited(_loadMore());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final favoritesService = widget.favoritesService;

    return DpadRegion(
      horizontalEdge: DpadEdgeBehavior.stop,
      onEdge: (direction) {
        if (direction == TraversalDirection.left) {
          widget.onSidebarActivate?.call();
        }
      },
      child: Scaffold(
        body: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        DpadInkWell(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(50),
                          ),
                          onTap: () => Navigator.of(context).maybePop(),
                          child: IconButton(
                            icon: AppIcon(
                              AppIcons.back(context),
                              size: 24 * scale,
                            ),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ),
                        SizedBox(width: 12 * scale),
                        Expanded(
                          child: Text(
                            _catalogDisplayTitle(l, widget.catalog),
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.catalog.searchable) ...[
                      const SizedBox(height: 16),
                      // activateOnSelect: D-padding down to the grid passes
                      // over this field, so it must not grab the keyboard
                      // until Select is pressed on it.
                      InlineMediaSearchField(
                        query: _search,
                        hintText: l.aiostreamsSearchHint,
                        activateOnSelect: true,
                        onChanged: _onSearchChanged,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_items.isEmpty && !_loading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text(l.aiostrreamsCatalogEmpty)),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: MediaBrowsingMetrics.contentPadding,
                ),
                // Poster grid sized to match the Movies / Series listing pages
                // (see VodScreen / SeriesScreen): cards up to 220 wide at a
                // 0.6 aspect ratio, rendered with the shared MediaPreviewCard.
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    childCount: _items.length,
                    (context, index) {
                      final item = _items[index];
                      return MediaPreviewCard(
                        posterStyle: true,
                        keepAlive: false,
                        autofocus: index == 0,
                        item: MediaPreviewItem(
                          title: item.name,
                          imageUrl: item.poster,
                          subtitle: item.year ?? item.type,
                          ratingLabel: formatRatingText(item.imdbRating),
                          fallbackIcon: item.type == 'series'
                              ? Icons.tv
                              : Icons.movie,
                          fallbackTitle: item.name,
                          isFavorite: _favoriteIds.contains(item.id),
                          onTap: () => widget.onItemSelect(item),
                          onFocused: () => _onCardFocused(index),
                          onLongTap: favoritesService == null
                              ? null
                              : () => unawaited(
                                  favoritesService.toggle(
                                    AIOStreamsFavoriteItem(
                                      id: item.id,
                                      type: item.type,
                                      name: item.name,
                                      integrationId: widget.integrationId,
                                      poster: item.poster,
                                    ),
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: MediaBrowsingMetrics.itemGap,
                    crossAxisSpacing: MediaBrowsingMetrics.itemGap,
                    childAspectRatio: 0.6,
                  ),
                ),
              ),
            if (_loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: AppLoadingIndicator()),
                ),
              ),
            if (_hasMore && !_loading && _items.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: DpadInkWell(
                      borderRadius: const BorderRadius.all(Radius.circular(8)),
                      onTap: () => unawaited(_loadMore()),
                      child: FilledButton(
                        onPressed: () => unawaited(_loadMore()),
                        child: Text(l.aiostreamsLoadMore),
                      ),
                    ),
                  ),
                ),
              ),
            // The bottom nav is hidden on this page, so nothing else clears
            // the system navigation bar.
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Large, always-focusable search affordance shown at the top of the
/// AIOStreams home tab in place of a small header icon button, so it's
/// easy to hit with a remote and stays reachable via D-pad navigation.
class _AIOStreamsSearchEntry extends StatelessWidget {
  const _AIOStreamsSearchEntry({required this.hintText, required this.onTap});

  final String hintText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DpadInkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      color: colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            AppIcon(Icons.search, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                hintText,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top-level screen for the AIOStreams nav tab.
/// Shows all integrations with their catalogs as horizontal rows,
/// plus optional Continue Watching, My Favorites, and Search sections.
class AIOStreamsHomeScreen extends StatefulWidget {
  const AIOStreamsHomeScreen({
    super.key,
    required this.integrations,
    required this.apiService,
    required this.onItemSelect,
    required this.onPlay,
    required this.onSearchSelect,
    this.onCatalogSelect,
    this.favoritesService,
    this.progressList = const [],
    this.onSidebarActivate,
    this.onSetWatchState,
    this.useSidebarLayout = false,
    this.viewSettingsService,
  });

  final List<AIOStreamsIntegration> integrations;
  final AIOStreamsApiService apiService;
  final void Function(AIOStreamsItem, int integrationId) onItemSelect;
  final void Function(PlayerArgs) onPlay;
  final VoidCallback onSearchSelect;

  /// Opens a catalog's full "View All" grid. Null hides the rows' View All
  /// cards.
  final void Function(AIOStreamsCatalog catalog, int integrationId)?
  onCatalogSelect;
  final AIOStreamsFavoritesService? favoritesService;
  final List<Progress> progressList;
  final VoidCallback? onSidebarActivate;

  /// Flips a Continue Watching entry to watched / unwatched from the resume
  /// modal's manage actions. Mirrors the Home row and player flows.
  final Future<void> Function(Progress progress, {required bool watched})?
  onSetWatchState;

  /// Whether this tab is hosted inside AppShell's TV/desktop sidebar layout,
  /// so the child [MediaPreviewSection]s size their cards identically to the
  /// Home screen's rows (see [MediaPreviewSection.useSidebarLayout]).
  final bool useSidebarLayout;

  /// Source of the Home screen style. In the sidebar layout the Spotlight
  /// style gives this tab the same hero as Home; null keeps the plain list.
  final ViewSettingsService? viewSettingsService;

  @override
  State<AIOStreamsHomeScreen> createState() => _AIOStreamsHomeScreenState();
}

class _AIOStreamsHomeScreenState extends State<AIOStreamsHomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final HomeSpotlightController _spotlight = HomeSpotlightController();

  /// Catalog metas already carry the art and plot, so nothing is fetched.
  final HomeSpotlightEnricher _enricher = HomeSpotlightEnricher();
  List<AIOStreamsFavoriteItem> _favorites = const [];
  late HomeScreenStyle _style;

  Set<String> get _favoriteIds => _favorites.map((f) => f.id).toSet();

  bool get _hasSearchableCatalog => widget.integrations.any(
    (i) => i.catalogs.any((c) => c.searchable),
  );

  @override
  void initState() {
    super.initState();
    widget.favoritesService?.addListener(_onFavoritesChanged);
    unawaited(_loadFavorites());
    _style =
        widget.viewSettingsService?.homeScreenStyleCached ??
        (widget.viewSettingsService == null
            ? HomeScreenStyle.simplified
            : HomeScreenStyle.rich);
    widget.viewSettingsService?.addListener(_onViewSettingsChanged);
    unawaited(_loadStyle());
  }

  @override
  void didUpdateWidget(AIOStreamsHomeScreen old) {
    super.didUpdateWidget(old);
    if (old.favoritesService != widget.favoritesService) {
      old.favoritesService?.removeListener(_onFavoritesChanged);
      widget.favoritesService?.addListener(_onFavoritesChanged);
      unawaited(_loadFavorites());
    }
    if (old.viewSettingsService != widget.viewSettingsService) {
      old.viewSettingsService?.removeListener(_onViewSettingsChanged);
      widget.viewSettingsService?.addListener(_onViewSettingsChanged);
      unawaited(_loadStyle());
    }
  }

  @override
  void dispose() {
    widget.favoritesService?.removeListener(_onFavoritesChanged);
    widget.viewSettingsService?.removeListener(_onViewSettingsChanged);
    _scrollController.dispose();
    _spotlight.dispose();
    super.dispose();
  }

  void _onViewSettingsChanged() => unawaited(_loadStyle());

  Future<void> _loadStyle() async {
    final service = widget.viewSettingsService;
    if (service == null) return;
    final style = await service.homeScreenStyle();
    if (!mounted || style == _style) return;
    // The rows remount under the new layout; without this the hero would
    // describe whatever was focused before the switch until focus moves.
    _spotlight.reset();
    setState(() => _style = style);
  }

  void _onFavoritesChanged() => unawaited(_loadFavorites());

  Future<void> _loadFavorites() async {
    final favs = await widget.favoritesService?.all() ?? const [];
    if (mounted) setState(() => _favorites = favs);
  }

  /// Focus entering the top row snaps the page all the way up so the search
  /// entry above it is back in view. The focused card's own reveal scroll
  /// starts in a post-frame callback and, coming down from search, would
  /// nudge the page down first. A microtask after that frame runs once every
  /// post-frame callback has, but before the reveal's first tick, so this
  /// replaces the reveal before it moves anything. It must run even when the
  /// page is already at the top: `animateTo` to the current offset becomes a
  /// `jumpTo`, which is what cancels the pending reveal.
  void _onTopRowFocusChange(bool hasFocus) {
    if (!hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduleMicrotask(() {
        if (!mounted || !_scrollController.hasClients) return;
        final position = _scrollController.position;
        unawaited(
          position.animateTo(
            position.minScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          ),
        );
      });
    });
  }

  Future<void> _playContinueWatching(
    BuildContext context, {
    required Progress progress,
    required String itemId,
    required int integrationId,
    required bool isSeries,
  }) async {
    // 1. Resume modal when there is meaningful progress. Mirrors the Home row
    //    and player flows: manage actions ("Clear progress" / "Mark watched")
    //    are offered and handled here too.
    double startPosition = 0;
    if (progress.positionSeconds > 0 && !progress.completed) {
      final chosen = await showResumeModal(
        context,
        title: progress.title ?? itemId,
        positionSeconds: progress.positionSeconds,
        showManageActions: true,
      );
      if (chosen == null) return; // dismissed
      switch (chosen.action) {
        case ResumeAction.resume:
          startPosition = chosen.startPositionSeconds;
        case ResumeAction.startOver || ResumeAction.watchLive:
          startPosition = 0;
        case ResumeAction.clearProgress:
          await widget.onSetWatchState?.call(progress, watched: false);
          return;
        case ResumeAction.markWatched:
          await widget.onSetWatchState?.call(progress, watched: true);
          return;
      }
    }

    if (!context.mounted) return;

    // 2. Build the stream ID. Series episodes use the Stremio
    //    "{seriesId}:{season}:{episode}" convention.
    final streamId =
        isSeries &&
            progress.seasonNumber != null &&
            progress.episodeNumber != null
        ? '$itemId:${progress.seasonNumber}:${progress.episodeNumber}'
        : itemId;
    final type = isSeries ? 'series' : 'movie';
    final title = isSeries && progress.episodeTitle != null
        ? '${progress.title ?? itemId} — ${progress.episodeTitle}'
        : progress.title ?? itemId;

    // 3. Show stream picker, then play.
    await showAppModalSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AIOStreamsStreamPickerSheet(
        integrationId: integrationId,
        type: type,
        id: streamId,
        apiService: widget.apiService,
        onStreamSelected: (stream) {
          Navigator.of(context).pop();
          widget.onPlay(
            PlayerArgs(
              streamUrl: stream.url,
              title: title,
              type: type,
              startPosition: startPosition,
              headers: _proxyRequestHeaders(stream.behaviorHints),
              metadata: <String, Object?>{
                'aiostreams': true,
                'aio_item_id': itemId,
                'aio_integration_id': integrationId,
                'title': progress.title ?? itemId,
                if (isSeries && progress.title != null)
                  'series_name': progress.title,
                if (progress.thumbnailUrl != null)
                  'thumbnail_url': progress.thumbnailUrl,
                if (progress.backdropUrl != null)
                  'backdrop_url': progress.backdropUrl,
                if (progress.seasonNumber != null)
                  'season_number': progress.seasonNumber,
                if (progress.episodeNumber != null)
                  'episode_number': progress.episodeNumber,
                if (progress.episodeTitle != null)
                  'episode_title': progress.episodeTitle,
                if (progress.year != null) 'year': progress.year,
                if (progress.rating != null) 'rating': progress.rating,
                if (progress.plot != null) 'plot': progress.plot,
                'source': stream.name,
                'quality': stream.title,
              },
            ),
          );
        },
      ),
    );
  }

  static Map<String, String> _proxyRequestHeaders(
    Map<String, dynamic> behaviorHints,
  ) {
    final proxyHeaders = behaviorHints['proxyHeaders'];
    if (proxyHeaders is! Map) return const {};
    final request = proxyHeaders['request'];
    if (request is! Map) return const {};
    final result = <String, String>{};
    request.forEach((key, value) {
      if (key is String && value is String && value.isNotEmpty) {
        result[key] = value;
      }
    });
    return result.isEmpty ? const {} : result;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    if (widget.integrations.isEmpty) {
      return Scaffold(
        body: Center(child: Text(l.aiostrreamsCatalogEmpty)),
      );
    }

    final continueWatching = widget.progressList
        .where((p) => p.aioItemId != null && isContinueWatchingEligible(p))
        .toList(growable: false);
    // The spotlight follows D-pad/mouse focus, so touch layouts always get
    // the plain list.
    final rich =
        widget.useSidebarLayout &&
        widget.viewSettingsService != null &&
        _style == HomeScreenStyle.rich;
    final spotlight = rich ? _spotlight : null;
    final rows = _buildRows(context, l, continueWatching, spotlight);
    final searchEntry = _hasSearchableCatalog
        // Its own region: in the page's region, Down would find nothing
        // there (each row is a nested region), so dpad would scroll the page
        // most of a viewport looking for more before settling on the top row.
        ? DpadRegion(
            horizontalEdge: DpadEdgeBehavior.stop,
            onEdge: (direction) {
              if (direction == TraversalDirection.left) {
                widget.onSidebarActivate?.call();
              }
            },
            child: _AIOStreamsSearchEntry(
              hintText: l.aiostreamsSearchHint,
              onTap: widget.onSearchSelect,
            ),
          )
        : null;

    if (rich) {
      return Scaffold(
        body: DpadRegion(
          horizontalEdge: DpadEdgeBehavior.stop,
          onEdge: (direction) {
            if (direction == TraversalDirection.left) {
              widget.onSidebarActivate?.call();
            }
          },
          child: RichHomeLayout(
            controller: _spotlight,
            enricher: _enricher,
            rows: [
              if (searchEntry != null)
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: MediaBrowsingMetrics.pagePadding,
                  ),
                  child: searchEntry,
                ),
              ...rows,
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: DpadRegion(
        horizontalEdge: DpadEdgeBehavior.stop,
        onEdge: (direction) {
          if (direction == TraversalDirection.left) {
            widget.onSidebarActivate?.call();
          }
        },
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.all(MediaBrowsingMetrics.pagePadding),
          children: [
            if (searchEntry != null) ...[
              searchEntry,
              const SizedBox(height: MediaBrowsingMetrics.pagePadding),
            ],
            for (final (index, row) in rows.indexed)
              if (index == 0)
                Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onFocusChange: _onTopRowFocusChange,
                  child: row,
                )
              else
                row,
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRows(
    BuildContext context,
    AppLocalizations l,
    List<Progress> continueWatching,
    HomeSpotlightController? spotlight,
  ) {
    return [
      // Continue Watching row (landscape style to match home screen)
      if (continueWatching.isNotEmpty)
        MediaPreviewSection(
          title: l.aiostreamsContinueWatching,
          titleIcon: Icons.history,
          emptyLabel: '',
          landscapeStyle: true,
          useSidebarLayout: widget.useSidebarLayout,
          items: continueWatching
              .map((p) {
                final fraction =
                    (p.durationSeconds != null && p.durationSeconds! > 0)
                    ? (p.positionSeconds / p.durationSeconds!).clamp(
                        0.0,
                        1.0,
                      )
                    : null;
                final isSeries =
                    p.seasonNumber != null || p.episodeNumber != null;
                final itemId = p.aioItemId!;
                final integrationId = p.aioIntegrationId ?? 0;
                final seOverlay = p.seasonNumber != null
                    ? 'S${p.seasonNumber}${p.episodeNumber != null ? ' E${p.episodeNumber}' : ''}'
                    : null;
                return MediaPreviewItem(
                  title: p.title ?? itemId,
                  imageUrl: p.thumbnailUrl ?? p.backdropUrl,
                  subtitle: p.episodeTitle,
                  overlayLabel: seOverlay ?? p.year,
                  fallbackIcon: isSeries ? Icons.tv : Icons.movie,
                  fallbackTitle: p.title ?? itemId,
                  progressFraction: p.upNext ? null : fraction,
                  upNextLabel: p.upNext ? l.homeUpNext : null,
                  isFavorite: _favoriteIds.contains(itemId),
                  overlayBadges: <String>[
                    ?formatRatingText(p.rating),
                    if (p.runtime != null) p.runtime!,
                  ],
                  onTap: () => _playContinueWatching(
                    context,
                    progress: p,
                    itemId: itemId,
                    integrationId: integrationId,
                    isSeries: isSeries,
                  ),
                  onFocused: spotlight == null
                      ? null
                      : () => spotlight.select(ProgressSpotlightTarget(p)),
                  onHoverChanged: spotlight?.hoverHandler(
                    ProgressSpotlightTarget(p),
                  ),
                  onLongTap: widget.favoritesService == null
                      ? null
                      : () => unawaited(
                          widget.favoritesService!.toggle(
                            AIOStreamsFavoriteItem(
                              id: itemId,
                              type: isSeries ? 'series' : 'movie',
                              name: p.title ?? itemId,
                              integrationId: integrationId,
                              poster: p.thumbnailUrl,
                            ),
                          ),
                        ),
                );
              })
              .toList(growable: false),
          onSidebarActivate: widget.onSidebarActivate,
        ),

      // My Favorites row
      if (_favorites.isNotEmpty)
        MediaPreviewSection(
          title: l.aiostreamsMyFavorites,
          emptyLabel: '',
          posterStyle: true,
          useSidebarLayout: widget.useSidebarLayout,
          items: _favorites
              .map((fav) {
                final target = AioStreamsSpotlightTarget(
                  AIOStreamsItem(
                    id: fav.id,
                    type: fav.type,
                    name: fav.name,
                    poster: fav.poster,
                  ),
                  integrationId: fav.integrationId,
                );
                return MediaPreviewItem(
                  title: fav.name,
                  imageUrl: fav.poster,
                  subtitle: fav.type,
                  fallbackIcon: fav.type == 'series' ? Icons.tv : Icons.movie,
                  fallbackTitle: fav.name,
                  isFavorite: true,
                  onTap: () => widget.onItemSelect(
                    AIOStreamsItem(
                      id: fav.id,
                      type: fav.type,
                      name: fav.name,
                      poster: fav.poster,
                    ),
                    fav.integrationId,
                  ),
                  onLongTap: widget.favoritesService == null
                      ? null
                      : () => unawaited(
                          widget.favoritesService!.toggle(
                            AIOStreamsFavoriteItem(
                              id: fav.id,
                              type: fav.type,
                              name: fav.name,
                              integrationId: fav.integrationId,
                              poster: fav.poster,
                            ),
                          ),
                        ),
                  onFocused: spotlight == null
                      ? null
                      : () => spotlight.select(target),
                  onHoverChanged: spotlight?.hoverHandler(target),
                );
              })
              .toList(growable: false),
          onSidebarActivate: widget.onSidebarActivate,
        ),

      // Catalog rows
      for (final integration in widget.integrations)
        for (final catalog in integration.catalogs)
          AIOStreamsCatalogRow(
            catalog: catalog,
            integrationId: integration.id,
            apiService: widget.apiService,
            favoritesService: widget.favoritesService,
            favoriteIds: _favoriteIds,
            useSidebarLayout: widget.useSidebarLayout,
            spotlight: spotlight,
            onItemSelect: (item) => widget.onItemSelect(item, integration.id),
            onViewAll: widget.onCatalogSelect == null
                ? null
                : () => widget.onCatalogSelect!(catalog, integration.id),
            onSidebarActivate: widget.onSidebarActivate,
          ),
    ];
  }
}

/// A single horizontal catalog row shown on the AIOStreams home tab.
class AIOStreamsCatalogRow extends StatefulWidget {
  const AIOStreamsCatalogRow({
    super.key,
    required this.catalog,
    required this.integrationId,
    required this.apiService,
    required this.onItemSelect,
    this.onViewAll,
    this.favoritesService,
    this.favoriteIds = const {},
    this.onSidebarActivate,
    this.useSidebarLayout = false,
    this.spotlight,
  });

  final AIOStreamsCatalog catalog;
  final int integrationId;
  final AIOStreamsApiService apiService;
  final void Function(AIOStreamsItem) onItemSelect;

  /// Opens the catalog's full grid from a View All card after the row's
  /// items, since the row itself only previews the first page.
  final VoidCallback? onViewAll;
  final AIOStreamsFavoritesService? favoritesService;
  final Set<String> favoriteIds;
  final VoidCallback? onSidebarActivate;
  final bool useSidebarLayout;

  /// The tab's spotlight in its rich layout; null in the plain list.
  final HomeSpotlightController? spotlight;

  @override
  State<AIOStreamsCatalogRow> createState() => _AIOStreamsCatalogRowState();
}

class _AIOStreamsCatalogRowState extends State<AIOStreamsCatalogRow> {
  late final Future<List<AIOStreamsItem>> _future = widget.apiService
      .getCatalog(
        widget.integrationId,
        widget.catalog.type,
        widget.catalog.id,
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FutureBuilder<List<AIOStreamsItem>>(
      future: _future,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        final onViewAll = widget.onViewAll;
        final spotlight = widget.spotlight;
        final title = _catalogDisplayTitle(l, widget.catalog);
        final viewAllTarget = StaticSpotlightTarget(
          id:
              'aio-view-all-${widget.integrationId}-${widget.catalog.type}'
              '-${widget.catalog.id}',
          title: title,
          description: l.homeBrowseCategory(title),
          kicker: l.homeViewAll,
          icon: _catalogTypeIcon(widget.catalog),
          artworkUrls: [for (final item in items) ?item.poster],
        );
        return MediaPreviewSection(
          title: title,
          titleIcon: _catalogTypeIcon(widget.catalog),
          emptyLabel: AppLocalizations.of(context).aiostrreamsCatalogEmpty,
          posterStyle: true,
          isLoading: snapshot.connectionState == ConnectionState.waiting,
          useSidebarLayout: widget.useSidebarLayout,
          viewAll: onViewAll == null || items.isEmpty
              ? null
              : MediaPreviewItem(
                  title: l.homeViewAll,
                  fallbackIcon: Icons.arrow_forward,
                  onTap: onViewAll,
                  onFocused: spotlight == null
                      ? null
                      : () => spotlight.select(viewAllTarget),
                  onHoverChanged: spotlight?.hoverHandler(viewAllTarget),
                ),
          items: items
              .take(MediaPreviewSection.maxVisibleItems)
              .map(
                (item) => MediaPreviewItem(
                  title: item.name,
                  imageUrl: item.poster,
                  subtitle: item.year ?? item.type,
                  fallbackIcon: item.type == 'series' ? Icons.tv : Icons.movie,
                  fallbackTitle: item.name,
                  isFavorite: widget.favoriteIds.contains(item.id),
                  onTap: () => widget.onItemSelect(item),
                  onFocused: spotlight == null
                      ? null
                      : () => spotlight.select(
                          AioStreamsSpotlightTarget(
                            item,
                            integrationId: widget.integrationId,
                          ),
                        ),
                  onHoverChanged: spotlight?.hoverHandler(
                    AioStreamsSpotlightTarget(
                      item,
                      integrationId: widget.integrationId,
                    ),
                  ),
                  onLongTap: widget.favoritesService == null
                      ? null
                      : () => unawaited(
                          widget.favoritesService!.toggle(
                            AIOStreamsFavoriteItem(
                              id: item.id,
                              type: item.type,
                              name: item.name,
                              integrationId: widget.integrationId,
                              poster: item.poster,
                            ),
                          ),
                        ),
                ),
              )
              .toList(growable: false),
          onSidebarActivate: widget.onSidebarActivate,
        );
      },
    );
  }
}
