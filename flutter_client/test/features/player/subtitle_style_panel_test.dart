import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/player/subtitle_style_panel.dart';
import 'package:m3u_tv/features/player/track_selector.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';
import 'package:m3u_tv/shared/selectable_swatch.dart';
import 'package:material_ui/material_ui.dart';

final AppLocalizations _l = lookupAppLocalizations(const Locale('en'));

Widget _host(Widget child) => Dpad(
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ),
);

void main() {
  group('SubtitleStylePanel', () {
    Future<List<SubtitleStyle?>> pumpPanel(
      WidgetTester tester, {
      SubtitleStyle? initial,
      bool showPreview = false,
    }) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final changes = <SubtitleStyle?>[];
      await tester.pumpWidget(
        _host(
          SubtitleStylePanel(
            initial: initial,
            onChanged: changes.add,
            showPreview: showPreview,
          ),
        ),
      );
      return changes;
    }

    /// The slider in the row titled [title].
    Finder sliderFor(String title) => find.descendant(
      of: find
          .ancestor(of: find.text(title), matching: find.byType(Column))
          .first,
      matching: find.byType(Slider),
    );

    bool rowFocused(WidgetTester tester, String title) {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null) return false;
      final slider = tester.widget<Slider>(sliderFor(title));
      return find
          .descendant(
            of: find.byElementPredicate((element) => element == focused),
            matching: find.byWidget(slider),
          )
          .evaluate()
          .isNotEmpty;
    }

    /// Down from the first row, the way a remote gets there.
    Future<void> focusRow(WidgetTester tester, String title) async {
      for (var i = 0; i < 12 && !rowFocused(tester, title); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
      }
      expect(rowFocused(tester, title), isTrue);
    }

    Finder swatch(String name) => find.byWidgetPredicate(
      (widget) => widget is SelectableSwatch && widget.label == name,
    );

    testWidgets('each pick reports the whole style', (tester) async {
      final changes = await pumpPanel(tester);

      await tester.tap(find.text('150%'));
      await tester.pump();
      await tester.tap(swatch(_l.subtitleStyleColorYellow));
      await tester.pump();

      expect(changes, [
        const SubtitleStyle(size: 1.5),
        const SubtitleStyle(size: 1.5, textColor: SubtitleStyle.yellow),
      ]);
    });

    testWidgets('the background color shows only with a background', (
      tester,
    ) async {
      final changes = await pumpPanel(tester);
      expect(find.text(_l.subtitleStyleBackgroundColor), findsNothing);
      await focusRow(tester, _l.subtitleStyleBackground);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(changes.single?.backgroundOpacity, 0.05);
      expect(find.text(_l.subtitleStyleBackgroundColor), findsOneWidget);
    });

    testWidgets('text opacity moves in 5% steps and stops at 25%', (
      tester,
    ) async {
      final changes = await pumpPanel(
        tester,
        initial: const SubtitleStyle(textOpacity: 0.3),
      );
      await focusRow(tester, _l.subtitleStyleTextOpacity);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      expect(changes.map((style) => style?.textOpacity), [0.25]);
      expect(find.text('25%'), findsOneWidget);
    });

    testWidgets('Left and Right move the position a percent at a time, and '
        'Down still moves on', (tester) async {
      final changes = await pumpPanel(tester);
      await focusRow(tester, _l.subtitleStylePosition);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      expect(changes.map((style) => style?.position), [1, 2, 1]);
      expect(find.text('+1%'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(changes, hasLength(3));
      expect(rowFocused(tester, _l.subtitleStylePosition), isFalse);
    });

    testWidgets('the slider stops at both ends', (tester) async {
      final changes = await pumpPanel(
        tester,
        initial: const SubtitleStyle(position: SubtitleStyle.maxPosition),
      );
      await focusRow(tester, _l.subtitleStylePosition);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(changes, isEmpty);
    });

    testWidgets('color rows offer every color as a swatch and name the '
        'picked one', (tester) async {
      final changes = await pumpPanel(
        tester,
        initial: const SubtitleStyle(backgroundOpacity: 0.5),
      );

      expect(
        find.byType(SelectableSwatch),
        findsNWidgets(SubtitleStyle.colors.length * 2),
      );
      expect(find.text(_l.subtitleStyleColorWhite), findsOneWidget);

      await tester.tap(swatch(_l.subtitleStyleColorBlue).first);
      await tester.pump();

      expect(changes.single?.textColor, SubtitleStyle.blue);
      expect(find.text(_l.subtitleStyleColorBlue), findsOneWidget);
    });

    testWidgets('Reset goes back to the player own look', (tester) async {
      final changes = await pumpPanel(
        tester,
        initial: const SubtitleStyle(bold: true),
      );

      await tester.tap(find.text(_l.subtitleStyleReset));
      await tester.pump();

      expect(changes, [null]);
    });

    testWidgets('the preview draws the sample in the picked style', (
      tester,
    ) async {
      await pumpPanel(
        tester,
        initial: const SubtitleStyle(textColor: SubtitleStyle.cyan),
        showPreview: true,
      );

      final sample = tester.widget<Text>(
        find.text(_l.subtitleStylePreviewSample),
      );
      expect(sample.style?.color, const Color(0xFF00FFFF));
    });
  });

  group('TrackSelector style row', () {
    Widget selector({VoidCallback? onStyle}) => _host(
      TrackSelector(
        audioTracks: const [],
        subtitleTracks: const [PlaybackTrack(id: 's1', label: 'English')],
        selectedAudioTrackId: null,
        selectedSubtitleTrackId: 's1',
        onAudioTrackSelected: (_) {},
        onSubtitleTrackSelected: (_) {},
        onAdjustSubtitleStyle: onStyle,
      ),
    );

    testWidgets('opens the panel after the picker closes', (tester) async {
      var opened = 0;
      await tester.pumpWidget(selector(onStyle: () => opened++));

      await tester.tap(find.text(_l.playerTrackSubtitles));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_l.subtitleStyleTitle));
      await tester.pumpAndSettle();

      expect(opened, 1);
      expect(find.text('English'), findsNothing);
    });

    testWidgets('no row when the backend cannot style subtitles', (
      tester,
    ) async {
      await tester.pumpWidget(selector());

      await tester.tap(find.text(_l.playerTrackSubtitles));
      await tester.pumpAndSettle();

      expect(find.text(_l.subtitleStyleTitle), findsNothing);
    });
  });
}
