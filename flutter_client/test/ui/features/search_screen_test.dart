import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:m3u_tv/features/search/search_screen.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/favorites_service.dart';
import 'package:m3u_tv/shared/channel_context.dart';
import 'package:m3u_tv/shared/channel_grid_tile.dart';
import 'package:m3u_tv/shared/dpad_tab_bar.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('SearchScreen', () {
    late List<Channel> testChannels;
    late List<VodItem> testVodItems;
    late List<Series> testSeriesList;
    late CatalogDatabase testDb;
    late CatalogRepository testRepo;

    setUp(() async {
      testChannels = [
        const Channel(
          id: 1,
          name: 'BBC News',
          streamUrl: 'http://example.com/1.m3u8',
          logoUrl: 'http://example.com/bbc.png',
          categoryId: '10',
        ),
        const Channel(
          id: 2,
          name: 'CNN International',
          streamUrl: 'http://example.com/2.m3u8',
          categoryId: '11',
          channelNumber: 1202,
        ),
      ];
      testVodItems = [
        const VodItem(
          id: 10,
          name: 'The Matrix',
          streamUrl: 'http://example.com/10.mp4',
          containerExtension: 'mp4',
          logoUrl: 'http://example.com/matrix.jpg',
          categoryId: '20',
        ),
        const VodItem(
          id: 11,
          name: 'Matrix Reloaded',
          streamUrl: 'http://example.com/11.mp4',
          containerExtension: 'mp4',
          categoryId: '20',
        ),
      ];
      testSeriesList = [
        const Series(
          id: 20,
          name: 'Breaking Bad',
          coverUrl: 'http://example.com/breaking-bad.jpg',
          categoryId: '30',
        ),
        const Series(id: 21, name: 'Bad Sisters', categoryId: '31'),
      ];
      // Runs before flutter_test's per-testWidgets fakeAsync zone exists, so
      // this real drift I/O completes normally without needing
      // tester.runAsync (unlike DB work done inside a testWidgets body).
      testDb = CatalogDatabase.memory();
      testRepo = CatalogRepository(testDb);
      await testRepo.replaceItems(
        sourceKey: CatalogRepository.defaultSource,
        kind: kCatalogKindVod,
        items: testVodItems,
      );
      await testRepo.replaceItems(
        sourceKey: CatalogRepository.defaultSource,
        kind: kCatalogKindSeries,
        items: testSeriesList,
      );
      await testRepo.replaceItems(
        sourceKey: CatalogRepository.defaultSource,
        kind: kCatalogKindLive,
        items: testChannels,
      );
    });

    tearDown(() => testDb.close());

    testWidgets('renders search field', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('renders All/Live TV/Movies/Series tabs', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Tab bar should have all four tabs
      expect(find.byType(DpadTabBar), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Live TV'), findsOneWidget);
      expect(find.text('Movies'), findsOneWidget);
      expect(find.text('Series'), findsOneWidget);
    });

    testWidgets('shows prompt instead of immediate results before query', (
      tester,
    ) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Type to search'), findsOneWidget);
      expect(find.text('BBC News'), findsNothing);
      expect(find.text('The Matrix'), findsNothing);
      expect(find.text('Breaking Bad'), findsNothing);
    });

    testWidgets('a channel number finds its channel and shows the number', (
      tester,
    ) async {
      await tester.pumpWidget(_TestApp(catalogRepository: testRepo));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '1202');
      await tester.pumpAndSettle();

      expect(find.text('1202  CNN International'), findsOneWidget);
      expect(find.textContaining('BBC News'), findsNothing);
    });

    testWidgets('searching filters results case-insensitively', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Type search query
      await tester.enterText(find.byType(TextField), 'matrix');
      await tester.pumpAndSettle();

      expect(find.text('The Matrix'), findsOneWidget);
      expect(find.text('Matrix Reloaded'), findsOneWidget);
      // BBC News and CNN should not appear in All results
      expect(find.text('BBC News'), findsNothing);
    });

    group('long-press favorites a result', () {
      testWidgets('movie', (tester) async {
        final favorites = FavoritesService();
        await tester.pumpWidget(
          _TestApp(catalogRepository: testRepo, vodFavoritesService: favorites),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'matrix');
        await tester.pumpAndSettle();

        await tester.longPress(find.text('The Matrix'));
        await tester.pumpAndSettle();
        expect(await favorites.all(), {10});
        expect(find.byIcon(Icons.star), findsOneWidget);

        await tester.longPress(find.text('The Matrix'));
        await tester.pumpAndSettle();
        expect(await favorites.all(), isEmpty);
        expect(find.byIcon(Icons.star), findsNothing);
      });

      testWidgets('series', (tester) async {
        final favorites = FavoritesService();
        await tester.pumpWidget(
          _TestApp(
            catalogRepository: testRepo,
            seriesFavoritesService: favorites,
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'bad');
        await tester.pumpAndSettle();

        await tester.longPress(find.text('Breaking Bad'));
        await tester.pumpAndSettle();
        expect(await favorites.all(), {20});
      });

      testWidgets('channel', (tester) async {
        final favorites = FavoritesService();
        await tester.pumpWidget(
          _TestApp(
            catalogRepository: testRepo,
            liveFavoritesService: favorites,
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'bbc');
        await tester.pumpAndSettle();

        await tester.longPress(find.text('BBC News'));
        await tester.pumpAndSettle();
        expect(await favorites.all(), {1});
      });

      testWidgets('shows an existing favorite as one', (tester) async {
        final favorites = FavoritesService();
        await favorites.add(11);
        await tester.pumpWidget(
          _TestApp(catalogRepository: testRepo, vodFavoritesService: favorites),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'matrix');
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.star), findsOneWidget);
      });
    });

    testWidgets('a catalog reload re-runs the search on the new rows', (
      tester,
    ) async {
      final categoriesState = StateProvider<List<Category>>(
        (_) => const <Category>[],
      );
      await tester.pumpWidget(
        _TestApp(catalogRepository: testRepo, categoriesState: categoriesState),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'matrix');
      await tester.pumpAndSettle();
      expect(find.text('Matrix Reloaded'), findsOneWidget);

      await testRepo.replaceItems(
        sourceKey: CatalogRepository.defaultSource,
        kind: kCatalogKindVod,
        items: const <VodItem>[
          VodItem(
            id: 30,
            name: 'Matrix Resurrections',
            streamUrl: 'http://example.com/30.mp4',
            containerExtension: 'mp4',
            categoryId: '20',
          ),
        ],
      );
      // Every load decodes a new list; that new identity is the signal.
      ProviderScope.containerOf(
        tester.element(find.byType(SearchScreen)),
      ).read(categoriesState.notifier).state = <Category>[
        const Category(id: '10', name: 'News'),
      ];
      await tester.pumpAndSettle();

      expect(find.text('Matrix Resurrections'), findsOneWidget);
      expect(find.text('Matrix Reloaded'), findsNothing);
    });

    testWidgets('a playlist switch re-runs the search', (tester) async {
      final playlistKeyState = StateProvider<String?>((_) => 'first');
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
          playlistKeyState: playlistKeyState,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'matrix');
      await tester.pumpAndSettle();
      expect(find.text('Matrix Reloaded'), findsOneWidget);

      await testRepo.replaceItems(
        sourceKey: CatalogRepository.defaultSource,
        kind: kCatalogKindVod,
        items: const <VodItem>[
          VodItem(
            id: 30,
            name: 'Matrix Resurrections',
            streamUrl: 'http://example.com/30.mp4',
            containerExtension: 'mp4',
            categoryId: '20',
          ),
        ],
      );
      // Both playlists have no live categories: the same empty list.
      ProviderScope.containerOf(
        tester.element(find.byType(SearchScreen)),
      ).read(playlistKeyState.notifier).state = 'second';
      await tester.pumpAndSettle();

      expect(find.text('Matrix Resurrections'), findsOneWidget);
      expect(find.text('Matrix Reloaded'), findsNothing);
    });

    testWidgets('Live TV tab shows only channels', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'news');
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(DpadTabBar),
          matching: find.text('Live TV'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('BBC News'), findsOneWidget);
      expect(find.text('The Matrix'), findsNothing);
    });

    testWidgets('channel matches come from the catalog', (
      tester,
    ) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'news');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(DpadTabBar),
          matching: find.text('Live TV'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('BBC News'), findsOneWidget);
      expect(find.text('CNN International'), findsNothing);
    });

    testWidgets('Movies tab shows only VOD items', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'matrix');
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(DpadTabBar),
          matching: find.text('Movies'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The Matrix'), findsOneWidget);
      expect(find.text('Matrix Reloaded'), findsOneWidget);
      expect(find.text('BBC News'), findsNothing);
    });

    testWidgets('Series tab shows only series', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'bad');
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(DpadTabBar),
          matching: find.text('Series'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Breaking Bad'), findsOneWidget);
      expect(find.text('Bad Sisters'), findsOneWidget);
      expect(find.text('BBC News'), findsNothing);
    });

    testWidgets('search result images use resilient media widgets', (
      tester,
    ) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'matrix');
      await tester.pumpAndSettle();

      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.byType(ResilientMediaImage), findsWidgets);
    });

    testWidgets('result taps dispatch shared media selection handlers', (
      tester,
    ) async {
      Channel? selectedChannel;
      VodItem? selectedVod;
      Series? selectedSeries;

      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
          onChannelSelect: (channel) => selectedChannel = channel,
          onVodSelect: (item) => selectedVod = item,
          onSeriesSelect: (series) => selectedSeries = series,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'bbc');
      await tester.pumpAndSettle();
      await tester.tap(find.text('BBC News'));
      await tester.pumpAndSettle();

      // Replacing an existing query goes through the catalog-filter debounce.
      await tester.enterText(find.byType(TextField), 'matrix');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await tester.tap(find.text('The Matrix'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'bad');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Breaking Bad'));
      await tester.pumpAndSettle();

      expect(selectedChannel?.id, 1);
      expect(selectedVod?.id, 10);
      expect(selectedSeries?.id, 20);
    });

    testWidgets(
      'tapping a channel reports the current search results as context',
      (tester) async {
        List<Channel>? reportedContext;

        await tester.pumpWidget(
          _TestApp(
            catalogRepository: testRepo,
            onChannelContextChanged: (channels) => reportedContext = channels,
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'bbc');
        await tester.pumpAndSettle();
        await tester.tap(find.text('BBC News'));
        await tester.pumpAndSettle();

        expect(reportedContext, isNotNull);
        expect(reportedContext!.map((c) => c.id), [1]);
      },
    );

    testWidgets('shows empty state when no results match', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'xyznonexistent');
      await tester.pumpAndSettle();

      expect(find.text('No results found'), findsOneWidget);
    });

    testWidgets('shows not configured message when not connected', (
      tester,
    ) async {
      await tester.pumpWidget(
        _TestApp(
          catalogRepository: testRepo,
          isConfigured: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Please connect to your service in Settings'),
        findsOneWidget,
      );
    });

    // --- EPG show search wiring (#227) ---

    group('D-pad', () {
      Future<void> focusCard(WidgetTester tester, String title) async {
        final card = find
            .ancestor(
              of: find.text(title),
              matching: find.byType(DpadFocusable),
            )
            .first;
        tester
            .widget<Focus>(
              find.descendant(of: card, matching: find.byType(Focus)).first,
            )
            .focusNode!
            .requestFocus();
        await tester.pump();
      }

      String? focusedLabel() => FocusManager.instance.primaryFocus?.debugLabel;

      for (final (tabLabel, tabIndex, title) in [
        ('All', 0, 'The Matrix'),
        ('Movies', 2, 'The Matrix'),
      ]) {
        testWidgets('Up from the top row of $tabLabel reaches the tab bar', (
          tester,
        ) async {
          await tester.pumpWidget(
            _TestApp(catalogRepository: testRepo, dpad: true),
          );
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'matrix');
          await tester.pumpAndSettle();
          if (tabIndex != 0) {
            await tester.tap(
              find.descendant(
                of: find.byType(DpadTabBar),
                matching: find.text(tabLabel),
              ),
            );
            await tester.pumpAndSettle();
          }

          await focusCard(tester, title);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await tester.pumpAndSettle();

          expect(focusedLabel(), 'DpadTabBar tab $tabIndex');
        });
      }

      testWidgets('Down from the tab bar enters the All rows', (tester) async {
        await tester.pumpWidget(
          _TestApp(catalogRepository: testRepo, dpad: true),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'matrix');
        await tester.pumpAndSettle();

        tester.state<DpadTabBarState>(find.byType(DpadTabBar)).requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();

        expect(
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<MediaPreviewCard>(),
          isNotNull,
        );
      });

      testWidgets('results appearing leave focus in the search field', (
        tester,
      ) async {
        await tester.pumpWidget(
          _TestApp(catalogRepository: testRepo, dpad: true),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'm');
        await tester.pumpAndSettle();
        // Keep typing through the IME, without the refocus enterText does.
        tester.testTextInput.enterText('ma');
        await tester.pumpAndSettle();
        tester.testTextInput.enterText('matrix');
        await tester.pumpAndSettle();

        expect(find.text('Matrix Reloaded'), findsOneWidget);
        expect(
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<EditableText>(),
          isNotNull,
        );
      });

      testWidgets('Right at the end of a row does not page to the next tab', (
        tester,
      ) async {
        await tester.pumpWidget(
          _TestApp(catalogRepository: testRepo, dpad: true),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'matrix');
        await tester.pumpAndSettle();

        await focusCard(tester, 'Matrix Reloaded');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();

        // No swipeable page above the results for a focused card's reveal
        // to nudge toward the next tab.
        expect(
          find.ancestor(
            of: find.text('Matrix Reloaded'),
            matching: find.byType(PageView),
          ),
          findsNothing,
        );
        expect(find.text('Matrix Reloaded'), findsOneWidget);
      });
    });

    group('EPG show search', () {
      // Now/future-relative fixtures: `airingNow` must be within [start,
      // end]; `recentEpisodes` for the Upcoming row must be in the future.
      final now = DateTime.now();
      final pastStart = now.subtract(const Duration(minutes: 5));
      final pastEnd = now.add(const Duration(minutes: 30));
      final futureStart = now.add(const Duration(hours: 1));
      final futureEnd = futureStart.add(const Duration(minutes: 30));

      final onNowShow = EpgShow(
        normalizedTitle: 'nightly-report',
        displayTitle: 'Nightly Report',
        channelCount: 1,
        channels: const [],
        episodeCount: 1,
        recentEpisodes: const [],
        airingNow: [
          EpgShowEpisode(
            channelId: 1,
            channelName: 'BBC News',
            title: 'Nightly Report Episode',
            startTime: pastStart,
            endTime: pastEnd,
          ),
        ],
      );
      final upcomingShow = EpgShow(
        normalizedTitle: 'bear',
        displayTitle: 'Bear',
        channelCount: 1,
        channels: const [],
        episodeCount: 1,
        recentEpisodes: [
          EpgShowEpisode(
            channelId: 2,
            channelName: 'CNN International',
            title: 'Bear Episode',
            startTime: futureStart,
            endTime: futureEnd,
          ),
        ],
      );
      final showResults = [onNowShow, upcomingShow];

      Future<List<EpgShow>> Function(String) staticShows(
        List<EpgShow> results,
      ) {
        return (query) async => results;
      }

      testWidgets(
        'Live TV tab shows Live TV and Upcoming rows on a qualifying query',
        (tester) async {
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: staticShows(showResults),
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'be');
          // Cross the 350ms debounce + the future async resolution.
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(
              of: find.byType(DpadTabBar),
              matching: find.text('Live TV'),
            ),
          );
          await tester.pumpAndSettle();

          // Rows like the All tab's top ones, not a second set of tabs. "be"
          // matches no channel name; the Live TV row holds the channel
          // airing the matching show now.
          expect(find.byType(DpadTabBar), findsOneWidget);
          final sections = tester
              .widgetList<MediaPreviewSection>(find.byType(MediaPreviewSection))
              .map((section) => section.title);
          expect(sections, ['Live TV', 'Upcoming']);
          expect(find.text('On Now'), findsNothing);
          // Every card is a Live TV channel tile, and a full list: no View
          // All card leading off the tab.
          expect(find.byType(MediaPreviewCard), findsNothing);
          expect(find.text('Nightly Report'), findsOneWidget);
          expect(find.text('Bear'), findsOneWidget);
          expect(find.text('View All'), findsNothing);
        },
      );

      testWidgets(
        'Live TV tab renders show results even when no channel name matches '
        'the query (regression guard for channel-list-source bug)',
        (tester) async {
          // Query "bear" matches no channel name (BBC News, CNN), no VOD
          // (Matrix…), no series (Breaking Bad…). Only the EPG show
          // "Bear" matches. Without the full-channels lookup, this test
          // would silently render the empty-state.
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: (query) async {
                return query == 'bear' ? showResults : const [];
              },
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'bear');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(
              of: find.byType(DpadTabBar),
              matching: find.text('Live TV'),
            ),
          );
          await tester.pumpAndSettle();

          // The show results are there without any channel name matching:
          // the channel airing one now, and the upcoming one.
          expect(find.text('Nightly Report'), findsOneWidget);
          expect(find.text('Upcoming'), findsOneWidget);
          // The "Bear" show still appears in the upcoming results.
          expect(find.text('Bear'), findsOneWidget);
          // Empty-state must NOT be shown.
          expect(find.text('No results found'), findsNothing);
        },
      );

      testWidgets(
        'All tab leads with the Live TV and Upcoming rows, as the Live TV tab '
        'does',
        (tester) async {
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: staticShows(showResults),
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'be');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          // We're on All by default. A show airing now is on its channel's
          // tile in the Live TV row; there is no On Now row.
          final sections = tester
              .widgetList<MediaPreviewSection>(find.byType(MediaPreviewSection))
              .map((section) => section.title);
          expect(sections.take(2), ['Live TV', 'Upcoming']);
          expect(find.text('On Now'), findsNothing);
          expect(find.text('Nightly Report'), findsOneWidget);
          expect(find.text('Bear'), findsOneWidget);
          expect(find.text('BBC News'), findsOneWidget);
        },
      );

      testWidgets(
        'shows airing now and later use the Live TV tile with the matched '
        'airing',
        (tester) async {
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: staticShows(showResults),
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'be');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          ChannelGridTile tileFor(String show) => tester.widget(
            find.ancestor(
              of: find.text(show),
              matching: find.byType(ChannelGridTile),
            ),
          );
          final onNow = tileFor('Nightly Report');
          final upcoming = tileFor('Bear');

          // One airing now carries its progress, as Live TV's current
          // programme does; an upcoming one has none, and says when it airs.
          expect(onNow.channel.id, 1);
          // The upcoming show's channel is resolved from the catalog, logo
          // and all, not stood in for by its name.
          expect(upcoming.channel.id, 2);
          expect(upcoming.channel.streamUrl, isNotEmpty);
          expect(onNow.programme?.progress, isNotNull);
          expect(upcoming.programme?.progress, isNull);
          // An hour out can cross midnight, which adds a "Tomorrow" prefix.
          expect(
            upcoming.programme?.timeLabel,
            endsWith(DateFormat.jm('en').format(futureStart)),
          );
        },
      );

      testWidgets(
        'All tab renders EPG sections when query matches no '
        'channel/VOD/series name but matches a show (regression guard '
        'for empty-state-guard bug)',
        (tester) async {
          // Query "bear" matches only the EPG show "Bear"; no channel
          // name, VOD name, or series name contains "bear". Without the
          // empty-state-guard fix, the EPG sections would be hidden by
          // the "all empty -> show empty state" early-return.
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: (query) async {
                return query == 'bear' ? showResults : const [];
              },
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'bear');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          expect(find.text('Bear'), findsOneWidget);
          // Empty-state must NOT be shown.
          expect(find.text('No results found'), findsNothing);
        },
      );

      testWidgets(
        'tapping a channel airing a matching show calls '
        'onChannelContextChanged then onChannelSelect with the right channel',
        (tester) async {
          List<Channel>? reportedContext;
          Channel? selectedChannel;

          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: staticShows(showResults),
              onChannelSelect: (channel) => selectedChannel = channel,
              onChannelContextChanged: (channels) => reportedContext = channels,
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'be');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          await tester.tap(find.text('Nightly Report'));
          await tester.pumpAndSettle();

          expect(reportedContext, isNotNull);
          expect(reportedContext!.map((c) => c.id), [1]);
          expect(selectedChannel?.id, 1);
        },
      );

      testWidgets(
        'tapping an Upcoming row calls onShowSelect with the parent show',
        (tester) async {
          EpgShow? selectedShow;

          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: staticShows(showResults),
              onShowSelect: (show) => selectedShow = show,
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'be');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          await tester.tap(find.text('Bear'));
          await tester.pumpAndSettle();

          expect(selectedShow, isNotNull);
          expect(selectedShow!.normalizedTitle, 'bear');
        },
      );

      testWidgets(
        'null onSearchShows keeps the channel-name results; no EPG '
        'sections/sub-tabs anywhere',
        (tester) async {
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              // No onSearchShows callback - the screen should behave
              // exactly like pre-#227.
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'bbc');
          await tester.pumpAndSettle();

          // Only one DpadTabBar (the screen's outer one) - no nested
          // sub-tabs from ShowSearchResultsView.
          expect(find.byType(DpadTabBar), findsOneWidget);
          // No EPG section headers rendered.
          expect(find.text('On Now'), findsNothing);
          expect(find.text('Upcoming'), findsNothing);
          // Channel-name filter still works.
          expect(find.text('BBC News'), findsOneWidget);
        },
      );

      testWidgets(
        'Movies and Series tabs are unaffected by EPG show search wiring',
        (tester) async {
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              onSearchShows: staticShows(showResults),
            ),
          );
          await tester.pumpAndSettle();

          // Movies tab: a query matching VOD items only.
          await tester.enterText(find.byType(TextField), 'matrix');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(
              of: find.byType(DpadTabBar),
              matching: find.text('Movies'),
            ),
          );
          await tester.pumpAndSettle();
          // The Movies tab still shows the VOD matches; the EPG show
          // search results are scoped to All/Live TV only.
          expect(find.text('The Matrix'), findsOneWidget);
          expect(find.text('Nightly Report'), findsNothing);
          expect(find.text('Bear'), findsNothing);

          // Series tab: a different query matching series.
          await tester.enterText(find.byType(TextField), 'bad');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(
              of: find.byType(DpadTabBar),
              matching: find.text('Series'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Breaking Bad'), findsOneWidget);
          expect(find.text('Nightly Report'), findsNothing);
          expect(find.text('Bear'), findsNothing);
        },
      );
    });

    group('DVR recordings', () {
      final recordings = [
        const DvrRecording(
          uuid: 'done-1',
          title: 'Catfish: The TV Show',
          subtitle: 'Kyle & Karisma',
          status: DvrRecordingStatus.completed,
          channelName: 'MTV',
          channelIconUrl: 'http://example.com/mtv.png',
          posterUrl: 'http://example.com/catfish-poster.jpg',
          seasonNumber: 6,
          episodeNumber: 7,
          streamUrl: 'http://example.com/dvr/done-1.ts',
          edlUrl: 'http://example.com/dvr/done-1/edl',
        ),
        const DvrRecording(
          uuid: 'scheduled-1',
          title: 'Catfish: Unplayable',
          status: DvrRecordingStatus.scheduled,
        ),
        const DvrRecording(
          uuid: 'done-2',
          title: 'Evening Report',
          status: DvrRecordingStatus.completed,
          channelName: 'Catfish Network',
          channelIconUrl: 'http://example.com/catfish-network.png',
          streamUrl: 'http://example.com/dvr/done-2.ts',
        ),
      ];

      Finder tab(String label) => find.descendant(
        of: find.byType(DpadTabBar),
        matching: find.text(label),
      );

      testWidgets('hidden when the DVR feature is off', (tester) async {
        await tester.pumpWidget(
          _TestApp(
            catalogRepository: testRepo,
            dvrRecordings: recordings,
            onRecordingPlay: (_) {},
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'catfish');
        await tester.pumpAndSettle();

        expect(tab('Recordings'), findsNothing);
        expect(find.text('Catfish: The TV Show'), findsNothing);
      });

      testWidgets(
        'All tab lists playable matches by title, episode or channel',
        (tester) async {
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              hasDvrFeature: true,
              dvrRecordings: recordings,
              onRecordingPlay: (_) {},
            ),
          );
          await tester.pumpAndSettle();
          expect(tab('Recordings'), findsOneWidget);

          await tester.enterText(find.byType(TextField), 'catfish');
          await tester.pumpAndSettle();

          expect(find.text('Catfish: The TV Show'), findsOneWidget);
          expect(find.text('S06E07 · Kyle & Karisma · MTV'), findsOneWidget);
          // Matched on its channel name.
          expect(find.text('Evening Report'), findsOneWidget);
          // Scheduled: nothing to play yet.
          expect(find.text('Catfish: Unplayable'), findsNothing);

          await tester.enterText(find.byType(TextField), 'karisma');
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
          expect(find.text('Catfish: The TV Show'), findsOneWidget);
          expect(find.text('Evening Report'), findsNothing);
        },
      );

      testWidgets(
        'recordings show their library poster, or the channel logo before one exists',
        (tester) async {
          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              hasDvrFeature: true,
              dvrRecordings: recordings,
              onRecordingPlay: (_) {},
            ),
          );
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'catfish');
          await tester.pumpAndSettle();

          MediaPreviewItem itemFor(String title) => tester
              .widget<MediaPreviewCard>(
                find.ancestor(
                  of: find.text(title),
                  matching: find.byType(MediaPreviewCard),
                ),
              )
              .item;

          final poster = itemFor('Catfish: The TV Show');
          expect(poster.imageUrl, 'http://example.com/catfish-poster.jpg');
          expect(poster.imageFit, BoxFit.cover);
          final logo = itemFor('Evening Report');
          expect(logo.imageUrl, 'http://example.com/catfish-network.png');
          expect(logo.imageFit, BoxFit.contain);
        },
      );

      testWidgets(
        'Up climbs back through All rows scrolled out of view, then to the tabs',
        (tester) async {
          // Short enough that the top rows leave the list's cache on the way
          // down, so Up has to scroll them back in.
          tester.view.physicalSize = const Size(1280, 520);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _TestApp(
              catalogRepository: testRepo,
              hasDvrFeature: true,
              dvrRecordings: recordings,
              onRecordingPlay: (_) {},
              dpad: true,
            ),
          );
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'a');
          await tester.pumpAndSettle();

          final firstCard = find
              .ancestor(
                of: find.text('Catfish: The TV Show'),
                matching: find.byType(DpadFocusable),
              )
              .first;
          tester
              .widget<Focus>(
                find
                    .descendant(of: firstCard, matching: find.byType(Focus))
                    .first,
              )
              .focusNode!
              .requestFocus();
          await tester.pumpAndSettle();

          // Recordings -> Movies -> Series.
          for (var i = 0; i < 2; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pumpAndSettle();
          }
          expect(find.text('Catfish: The TV Show'), findsNothing);

          for (var i = 0; i < 2; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
            await tester.pumpAndSettle();
          }
          final focused = FocusManager.instance.primaryFocus!.context!;
          expect(
            find.descendant(
              of: find.byWidget(
                focused.findAncestorWidgetOfExactType<MediaPreviewCard>()!,
              ),
              matching: find.text('Catfish: The TV Show'),
            ),
            findsOneWidget,
          );

          // Up to the Live TV row at the top, then to the tabs.
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await tester.pumpAndSettle();
          expect(
            FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<ChannelGridTile>(),
            isNotNull,
          );

          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await tester.pumpAndSettle();
          expect(
            FocusManager.instance.primaryFocus?.debugLabel,
            'DpadTabBar tab 0',
          );
        },
      );

      testWidgets('Recordings tab plays the selected recording', (
        tester,
      ) async {
        PlayerArgs? played;
        await tester.pumpWidget(
          _TestApp(
            catalogRepository: testRepo,
            hasDvrFeature: true,
            dvrRecordings: recordings,
            onRecordingPlay: (args) => played = args,
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'catfish');
        await tester.pumpAndSettle();

        await tester.tap(tab('Recordings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Catfish: The TV Show'));
        await tester.pumpAndSettle();

        expect(played?.streamUrl, 'http://example.com/dvr/done-1.ts');
        expect(played?.type, 'vod');
        expect(played?.metadata['dvr_uuid'], 'done-1');
        expect(
          played?.metadata['edl_url'],
          'http://example.com/dvr/done-1/edl',
        );
      });
    });
  });
}

class _TestApp extends StatelessWidget {
  const _TestApp({
    required this.catalogRepository,
    this.isConfigured = true,
    this.onChannelSelect,
    this.onChannelContextChanged,
    this.onVodSelect,
    this.onSeriesSelect,
    this.onSearchShows,
    this.onShowSelect,
    this.categoriesState,
    this.playlistKeyState,
    this.hasDvrFeature = false,
    this.dvrRecordings = const <DvrRecording>[],
    this.onRecordingPlay,
    this.dpad = false,
    this.liveFavoritesService,
    this.vodFavoritesService,
    this.seriesFavoritesService,
  });

  final FavoritesService? liveFavoritesService;
  final FavoritesService? vodFavoritesService;
  final FavoritesService? seriesFavoritesService;

  final CatalogRepository catalogRepository;
  final bool isConfigured;
  final void Function(Channel)? onChannelSelect;
  final void Function(List<Channel>)? onChannelContextChanged;
  final void Function(VodItem)? onVodSelect;
  final void Function(Series)? onSeriesSelect;
  final Future<List<EpgShow>> Function(String)? onSearchShows;
  final void Function(EpgShow)? onShowSelect;

  /// When set, a test can replace the live categories while the screen stays
  /// mounted, the way every catalog load does.
  final StateProvider<List<Category>>? categoriesState;

  /// When set, a test can switch the shown playlist.
  final StateProvider<String?>? playlistKeyState;

  final bool hasDvrFeature;
  final List<DvrRecording> dvrRecordings;
  final void Function(PlayerArgs)? onRecordingPlay;

  /// Wraps the app in [Dpad] so arrow keys use its directional traversal.
  final bool dpad;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        isBootstrappingProvider.overrideWith((_) => false),
        isConfiguredProvider.overrideWith((_) => isConfigured),
        catalogRepositoryProvider.overrideWith((_) => catalogRepository),
        liveCategoriesProvider.overrideWith(
          (ref) => categoriesState == null
              ? const <Category>[]
              : ref.watch(categoriesState!),
        ),
        shownPlaylistKeyProvider.overrideWith(
          (ref) => playlistKeyState == null
              ? 'playlist'
              : ref.watch(playlistKeyState!),
        ),
        hasDvrFeatureProvider.overrideWith((_) => hasDvrFeature),
        dvrRecordingsProvider.overrideWith((_) => dvrRecordings),
        epgServiceProvider.overrideWith((_) => EpgService()),
        recordingChannelIdsProvider.overrideWith((_) => const <int>{}),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: ThemeData.dark(useMaterial3: true),
        builder: dpad ? (context, child) => Dpad(child: child!) : null,
        home: SearchScreen(
          onChannelSelect: onChannelSelect ?? (_) {},
          onChannelContextChanged: onChannelContextChanged == null
              ? null
              : (context) => onChannelContextChanged!(
                  (context as ListChannelContext).channels,
                ),
          onVodSelect: onVodSelect ?? (_) {},
          onSeriesSelect: onSeriesSelect ?? (_) {},
          onSearchShows: onSearchShows,
          onShowSelect: onShowSelect,
          onRecordingPlay: onRecordingPlay,
          liveFavoritesService: liveFavoritesService,
          vodFavoritesService: vodFavoritesService,
          seriesFavoritesService: seriesFavoritesService,
        ),
      ),
    );
  }
}
