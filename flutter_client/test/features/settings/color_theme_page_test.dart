import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/settings/sections/color_theme_page.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/app_logo.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:material_ui/material_ui.dart';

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
          home: Scaffold(
            body: SingleChildScrollView(
              child: ColorThemePage(service: service),
            ),
          ),
        ),
      ),
    );

    final context = tester.element(find.byType(ColorThemePage));
    expect(AppPaletteTheme.of(context), AppPalette.tv);
    expect(find.byIcon(Icons.check), findsOneWidget);

    await tester.tap(find.text('M3U Editor'));
    await tester.pumpAndSettle();

    expect(service.colorPaletteSync, AppPalette.editor);
    expect(
      AppPaletteTheme.of(tester.element(find.byType(ColorThemePage))),
      AppPalette.editor,
    );
    expect(focusGradientColors(context), AppPalette.editor.focusGradient);
    expect(find.byIcon(Icons.check), findsOneWidget);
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
}
