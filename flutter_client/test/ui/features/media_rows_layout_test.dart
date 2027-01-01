import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/series/series_screen.dart';
import 'package:m3u_tv/features/vod/vod_screen.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/catalog_window_grid.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:m3u_tv/shared/media_category_nav.dart';
import 'package:m3u_tv/shared/media_rows_layout.dart';
import 'package:material_ui/material_ui.dart';

const _titlesPerCategory = 15;

String _categoryName(int category) => 'Group $category';
String _title(int category, int index) => 'G$category Title $index';

List<Category> _categories(int count) => [
  for (var c = 0; c < count; c++)
    Category(id: '${c + 1}', name: _categoryName(c)),
];

VodItem _movie(int category, int index) => VodItem(
  id: category * 100 + index + 1,
  name: _title(category, index),
  streamUrl: 'http://example.com/$category/$index.mp4',
  containerExtension: 'mp4',
  categoryId: '${category + 1}',
);

Future<CatalogRepository> _repo(
  WidgetTester tester,
  String kind,
  List<Object> items,
) async => (await tester.runAsync(() async {
  final db = CatalogDatabase.memory();
  addTearDown(db.close);
  final repo = CatalogRepository(db);
  await repo.replaceItems(
    sourceKey: CatalogRepository.defaultSource,
    kind: kind,
    items: items,
  );
  return repo;
}))!;

/// The title under the focused card, tab or button.
String? _focusedLabel() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  String? label;
  void visit(Element element) {
    if (label != null) return;
    final widget = element.widget;
    if (widget is Text) {
      label = widget.data;
      return;
    }
    element.visitChildren(visit);
  }

  (context as Element).visitChildren(visit);
  return label;
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  late ViewSettingsService settings;
  late bool Function() back;
  late int sidebarActivations;
  late List<Category> shownCategories;
  final selected = <Object>[];

  setUp(() async {
    settings = ViewSettingsService();
    await settings.setMediaBrowseLayout(MediaBrowseLayout.rows);
    back = () => false;
    sidebarActivations = 0;
    selected.clear();
  });

  Future<void> pump(
    WidgetTester tester, {
    required CatalogRepository repo,
    required List<Category> categories,
    bool series = false,
    bool useSidebarLayout = true,
  }) async {
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    shownCategories = categories;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isBootstrappingProvider.overrideWith((_) => false),
          isConfiguredProvider.overrideWith((_) => true),
          vodCategoriesProvider.overrideWith((_) => shownCategories),
          seriesCategoriesProvider.overrideWith((_) => shownCategories),
          viewSettingsServiceProvider.overrideWith((_) => settings),
          catalogRepositoryProvider.overrideWith((_) => repo),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => Dpad(child: child!),
          home: series
              ? SeriesScreen(
                  useSidebarLayout: useSidebarLayout,
                  onSeriesSelect: selected.add,
                  onSidebarActivate: () => sidebarActivations++,
                  onBackHandlerReady: (handler) => back = handler,
                )
              : VodScreen(
                  useSidebarLayout: useSidebarLayout,
                  onVodSelect: selected.add,
                  onSidebarActivate: () => sidebarActivations++,
                  onBackHandlerReady: (handler) => back = handler,
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpMovies(
    WidgetTester tester, {
    int categories = 4,
    Set<int> empty = const {},
    bool useSidebarLayout = true,
  }) async {
    final repo = await _repo(tester, kCatalogKindVod, [
      for (var c = 0; c < categories; c++)
        if (!empty.contains(c))
          for (var i = 0; i < _titlesPerCategory; i++) _movie(c, i),
    ]);
    await pump(
      tester,
      repo: repo,
      categories: _categories(categories),
      useSidebarLayout: useSidebarLayout,
    );
  }

  testWidgets('shows a row per category under the tabs', (tester) async {
    await pumpMovies(tester);

    expect(find.byType(MediaCategoryNav), findsNothing);
    expect(find.byType(MediaPreviewSection), findsWidgets);
    expect(find.text('Browse'), findsOneWidget);
    expect(find.text('All Movies'), findsOneWidget);
    // The tab and the row title.
    expect(find.text(_categoryName(0)), findsNWidgets(2));
    expect(find.text(_title(0, 0)), findsOneWidget);
    expect(find.text(_title(1, 0)), findsOneWidget);
    expect(_focusedLabel(), _title(0, 0));
  });

  testWidgets('posters are the size they are everywhere else', (tester) async {
    await pumpMovies(tester);
    Size card() => tester.getSize(
      find.ancestor(
        of: find.text(_title(0, 0)),
        matching: find.byType(MediaPreviewCard),
      ),
    );
    SliverGridDelegateWithFixedCrossAxisCount grid() =>
        tester
                .widget<CatalogWindowGrid<VodItem>>(
                  find.byType(CatalogWindowGrid<VodItem>),
                )
                .gridDelegate
            as SliverGridDelegateWithFixedCrossAxisCount;
    // As on Home.
    expect(card().width, MediaBrowsingMetrics.posterCardWidth);

    await tester.tap(find.text('All Movies'));
    await tester.pumpAndSettle();
    final shape = grid().childAspectRatio;
    await settings.setMediaBrowseLayout(MediaBrowseLayout.list);
    await tester.pumpAndSettle();
    expect(shape, grid().childAspectRatio);
  });

  testWidgets('a category with nothing in it has no row', (tester) async {
    await pumpMovies(tester, empty: {0});

    expect(find.text(_categoryName(0)), findsOneWidget);
    expect(find.text(_title(1, 0)), findsOneWidget);
    // The first row that is shown is the one leading up to the tabs.
    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedLabel(), _title(1, 0));
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedLabel(), 'Browse');
  });

  testWidgets('the remote moves between the tabs and the rows', (tester) async {
    await pumpMovies(tester);

    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedLabel(), _title(1, 0));
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedLabel(), _title(0, 0));
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedLabel(), _title(0, 1));

    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedLabel(), 'Browse');
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedLabel(), 'All Movies');
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedLabel(), _title(0, 1));

    await _press(tester, LogicalKeyboardKey.arrowLeft);
    expect(sidebarActivations, 0);
    await _press(tester, LogicalKeyboardKey.arrowLeft);
    expect(sidebarActivations, 1);
  });

  testWidgets('Right scrolls through more tabs than fit', (tester) async {
    await pumpMovies(tester, categories: 40);

    await _press(tester, LogicalKeyboardKey.arrowUp);
    for (var i = 0; i < 41; i++) {
      await _press(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(_focusedLabel(), _categoryName(39));

    // Picking it filters, and the tab keeps the focus.
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_focusedLabel(), _categoryName(39));
    expect(find.text(_title(39, 0)), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedLabel(), _title(39, 0));
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedLabel(), _categoryName(39));
  });

  testWidgets('View All opens the category, and Back returns to its card', (
    tester,
  ) async {
    await pumpMovies(tester, categories: 40);

    // Far enough down that its tab was never built.
    for (var i = 0; i < 25; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_focusedLabel(), _title(25, 0));
    for (var i = 0; i < MediaPreviewSection.maxVisibleItems; i++) {
      await _press(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(_focusedLabel(), 'View All');

    await _press(tester, LogicalKeyboardKey.enter);
    // All of it now, not only the row's first twelve.
    expect(find.text(_title(25, _titlesPerCategory - 1)), findsOneWidget);
    expect(find.text(_title(24, 0)), findsNothing);
    expect(_focusedLabel(), _title(25, 0));
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedLabel(), _categoryName(25));

    expect(back(), isTrue);
    await tester.pumpAndSettle();
    expect(_focusedLabel(), 'View All');
    expect(find.text(_title(25, 11)), findsOneWidget);
    // Nothing left to go back from: AppShell opens the sidebar.
    expect(back(), isFalse);
  });

  testWidgets('Back while the sidebar has the focus stays out of it', (
    tester,
  ) async {
    await pumpMovies(tester);
    await tester.tap(find.text(_categoryName(1)).first);
    await tester.pumpAndSettle();

    // AppShell offers Back here whichever side the focus is on.
    FocusManager.instance.primaryFocus!.unfocus();
    final outside = FocusNode();
    addTearDown(outside.dispose);
    FocusManager.instance.rootScope.requestFocus(outside);
    await tester.pumpAndSettle();

    expect(back(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text(_title(1, 0)), findsOneWidget);
    expect(find.text(_title(0, 0)), findsNothing);
  });

  testWidgets('Back from a searched category keeps the focus on screen', (
    tester,
  ) async {
    await pumpMovies(tester);
    for (var i = 0; i < MediaPreviewSection.maxVisibleItems; i++) {
      await _press(tester, LogicalKeyboardKey.arrowRight);
    }
    await _press(tester, LogicalKeyboardKey.enter);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'title');
    await tester.pumpAndSettle();

    expect(back(), isTrue);
    await tester.pumpAndSettle();
    // The search still hides the rows, so the card there can't take it.
    expect(_focusedLabel(), 'Browse');
  });

  testWidgets('searching from the rows looks through every category', (
    tester,
  ) async {
    await pumpMovies(tester);

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'title 14');
    await tester.pumpAndSettle();

    for (var c = 0; c < 4; c++) {
      expect(find.text(_title(c, 14)), findsOneWidget);
    }
    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    expect(editable.widget.focusNode.hasPrimaryFocus, isTrue);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.byType(MediaPreviewSection), findsWidgets);
  });

  testWidgets('a catalog refresh keeps the rows and the focused card', (
    tester,
  ) async {
    await pumpMovies(tester, categories: 10);
    for (var i = 0; i < 6; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedLabel(), _title(6, 1));

    // Same categories in a new list, less one the refresh dropped.
    shownCategories = _categories(9);
    ProviderScope.containerOf(
      tester.element(find.byType(VodScreen)),
    ).invalidate(vodCategoriesProvider);
    await tester.pump();
    expect(_focusedLabel(), _title(6, 1));
    await tester.pumpAndSettle();
    expect(_focusedLabel(), _title(6, 1));
    for (var i = 0; i < 3; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    // The rows after it are still there to move on to.
    expect(_focusedLabel(), startsWith('G8 '));
  });

  testWidgets('selecting a card opens it', (tester) async {
    await pumpMovies(tester);
    await _press(tester, LogicalKeyboardKey.enter);
    expect((selected.single as VodItem).name, _title(0, 0));
  });

  testWidgets('the layout switches while the screen is open', (tester) async {
    await pumpMovies(tester);

    await settings.setMediaBrowseLayout(MediaBrowseLayout.list);
    await tester.pumpAndSettle();
    expect(find.byType(MediaCategoryNav), findsOneWidget);
    expect(find.byType(MediaTopNav), findsNothing);
    expect(find.text(_title(0, 0)), findsOneWidget);
    expect(back(), isFalse);

    await settings.setMediaBrowseLayout(MediaBrowseLayout.rows);
    await tester.pumpAndSettle();
    expect(find.byType(MediaTopNav), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('touch layouts keep the list', (tester) async {
    await pumpMovies(tester, useSidebarLayout: false);
    expect(find.byType(MediaTopNav), findsNothing);
    expect(find.byType(MediaCategoryNav), findsOneWidget);
  });

  testWidgets('without categories it shows every title', (tester) async {
    final repo = await _repo(tester, kCatalogKindVod, [_movie(0, 0)]);
    await pump(tester, repo: repo, categories: const []);
    expect(find.text('Browse'), findsNothing);
    expect(find.text(_title(0, 0)), findsOneWidget);
  });

  testWidgets('Series has it too', (tester) async {
    final repo = await _repo(tester, kCatalogKindSeries, [
      for (var c = 0; c < 3; c++)
        for (var i = 0; i < _titlesPerCategory; i++)
          Series(
            id: c * 100 + i + 1,
            name: _title(c, i),
            categoryId: '${c + 1}',
          ),
    ]);
    await pump(tester, repo: repo, categories: _categories(3), series: true);

    expect(find.text(_title(1, 0)), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await _press(tester, LogicalKeyboardKey.enter);
    expect((selected.single as Series).name, _title(1, 0));
  });
}
