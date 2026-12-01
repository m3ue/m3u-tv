import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/epg/timeline_epg_view.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:material_ui/material_ui.dart';

import '../../fixtures/list_channel_rows.dart';

void main() {
  final now = DateTime(2026, 6, 1, 12);

  final channels = List.generate(
    150,
    (index) => Channel(
      id: index + 1,
      name: 'Channel ${index + 1}',
      streamUrl: 'https://streams.example/live/${index + 1}.m3u8',
      epgChannelId: 'channel.${index + 1}',
    ),
  );

  Future<void> pumpGuide(
    WidgetTester tester, {
    NavigationMode navigationMode = NavigationMode.traditional,
  }) async {
    final epgService = EpgService();
    addTearDown(epgService.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(navigationMode: navigationMode),
            child: Scaffold(
              body: SizedBox(
                width: 800,
                height: 400,
                child: TimelineEpgView(
                  channels: ListChannelRows(channels),
                  epgService: epgService,
                  onChannelSelect: (_) {},
                  clock: () => now,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ScrollPosition channelListPosition(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      )
      .position;

  Finder visibleChannelScrollbar() => find.byWidgetPredicate(
    (widget) => widget is Scrollbar && widget.thumbVisibility == true,
  );

  group('TimelineEpgView channel scrollbar (#360)', () {
    testWidgets('desktop shows a draggable scrollbar on the viewport edge', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await pumpGuide(tester);

      expect(visibleChannelScrollbar(), findsOneWidget);
      final scrollbarBox = tester.getRect(visibleChannelScrollbar());
      expect(scrollbarBox.right, lessThanOrEqualTo(800));

      final position = channelListPosition(tester);
      expect(position.pixels, 0);

      // Drag the thumb from near the top of the track down the right edge.
      final thumbStart = Offset(
        scrollbarBox.right - 4,
        scrollbarBox.top + 80,
      );
      await tester.dragFrom(thumbStart, const Offset(0, 150));
      await tester.pumpAndSettle();

      expect(position.pixels, greaterThan(0));
    });

    testWidgets('directional (TV) navigation shows no scrollbar', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await pumpGuide(tester, navigationMode: NavigationMode.directional);

      expect(visibleChannelScrollbar(), findsNothing);
    });
  });
}
