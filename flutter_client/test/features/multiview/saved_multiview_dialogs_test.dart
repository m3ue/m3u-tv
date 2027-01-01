import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/multiview/saved_multiview_dialogs.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/saved_multiviews_service.dart';
import 'package:material_ui/material_ui.dart';

Channel _channel(int id) => Channel(
  id: id,
  name: 'Channel $id',
  streamUrl: 'http://example.com/$id.m3u8',
);

void main() {
  late SavedMultiviewsService service;
  late CatalogRepository repo;
  late ProviderContainer container;
  MultiviewChoice? choice;

  // Built in the test body: a future made outside its fakeAsync zone never
  // completes in it.
  void start() {
    service = SavedMultiviewsService();
    choice = null;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester) async {
    await tester.runAsync(() async {
      final db = CatalogDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      repo = CatalogRepository(db);
      await repo.replaceItems(
        sourceKey: CatalogRepository.defaultSource,
        kind: kCatalogKindLive,
        items: [_channel(1), _channel(2), _channel(3)],
      );
    });
    container = ProviderContainer(
      overrides: [
        shownPlaylistKeyProvider.overrideWith((_) => 'playlist'),
        savedMultiviewsServiceProvider.overrideWith((_) => service),
        catalogRepositoryProvider.overrideWith((_) => repo),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                ref.watch(savedMultiviewsProvider);
                return Column(
                  children: [
                    TextButton(
                      onPressed: () async =>
                          choice = await chooseMultiview(context, ref),
                      child: const Text('open'),
                    ),
                    TextButton(
                      onPressed: () =>
                          showSaveToMultiviewDialog(context, _channel(3)),
                      child: const Text('save to'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('opens a saved multiview in its own order', (tester) async {
    start();
    await service.create('Games', [3, 1, 99]);
    await pump(tester);

    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('3 channels'), findsOneWidget);
    await tester.tap(find.text('Games'));
    await settle(tester);

    expect(choice?.title, 'Games');
    expect(choice?.channels?.map((channel) => channel.id), [3, 1]);
  });

  testWidgets('with nothing saved, opens the current selection', (
    tester,
  ) async {
    start();
    await pump(tester);

    await tester.tap(find.text('open'));
    await settle(tester);

    expect(choice, (title: null, channels: null));
  });

  testWidgets('says so when none of its channels are available', (
    tester,
  ) async {
    start();
    await service.create('Old', [98, 99]);
    await pump(tester);

    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.text('Old'));
    await settle(tester);

    expect(choice, isNull);
    expect(
      find.text("None of this multiview's channels are available"),
      findsOneWidget,
    );
  });

  testWidgets('creates one from the current selection', (tester) async {
    start();
    await service.create('Other', [1]);
    await pump(tester);
    container.read(multiviewControllerProvider)
      ..toggle(_channel(2))
      ..toggle(_channel(1));

    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.text('Save current selection…'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'other');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(
      find.text('You already have a multiview with this name'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'Mine');
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect((await service.findByName('Mine'))?.channelIds, [2, 1]);
    expect(find.text('Mine'), findsOneWidget);
  });

  testWidgets('adds a channel to a saved multiview and takes it out', (
    tester,
  ) async {
    start();
    await service.create('Games', [1]);
    await pump(tester);

    await tester.tap(find.text('save to'));
    await settle(tester);
    await tester.tap(find.text('Games'));
    await settle(tester);
    expect((await service.all()).single.channelIds, [1, 3]);

    await tester.tap(find.text('Games'));
    await settle(tester);
    expect((await service.all()).single.channelIds, [1]);
  });

  testWidgets('a full multiview takes no tenth channel', (tester) async {
    start();
    await service.create('Full', [for (var id = 11; id < 20; id++) id]);
    await pump(tester);

    await tester.tap(find.text('save to'));
    await settle(tester);
    await tester.tap(find.text('Full'));
    await settle(tester);

    expect((await service.all()).single.channelIds, hasLength(9));
  });

  testWidgets('edits order and channels, renames and deletes', (tester) async {
    start();
    await service.create('Games', [1, 2, 99]);
    await pump(tester);

    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.byTooltip('Edit Games'));
    await settle(tester);
    expect(find.text('Unavailable channel'), findsOneWidget);

    await tester.tap(find.byTooltip('Move Channel 2 up'));
    await settle(tester);
    expect((await service.all()).single.channelIds, [2, 1, 99]);

    await tester.tap(find.byTooltip('Remove Channel 1'));
    await settle(tester);
    expect((await service.all()).single.channelIds, [2, 99]);

    await tester.tap(find.text('Rename'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Matches');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect((await service.all()).single.name, 'Matches');

    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('Delete Matches?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await settle(tester);
    expect(await service.all(), isEmpty);
  });

  testWidgets('quick edits all count', (tester) async {
    start();
    await service.create('Games', [1, 2, 3, 99]);
    await pump(tester);
    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.byTooltip('Edit Games'));
    await settle(tester);

    // Before the first one is saved and shown.
    await tester.tap(find.byTooltip('Remove Channel 1'));
    await tester.tap(find.byTooltip('Remove Channel 2'));
    await settle(tester);

    expect((await service.all()).single.channelIds, [3, 99]);
  });

  testWidgets('editing keeps the focus on the channels', (tester) async {
    start();
    await service.create('Games', [1, 2, 3]);
    await pump(tester);
    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.byTooltip('Edit Games'));
    await settle(tester);

    void expectFocusOn(String tooltip) {
      final focus = FocusManager.instance.primaryFocus!;
      expect(focus, isNot(isA<FocusScopeNode>()));
      expect(
        focus.rect.contains(tester.getCenter(find.byTooltip(tooltip))),
        isTrue,
      );
    }

    // At the top it has no up button left to hold the focus.
    await tester.tap(find.byTooltip('Move Channel 2 up'));
    await settle(tester);
    expect((await service.all()).single.channelIds, [2, 1, 3]);
    expectFocusOn('Remove Channel 2');

    await tester.tap(find.byTooltip('Remove Channel 2'));
    await settle(tester);
    expect((await service.all()).single.channelIds, [1, 3]);
    expectFocusOn('Remove Channel 1');
  });

  testWidgets('nine channels fit a short screen', (tester) async {
    tester.view
      ..physicalSize = const Size(844, 390)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    start();
    await service.create('Full', [for (var id = 11; id < 20; id++) id]);
    await pump(tester);
    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.byTooltip('Edit Full'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Unavailable channel'), findsNWidgets(9));
  });
}
