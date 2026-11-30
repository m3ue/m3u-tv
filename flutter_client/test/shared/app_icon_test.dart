import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

Future<Icon> _pumpIcon(
  WidgetTester tester,
  IconData icon,
  AppPalette palette, {
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: [AppPaletteTheme(palette)]),
      home: Directionality(
        textDirection: direction,
        child: AppIcon(icon, size: 24),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.widget<Icon>(find.byType(Icon));
}

void main() {
  testWidgets('M3U TV and OLED keep the Material icons as written', (
    tester,
  ) async {
    for (final palette in [AppPalette.tv, AppPalette.oled]) {
      final icon = await _pumpIcon(tester, Icons.home, palette);
      expect(icon.icon, Icons.home, reason: palette.value);
    }
  });

  testWidgets('other palettes draw Material Symbols in their style', (
    tester,
  ) async {
    var icon = await _pumpIcon(tester, Icons.home, AppPalette.cyberpunk);
    expect(icon.icon, Symbols.home_sharp);
    expect(icon.fill, 1);
    expect(icon.weight, AppIconStyle.sharp.weight);

    icon = await _pumpIcon(tester, Icons.home, AppPalette.dracula);
    expect(icon.icon, Symbols.home_rounded);

    icon = await _pumpIcon(tester, Icons.home, AppPalette.editor);
    expect(icon.icon, Symbols.home);
  });

  testWidgets('outlined Material icons stay unfilled', (tester) async {
    final icon = await _pumpIcon(
      tester,
      Icons.palette_outlined,
      AppPalette.dracula,
    );
    expect(icon.icon, Symbols.palette_rounded);
    expect(icon.fill, 0);
  });

  testWidgets('mirrored icons still flip in right-to-left layouts', (
    tester,
  ) async {
    await _pumpIcon(
      tester,
      Icons.arrow_back,
      AppPalette.cyberpunk,
      direction: TextDirection.rtl,
    );
    final flips = tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byType(AppIcon),
            matching: find.byType(Transform),
          ),
        )
        .where((transform) => transform.transform.storage[0] < 0);
    // Mirrored exactly once (the Symbols glyph carries the flag, so Icon
    // does it), not twice back to pointing the wrong way.
    expect(flips, hasLength(1));
  });

  test('the symbol table covers every icon the app uses', () {
    // Fails when an icon was added without rerunning the generator.
    final result = Process.runSync('dart', [
      'run',
      'scripts/generate_app_icon_symbols.dart',
      '--check',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
  });
}
