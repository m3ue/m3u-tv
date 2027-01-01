import 'package:dpad/dpad.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/home/home_spotlight.dart';
import 'package:m3u_tv/features/home/home_spotlight_hero.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/auto_scroll_text.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/item_meta_info.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:material_ui/material_ui.dart';

void _noop() {}

const _items = [
  MediaPreviewItem(
    title: 'A Title Long Enough To Be Cut Off On Every Card Size',
    subtitle: '2026',
    ratingLabel: '★ 8.1',
    fallbackIcon: Icons.movie,
    onTap: _noop,
  ),
  MediaPreviewItem(title: 'Second', fallbackIcon: Icons.movie, onTap: _noop),
];

Widget _app({
  required Widget child,
  PosterSize? posterSize,
  AppFontSize fontSize = AppFontSize.normal,
}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) {
    final app = FontSizeScope(
      fontSize: fontSize,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(fontSize.scale)),
        child: Dpad(child: child!),
      ),
    );
    return posterSize == null
        ? app
        : PosterSizeScope(posterSize: posterSize, child: app);
  },
  home: Scaffold(body: child),
);

Widget _row() => const SingleChildScrollView(
  child: MediaPreviewSection(
    title: 'Row',
    emptyLabel: '',
    items: _items,
    posterStyle: true,
  ),
);

Widget _grid() => LayoutBuilder(
  builder: (context, constraints) => GridView(
    gridDelegate: posterGridDelegate(context, constraints.maxWidth),
    children: [
      for (final item in _items)
        MediaPreviewCard(item: item, posterStyle: true),
    ],
  ),
);

void main() {
  Size card(WidgetTester tester) =>
      tester.getSize(find.byType(MediaPreviewCard).first);
  Size artwork(WidgetTester tester) => tester.getSize(
    find
        .descendant(
          of: find.byType(MediaPreviewCard).first,
          matching: find.byType(ResilientMediaImage),
        )
        .first,
  );

  void useTvScreen(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  for (final (name, build) in [('a row', _row), ('a grid', _grid)]) {
    for (final fontSize in [AppFontSize.normal, AppFontSize.veryLarge]) {
      testWidgets(
        'posters in $name get smaller but keep their shape at '
        '${fontSize.name} display size',
        (tester) async {
          useTvScreen(tester);
          Future<void> pump(PosterSize? size) => tester.pumpWidget(
            _app(child: build(), posterSize: size, fontSize: fontSize),
          );

          // What the app looked like before there was a setting.
          await pump(null);
          final before = card(tester);
          expect(before.width / before.height, closeTo(0.6, 0.02));
          await pump(PosterSize.large);
          expect(card(tester), before);
          final shape = artwork(tester).aspectRatio;

          var width = before.width;
          for (final size in [PosterSize.normal, PosterSize.compact]) {
            await pump(size);
            expect(card(tester).width, lessThan(width));
            width = card(tester).width;
            expect(artwork(tester).aspectRatio, closeTo(shape, 0.03));
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  }

  testWidgets('smaller posters make more columns', (tester) async {
    useTvScreen(tester);
    final columns = <int>[];
    for (final size in PosterSize.values) {
      await tester.pumpWidget(
        _app(
          posterSize: size,
          fontSize: AppFontSize.veryLarge,
          child: LayoutBuilder(
            builder: (context, constraints) {
              columns.add(
                posterGridDelegate(
                  context,
                  constraints.maxWidth,
                ).crossAxisCount,
              );
              return const SizedBox();
            },
          ),
        ),
      );
    }
    expect(columns, [5, 7, 8]);
  });

  for (final (screen, fontSize) in [
    (const Size(1920, 1080), AppFontSize.veryLarge),
    (const Size(1280, 720), AppFontSize.normal),
  ]) {
    testWidgets(
      'the Home spotlight takes the height smaller posters leave at $screen',
      (tester) async {
        tester.view
          ..physicalSize = screen
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final controller = HomeSpotlightController(settleDelay: Duration.zero);
        addTearDown(controller.dispose);

        Future<double> rowsTop(PosterSize size) async {
          await tester.pumpWidget(
            ProviderScope(
              child: _app(
                posterSize: size,
                fontSize: fontSize,
                child: RichHomeLayout(
                  controller: controller,
                  enricher: HomeSpotlightEnricher(),
                  rows: const [
                    MediaPreviewSection(
                      title: 'Row',
                      emptyLabel: '',
                      items: _items,
                      posterStyle: true,
                      useSidebarLayout: true,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 400));
          return tester.getTopLeft(find.text('Row')).dy;
        }

        // Large leaves the hero at the share of the screen it always had.
        final large = await rowsTop(PosterSize.large);
        expect(large, closeTo(screen.height * RichHomeLayout.heroFraction, 1));
        final largeBottom = tester
            .getBottomLeft(find.byType(MediaPreviewCard).first)
            .dy;
        var top = large;
        for (final size in [PosterSize.normal, PosterSize.compact]) {
          final next = await rowsTop(size);
          expect(next, greaterThan(top + 20));
          top = next;
          // The row ends where it did, so none of it is pushed off screen.
          expect(
            tester.getBottomLeft(find.byType(MediaPreviewCard).first).dy,
            lessThanOrEqualTo(largeBottom + 0.5),
          );
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('the spotlight description fills the height smaller posters '
      'leave, without resizing the title', (tester) async {
    useTvScreen(tester);
    final controller = HomeSpotlightController(settleDelay: Duration.zero);
    addTearDown(controller.dispose);

    Future<({double plot, double title})> heights(
      PosterSize size, {
      int words = 400,
    }) async {
      controller.select(
        SeriesSpotlightTarget(
          Series(
            id: words,
            name: 'Severance',
            year: '2022',
            rating: 8.7,
            plot: List.filled(words, 'word').join(' '),
          ),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          child: _app(
            posterSize: size,
            fontSize: AppFontSize.veryLarge,
            child: RichHomeLayout(
              controller: controller,
              enricher: HomeSpotlightEnricher(),
              rows: const [SizedBox(height: 200)],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      return (
        plot: tester.getSize(find.byType(AutoScrollText)).height,
        title: tester.getSize(find.byType(ItemTitleHeading)).height,
      );
    }

    final large = await heights(PosterSize.large);
    final line = large.plot / 3;
    final normal = await heights(PosterSize.normal);
    final compact = await heights(PosterSize.compact);
    expect(normal.plot, greaterThanOrEqualTo(line * 5 - 0.5));
    expect(compact.plot, greaterThan(normal.plot));
    expect(normal.title, large.title);
    expect(compact.title, large.title);

    // A plot that needed scrolling at three lines now shows in full.
    await heights(PosterSize.large, words: 50);
    expect(
      find.descendant(
        of: find.byType(AutoScrollText),
        matching: find.byType(SingleChildScrollView),
      ),
      findsOneWidget,
    );
    await heights(PosterSize.compact, words: 50);
    expect(
      find.descendant(
        of: find.byType(AutoScrollText),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
