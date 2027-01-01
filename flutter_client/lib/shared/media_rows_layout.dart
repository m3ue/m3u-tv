import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// The tab of the rows layout that shows [MediaCategoryRows].
const kBrowseCategoryId = '__BROWSE__';

/// Movies and Series in [MediaBrowseLayout.rows]: a [MediaTopNav] over either
/// one row per category or the screen's own grid of one category.
///
/// A selected category of null is the rows; the screen's other values keep
/// their meaning. Call [initRowsLayout] from `initState` and
/// [disposeRowsLayout] from `dispose`.
mixin MediaRowsLayout<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  final GlobalKey<MediaTopNavState> _topNavKey = GlobalKey<MediaTopNavState>();
  final FocusScopeNode _screenFocusNode = FocusScopeNode();
  final FocusScopeNode _rowsFocusNode = FocusScopeNode();
  late final ViewSettingsService _viewSettings;
  ValueChanged<FocusScopeNode>? _onEntryFocusScopeReady;
  bool _wide = false;
  bool _usesRowsLayout = false;

  /// Until the content or the user has claimed the focus once: opening the
  /// screen puts it on the top bar only because no title has loaded yet.
  bool _openingFocusPending = true;

  /// The category opened from a View all card and that card, for Back to
  /// return to.
  ({String category, FocusNode? card})? _openedFrom;

  /// Whether the screen shows the rows layout now. Never on touch layouts.
  bool get usesRowsLayout => _usesRowsLayout;

  String? get selectedCategoryId;

  /// The scope around the screen's grid.
  FocusScopeNode get gridFocusNode;

  /// Shows [id], or the rows when null.
  void selectCategory(String? id);

  void initRowsLayout({
    required bool useSidebarLayout,
    required ValueChanged<FocusScopeNode>? onEntryFocusScopeReady,
    required ValueChanged<bool Function()>? onBackHandlerReady,
  }) {
    _wide = useSidebarLayout;
    _onEntryFocusScopeReady = onEntryFocusScopeReady;
    _viewSettings = ref.read(viewSettingsServiceProvider);
    _viewSettings.addListener(_syncLayout);
    _rowsFocusNode.addListener(_onContentFocus);
    gridFocusNode.addListener(_onContentFocus);
    _usesRowsLayout = _wantsRows;
    if (_usesRowsLayout) onEntryFocusScopeReady?.call(_screenFocusNode);
    onBackHandlerReady?.call(_handleBack);
  }

  void disposeRowsLayout() {
    _viewSettings.removeListener(_syncLayout);
    gridFocusNode.removeListener(_onContentFocus);
    _screenFocusNode.dispose();
    _rowsFocusNode.dispose();
  }

  void _onContentFocus() {
    if (_rowsFocusNode.hasFocus || gridFocusNode.hasFocus) {
      _openingFocusPending = false;
    }
  }

  bool get _wantsRows =>
      _wide && _viewSettings.mediaBrowseLayoutSync == MediaBrowseLayout.rows;

  void _syncLayout() {
    if (!mounted || _wantsRows == _usesRowsLayout) return;
    setState(() => _usesRowsLayout = _wantsRows);
    _openedFrom = null;
    // The category strip registers itself when it is the one shown.
    if (_usesRowsLayout) _onEntryFocusScopeReady?.call(_screenFocusNode);
  }

  void focusTopNav() => _topNavKey.currentState?.requestFocus();

  /// Whether a grid's first card may take focus as it appears: not while the
  /// user is on the top bar picking a category or typing.
  bool get contentMayAutofocus =>
      !_usesRowsLayout ||
      _openingFocusPending ||
      !(_topNavKey.currentState?.hasFocus ?? false);

  /// Opens a category from its row's View all card.
  void openCategoryFromRow(String id) {
    _openedFrom = (category: id, card: FocusManager.instance.primaryFocus);
    selectCategory(id);
  }

  void _onTabSelected(String id) {
    _openedFrom = null;
    _openingFocusPending = false;
    selectCategory(id == kBrowseCategoryId ? null : id);
  }

  /// Back from a category goes to the rows, onto the card that opened it.
  bool _handleBack() {
    if (!_usesRowsLayout || selectedCategoryId == null) return false;
    // The sidebar has the focus: Back there is AppShell's.
    if (!_screenFocusNode.hasFocus) return false;
    final openedFrom = _openedFrom;
    // Home can open another category over the one a card here opened.
    final card = openedFrom?.category == selectedCategoryId
        ? openedFrom?.card
        : null;
    _openedFrom = null;
    selectCategory(null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A search still shows its results in place of the rows.
      if (card != null && card.context != null && card.canRequestFocus) {
        card.requestFocus();
      } else {
        focusTopNav();
      }
    });
    return true;
  }

  void _enterContent({required bool rowsShown}) {
    final scope = rowsShown ? _rowsFocusNode : gridFocusNode;
    if (scope.focusedChild != null) {
      scope.requestFocus();
      return;
    }
    // Nothing focused in there yet: a bare scope would take the focus
    // without anything on screen showing it.
    scope.traversalDescendants
        .where((node) => node is! FocusScopeNode && node.canRequestFocus)
        .firstOrNull
        ?.requestFocus();
  }

  Widget buildRowsLayout({
    required List<CategoryTabData> tabs,
    required String query,
    required ValueChanged<String> onQueryChanged,
    required String searchHint,
    required Widget sortButton,
    required VoidCallback? onSidebarActivate,
    required bool hasCategories,
    required Widget Function(FocusScopeNode focusNode, VoidCallback onTopEdge)
    rowsBuilder,
    required Widget Function() gridBuilder,
  }) {
    final category = selectedCategoryId;
    final browsing = hasCategories && category == null;
    final rowsShown = browsing && query.trim().isEmpty;
    return FocusScope(
      node: _screenFocusNode,
      child: Column(
        children: [
          MediaTopNav(
            key: _topNavKey,
            tabs: [
              if (hasCategories)
                CategoryTabData(
                  id: kBrowseCategoryId,
                  name: AppLocalizations.of(context).mediaBrowseTab,
                ),
              ...tabs,
            ],
            selectedId: browsing ? kBrowseCategoryId : category ?? '',
            onSelected: _onTabSelected,
            query: query,
            onQueryChanged: (value) {
              _openingFocusPending = false;
              onQueryChanged(value);
            },
            searchHint: searchHint,
            actions: [sortButton],
            onSidebarActivate: onSidebarActivate,
            onContentEnter: () => _enterContent(rowsShown: rowsShown),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Kept alive beneath a category so Back finds it as it was.
                if (hasCategories)
                  Offstage(
                    offstage: !rowsShown,
                    child: TickerMode(
                      enabled: rowsShown,
                      child: ExcludeFocus(
                        excluding: !rowsShown,
                        child: rowsBuilder(_rowsFocusNode, focusTopNav),
                      ),
                    ),
                  ),
                if (!rowsShown) gridBuilder(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Search, sort and a sideways-scrolling row of category tabs, above the
/// content instead of beside it as in `MediaCategoryNav`.
class MediaTopNav extends StatefulWidget {
  const MediaTopNav({
    super.key,
    required this.tabs,
    required this.selectedId,
    required this.onSelected,
    required this.query,
    required this.onQueryChanged,
    required this.searchHint,
    required this.actions,
    required this.onSidebarActivate,
    required this.onContentEnter,
  });

  final List<CategoryTabData> tabs;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final String searchHint;

  /// Buttons after the search field.
  final List<Widget> actions;

  /// Left at the left edge.
  final VoidCallback? onSidebarActivate;

  /// Down from the tabs.
  final VoidCallback onContentEnter;

  static const double _searchWidth = 320;
  static const double _tabGap = MediaBrowsingMetrics.chipGap;

  @override
  State<MediaTopNav> createState() => MediaTopNavState();
}

class MediaTopNavState extends State<MediaTopNav> {
  final FocusScopeNode _scopeNode = FocusScopeNode();
  final ScrollController _tabsController = ScrollController();
  final Map<String, FocusNode> _tabNodes = {};

  bool get hasFocus => _scopeNode.hasFocus;

  @override
  void didUpdateWidget(MediaTopNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId && !hasFocus) {
      _revealSelected();
    }
  }

  @override
  void dispose() {
    for (final node in _tabNodes.values) {
      node.dispose();
    }
    _tabsController.dispose();
    _scopeNode.dispose();
    super.dispose();
  }

  FocusNode _nodeFor(String id) =>
      _tabNodes[id] ??= FocusNode(debugLabel: 'MediaTopNav tab $id');

  /// Focuses the selected tab, scrolling to it first when it is out of view.
  void requestFocus() {
    if (_focusSelected()) return;
    _revealSelected();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_focusSelected()) _scopeNode.requestFocus();
    });
  }

  bool _focusSelected() {
    final node = _nodeFor(widget.selectedId);
    if (node.context == null) return false;
    node.requestFocus();
    return true;
  }

  /// The list builds only the tabs near the view, so a distant one has no
  /// position to ask for: measure the labels before it instead.
  void _revealSelected() {
    if (_nodeFor(widget.selectedId).context != null) return;
    final index = widget.tabs.indexWhere((tab) => tab.id == widget.selectedId);
    if (index < 0 || !_tabsController.hasClients) return;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    final style = Theme.of(context).textTheme.labelLarge;
    var offset = 0.0;
    for (final tab in widget.tabs.take(index)) {
      painter
        ..text = TextSpan(text: tab.name, style: style)
        ..layout();
      offset +=
          painter.width +
          CategoryFilterChip.horizontalPadding * 2 +
          MediaTopNav._tabGap;
    }
    painter.dispose();
    final position = _tabsController.position;
    // Short of the edge, so the tab before it shows there is more that way.
    _tabsController.jumpTo(
      (offset - position.viewportDimension / 3).clamp(
        position.minScrollExtent,
        // The extent is itself a guess from the tabs built so far.
        double.maxFinite,
      ),
    );
  }

  void _onEdge(TraversalDirection direction) {
    switch (direction) {
      case TraversalDirection.left:
        widget.onSidebarActivate?.call();
      case TraversalDirection.down:
        widget.onContentEnter();
      case TraversalDirection.up:
      case TraversalDirection.right:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = FontSizeScope.scaleOf(context);
    return FocusScope(
      node: _scopeNode,
      child: DpadRegion(
        horizontalEdge: DpadEdgeBehavior.stop,
        verticalEdge: DpadEdgeBehavior.stop,
        onEdge: _onEdge,
        child: Padding(
          padding: const EdgeInsets.only(
            top: MediaBrowsingMetrics.contentPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: MediaBrowsingMetrics.contentPadding,
                ),
                child: Row(
                  children: [
                    Flexible(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaTopNav._searchWidth * scale,
                        ),
                        child: InlineMediaSearchField(
                          query: widget.query,
                          hintText: widget.searchHint,
                          onChanged: widget.onQueryChanged,
                          activateOnSelect: true,
                        ),
                      ),
                    ),
                    for (final action in widget.actions) ...[
                      const SizedBox(width: MediaBrowsingMetrics.chipGap),
                      action,
                    ],
                  ],
                ),
              ),
              const SizedBox(height: MediaBrowsingMetrics.chipGap),
              SizedBox(
                height: 44 * scale,
                child: ExcludeSemantics(
                  child: ListView.separated(
                    controller: _tabsController,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: MediaBrowsingMetrics.contentPadding,
                    ),
                    itemCount: widget.tabs.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: MediaTopNav._tabGap),
                    itemBuilder: (context, index) {
                      final tab = widget.tabs[index];
                      return Center(
                        key: ValueKey(tab.id),
                        child: CategoryFilterChip(
                          label: tab.name,
                          isSelected: tab.id == widget.selectedId,
                          focusNode: _nodeFor(tab.id),
                          onTap: () => widget.onSelected(tab.id),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row per category with its first titles and a View all card. Rows load
/// as they come near the view, and a category with nothing in it is left out.
class MediaCategoryRows<T> extends StatefulWidget {
  const MediaCategoryRows({
    super.key,
    required this.categories,
    required this.orderKey,
    required this.fetch,
    required this.itemBuilder,
    required this.titleIcon,
    required this.emptyLabel,
    required this.onViewAll,
    required this.focusNode,
    required this.onTopEdge,
    required this.onSidebarActivate,
    required this.autofocus,
  });

  /// A new list means a new catalog under it: every row is read again.
  final List<Category> categories;

  /// What the rows are ordered by; they are read again when it changes.
  final Object orderKey;
  final Future<List<T>> Function(String categoryId, int limit) fetch;
  final MediaPreviewItem Function(T item) itemBuilder;
  final IconData titleIcon;
  final String emptyLabel;
  final ValueChanged<String> onViewAll;
  final FocusScopeNode focusNode;

  /// Up from the first row.
  final VoidCallback onTopEdge;
  final VoidCallback? onSidebarActivate;

  /// Whether the first card takes focus when the rows first appear.
  final bool autofocus;

  @override
  State<MediaCategoryRows<T>> createState() => _MediaCategoryRowsState<T>();
}

class _MediaCategoryRowsState<T> extends State<MediaCategoryRows<T>> {
  /// What each category showed last, with the generation it was read for.
  final Map<String, ({int generation, List<T> items})> _rows = {};
  final Set<(String, int)> _loading = {};

  /// Rows read ahead of the one being built, so holding Down doesn't outrun
  /// them: a row still loading has nothing to focus.
  static const int _lookAheadRows = 4;
  int _generation = 0;

  @override
  void didUpdateWidget(MediaCategoryRows<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.categories, widget.categories)) {
      // The old rows stay up until they are read again, or a refresh would
      // take the focused card away. Only of the same categories: an id can be
      // another one in another playlist.
      _generation++;
      final kept = widget.categories.toSet();
      for (final category in oldWidget.categories) {
        if (!kept.contains(category)) _rows.remove(category.id);
      }
    } else if (oldWidget.orderKey != widget.orderKey) {
      // The old rows stay up until the reordered ones are read.
      _generation++;
    }
  }

  void _ensureLoaded(String categoryId) {
    final generation = _generation;
    if (_rows[categoryId]?.generation == generation) return;
    if (!_loading.add((categoryId, generation))) return;
    unawaited(() async {
      List<T> items;
      try {
        items = await widget.fetch(
          categoryId,
          MediaPreviewSection.maxVisibleItems,
        );
      } on Object catch (error) {
        debugPrint('Could not read a category row: $error');
        items = const [];
      }
      _loading.remove((categoryId, generation));
      if (!mounted || generation != _generation) return;
      setState(
        () => _rows[categoryId] = (generation: generation, items: items),
      );
    }());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final shown = [
      for (final category in widget.categories)
        if (_rows[category.id]?.items.isEmpty != true) category,
    ];
    if (shown.isEmpty) {
      return Center(
        child: Text(
          widget.emptyLabel,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    return FocusScope(
      node: widget.focusNode,
      child: ExcludeSemantics(
        child: ListView.builder(
          padding: const EdgeInsets.all(MediaBrowsingMetrics.contentPadding),
          itemCount: shown.length,
          itemBuilder: (context, index) {
            final category = shown[index];
            for (final ahead in shown.skip(index).take(1 + _lookAheadRows)) {
              _ensureLoaded(ahead.id);
            }
            final items = _rows[category.id]?.items;
            return MediaPreviewSection(
              key: ValueKey(category.id),
              title: category.name,
              titleIcon: widget.titleIcon,
              emptyLabel: widget.emptyLabel,
              posterStyle: true,
              isLoading: items == null,
              autofocusFirst: widget.autofocus && index == 0,
              items: [
                for (final item in items ?? <T>[]) widget.itemBuilder(item),
              ],
              viewAll: MediaPreviewItem(
                title: l.homeViewAll,
                fallbackIcon: Icons.arrow_forward,
                onTap: () => widget.onViewAll(category.id),
              ),
              useSidebarLayout: true,
              onSidebarActivate: widget.onSidebarActivate,
              onTopEdge: index == 0 ? widget.onTopEdge : null,
            );
          },
        ),
      ),
    );
  }
}
