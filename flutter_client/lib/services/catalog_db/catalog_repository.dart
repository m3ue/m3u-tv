import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/extensions/json1.dart';
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/epg_store.dart';
import 'package:m3u_tv/services/json_isolate.dart';
import 'package:m3u_tv/shared/natural_sort.dart';

/// Which promoted column (if any) a windowed page/count query orders by,
/// beyond the provider's own [CatalogItems.sortIndex]. A dedicated enum
/// rather than a `sortByXDesc` bool per dimension, so a new sort dimension
/// is one more case here instead of one more parameter on
/// `CatalogRepository.pageItems`.
enum CatalogSort {
  /// [CatalogItems.sortIndex] - the provider's own order.
  providerOrder,
  ratingDesc,
  yearDesc,
  yearAsc,

  /// [CatalogItems.recency], newest first.
  recentDesc,

  /// [CatalogItems.channelNumber] ascending, unnumbered rows last, then
  /// natural name order.
  channelNumber,

  /// [CatalogItems.nameSortKey]: `compareNatural` order, A-Z.
  nameNatural,

  /// [CatalogItems.nameSortKey] reversed: Z-A.
  nameNaturalDesc,
}

/// The channel number [search] asks for, or null when it isn't one.
int? searchedChannelNumber(String? search) {
  final trimmed = search?.trim() ?? '';
  return RegExp(r'^\d+$').hasMatch(trimmed) ? int.tryParse(trimmed) : null;
}

/// Domain-facing wrapper over [CatalogDatabase]. Encodes/decodes rows through
/// `catalog_codec`, keeps the promoted columns in sync, and exposes both the
/// full-list reads the app still relies on and the windowed page/count reads
/// the grids will move to.
class CatalogRepository implements EpgProgrammeStore {
  CatalogRepository(this._db);

  final CatalogDatabase _db;
  bool _closed = false;

  CatalogDatabase get database => _db;

  /// True once [close] has run. Callers touching the repository from a
  /// fire-and-forget path (e.g. a debounced EPG persist that can land after the
  /// owning controller is disposed) check this to skip the work instead of
  /// hitting drift's "can't use a closed database" error.
  bool get isClosed => _closed;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _db.close();
  }

  /// Where rows lived before each saved playlist had its own (and still the
  /// [shownSource] while no playlist is shown).
  static const String defaultSource = 'active';

  /// The playlist whose rows are on screen: the `*Active` helpers below read
  /// it. Each saved playlist keeps its rows under its own source key, so
  /// loading another playlist never disturbs the shown one's.
  String shownSource = defaultSource;

  Map<String, Set<String>> _hiddenCategoryIds = const {};

  /// Category ids, by catalog kind, that every active-source read below
  /// leaves out: the categories parental controls lock, while they are
  /// locked. A row is left out when its primary category or any of its extra
  /// categories is hidden.
  Map<String, Set<String>> get hiddenCategoryIds => _hiddenCategoryIds;

  set hiddenCategoryIds(Map<String, Set<String>> value) {
    _hiddenCategoryIds = {
      for (final MapEntry(key: kind, value: ids) in value.entries)
        if (ids.isNotEmpty) kind: Set<String>.unmodifiable(ids),
    };
  }

  bool get hasHiddenCategories => _hiddenCategoryIds.isNotEmpty;

  Future<List<T>> pageActiveItems<T>({
    required String kind,
    String? categoryId,
    String? search,
    Set<int>? ids,
    CatalogSort sort = CatalogSort.providerOrder,
    Set<int> favoritesFirst = const {},
    required int offset,
    required int limit,
  }) => _pageItems<T>(
    sourceKey: shownSource,
    kind: kind,
    categoryId: categoryId,
    search: search,
    ids: ids,
    sort: sort,
    favoritesFirst: favoritesFirst,
    offset: offset,
    limit: limit,
    visibleOnly: true,
  );

  Future<int> countActiveItems({
    required String kind,
    String? categoryId,
    String? search,
    Set<int>? ids,
  }) => _countItems(
    sourceKey: shownSource,
    kind: kind,
    categoryId: categoryId,
    search: search,
    ids: ids,
    visibleOnly: true,
  );

  /// The deepest catchup retention, in days, among the active live channels
  /// matching the same filters as [pageActiveItems]. 0 when none has catchup.
  Future<int> maxActiveCatchupDays({
    String? categoryId,
    String? search,
    Set<int>? ids,
  }) async {
    final table = _db.catalogItems;
    final max = table.catchupDays.max();
    final query = _db.selectOnly(table)
      ..addColumns([max])
      ..where(
        _itemFilter(
              table,
              shownSource,
              kCatalogKindLive,
              categoryId,
              search,
              ids,
            ) &
            _visiblePredicate(table, kCatalogKindLive),
      );
    final row = await query.getSingle();
    return row.read(max) ?? 0;
  }

  /// A single active-source row by id, or null if it isn't in the current
  /// catalog. For resolving a bare id (a deep link, a push notification, a
  /// related-item tap) to the full domain object without holding the whole
  /// catalog in memory to `firstWhere` against.
  Future<T?> activeItemById<T>({required String kind, required int id}) async {
    final row =
        await (_db.select(_db.catalogItems)..where(
              (t) =>
                  t.sourceKey.equals(shownSource) &
                  t.kind.equals(kind) &
                  t.streamId.equals(id) &
                  _visiblePredicate(t, kind),
            ))
            .getSingleOrNull();
    return row == null ? null : _decodeRow(kind, row.json) as T;
  }

  /// Active-source rows matching any id in [ids], in no particular order. For
  /// resolving a bounded set of ids (favorites, Continue Watching entries) -
  /// callers needing catalog order should re-sort by the input list.
  Future<List<T>> activeItemsByIds<T>({
    required String kind,
    required Set<int> ids,
  }) async {
    if (ids.isEmpty) return const [];
    final rows =
        await (_db.select(_db.catalogItems)..where(
              (t) =>
                  t.sourceKey.equals(shownSource) &
                  t.kind.equals(kind) &
                  t.streamId.isIn(ids) &
                  _visiblePredicate(t, kind),
            ))
            .get();
    return rows
        .map((r) => _decodeRow(kind, r.json) as T)
        .toList(
          growable: false,
        );
  }

  /// Per-category membership counts among the active-source rows of [kind],
  /// matching [_categoryPredicate]'s primary-or-overlap semantics (so a
  /// dynamic multi-category item counts toward every category it belongs to).
  /// One query per category id - cheap for the tens of categories a real
  /// catalog has, unlike scanning every row in Dart.
  Future<Map<String, int>> activeCategoryCounts({
    required String kind,
    required List<String> categoryIds,
  }) async {
    final counts = await Future.wait(
      categoryIds.map(
        (id) => countActiveItems(kind: kind, categoryId: id),
      ),
    );
    return {
      for (var i = 0; i < categoryIds.length; i++) categoryIds[i]: counts[i],
    };
  }

  // -------------------------------------------------------------------------
  // Catalog items
  // -------------------------------------------------------------------------

  /// Replace every stored row of [kind] for [sourceKey] with [items] (a list
  /// of `Channel` / `VodItem` / `Series`, matching [kind]). Order in [items]
  /// becomes the stored `sortIndex`. Runs in one transaction so a reader never
  /// sees a half-swapped catalog.
  Future<void> replaceItems({
    required String sourceKey,
    required String kind,
    required List<Object> items,
  }) {
    // Every row is a jsonEncode plus a companion; for a large library that
    // per-row work (not the SQL, which drift already runs off-thread) blocked
    // the UI isolate for the length of a catalog refresh.
    if (!_offloadWrites || items.length < _offloadThresholdRows) {
      return _replaceItemsOn(_db, sourceKey, kind, items);
    }
    return _db.computeWithDatabase(
      connect: CatalogDatabase.new,
      computation: (db) => _replaceItemsOn(db, sourceKey, kind, items),
    );
  }

  /// No isolates (and so no `computeWithDatabase`) on the web.
  static const bool _offloadWrites = !kIsWeb;

  static Future<void> _replaceItemsOn(
    CatalogDatabase db,
    String sourceKey,
    String kind,
    List<Object> items,
  ) async {
    await db.transaction(() async {
      await (db.delete(db.catalogItems)
            ..where((t) => t.sourceKey.equals(sourceKey) & t.kind.equals(kind)))
          .go();
      // The PK is (sourceKey, kind, streamId). Provider payloads are not
      // guaranteed unique on stream_id - a missing id decodes to 0, and merged
      // / multi-playlist / AIOStreams sources can repeat ids - and
      // insertOrReplace would silently collapse every clash into one row. Give
      // any clashing element a negative, position-derived surrogate id (real
      // provider ids are positive) so every element survives the round trip.
      // Nothing reads a row back by this column; the decoded `.id` comes from
      // the json payload.
      final usedIds = <int>{};
      await db.batch((batch) {
        for (var i = 0; i < items.length; i++) {
          var row = _rowFor(sourceKey, kind, items[i], i);
          if (row.streamId.value <= 0 || !usedIds.add(row.streamId.value)) {
            final surrogate = -(i + 1);
            usedIds.add(surrogate);
            row = row.copyWith(streamId: Value(surrogate));
          }
          batch.insert(db.catalogItems, row, mode: InsertMode.insertOrReplace);
        }
      });
    });
  }

  static CatalogItemsCompanion _rowFor(
    String sourceKey,
    String kind,
    Object item,
    int sortIndex,
  ) {
    switch (kind) {
      case kCatalogKindLive:
        final channel = item as Channel;
        final number = channel.channelNumber;
        return CatalogItemsCompanion.insert(
          sourceKey: sourceKey,
          kind: kind,
          streamId: channel.id,
          name: channel.name,
          nameFold: channel.name.toLowerCase(),
          nameSortKey: Value(NaturalSortKey.of(channel.name).encode()),
          categoryId: Value(channel.categoryId),
          channelNumber: Value(number == 0 ? null : number),
          catchupDays: Value(
            EpgService.effectiveCatchupRetentionDays(
              channel.catchupSupported,
              channel.catchupDays,
            ),
          ),
          sortIndex: sortIndex,
          json: jsonEncode(encodeChannel(channel)),
        );
      case kCatalogKindVod:
        final vod = item as VodItem;
        return CatalogItemsCompanion.insert(
          sourceKey: sourceKey,
          kind: kind,
          streamId: vod.id,
          name: vod.name,
          nameFold: vod.name.toLowerCase(),
          nameSortKey: Value(NaturalSortKey.of(vod.name).encode()),
          categoryId: Value(vod.categoryId),
          categoryIdsJson: Value(
            vod.categoryIds.isEmpty ? null : jsonEncode(vod.categoryIds),
          ),
          rating: Value(vod.rating),
          year: Value(_parseYear(vod.year)),
          recency: Value(vod.addedAt),
          sortIndex: sortIndex,
          json: jsonEncode(encodeVod(vod)),
        );
      case kCatalogKindSeries:
        final series = item as Series;
        return CatalogItemsCompanion.insert(
          sourceKey: sourceKey,
          kind: kind,
          streamId: series.id,
          name: series.name,
          nameFold: series.name.toLowerCase(),
          nameSortKey: Value(NaturalSortKey.of(series.name).encode()),
          categoryId: Value(series.categoryId),
          categoryIdsJson: Value(
            series.categoryIds.isEmpty ? null : jsonEncode(series.categoryIds),
          ),
          rating: Value(series.rating),
          year: Value(_parseYear(series.year)),
          recency: Value(series.lastModifiedAt),
          sortIndex: sortIndex,
          json: jsonEncode(encodeSeries(series)),
        );
      default:
        throw ArgumentError.value(kind, 'kind', 'unknown catalog kind');
    }
  }

  /// Parses a domain object's four-digit `year` string into the promoted
  /// column's int, or null for anything absent/malformed.
  static int? _parseYear(String? year) =>
      year == null ? null : int.tryParse(year);

  static Object _decodeRow(String kind, String json) {
    final map = asMap(jsonDecode(json));
    return switch (kind) {
      kCatalogKindLive => decodeChannel(map),
      kCatalogKindVod => decodeVod(map),
      kCatalogKindSeries => decodeSeries(map),
      _ => throw ArgumentError.value(kind, 'kind', 'unknown catalog kind'),
    };
  }

  /// Every stored item of [kind], in provider order. Used while callers still
  /// expect the whole list; the windowed reads below replace it per surface.
  Future<List<T>> allItems<T>(String sourceKey, String kind) async {
    final rows =
        await (_db.select(_db.catalogItems)
              ..where(
                (t) => t.sourceKey.equals(sourceKey) & t.kind.equals(kind),
              )
              ..orderBy([(t) => OrderingTerm(expression: t.sortIndex)]))
            .get();
    final decoded = await _decodeRowsOffMainIsolate(kind, [
      for (final row in rows) row.json,
    ]);
    return List<T>.from(decoded, growable: false);
  }

  /// Below this many rows the decode is quicker than spawning an isolate.
  static const int _offloadThresholdRows = 500;

  /// Decodes whole-catalog reads (tens of thousands of rows, one jsonDecode
  /// each) on a short-lived isolate: inline, it blocked the UI thread for
  /// seconds during boot's cache hydration, stalling every frame of the
  /// launch splash. Static so the closure can't capture the repository, and
  /// Isolate.run hands the result back without copying it.
  static Future<List<Object>> _decodeRowsOffMainIsolate(
    String kind,
    List<String> jsons,
  ) {
    List<Object> decodeAll() => [
      for (final json in jsons) _decodeRow(kind, json),
    ];
    if (jsons.length < _offloadThresholdRows) return Future.value(decodeAll());
    return runOffMainIsolate(decodeAll);
  }

  /// A windowed slice of [kind], provider order, optionally filtered to
  /// [categoryId], a case-insensitive [search] substring of the name and/or
  /// the rows whose id is in [ids], ordered per [sort] (see [_orderingFor]).
  /// Rows whose id is in [favoritesFirst] are ordered ahead of the rest, each
  /// group still in [sort] order.
  Future<List<T>> pageItems<T>({
    required String sourceKey,
    required String kind,
    String? categoryId,
    String? search,
    Set<int>? ids,
    CatalogSort sort = CatalogSort.providerOrder,
    Set<int> favoritesFirst = const {},
    required int offset,
    required int limit,
  }) => _pageItems<T>(
    sourceKey: sourceKey,
    kind: kind,
    categoryId: categoryId,
    search: search,
    ids: ids,
    sort: sort,
    favoritesFirst: favoritesFirst,
    offset: offset,
    limit: limit,
    visibleOnly: false,
  );

  Future<List<T>> _pageItems<T>({
    required String sourceKey,
    required String kind,
    String? categoryId,
    String? search,
    Set<int>? ids,
    required CatalogSort sort,
    required Set<int> favoritesFirst,
    required int offset,
    required int limit,
    required bool visibleOnly,
  }) async {
    final query = _db.select(_db.catalogItems)
      ..where(
        (t) =>
            _itemFilter(t, sourceKey, kind, categoryId, search, ids) &
            (visibleOnly ? _visiblePredicate(t, kind) : const Constant(true)),
      )
      ..orderBy(
        _orderingWithFavorites(
          sort,
          favoritesFirst,
          channelNumber: _searchedChannelNumber(kind, search),
        ),
      )
      ..limit(limit, offset: offset);
    final rows = await query.get();
    return rows
        .map((r) => _decodeRow(kind, r.json) as T)
        .toList(growable: false);
  }

  /// The stored ids of the active rows [pageActiveItems] would return for
  /// the same arguments, in the same order, without decoding a single row:
  /// for finding where one row sits in a slice.
  Future<List<int>> activeIdsInOrder({
    required String kind,
    String? categoryId,
    String? search,
    Set<int>? ids,
    CatalogSort sort = CatalogSort.providerOrder,
    Set<int> favoritesFirst = const {},
  }) async {
    final table = _db.catalogItems;
    final query = _db.selectOnly(table)
      ..addColumns([table.streamId])
      ..where(
        _itemFilter(table, shownSource, kind, categoryId, search, ids) &
            _visiblePredicate(table, kind),
      )
      ..orderBy([
        for (final term in _orderingWithFavorites(
          sort,
          favoritesFirst,
          channelNumber: _searchedChannelNumber(kind, search),
        ))
          term(table),
      ]);
    final rows = await query.get();
    return [for (final row in rows) row.read(table.streamId)!];
  }

  List<OrderingTerm Function($CatalogItemsTable)> _orderingWithFavorites(
    CatalogSort sort,
    Set<int> favoritesFirst, {
    int? channelNumber,
  }) => [
    // A searched number goes above channels with those digits in their name.
    if (channelNumber != null)
      (t) => OrderingTerm(
        expression: t.channelNumber.equalsNullable(channelNumber),
        mode: OrderingMode.desc,
        nulls: NullsOrder.last,
      ),
    if (favoritesFirst.isNotEmpty)
      (t) => OrderingTerm(
        expression: t.streamId.isIn(favoritesFirst),
        mode: OrderingMode.desc,
      ),
    ..._orderingFor(sort),
  ];

  /// Ordering terms for [sort], always ending in [CatalogItems.sortIndex] as
  /// a stable tiebreaker. `ratingDesc`/`yearDesc`/`recentDesc` rely on SQLite's default
  /// NULL-sorts-smaller-than-anything behavior to sink unrated/unknown-year
  /// rows to the bottom for free; `yearAsc` orders oldest-first but still
  /// wants unknown years last rather than first, so it asks for that
  /// explicitly via `nulls: NullsOrder.last`.
  List<OrderingTerm Function($CatalogItemsTable)> _orderingFor(
    CatalogSort sort,
  ) {
    OrderingTerm tiebreaker($CatalogItemsTable t) =>
        OrderingTerm(expression: t.sortIndex);
    return switch (sort) {
      CatalogSort.providerOrder => [tiebreaker],
      CatalogSort.ratingDesc => [
        (t) => OrderingTerm(expression: t.rating, mode: OrderingMode.desc),
        tiebreaker,
      ],
      CatalogSort.yearDesc => [
        (t) => OrderingTerm(expression: t.year, mode: OrderingMode.desc),
        tiebreaker,
      ],
      CatalogSort.yearAsc => [
        (t) => OrderingTerm(
          expression: t.year,
          nulls: NullsOrder.last,
        ),
        tiebreaker,
      ],
      CatalogSort.recentDesc => [
        (t) => OrderingTerm(expression: t.recency, mode: OrderingMode.desc),
        tiebreaker,
      ],
      CatalogSort.channelNumber => [
        (t) => OrderingTerm(
          expression: t.channelNumber,
          nulls: NullsOrder.last,
        ),
        (t) => OrderingTerm(expression: t.nameSortKey),
        tiebreaker,
      ],
      CatalogSort.nameNatural => [
        (t) => OrderingTerm(expression: t.nameSortKey),
        tiebreaker,
      ],
      CatalogSort.nameNaturalDesc => [
        (t) => OrderingTerm(
          expression: t.nameSortKey,
          mode: OrderingMode.desc,
        ),
        tiebreaker,
      ],
    };
  }

  Future<int> countItems({
    required String sourceKey,
    required String kind,
    String? categoryId,
    String? search,
    Set<int>? ids,
  }) => _countItems(
    sourceKey: sourceKey,
    kind: kind,
    categoryId: categoryId,
    search: search,
    ids: ids,
    visibleOnly: false,
  );

  Future<int> _countItems({
    required String sourceKey,
    required String kind,
    String? categoryId,
    String? search,
    Set<int>? ids,
    required bool visibleOnly,
  }) async {
    final table = _db.catalogItems;
    final count = table.streamId.count();
    final query = _db.selectOnly(table)
      ..addColumns([count])
      ..where(
        _itemFilter(table, sourceKey, kind, categoryId, search, ids) &
            (visibleOnly
                ? _visiblePredicate(table, kind)
                : const Constant(true)),
      );
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Expression<bool> _itemFilter(
    $CatalogItemsTable t,
    String sourceKey,
    String kind,
    String? categoryId,
    String? search, [
    Set<int>? ids,
  ]) {
    var predicate = t.sourceKey.equals(sourceKey) & t.kind.equals(kind);
    if (categoryId != null) {
      predicate = predicate & _categoryPredicate(t, categoryId);
    }
    if (ids != null) predicate = predicate & t.streamId.isIn(ids);
    final trimmed = search?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      var matches = _likeContains(t.nameFold, trimmed);
      final number = _searchedChannelNumber(kind, trimmed);
      if (number != null) {
        matches = matches | t.channelNumber.equalsNullable(number);
      }
      predicate = predicate & matches;
    }
    return predicate;
  }

  /// The channel number a live search asks for, or null when [search] isn't
  /// one.
  static int? _searchedChannelNumber(String kind, String? search) =>
      kind == kCatalogKindLive ? searchedChannelNumber(search) : null;

  /// Matches rows whose primary [CatalogItems.categoryId] is [categoryId] or
  /// whose multi-category JSON array contains it. The `"id"` form keeps the
  /// match token-exact inside the JSON string.
  Expression<bool> _categoryPredicate($CatalogItemsTable t, String categoryId) {
    final inList = _like(
      t.categoryIdsJson,
      '%"${_escapeLike(categoryId)}"%',
    );
    return t.categoryId.equals(categoryId) | inList;
  }

  /// Leaves out the rows of [kind] in a [hiddenCategoryIds] category. A row
  /// with no category, or no extra categories, stays in: SQL's NULL would
  /// otherwise drop it from a plain `NOT IN`, and `json_each(NULL)` has no
  /// rows. The extra categories are checked with one `json_each` lookup
  /// rather than a `LIKE` per hidden id, so the cost (and the expression's
  /// depth, which SQLite caps) doesn't grow with the number of hidden ids.
  Expression<bool> _visiblePredicate($CatalogItemsTable t, String kind) {
    final hidden = _hiddenCategoryIds[kind];
    if (hidden == null || hidden.isEmpty) return const Constant(true);
    final extraCategories = t.categoryIdsJson.jsonEach(_db);
    final hiddenExtra = _db.selectOnly(extraCategories)
      ..addColumns([extraCategories.value])
      ..where(extraCategories.value.dartCast<String>().isIn(hidden));
    return (t.categoryId.isNull() | t.categoryId.isNotIn(hidden)) &
        notExistsQuery(hiddenExtra);
  }

  /// The stream ids of the shown playlist's [kind] rows that
  /// [hiddenCategoryIds] hides right now: for things that refer to catalog
  /// rows by id without reading them, like DVR recordings and their channels.
  Future<Set<int>> hiddenActiveItemIds(String kind) async {
    final hidden = _hiddenCategoryIds[kind];
    if (hidden == null || hidden.isEmpty) return const <int>{};
    final table = _db.catalogItems;
    final query = _db.selectOnly(table)
      ..addColumns([table.streamId])
      ..where(
        table.sourceKey.equals(shownSource) &
            table.kind.equals(kind) &
            _visiblePredicate(table, kind).not(),
      );
    final rows = await query.get();
    return {for (final row in rows) row.read(table.streamId)!};
  }

  Expression<bool> _likeContains(Expression<String> column, String raw) =>
      _like(column, '%${_escapeLike(raw)}%');

  /// `column LIKE pattern ESCAPE '\'`. The explicit escape char means a `%` /
  /// `_` the user typed into a search box (or a category id containing one) is
  /// matched literally instead of as a wildcard.
  Expression<bool> _like(Expression<String> column, String pattern) =>
      column.like(pattern, escapeChar: r'\');

  String _escapeLike(String raw) => raw
      .toLowerCase()
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  // -------------------------------------------------------------------------
  // Categories
  // -------------------------------------------------------------------------

  Future<void> replaceCategories({
    required String sourceKey,
    required String kind,
    required List<Category> categories,
  }) async {
    await _db.transaction(() async {
      await (_db.delete(_db.catalogCategories)
            ..where((t) => t.sourceKey.equals(sourceKey) & t.kind.equals(kind)))
          .go();
      await _db.batch((batch) {
        for (var i = 0; i < categories.length; i++) {
          final category = categories[i];
          batch.insert(
            _db.catalogCategories,
            CatalogCategoriesCompanion.insert(
              sourceKey: sourceKey,
              kind: kind,
              categoryId: category.id,
              name: category.name,
              parentId: Value(category.parentId),
              sortIndex: i,
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });
  }

  Future<List<Category>> allCategories(String sourceKey, String kind) async {
    final rows =
        await (_db.select(_db.catalogCategories)
              ..where(
                (t) => t.sourceKey.equals(sourceKey) & t.kind.equals(kind),
              )
              ..orderBy([(t) => OrderingTerm(expression: t.sortIndex)]))
            .get();
    return rows
        .map(
          (r) => decodeCategory(<String, Object?>{
            'category_id': r.categoryId,
            'category_name': r.name,
            'parent_id': r.parentId,
          }),
        )
        .toList(growable: false);
  }

  // -------------------------------------------------------------------------
  // EPG programmes
  // -------------------------------------------------------------------------

  // Each playlist keeps its own guide; every read and write below is the
  // [shownSource]'s, captured when called (before any await), so a write
  // queued for the playlist being left can't land in the next one's.

  Future<void> upsertProgrammes(List<EpgProgram> programmes) {
    if (programmes.isEmpty) return Future.value();
    final source = shownSource;
    if (!_offloadWrites || programmes.length < _offloadThresholdRows) {
      return _upsertProgrammesOn(_db, source, programmes);
    }
    return _db.computeWithDatabase(
      connect: CatalogDatabase.new,
      computation: (db) => _upsertProgrammesOn(db, source, programmes),
    );
  }

  /// Replace a playlist's guide (the shown one's unless [sourceKey] names
  /// another) with [programmes] (clear + insert),
  /// matching the "wipe and rewrite" semantics the persisted `epgGuide` blob
  /// had.
  Future<void> replaceProgrammes(
    List<EpgProgram> programmes, {
    String? sourceKey,
  }) {
    final source = sourceKey ?? shownSource;
    if (!_offloadWrites || programmes.length < _offloadThresholdRows) {
      return _replaceProgrammesOn(_db, source, programmes);
    }
    return _db.computeWithDatabase(
      connect: CatalogDatabase.new,
      computation: (db) => _replaceProgrammesOn(db, source, programmes),
    );
  }

  static Future<void> _replaceProgrammesOn(
    CatalogDatabase db,
    String source,
    List<EpgProgram> programmes,
  ) => db.transaction(() async {
    await (db.delete(
      db.epgProgrammes,
    )..where((t) => t.sourceKey.equals(source))).go();
    await _upsertProgrammesOn(db, source, programmes);
  });

  static Future<void> _upsertProgrammesOn(
    CatalogDatabase db,
    String source,
    List<EpgProgram> programmes,
  ) async {
    if (programmes.isEmpty) return;
    await db.batch((batch) {
      for (final program in programmes) {
        batch.insert(
          db.epgProgrammes,
          EpgProgrammesCompanion.insert(
            sourceKey: source,
            channelId: program.channelId,
            startMs: program.start.millisecondsSinceEpoch,
            endMs: program.end.millisecondsSinceEpoch,
            title: Value(program.title),
            subtitle: Value(program.subtitle),
            description: Value(program.description),
            iconUrl: Value(program.iconUrl),
            posterUrl: Value(program.posterUrl),
            backdropUrl: Value(program.backdropUrl),
            category: Value(program.category),
            rating: Value(program.rating),
            season: Value(program.season),
            episode: Value(program.episode),
            year: Value(program.year),
            isNew: Value(program.isNew),
            isPremiere: Value(program.isPremiere),
            isRepeat: Value(program.isRepeat),
            isPlaceholder: Value(program.isPlaceholder),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  /// Every programme ending at or after [cutoff], start-ordered. A full-guide
  /// read (boot hydration) can be 100k+ rows, so above the offload threshold
  /// both the query and the row mapping run on a background isolate.
  Future<List<EpgProgram>> programmesEndingAfter(
    DateTime cutoff, {
    String? sourceKey,
  }) async {
    final source = sourceKey ?? shownSource;
    if (_offloadWrites &&
        await _countProgrammesEndingAfter(source, cutoff) >=
            _offloadThresholdRows) {
      // The computation must capture only sendable values (not `this` or a
      // drift expression), so it is built apart from the count query.
      return _db.computeWithDatabase(
        connect: CatalogDatabase.new,
        computation: (db) => _programmesEndingAfterOn(db, source, cutoff),
      );
    }
    return _programmesEndingAfterOn(_db, source, cutoff);
  }

  Future<int> _countProgrammesEndingAfter(String source, DateTime cutoff) {
    final count = _db.epgProgrammes.channelId.count();
    return (_db.selectOnly(_db.epgProgrammes)
          ..addColumns([count])
          ..where(
            _db.epgProgrammes.sourceKey.equals(source) &
                _db.epgProgrammes.endMs.isBiggerOrEqualValue(
                  cutoff.millisecondsSinceEpoch,
                ),
          ))
        .map((row) => row.read(count) ?? 0)
        .getSingle();
  }

  static Future<List<EpgProgram>> _programmesEndingAfterOn(
    CatalogDatabase db,
    String source,
    DateTime cutoff,
  ) async {
    final rows =
        await (db.select(db.epgProgrammes)
              ..where(
                (t) =>
                    t.sourceKey.equals(source) &
                    t.endMs.isBiggerOrEqualValue(
                      cutoff.millisecondsSinceEpoch,
                    ),
              )
              ..orderBy([(t) => OrderingTerm(expression: t.startMs)]))
            .get();
    return rows.map(_programFromRow).toList(growable: false);
  }

  Future<void> pruneProgrammesEndingBefore(DateTime cutoff) async {
    final source = shownSource;
    await (_db.delete(_db.epgProgrammes)..where(
          (t) =>
              t.sourceKey.equals(source) &
              t.endMs.isSmallerThanValue(cutoff.millisecondsSinceEpoch),
        ))
        .go();
  }

  @override
  Future<void> applyEpgOps(List<EpgStoreOp> ops) {
    if (ops.isEmpty) return Future.value();
    final source = shownSource;
    var rows = 0;
    for (final op in ops) {
      rows += switch (op) {
        EpgReplaceChannels(:final byChannel) ||
        EpgMergeIntoChannels(:final byChannel) => byChannel.values.fold(
          0,
          (n, list) => n + list.length,
        ),
        EpgPruneBefore() => 0,
      };
    }
    if (!_offloadWrites || rows < _offloadThresholdRows) {
      return _applyEpgOpsOn(_db, source, ops);
    }
    return _db.computeWithDatabase(
      connect: CatalogDatabase.new,
      computation: (db) => _applyEpgOpsOn(db, source, ops),
    );
  }

  static Future<void> _applyEpgOpsOn(
    CatalogDatabase db,
    String source,
    List<EpgStoreOp> ops,
  ) => db.transaction(() async {
    for (final op in ops) {
      switch (op) {
        case EpgReplaceChannels(:final byChannel):
          if (byChannel.isEmpty) continue;
          await (db.delete(db.epgProgrammes)..where(
                (t) =>
                    t.sourceKey.equals(source) &
                    t.channelId.isIn(byChannel.keys),
              ))
              .go();
          await _upsertProgrammesOn(db, source, [
            for (final programmes in byChannel.values) ...programmes,
          ]);
        case EpgMergeIntoChannels(:final byChannel):
          for (final MapEntry(key: channelId, value: programmes)
              in byChannel.entries) {
            final sorted = [...programmes]
              ..sort((a, b) => a.start.compareTo(b.start));
            for (final (start, end) in epgDisjointSpans(sorted)) {
              await (db.delete(db.epgProgrammes)..where(
                    (t) =>
                        t.sourceKey.equals(source) &
                        t.channelId.equals(channelId) &
                        t.startMs.isSmallerThanValue(
                          end.millisecondsSinceEpoch,
                        ) &
                        t.endMs.isBiggerThanValue(start.millisecondsSinceEpoch),
                  ))
                  .go();
            }
            await _upsertProgrammesOn(db, source, programmes);
          }
        case EpgPruneBefore(:final cutoff):
          await (db.delete(db.epgProgrammes)..where(
                (t) =>
                    t.sourceKey.equals(source) &
                    t.endMs.isSmallerThanValue(cutoff.millisecondsSinceEpoch),
              ))
              .go();
      }
    }
  });

  @override
  Future<Map<String, List<EpgProgram>>> programmesForChannels(
    Set<String> channelIds,
  ) async {
    if (channelIds.isEmpty) return const {};
    final source = shownSource;
    final rows =
        await (_db.select(_db.epgProgrammes)
              ..where(
                (t) =>
                    t.sourceKey.equals(source) & t.channelId.isIn(channelIds),
              )
              ..orderBy([(t) => OrderingTerm(expression: t.startMs)]))
            .get();
    return _groupByChannel(rows);
  }

  /// Without [channelIds] this is the cold-start restore of every channel's
  /// next hours (tens of thousands of rows on a large guide), so above the
  /// offload threshold the query and the row mapping run on a database
  /// worker.
  @override
  Future<Map<String, List<EpgProgram>>> programmesBetween(
    DateTime endAfter,
    DateTime startBefore, {
    Set<String>? channelIds,
  }) async {
    if (channelIds != null && channelIds.isEmpty) return const {};
    final source = shownSource;
    final endAfterMs = endAfter.millisecondsSinceEpoch;
    final startBeforeMs = startBefore.millisecondsSinceEpoch;
    if (_offloadWrites &&
        channelIds == null &&
        await _countProgrammesBetween(source, endAfterMs, startBeforeMs) >=
            _offloadThresholdRows) {
      return _db.computeWithDatabase(
        connect: CatalogDatabase.new,
        computation: (db) =>
            _programmesBetweenOn(db, source, endAfterMs, startBeforeMs, null),
      );
    }
    return _programmesBetweenOn(
      _db,
      source,
      endAfterMs,
      startBeforeMs,
      channelIds,
    );
  }

  Future<int> _countProgrammesBetween(
    String source,
    int endAfterMs,
    int startBeforeMs,
  ) {
    final table = _db.epgProgrammes;
    final count = table.channelId.count();
    return (_db.selectOnly(table)
          ..addColumns([count])
          ..where(
            table.sourceKey.equals(source) &
                table.endMs.isBiggerThanValue(endAfterMs) &
                table.startMs.isSmallerThanValue(startBeforeMs),
          ))
        .map((row) => row.read(count) ?? 0)
        .getSingle();
  }

  static Future<Map<String, List<EpgProgram>>> _programmesBetweenOn(
    CatalogDatabase db,
    String source,
    int endAfterMs,
    int startBeforeMs,
    Set<String>? channelIds,
  ) async {
    final rows =
        await (db.select(db.epgProgrammes)
              ..where((t) {
                final window =
                    t.sourceKey.equals(source) &
                    t.endMs.isBiggerThanValue(endAfterMs) &
                    t.startMs.isSmallerThanValue(startBeforeMs);
                return channelIds == null
                    ? window
                    : window & t.channelId.isIn(channelIds);
              })
              ..orderBy([(t) => OrderingTerm(expression: t.startMs)]))
            .get();
    return _groupByChannel(rows);
  }

  static Map<String, List<EpgProgram>> _groupByChannel(
    List<EpgProgrammeRow> rows,
  ) {
    final byChannel = <String, List<EpgProgram>>{};
    for (final row in rows) {
      byChannel.putIfAbsent(row.channelId, () => []).add(_programFromRow(row));
    }
    return byChannel;
  }

  static EpgProgram _programFromRow(EpgProgrammeRow row) => EpgProgram(
    channelId: row.channelId,
    title: row.title,
    description: row.description,
    // EPG times are absolute schedule instants; the rest of the app treats
    // them as UTC (see domain_models `_asDateTimeOrNull`), so rebuild them
    // that way rather than in the host's local zone.
    start: DateTime.fromMillisecondsSinceEpoch(row.startMs, isUtc: true),
    end: DateTime.fromMillisecondsSinceEpoch(row.endMs, isUtc: true),
    subtitle: row.subtitle,
    iconUrl: row.iconUrl,
    posterUrl: row.posterUrl,
    backdropUrl: row.backdropUrl,
    category: row.category,
    rating: row.rating,
    season: row.season,
    episode: row.episode,
    year: row.year,
    isNew: row.isNew,
    isPremiere: row.isPremiere,
    isRepeat: row.isRepeat,
    isPlaceholder: row.isPlaceholder,
  );

  // -------------------------------------------------------------------------
  // Key/value slots
  // -------------------------------------------------------------------------

  Future<String?> kvGet(String key) async {
    final row = await (_db.select(
      _db.kvCache,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// The `updatedAtMs` recorded for [key]'s slot, or null when it has never
  /// been written. `CacheService` reads this back as the write time for the
  /// SQLite-backed catalog keys' staleness check.
  Future<int?> kvUpdatedAt(String key) async {
    final row = await (_db.select(
      _db.kvCache,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.updatedAtMs;
  }

  Future<void> kvPut(String key, String value, {int? updatedAtMs}) async {
    await _db
        .into(_db.kvCache)
        .insertOnConflictUpdate(
          KvCacheCompanion.insert(
            key: key,
            value: value,
            updatedAtMs: updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> kvDelete(String key) async {
    await (_db.delete(_db.kvCache)..where((t) => t.key.equals(key))).go();
  }

  // -------------------------------------------------------------------------
  // Maintenance
  // -------------------------------------------------------------------------

  Future<bool> isEmpty() async {
    final any = await (_db.select(
      _db.catalogItems,
    )..limit(1)).getSingleOrNull();
    return any == null;
  }

  Future<void> clearAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.catalogItems).go();
      await _db.delete(_db.catalogCategories).go();
      await _db.delete(_db.epgProgrammes).go();
      await _db.delete(_db.kvCache).go();
    });
  }

  /// Every source key that has catalog or guide rows stored.
  Future<Set<String>> storedSources() async {
    Future<Set<String>> distinct(
      TableInfo<Table, Object?> table,
      GeneratedColumn<String> col,
    ) => (_db.selectOnly(table, distinct: true)..addColumns([col]))
        .map((row) => row.read(col)!)
        .get()
        .then((keys) => keys.toSet());
    return {
      ...await distinct(_db.catalogItems, _db.catalogItems.sourceKey),
      ...await distinct(
        _db.catalogCategories,
        _db.catalogCategories.sourceKey,
      ),
      ...await distinct(_db.epgProgrammes, _db.epgProgrammes.sourceKey),
    };
  }

  /// Deletes every item, category and guide row stored for [sourceKey].
  Future<void> deleteSource(String sourceKey) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.catalogItems,
      )..where((t) => t.sourceKey.equals(sourceKey))).go();
      await (_db.delete(
        _db.catalogCategories,
      )..where((t) => t.sourceKey.equals(sourceKey))).go();
      await (_db.delete(
        _db.epgProgrammes,
      )..where((t) => t.sourceKey.equals(sourceKey))).go();
    });
  }

  /// Moves every item, category and guide row from [from] to [to], replacing
  /// any [to] already had, and renames the key/value slots in [renameKeys]
  /// (old key to new) in the same transaction.
  Future<void> moveSource(
    String from,
    String to, {
    Map<String, String> renameKeys = const {},
  }) async {
    if (from == to) return;
    await _db.transaction(() async {
      for (final MapEntry(key: oldKey, value: newKey) in renameKeys.entries) {
        await kvDelete(newKey);
        await (_db.update(_db.kvCache)..where((t) => t.key.equals(oldKey)))
            .write(KvCacheCompanion(key: Value(newKey)));
      }
      await (_db.delete(
        _db.catalogItems,
      )..where((t) => t.sourceKey.equals(to))).go();
      await (_db.delete(
        _db.catalogCategories,
      )..where((t) => t.sourceKey.equals(to))).go();
      await (_db.delete(
        _db.epgProgrammes,
      )..where((t) => t.sourceKey.equals(to))).go();
      await (_db.update(_db.catalogItems)
            ..where((t) => t.sourceKey.equals(from)))
          .write(CatalogItemsCompanion(sourceKey: Value(to)));
      await (_db.update(_db.catalogCategories)
            ..where((t) => t.sourceKey.equals(from)))
          .write(CatalogCategoriesCompanion(sourceKey: Value(to)));
      await (_db.update(_db.epgProgrammes)
            ..where((t) => t.sourceKey.equals(from)))
          .write(EpgProgrammesCompanion(sourceKey: Value(to)));
    });
  }

  /// What the database holds, for the Storage settings page. Byte figures
  /// are the stored payloads; `usedBytes` is what the file actually takes
  /// (payloads plus SQLite's own overhead), so callers can scale by it.
  Future<CatalogStorageUsage> storageUsage() async {
    final items = _db.catalogItems;
    final count = items.streamId.count();
    final bytes = items.json.length.sum();
    final perKind =
        await (_db.selectOnly(items)
              ..addColumns([items.sourceKey, items.kind, count, bytes])
              ..groupBy([items.sourceKey, items.kind]))
            .get();
    final sources = <String, CatalogSourceUsage>{};
    for (final row in perKind) {
      final source = row.read(items.sourceKey)!;
      final current = sources[source] ?? const CatalogSourceUsage();
      sources[source] = current.add(
        kind: row.read(items.kind)!,
        count: row.read(count) ?? 0,
        bytes: row.read(bytes) ?? 0,
      );
    }

    final guide = _db.epgProgrammes;
    final programmes = guide.startMs.count();
    final guideBytes =
        (guide.title.length +
                guide.description.length +
                coalesce([guide.subtitle.length, const Constant(0)]) +
                coalesce([guide.iconUrl.length, const Constant(0)]) +
                coalesce([guide.posterUrl.length, const Constant(0)]) +
                coalesce([guide.backdropUrl.length, const Constant(0)]) +
                guide.channelId.length)
            .sum();
    final perGuide =
        await (_db.selectOnly(guide)
              ..addColumns([guide.sourceKey, programmes, guideBytes])
              ..groupBy([guide.sourceKey]))
            .get();
    for (final row in perGuide) {
      final source = row.read(guide.sourceKey)!;
      sources[source] = (sources[source] ?? const CatalogSourceUsage())
          .withGuide(
            programmes: row.read(programmes) ?? 0,
            bytes: row.read(guideBytes) ?? 0,
          );
    }

    Future<int> pragma(String name) async {
      final row = await _db.customSelect('PRAGMA $name').getSingle();
      return (row.data.values.first as int?) ?? 0;
    }

    final pageSize = await pragma('page_size');
    final usedPages =
        await pragma('page_count') - await pragma('freelist_count');
    return CatalogStorageUsage(
      sources: sources,
      usedBytes: usedPages * pageSize,
    );
  }

  /// Gives the space freed by deletes back to the device: SQLite otherwise
  /// keeps it in the file for reuse.
  Future<void> compact() => _db.customStatement('VACUUM');
}

/// One source's rows: its catalog, per kind, and its guide (see
/// [CatalogStorageUsage]).
@immutable
class CatalogSourceUsage {
  const CatalogSourceUsage({
    this.channels = 0,
    this.movies = 0,
    this.series = 0,
    this.bytes = 0,
    this.programmes = 0,
    this.guideBytes = 0,
  });

  final int channels;
  final int movies;
  final int series;

  /// The catalog's stored payload size, before SQLite's overhead.
  final int bytes;

  final int programmes;

  /// The guide's stored payload size, before SQLite's overhead.
  final int guideBytes;

  CatalogSourceUsage add({
    required String kind,
    required int count,
    required int bytes,
  }) => CatalogSourceUsage(
    channels: channels + (kind == kCatalogKindLive ? count : 0),
    movies: movies + (kind == kCatalogKindVod ? count : 0),
    series: series + (kind == kCatalogKindSeries ? count : 0),
    bytes: this.bytes + bytes,
    programmes: programmes,
    guideBytes: guideBytes,
  );

  CatalogSourceUsage withGuide({required int programmes, required int bytes}) =>
      CatalogSourceUsage(
        channels: channels,
        movies: movies,
        series: series,
        bytes: this.bytes,
        programmes: programmes,
        guideBytes: bytes,
      );
}

/// See [CatalogRepository.storageUsage].
@immutable
class CatalogStorageUsage {
  const CatalogStorageUsage({required this.sources, required this.usedBytes});

  final Map<String, CatalogSourceUsage> sources;
  final int usedBytes;

  /// [payloadBytes] scaled to its share of [usedBytes], so the parts add up to
  /// the space the file takes.
  int onDisk(int payloadBytes) {
    final payload = sources.values.fold<int>(
      0,
      (sum, source) => sum + source.bytes + source.guideBytes,
    );
    if (payload == 0) return 0;
    return (payloadBytes * usedBytes / payload).round();
  }
}
