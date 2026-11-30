import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/settings/sections/color_theme_page.dart';
import 'package:m3u_tv/features/settings/sections/theme_preview_scene.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_logo.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:m3u_tv/shared/app_palette_background.dart';
import 'package:material_ui/material_ui.dart';

/// Check marks by the icon asked for, whatever style draws them.
final Finder _checkMarks = find.byWidgetPredicate(
  (widget) => widget is AppIcon && widget.icon == Icons.check,
);

void main() {
  test('defaults to the original M3U TV palette', () {
    expect(AppPalette.fromValue(null), AppPalette.tv);
    expect(AppPalette.fromValue('unknown'), AppPalette.tv);
    expect(ViewSettingsService().colorPaletteSync, AppPalette.tv);
    expect(AppPalette.tv.focusGradient, [
      const Color(0xFF4f39f6),
      const Color(0xFFec003f),
    ]);
  });

  test('lays presets out six, three or two per row', () {
    expect(AppPalette.values, hasLength(6));
    int columns(double width) =>
        presetColumns(width, minTileWidth: 135, gap: 12);
    expect(columns(1200), 6);
    expect(columns(870), 6);
    expect(columns(869), 3);
    expect(columns(429), 3);
    expect(columns(428), 2);
    expect(columns(200), 2);
  });

  test('persists the chosen palette', () async {
    final memory = <String, Object?>{};
    await ViewSettingsService(memory: memory).setColorPalette(AppPalette.proxy);
    final reloaded = ViewSettingsService(memory: memory);
    expect(await reloaded.colorPalette(), AppPalette.proxy);
    expect(reloaded.colorPaletteSync, AppPalette.proxy);
  });

  testWidgets('selecting a swatch re-themes the app in place', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = ViewSettingsService();
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: service,
        builder: (context, _) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData(
            extensions: [AppPaletteTheme(service.colorPaletteSync)],
          ),
          home: Scaffold(body: ColorThemePage(service: service)),
        ),
      ),
    );

    final context = tester.element(find.byType(ColorThemePage));
    expect(AppPaletteTheme.of(context), AppPalette.tv);
    // The preview's Selected chip plus the selected swatch's mark.
    expect(_checkMarks, findsNWidgets(2));

    await tester.tap(find.text('M3U Editor'));
    await tester.pumpAndSettle();

    expect(service.colorPaletteSync, AppPalette.editor);
    expect(
      AppPaletteTheme.of(tester.element(find.byType(ColorThemePage))),
      AppPalette.editor,
    );
    expect(focusGradientColors(context), AppPalette.editor.focusGradient);
    // The preview's Selected chip plus the selected swatch's mark.
    expect(_checkMarks, findsNWidgets(2));
    // Still on the page, so presets can be compared.
    expect(find.byType(ColorThemePage), findsOneWidget);
  });

  testWidgets('the logo keeps its colors on M3U TV and tints elsewhere', (
    tester,
  ) async {
    Future<void> pumpLogo(AppPalette palette) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [AppPaletteTheme(palette)]),
          home: const AppLogo(size: 36),
        ),
      );
      // MaterialApp animates theme changes; let it land on the new palette.
      await tester.pumpAndSettle();
    }

    await pumpLogo(AppPalette.tv);
    expect(find.byType(ShaderMask), findsNothing);
    await pumpLogo(AppPalette.oled);
    expect(find.byType(ShaderMask), findsNothing);
    await pumpLogo(AppPalette.dracula);
    expect(find.byType(ShaderMask), findsOneWidget);
  });

  testWidgets('only Cyberpunk paints the neon scene', (tester) async {
    for (final palette in AppPalette.values) {
      await tester.pumpWidget(AppPaletteBackground(palette: palette));
      final painters = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter);
      expect(
        painters.whereType<NeonHazePainter>(),
        palette == AppPalette.cyberpunk ? hasLength(1) : isEmpty,
        reason: palette.value,
      );
    }
  });

  testWidgets('pages inside the shell scope leave the background to it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const [AppPaletteTheme(AppPalette.cyberpunk)],
        ),
        home: const AppPaletteBackgroundScope(
          child: Column(
            children: [
              Expanded(child: AppPaletteBackground(child: Text('page'))),
              Expanded(
                child: AppPaletteBackground(palette: AppPalette.cyberpunk),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('page'), findsOneWidget);
    // Only the explicit (swatch-style) one paints.
    expect(
      tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .where((paint) => paint.painter is NeonHazePainter),
      hasLength(1),
    );
  });

  test('every palette selects in a solid color', () {
    // M3U TV selects in its rose secondary, not the washed out container
    // Material derives from its primary.
    expect(AppPalette.tv.primaryContainer, AppPalette.tv.secondary);
    expect(AppPalette.cyberpunk.primaryContainer, const Color(0xFFfcee0a));
    for (final palette in AppPalette.values) {
      expect(
        palette.primaryContainer.a,
        1,
        reason: '${palette.value} selected color should be opaque',
      );
    }
  });

  test('theme washes use the primary except where it turns olive', () {
    for (final palette in AppPalette.values) {
      expect(
        palette.wash,
        palette == AppPalette.cyberpunk
            ? const Color(0xFFff2a6d)
            : palette.primary,
        reason: palette.value,
      );
    }
  });

  testWidgets('the angled preview lays out for every palette and width', (
    tester,
  ) async {
    for (final width in const [360.0, 1280.0]) {
      await tester.binding.setSurfaceSize(Size(width, 900));
      for (final palette in AppPalette.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(extensions: [AppPaletteTheme(palette)]),
            home: Scaffold(
              body: SingleChildScrollView(
                child: TiltedThemePreview(palette: palette),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: palette.value);
        final size = tester.getSize(find.byType(TiltedThemePreview));
        expect(size.width, width, reason: palette.value);
        expect(
          size.height,
          lessThan(TiltedThemePreview.maxWidth),
          reason: palette.value,
        );
      }
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('the preview stays in view while the presets scroll', (
    tester,
  ) async {
    // A TV (landscape: side by side) and a phone (portrait: pinned on top).
    for (final size in const [Size(960, 540), Size(390, 760)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ColorThemePage(service: ViewSettingsService())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size');
      expect(
        find.ancestor(
          of: find.byType(TiltedThemePreview),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
        reason: '$size',
      );
      expect(find.byType(Scrollable), findsOneWidget, reason: '$size');
    }
    await tester.binding.setSurfaceSize(null);
  });
}
