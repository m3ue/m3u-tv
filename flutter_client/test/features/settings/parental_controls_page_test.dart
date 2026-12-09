import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/settings/sections/parental_controls_page.dart';
import 'package:m3u_tv/features/settings/settings_ui.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/parental_controls.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ParentalControls controls;
  late ParentalControlsManagement management;

  setUp(() {
    controls = ParentalControls();
    management = ParentalControlsManagement(
      controls: controls,
      source: () => 'playlist-a',
      categoriesOf: (kind) => kind == kCatalogKindLive
          ? const [
              Category(id: '1', name: 'News'),
              Category(id: '2', name: 'FOR ADULTS (18+)'),
            ]
          : const [],
    );
  });

  Future<AppLocalizations> pump(
    WidgetTester tester,
    Widget body, {
    bool scrolls = true,
  }) async {
    await tester.pumpWidget(
      Dpad(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: scrolls ? SingleChildScrollView(child: body) : body,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.delegate.load(const Locale('en'));
  }

  Future<void> enterPin(
    WidgetTester tester,
    AppLocalizations l,
    String pin,
  ) async {
    await tester.enterText(find.byType(TextField), pin);
    await tester.tap(find.text(l.settingsParentalPinSubmit));
    await tester.pumpAndSettle();
  }

  testWidgets('turning them on asks for a new PIN twice', (tester) async {
    final l = await pump(tester, ParentalControlsPage(management: management));

    await tester.tap(find.text(l.settingsParentalControlsEnabled));
    await tester.pumpAndSettle();
    expect(find.text(l.settingsParentalPinChoose), findsOneWidget);
    await enterPin(tester, l, '1234');

    expect(find.text(l.settingsParentalPinRepeat), findsOneWidget);
    await enterPin(tester, l, '9999');
    expect(find.text(l.settingsParentalPinMismatch), findsOneWidget);
    await enterPin(tester, l, '1234');

    expect(controls.enabled, isTrue);
    expect(controls.isLocked, isTrue);
    expect(controls.verifyPin('1234'), isTrue);
    expect(find.text(l.settingsParentalControlsShowLocked), findsOneWidget);
  });

  testWidgets('locks a picked category; adult ones are locked already', (
    tester,
  ) async {
    final l = await pump(
      tester,
      ParentalCategoriesPage(management: management, kind: kCatalogKindLive),
      scrolls: false,
    );
    expect(find.text(l.settingsParentalControlsAutoLocked), findsOneWidget);

    await tester.tap(find.text('News'));
    await tester.pumpAndSettle();

    expect(
      controls.isManuallyLocked(
        source: 'playlist-a',
        kind: kCatalogKindLive,
        categoryId: '1',
      ),
      isTrue,
    );
  });

  testWidgets('opening them while on asks for the PIN first', (tester) async {
    await controls.setPin('2468');
    await controls.setEnabled(enabled: true);
    final l = await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              openParentalControlsPage(context, management: management),
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await enterPin(tester, l, '0000');
    expect(find.text(l.settingsParentalPinWrong), findsOneWidget);
    expect(find.text(l.settingsParentalControlsEnabled), findsNothing);

    await enterPin(tester, l, '2468');
    expect(find.text(l.settingsParentalControlsEnabled), findsOneWidget);
    expect(
      controls.isLocked,
      isTrue,
      reason: 'opening settings does not show locked content',
    );

    await tester.tap(find.text(l.settingsParentalControlsShowLocked));
    await tester.pumpAndSettle();
    expect(controls.isLocked, isFalse);
    // Stops the idle re-lock timer the unlock started.
    controls.lock();
  });

  testWidgets('builds only the category rows on screen', (tester) async {
    final many = ParentalControlsManagement(
      controls: controls,
      source: () => 'playlist-a',
      categoriesOf: (_) => [
        for (var i = 0; i < 500; i++) Category(id: '$i', name: 'Category $i'),
      ],
    );
    await pump(
      tester,
      ParentalCategoriesPage(management: many, kind: kCatalogKindVod),
      scrolls: false,
    );

    expect(find.text('Category 0'), findsOneWidget);
    expect(find.text('Category 499'), findsNothing);
    expect(
      find.byType(SettingsSwitchRow).evaluate().length,
      lessThan(100),
    );
  });

  testWidgets('too many wrong PINs lock entry out', (tester) async {
    await controls.setPin('2468');
    await controls.setEnabled(enabled: true);
    final l = await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              openParentalControlsPage(context, management: management),
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (var i = 0; i < ParentalControls.freeAttempts; i++) {
      await enterPin(tester, l, '0000');
    }
    expect(find.text(l.settingsParentalPinLockedOut(1)), findsOneWidget);

    await enterPin(tester, l, '2468');
    expect(
      find.text(l.settingsParentalControlsEnabled),
      findsNothing,
      reason: 'the right PIN waits out the lockout too',
    );
  });

  testWidgets('Down on the remote moves from the PIN field to Submit', (
    tester,
  ) async {
    final l = await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showParentalPinDialog(context, title: 'PIN'),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.focusNode.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();

    expect(field.focusNode.hasFocus, isFalse);
    final submit = find.ancestor(
      of: find.text(l.settingsParentalPinSubmit),
      matching: find.byType(Focus),
    );
    expect(
      submit.evaluate().any(
        (e) => (e.widget as Focus).focusNode?.hasPrimaryFocus ?? false,
      ),
      isTrue,
    );
  });
}
