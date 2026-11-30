import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/xtream_service.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_loading_indicator.dart';
import 'package:m3u_tv/shared/app_top_bar.dart';
import 'package:m3u_tv/shared/dpad_tab_bar.dart';
import 'package:m3u_tv/shared/formatters.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:m3u_tv/shared/media_category_nav.dart';
import 'package:material_ui/material_ui.dart';

/// Guest content requests against the owner's Sonarr/Radarr integrations.
///
/// Mirrors the DVR screen's real-time wiring: AppStateController keeps
/// [mediaRequestsProvider] warm via `request_history` on connect and
/// `request.status` Reverb pushes (see MediaRequestStatusEvent on the
/// server), so this screen only owns transient search state.
class RequestScreen extends ConsumerStatefulWidget {
  const RequestScreen({
    super.key,
    required this.isConfigured,
    required this.onSearch,
    required this.onResultSelect,
    required this.onDismiss,
    required this.onRefreshRequests,
    required this.useSidebarLayout,
    this.onSidebarActivate,
    this.onEntryFocusScopeReady,
  });

  final bool isConfigured;
  final Future<List<ContentRequestSearchResult>> Function(
    String query, {
    String? type,
  })
  onSearch;
  final void Function(ContentRequestSearchResult result) onResultSelect;
  final Future<void> Function(int requestId) onDismiss;
  final Future<void> Function() onRefreshRequests;

  /// TV/desktop (`true`): the search tab's search+type filter render as a
  /// vertical strip beside the results grid. Mobile (`false`): stacked at
  /// the top with a Filter button.
  final bool useSidebarLayout;
  final VoidCallback? onSidebarActivate;

  /// TV/desktop only: forwarded to [MediaCategoryNav.onEntryFocusScopeReady]
  /// so AppShell can always re-enter this screen's strip first when the
  /// sidebar deactivates.
  final ValueChanged<FocusScopeNode>? onEntryFocusScopeReady;

  @override
  ConsumerState<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends ConsumerState<RequestScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
  );
  Timer? _debounce;
  final FocusScopeNode _gridFocusNode = FocusScopeNode();
  final GlobalKey<MediaCategoryNavState> _navKey =
      GlobalKey<MediaCategoryNavState>();
  final GlobalKey<DpadTabBarState> _tabBarKey = GlobalKey<DpadTabBarState>();

  String _query = '';
  String _typeFilter = '';
  bool _isSearching = false;
  String? _searchError;
  List<ContentRequestSearchResult> _results = const [];
  final Set<int> _dismissingIds = <int>{};

  @override
  void initState() {
    super.initState();
    if (widget.isConfigured) unawaited(widget.onRefreshRequests());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _tabController.dispose();
    _gridFocusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value == _query) return;
    if (value.trim().length < 2) {
      setState(() {
        _query = value;
        _results = const [];
        _isSearching = false;
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) unawaited(_search(value));
    });
  }

  Future<void> _search(String query) async {
    setState(() {
      _query = query;
      _isSearching = true;
      _searchError = null;
    });
    try {
      final results = await widget.onSearch(
        query.trim(),
        type: _typeFilter.isEmpty ? null : _typeFilter,
      );
      if (!mounted || _query != query) return;
      setState(() {
        _results = results;
        _isSearching = false;
      });
    } on Object catch (error) {
      if (!mounted || _query != query) return;
      setState(() {
        _isSearching = false;
        _searchError = _errorMessage(error);
      });
    }
  }

  String _errorMessage(Object error) =>
      error is XtreamRequestException ? error.message : error.toString();

  void _onTypeFilterChanged(String type) {
    if (type == _typeFilter) return;
    setState(() => _typeFilter = type);
    if (_query.trim().length >= 2) unawaited(_search(_query));
  }

  static const Set<MediaRequestStatus> _activeStatuses = <MediaRequestStatus>{
    MediaRequestStatus.pendingApproval,
    MediaRequestStatus.approved,
  };

  /// Flagged (available or requested) only when no integration is left that
  /// could still take a request, so one integration having or being asked
  /// for the title doesn't hide another that could (#137).
  bool _nothingLeftToRequest(
    ContentRequestSearchResult result,
    List<MediaRequestSummary> myRequests,
  ) => result.requestableProviders(myRequests, _activeStatuses).isEmpty;

  Future<void> _dismiss(MediaRequestSummary request) async {
    final l = AppLocalizations.of(context);
    setState(() => _dismissingIds.add(request.id));
    try {
      await widget.onDismiss(request.id);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.requestsDismissFailed(_errorMessage(error)))),
      );
    } finally {
      if (mounted) setState(() => _dismissingIds.remove(request.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    if (!widget.isConfigured) {
      return Scaffold(
        appBar: AppTopBar(title: Text(l.navRequests)),
        body: Center(
          child: Text(
            l.appNotConfigured,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
    }

    final myRequests = ref.watch(mediaRequestsProvider);

    return Scaffold(
      body: DpadRegion(
        memoryKey: 'requests/screen',
        horizontalEdge: DpadEdgeBehavior.stop,
        onEdge: (direction) {
          if (direction == TraversalDirection.left) {
            widget.onSidebarActivate?.call();
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DpadTabBar(
              key: _tabBarKey,
              controller: _tabController,
              tabs: [l.requestsTabSearch, l.requestsTabMyRequests],
            ),
            Expanded(
              child: DpadTabBarView(
                controller: _tabController,
                children: [
                  _buildSearchTab(l, myRequests),
                  _buildMyRequestsTab(l, myRequests),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchTab(
    AppLocalizations l,
    List<MediaRequestSummary> myRequests,
  ) {
    final contentTypes =
        ref.watch(requestsCapabilityProvider)?.contentTypes ?? const [];
    final tabs = contentTypes.length > 1
        ? [
            CategoryTabData(id: '', name: l.aiostreamsSearchAll),
            if (contentTypes.contains('movie'))
              CategoryTabData(id: 'movie', name: l.searchSectionMovies),
            if (contentTypes.contains('series'))
              CategoryTabData(id: 'series', name: l.searchSectionSeries),
          ]
        : const <CategoryTabData>[];
    final nav = MediaCategoryNav(
      key: _navKey,
      useSidebarLayout: widget.useSidebarLayout,
      query: _query,
      onQueryChanged: _onQueryChanged,
      searchHint: l.requestsSearchHint,
      searchAutofocus: true,
      tabs: tabs,
      selectedId: _typeFilter,
      onSelected: _onTypeFilterChanged,
      filterButtonLabel: l.mediaCategoryFilterButton,
      filterScreenTitle: l.mediaCategoryFilterScreenTitle,
      onSidebarActivate: widget.onSidebarActivate,
      gridFocusScopeNode: _gridFocusNode,
      memoryKeyPrefix: 'requests',
      onEntryFocusScopeReady: widget.onEntryFocusScopeReady,
      onTopEdge: () => _tabBarKey.currentState?.requestFocus(),
    );
    final content = Expanded(child: _buildSearchResults(l, myRequests));

    return widget.useSidebarLayout
        ? Row(children: [nav, content])
        : Column(children: [nav, content]);
  }

  Widget _buildSearchResults(
    AppLocalizations l,
    List<MediaRequestSummary> myRequests,
  ) {
    if (_isSearching) {
      return const Center(child: AppLoadingIndicator());
    }
    if (_query.trim().length < 2) {
      return Center(
        child: Text(
          l.searchTypeToSearch,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    if (_searchError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(MediaBrowsingMetrics.pagePadding),
          child: Text(
            _searchError!,
            style:
                Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: Text(
          l.requestsNoResults,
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
            memoryKey: 'requests/grid',
            horizontalEdge: DpadEdgeBehavior.stop,
            // The tabs sit outside this scope, beyond plain traversal
            upEdge: DpadEdgeBehavior.stop,
            onEdge: (direction) {
              if (direction == TraversalDirection.up) {
                _tabBarKey.currentState?.requestFocusFromContent();
                return;
              }
              if (direction != TraversalDirection.left) return;
              if (widget.useSidebarLayout) {
                _navKey.currentState?.requestFocus();
              } else {
                widget.onSidebarActivate?.call();
              }
            },
            child: ScrollbarGridView(
              padding: const EdgeInsets.all(MediaBrowsingMetrics.pagePadding),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columnCount,
                childAspectRatio: 0.6,
                mainAxisSpacing: MediaBrowsingMetrics.itemGap,
                crossAxisSpacing: MediaBrowsingMetrics.itemGap,
              ),
              itemCount: _results.length,
              itemBuilder: (context, index) {
                final result = _results[index];
                final flagged = _nothingLeftToRequest(result, myRequests);
                return MediaPreviewCard(
                  posterStyle: true,
                  keepAlive: false,
                  autofocus: index == 0,
                  item: MediaPreviewItem(
                    title: result.title,
                    imageUrl: result.poster,
                    subtitle: result.year,
                    ratingLabel: result.rating == null
                        ? null
                        : formatRating(result.rating!.value),
                    fallbackIcon: result.type == 'series'
                        ? Icons.tv
                        : Icons.movie,
                    cornerBadgeIcon: flagged
                        ? (result.alreadyAvailable
                              ? Icons.check_circle_outline
                              : Icons.hourglass_top)
                        : null,
                    onTap: () => widget.onResultSelect(result),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  static const double _minPosterCardWidth = 120;
  static const double _maxPosterCardWidth = 220;

  int _posterColumnCount(double availableWidth, double scale) {
    final maxCardWidth = _maxPosterCardWidth * scale;
    final minCardWidth = _minPosterCardWidth * scale;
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

  Widget _buildMyRequestsTab(
    AppLocalizations l,
    List<MediaRequestSummary> myRequests,
  ) {
    if (myRequests.isEmpty) {
      return Center(
        child: Text(
          l.requestsMyRequestsEmpty,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    return ScrollbarListView(
      padding: const EdgeInsets.all(MediaBrowsingMetrics.pagePadding),
      itemCount: myRequests.length,
      itemBuilder: (context, index) {
        final request = myRequests[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: MediaBrowsingMetrics.itemGap),
          child: _MyRequestCard(
            request: request,
            l: l,
            isDismissing: _dismissingIds.contains(request.id),
            onDismiss: request.canDismiss
                ? () => unawaited(_dismiss(request))
                : null,
          ),
        );
      },
    );
  }
}

class _MyRequestCard extends StatelessWidget {
  const _MyRequestCard({
    required this.request,
    required this.l,
    this.onDismiss,
    this.isDismissing = false,
  });

  final MediaRequestSummary request;
  final AppLocalizations l;
  final VoidCallback? onDismiss;
  final bool isDismissing;

  String _statusLabel() => switch (request.status) {
    MediaRequestStatus.pendingApproval => l.requestsStatusPendingApproval,
    MediaRequestStatus.approved => l.requestsStatusApproved,
    MediaRequestStatus.rejected => l.requestsStatusRejected,
    MediaRequestStatus.completed => l.requestsStatusCompleted,
    MediaRequestStatus.unknown => l.requestsStatusUnknown,
  };

  Color _statusColor(ColorScheme colorScheme) => switch (request.status) {
    MediaRequestStatus.pendingApproval => colorScheme.secondary,
    MediaRequestStatus.approved => colorScheme.primary,
    MediaRequestStatus.rejected => colorScheme.error,
    MediaRequestStatus.completed => colorScheme.primary,
    MediaRequestStatus.unknown => colorScheme.onSurfaceVariant,
  };

  IconData _statusIcon() => switch (request.status) {
    MediaRequestStatus.pendingApproval => Icons.hourglass_top,
    MediaRequestStatus.approved => Icons.downloading,
    MediaRequestStatus.rejected => Icons.cancel,
    MediaRequestStatus.completed => Icons.check_circle,
    MediaRequestStatus.unknown => Icons.radio_button_unchecked,
  };

  String? _episodeLabel(BuildContext context) {
    final season = request.seasonNumber;
    final episode = request.episodeNumber;
    final l = AppLocalizations.of(context);
    if (season != null && episode != null) return 'S$season E$episode';
    if (season != null) return l.homeSeason(season);
    if (episode != null) return l.epgEpisodeNumber(episode);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _statusColor(theme.colorScheme);
    final episodeLabel = _episodeLabel(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(MediaBrowsingMetrics.contentPadding),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: AppIcon(_statusIcon(), color: color),
          ),
          const SizedBox(width: MediaBrowsingMetrics.contentPadding),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  request.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _Badge(label: _statusLabel()),
                    if (request.integrationName != null)
                      _Badge(label: request.integrationName!),
                    if (episodeLabel != null) _Badge(label: episodeLabel),
                  ],
                ),
              ],
            ),
          ),
          if (onDismiss != null) ...[
            const SizedBox(width: MediaBrowsingMetrics.contentPadding),
            if (isDismissing)
              const SizedBox(
                width: 24,
                height: 24,
                child: AppLoadingIndicator(strokeWidth: 2),
              )
            else
              AppIconButton(
                tooltip: l.requestsDismiss,
                icon: Icons.close,
                dense: true,
                onPressed: onDismiss,
              ),
          ],
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(50),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(label, style: theme.textTheme.labelMedium),
      ),
    );
  }
}
