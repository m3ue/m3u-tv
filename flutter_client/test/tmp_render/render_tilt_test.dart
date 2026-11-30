import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/settings/sections/color_theme_page.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, size, fontSize) in [
    ('page_tv', const Size(960, 540), AppFontSize.veryLarge),
    ('page_desktop', const Size(1280, 760), AppFontSize.normal),
    ('page_phone', const Size(390, 760), AppFontSize.normal),
  ]) {
    testWidgets(name, (tester) async {
      await tester.binding.setSurfaceSize(size);
      tester.view.devicePixelRatio = 1;
      final key = GlobalKey();
      final service = ViewSettingsService();
      await service.setColorPalette(AppPalette.cyberpunk);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData.dark().copyWith(
            extensions: const [AppPaletteTheme(AppPalette.cyberpunk)],
          ),
          home: FontSizeScope(
            fontSize: fontSize,
            child: RepaintBoundary(
              key: key,
              child: Scaffold(
                backgroundColor: const Color(0xFF08070d),
                // Stands in for the settings top bar.
                body: Padding(
                  padding: const EdgeInsets.only(top: 56),
                  child: ColorThemePage(service: service),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final error = tester.takeException();
      if (error != null) stderr.writeln('$name: $error');
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${Platform.environment['OUT']}/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
