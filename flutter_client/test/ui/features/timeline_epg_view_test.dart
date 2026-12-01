import 'dart:math' as math;

import 'package:dpad/dpad.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/epg/epg_preview_player.dart';
import 'package:m3u_tv/features/epg/epg_program_details.dart';
import 'package:m3u_tv/features/epg/timeline_epg_view.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/channel_rows.dart';
import 'package:m3u_tv/shared/draggable_text.dart';
import 'package:m3u_tv/shared/hover_scroll_arrows.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

import '../../fixtures/list_channel_rows.dart';

/// One [ListChannelRows] per list, so re-pumping the same list doesn't read
/// as new content to the guide.
final _rows = Expando<ListChannelRows>();
ListChannelRows _rowsFor(List<Channel> channels) =>
    _rows[channels] ??= ListChannelRows(channels);

void main() {
  final observesBerlinDst =
      DateTime(2026, 3, 29).timeZoneOffset == const Duration(hours: 1) &&
      DateTime(2026, 3, 30).timeZoneOffset == const Duration(hours: 2) &&
      DateTime(2026, 10, 25).timeZoneOffset == const Duration(hours: 2) &&
      DateTime(2026, 10, 26).timeZoneOffset == const Duration(hours: 1);

  const bbcOne = Channel(
    id: 101,
    name: 'BBC One',
    streamUrl: 'https://streams.example/live/101.m3u8',
    epgChannelId: 'bbc.one',
    catchupSupported: true,
    catchupDays: 7,
  );

  Future<void> pumpGuide(
    WidgetTester tester, {
    required List<Channel> channels,
    ChannelRows? rows,
    required EpgService epgService,
    DateTime Function()? clock,
    void Function(Channel)? onChannelSelect,
    CatchupProgramSelect? onCatchupProgramSelect,
    CatchupProgramSelect? onChannelLongPress,
    void Function(Channel)? onChannelColumnLongPress,
    EnsureEpg? onEnsureEpg,
    EpgStartView epgStartView = EpgStartView.currentTime,
    int futureDays = 7,
    bool showPreview = false,
    bool tapOpensDetails = false,
    double width = 800,
    double height = 300,
    bool inRegion = false,
    Key? guideKey,
    VoidCallback? onCursorMove,
    EpgPreviewPlayerController? previewPlayer,
    EpgPreviewPlayback previewPlayback = EpgPreviewPlayback.off,
    Duration previewDelay = const Duration(seconds: 5),
    ChannelColumnLayout channelColumnLayout = ChannelColumnLayout.logoOnly,
    AppFontSize? fontSize,
  }) async {
    Widget guide = SizedBox(
      width: width,
      height: height,
      child: TimelineEpgView(
        key: guideKey,
        channels: rows ?? _rowsFor(channels),
        epgService: epgService,
        onChannelSelect: onChannelSelect ?? (_) {},
        onCatchupProgramSelect: onCatchupProgramSelect,
        onChannelLongPress: onChannelLongPress,
        onChannelColumnLongPress: onChannelColumnLongPress,
        onEnsureEpg: onEnsureEpg,
        epgStartView: epgStartView,
        futureDays: futureDays,
        showPreview: showPreview,
        tapOpensDetails: tapOpensDetails,
        clock: clock ?? DateTime.now,
        onCursorMove: onCursorMove,
        previewPlayer: previewPlayer,
        previewPlayback: previewPlayback,
        previewDelay: previewDelay,
        channelColumnLayout: channelColumnLayout,
      ),
    );
    if (inRegion) {
      // Matches the production wrapping in live_tv_screen.dart's
      // `_buildEpgGrid` (`horizontalEdge: stop`).
      guide = DpadRegion(horizontalEdge: DpadEdgeBehavior.stop, child: guide);
    }
    // Grow the test surface (800x600 by default) so the guide really gets
    // the requested size instead of being squeezed to the window.
    if (width > 800 || height > 600) {
      tester.view
        ..physicalSize = Size(math.max(width, 800), math.max(height, 600))
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: fontSize == null
            ? null
            : (context, child) => FontSizeScope(
                fontSize: fontSize,
                child: MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(fontSize.scale)),
                  child: child!,
                ),
              ),
        home: Scaffold(
          body: Align(alignment: Alignment.topLeft, child: guide),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder programCell(EpgProgram program) => find.byKey(
    ValueKey(
      'timeline-program-${program.channelId}-'
      '${program.start.toIso8601String()}',
    ),
  );

  bool cursorOn(Finder cell) => find
      .descendant(
        of: cell,
        matching: find.byKey(const ValueKey('timeline-cursor')),
      )
      .evaluate()
      .isNotEmpty;

  final anyProgramCell = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('timeline-program-');
  });

  bool cursorOnChannelCell() {
    final rings = find.byKey(const ValueKey('timeline-cursor'));
    if (rings.evaluate().length != 1) return false;
    return find
        .descendant(of: anyProgramCell, matching: rings)
        .evaluate()
        .isEmpty;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// Presses [key] until [reached]: the guide fills gaps in sparse test
  /// data with "No data" blocks the cursor steps through on the way.
  Future<void> pressUntil(
    WidgetTester tester,
    LogicalKeyboardKey key,
    bool Function() reached, {
    int maxPresses = 30,
  }) async {
    for (var i = 0; i < maxPresses && !reached(); i++) {
      await press(tester, key);
    }
    expect(reached(), isTrue);
  }

  /// Holds [key] past the dpad long-select delay.
  Future<void> hold(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(key);
    await tester.pump(const Duration(seconds: 2));
    await tester.sendKeyUpEvent(key);
    await tester.pumpAndSettle();
  }

  group('TimelineEpgView', () {
    group('channel column on a phone', () {
      const longName = Channel(
        id: 7,
        channelNumber: 1234,
        name: 'A Very Long Regional Sports Network Name HD',
        streamUrl: 'https://streams.example/live/7.m3u8',
      );

      for (final layout in [
        ChannelColumnLayout.logoAndTitle,
        ChannelColumnLayout.titleOnly,
      ]) {
        testWidgets('$layout gives the title the full width and a drag', (
          tester,
        ) async {
          await pumpGuide(
            tester,
            channels: const [longName],
            epgService: EpgService(),
            width: 400,
            channelColumnLayout: layout,
          );

          final title = find.ancestor(
            of: find.text(longName.name),
            matching: find.byType(DraggableText),
          );
          expect(title, findsOneWidget);
          // Beside the number it had about half the column
          expect(tester.getSize(title).width, greaterThan(70));
          expect(find.text('1234'), findsOneWidget);
          expect(
            tester.getTopLeft(find.text('1234')).dy,
            lessThan(tester.getTopLeft(find.text(longName.name)).dy),
          );

          final scrollable = tester.state<ScrollableState>(
            find.descendant(of: title, matching: find.byType(Scrollable)),
          );
          expect(scrollable.position.pixels, 0);
          await tester.drag(title, const Offset(-60, 0));
          await tester.pump();
          expect(scrollable.position.pixels, greaterThan(0));
        });
      }

      testWidgets('a wide layout is unchanged', (tester) async {
        await pumpGuide(
          tester,
          channels: const [longName],
          epgService: EpgService(),
          channelColumnLayout: ChannelColumnLayout.logoAndTitle,
        );

        expect(find.byType(DraggableText), findsNothing);
      });
    });

    testWidgets('a row still loading renders a placeholder and asks for it', (
      tester,
    ) async {
      final rows = _PartialRows([bbcOne, null]);
      Channel? selected;
      await pumpGuide(
        tester,
        channels: const [],
        rows: rows,
        epgService: EpgService(),
        onChannelSelect: (channel) => selected = channel,
      );

      expect(find.byKey(const ValueKey('timeline-row-101')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('timeline-placeholder-1')),
        findsOneWidget,
      );
      expect(rows.requested, contains(1));

      // Moving onto the loading row and pressing OK does nothing.
      await tester.tap(find.byKey(const ValueKey('timeline-row-101')));
      await tester.pump();
      selected = null;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected, isNull);
    });

    testWidgets('catchup channels show replay availability indicator', (
      tester,
    ) async {
      await pumpGuide(
        tester,
        channels: const [
          bbcOne,
          Channel(
            id: 102,
            name: 'BBC Two',
            streamUrl: 'https://streams.example/live/102.m3u8',
          ),
        ],
        epgService: EpgService(),
      );

      expect(find.byIcon(Icons.replay_rounded), findsOneWidget);
      expect(find.text('7d'), findsOneWidget);
    });

    testWidgets(
      'past programs on catchup channels render per-program replay icon',
      (tester) async {
        // Midday, so the past programme is on the guide's day whenever the
        // suite runs.
        final now = DateTime(2026, 7, 31, 12);
        final pastProgram = EpgProgram(
          channelId: 'bbc.one',
          title: 'Archived Show',
          description: 'Replayable fixture',
          start: now.subtract(const Duration(minutes: 60)),
          end: now.subtract(const Duration(minutes: 30)),
        );
        final futureProgram = EpgProgram(
          channelId: 'bbc.one',
          title: 'Upcoming Show',
          description: 'Future fixture',
          start: now.add(const Duration(minutes: 30)),
          end: now.add(const Duration(minutes: 60)),
        );
        await pumpGuide(
          tester,
          clock: () => now,
          channels: const [bbcOne],
          epgService: EpgService(clock: () => now)
            ..loadPrograms([pastProgram, futureProgram]),
        );

        // One from the channel's catchup badge, one on the past programme.
        expect(find.byIcon(Icons.replay_rounded), findsNWidgets(2));
        expect(
          find.descendant(
            of: programCell(pastProgram),
            matching: find.byIcon(Icons.replay_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: programCell(futureProgram),
            matching: find.byIcon(Icons.replay_rounded),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'past programs on non-catchup channels do not render per-program replay icon',
      (tester) async {
        final now = DateTime(2026, 7, 31, 12);
        await pumpGuide(
          tester,
          clock: () => now,
          channels: const [
            Channel(
              id: 102,
              name: 'BBC Two',
              streamUrl: 'https://streams.example/live/102.m3u8',
              epgChannelId: 'bbc.two',
            ),
          ],
          epgService: EpgService(clock: () => now)
            ..loadPrograms([
              EpgProgram(
                channelId: 'bbc.two',
                title: 'Old Show',
                description: 'Not replayable',
                start: now.subtract(const Duration(minutes: 60)),
                end: now.subtract(const Duration(minutes: 30)),
              ),
            ]),
        );

        expect(find.byIcon(Icons.replay_rounded), findsNothing);
      },
    );

    testWidgets('placeholder programmes read as no data, not the channel', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)
          ..loadPrograms([
            EpgProgram(
              channelId: 'bbc.one',
              title: 'BBC One',
              description: 'No information available',
              start: DateTime(2026, 7, 31, 11, 30),
              end: DateTime(2026, 7, 31, 12, 30),
              isPlaceholder: true,
            ),
          ]),
      );

      expect(
        find.descendant(
          of: programCell(
            EpgProgram(
              channelId: 'bbc.one',
              title: '',
              description: '',
              start: DateTime(2026, 7, 31, 11, 30),
              end: DateTime(2026, 7, 31, 12, 30),
            ),
          ),
          matching: find.text('No EPG data'),
        ),
        findsOneWidget,
      );
      expect(find.text('BBC One'), findsNothing);
    });

    testWidgets('Now snaps to the current time from a prime-time start', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      await pumpGuide(
        tester,
        clock: () => now,
        epgStartView: EpgStartView.primeTime,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)
          ..loadPrograms([
            EpgProgram(
              channelId: 'bbc.one',
              title: 'Midday News',
              description: '',
              start: DateTime(2026, 7, 31, 11, 30),
              end: DateTime(2026, 7, 31, 13),
            ),
            EpgProgram(
              channelId: 'bbc.one',
              title: 'Prime Show',
              description: '',
              start: DateTime(2026, 7, 31, 20),
              end: DateTime(2026, 7, 31, 21),
            ),
          ]),
      );
      expect(find.text('Prime Show'), findsOneWidget);
      expect(find.text('Midday News'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('timeline-now')));
      await tester.pumpAndSettle();

      expect(find.text('Midday News'), findsOneWidget);
      expect(find.text('Prime Show'), findsNothing);
    });

    for (final fontSize in [AppFontSize.verySmall, AppFontSize.small]) {
      for (final layout in ChannelColumnLayout.values) {
        testWidgets('fits at ${fontSize.name} with $layout', (tester) async {
          final now = DateTime(2026, 7, 31, 12);
          final program = EpgProgram(
            channelId: 'bbc.one',
            title: 'Long Movie',
            description: 'A description',
            start: DateTime(2026, 7, 31, 10),
            end: DateTime(2026, 7, 31, 14),
          );
          await pumpGuide(
            tester,
            clock: () => now,
            channels: const [bbcOne],
            epgService: EpgService(clock: () => now)..loadPrograms([program]),
            width: 1920,
            height: 1080,
            showPreview: true,
            channelColumnLayout: layout,
            fontSize: fontSize,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Long Movie'), findsWidgets);
        });
      }
    }

    testWidgets('keeps an airing programme title in view', (tester) async {
      final now = DateTime(2026, 7, 31, 12);
      final movie = EpgProgram(
        channelId: 'bbc.one',
        title: 'Long Movie',
        description: '',
        start: DateTime(2026, 7, 31, 10),
        end: DateTime(2026, 7, 31, 14),
      );
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)..loadPrograms([movie]),
      );

      // The guide opens just before noon, two hours into the movie: its cell
      // starts far off the left edge, but the title is held in view.
      final cellLeft = tester.getTopLeft(programCell(movie)).dx;
      final titleLeft = tester.getTopLeft(find.text('Long Movie')).dx;
      expect(cellLeft, lessThan(0));
      expect(titleLeft, greaterThan(0));
      expect(titleLeft, lessThan(800));
    });

    testWidgets('follows today into the next day at midnight', (
      tester,
    ) async {
      var now = DateTime(2026, 7, 31, 23, 59, 50);
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now),
      );
      expect(find.text('Jul 31, 2026'), findsOneWidget);

      now = DateTime(2026, 8, 1, 0, 0, 20);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();

      expect(find.text('Aug 1, 2026'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('waits for the user to go idle before following midnight', (
      tester,
    ) async {
      var now = DateTime(2026, 7, 31, 23, 59, 50);
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now),
      );
      final grid = find.byWidgetPredicate(
        (widget) => widget is DpadFocusable && widget.debugLabel == 'epg-guide',
      );
      tester.widget<DpadFocusable>(grid).focusNode!.requestFocus();
      await tester.pumpAndSettle();

      now = DateTime(2026, 8, 1, 0, 0, 10);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Jul 31, 2026'), findsOneWidget);

      now = now.add(const Duration(minutes: 2));
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Aug 1, 2026'), findsOneWidget);
    });

    testWidgets('navigates days, displays the date, and returns to now', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      final requestedDates = <DateTime>[];
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now),
        onEnsureEpg: (channels, {startDate, endDate}) {
          requestedDates.add(startDate!);
        },
      );

      expect(find.text('Jul 31, 2026'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('timeline-previous-day')));
      await tester.pump();
      expect(find.text('Jul 30, 2026'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(requestedDates.last, DateTime(2026, 7, 30));

      await tester.tap(find.byKey(const ValueKey('timeline-next-day')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('timeline-next-day')));
      await tester.pump();
      expect(find.text('Aug 1, 2026'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('timeline-now')));
      await tester.pump();
      expect(find.text('Jul 31, 2026'), findsOneWidget);
      expect(requestedDates.last, DateTime(2026, 7, 31));

      for (var day = 0; day < 8; day += 1) {
        await tester.tap(find.byKey(const ValueKey('timeline-previous-day')));
        await tester.pump();
      }
      expect(find.text('Jul 24, 2026'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('timeline-now')));
      await tester.pump();
      for (var day = 0; day < 8; day += 1) {
        await tester.tap(find.byKey(const ValueKey('timeline-next-day')));
        await tester.pump();
      }
      expect(find.text('Aug 7, 2026'), findsOneWidget);

      for (final key in const [
        ValueKey('timeline-previous-day'),
        ValueKey('timeline-now'),
        ValueKey('timeline-next-day'),
      ]) {
        expect(
          find.descendant(
            of: find.byKey(key),
            matching: find.byType(DpadFocusable),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('requests EPG for a look-ahead window past the visible rows', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      final channels = <Channel>[
        for (var i = 1; i <= 40; i += 1)
          Channel(
            id: i,
            name: 'Channel $i',
            streamUrl: 'https://streams.example/live/$i.m3u8',
            epgChannelId: 'chan.$i',
          ),
      ];
      final requestedIndexes = <int>{};
      var sawMultiChannelBatch = false;

      await pumpGuide(
        tester,
        clock: () => now,
        channels: channels,
        epgService: EpgService(clock: () => now),
        onEnsureEpg: (batch, {startDate, endDate}) {
          if (batch.length > 1) sawMultiChannelBatch = true;
          for (final channel in batch) {
            requestedIndexes.add(channel.id - 1);
          }
        },
      );

      // Each built row also queues a forward slice, so the guide asks for
      // channels well beyond the handful that fit on screen.
      expect(sawMultiChannelBatch, isTrue);
      expect(
        requestedIndexes.reduce((a, b) => a > b ? a : b),
        greaterThanOrEqualTo(20),
      );
    });

    testWidgets('null catchup metadata uses a finite seven-day retention', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      final olderProgram = EpgProgram(
        channelId: 'bbc.one',
        title: 'Outside Fallback',
        description: 'Started before the fallback cutoff',
        start: DateTime(2026, 7, 24, 10),
        end: DateTime(2026, 7, 24, 11),
      );
      final retainedProgram = EpgProgram(
        channelId: 'bbc.one',
        title: 'Inside Fallback',
        description: 'Started after the fallback cutoff',
        start: DateTime(2026, 7, 24, 13),
        end: DateTime(2026, 7, 24, 14),
      );
      final replayedPrograms = <EpgProgram>[];
      final selectedChannels = <Channel>[];

      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [
          Channel(
            id: 101,
            name: 'BBC One',
            streamUrl: 'https://streams.example/live/101.m3u8',
            epgChannelId: 'bbc.one',
            catchupSupported: true,
          ),
          Channel(
            id: 102,
            name: 'Short Archive',
            streamUrl: 'https://streams.example/live/102.m3u8',
            catchupSupported: true,
            catchupDays: 2,
          ),
          Channel(
            id: 103,
            name: 'No Archive',
            streamUrl: 'https://streams.example/live/103.m3u8',
          ),
        ],
        epgService: EpgService(clock: () => now)
          ..loadPrograms([olderProgram, retainedProgram]),
        onChannelSelect: selectedChannels.add,
        onCatchupProgramSelect: (_, program) => replayedPrograms.add(program),
      );

      for (var day = 0; day < 7; day += 1) {
        await tester.tap(find.byKey(const ValueKey('timeline-previous-day')));
        await tester.pump();
      }
      expect(find.text('Jul 24, 2026'), findsOneWidget);
      expect(
        _dateControlFocusable(
          tester,
          const ValueKey('timeline-previous-day'),
        ).enabled,
        isFalse,
      );
      await tester.tap(find.byKey(const ValueKey('timeline-previous-day')));
      await tester.pump();
      expect(find.text('Jul 24, 2026'), findsOneWidget);

      expect(
        find.descendant(
          of: programCell(retainedProgram),
          matching: find.byIcon(Icons.replay_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: programCell(olderProgram),
          matching: find.byIcon(Icons.replay_rounded),
        ),
        findsNothing,
      );

      // OK on each block via the guide cursor: the older one is outside
      // the retention window, so only the retained one replays.
      await tester.pumpAndSettle();
      final grid = find.byWidgetPredicate(
        (widget) => widget is DpadFocusable && widget.debugLabel == 'epg-guide',
      );
      tester.widget<DpadFocusable>(grid).focusNode!.requestFocus();
      await tester.pumpAndSettle();
      // Enters on the filler at the scrolled-to time, after the older block.
      await press(tester, LogicalKeyboardKey.arrowRight);
      await pressUntil(
        tester,
        LogicalKeyboardKey.arrowLeft,
        () => cursorOn(programCell(olderProgram)),
      );
      await press(tester, LogicalKeyboardKey.select);
      await pressUntil(
        tester,
        LogicalKeyboardKey.arrowRight,
        () => cursorOn(programCell(retainedProgram)),
      );
      await press(tester, LogicalKeyboardKey.select);

      expect(replayedPrograms, [retainedProgram]);
      expect(selectedChannels, isEmpty);
    });

    testWidgets('zero and negative catchup retention remain unavailable', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      final programs = [
        EpgProgram(
          channelId: 'zero',
          title: 'Zero Archive',
          description: 'Unavailable with zero retention',
          start: DateTime(2026, 7, 31, 10),
          end: DateTime(2026, 7, 31, 11),
        ),
        EpgProgram(
          channelId: 'negative',
          title: 'Negative Archive',
          description: 'Unavailable with negative retention',
          start: DateTime(2026, 7, 31, 10),
          end: DateTime(2026, 7, 31, 11),
        ),
      ];
      final replayedPrograms = <EpgProgram>[];
      final selectedChannels = <Channel>[];

      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [
          Channel(
            id: 101,
            name: 'Zero',
            streamUrl: 'https://streams.example/live/101.m3u8',
            epgChannelId: 'zero',
            catchupSupported: true,
            catchupDays: 0,
          ),
          Channel(
            id: 102,
            name: 'Negative',
            streamUrl: 'https://streams.example/live/102.m3u8',
            epgChannelId: 'negative',
            catchupSupported: true,
            catchupDays: -1,
          ),
        ],
        epgService: EpgService(clock: () => now)..loadPrograms(programs),
        onChannelSelect: selectedChannels.add,
        onCatchupProgramSelect: (_, program) => replayedPrograms.add(program),
      );

      expect(
        _dateControlFocusable(
          tester,
          const ValueKey('timeline-previous-day'),
        ).enabled,
        isFalse,
      );
      for (final program in programs) {
        expect(
          find.descendant(
            of: programCell(program),
            matching: find.byIcon(Icons.replay_rounded),
          ),
          findsNothing,
        );
      }

      await press(tester, LogicalKeyboardKey.arrowRight);
      await pressUntil(
        tester,
        LogicalKeyboardKey.arrowLeft,
        () => cursorOn(programCell(programs[0])),
      );
      await press(tester, LogicalKeyboardKey.select);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(cursorOn(programCell(programs[1])), isTrue);
      await press(tester, LogicalKeyboardKey.select);

      expect(replayedPrograms, isEmpty);
      expect(selectedChannels, isEmpty);
    });

    testWidgets(
      'spring-forward navigation and window keep calendar boundaries',
      (tester) async {
        final now = DateTime(2026, 3, 30, 12);
        await pumpGuide(
          tester,
          clock: () => now,
          // Prime time puts the late-evening programmes on screen.
          epgStartView: EpgStartView.primeTime,
          channels: const [bbcOne],
          epgService: EpgService(clock: () => now)
            ..loadPrograms([
              EpgProgram(
                channelId: 'bbc.one',
                title: 'Late Sunday',
                description: 'Inside Sunday',
                start: DateTime(2026, 3, 29, 23, 30),
                end: DateTime(2026, 3, 29, 23, 50),
              ),
              EpgProgram(
                channelId: 'bbc.one',
                title: 'Early Monday',
                description: 'Outside Sunday',
                start: DateTime(2026, 3, 30, 0, 15),
                end: DateTime(2026, 3, 30, 0, 45),
              ),
            ]),
        );

        await tester.tap(find.byKey(const ValueKey('timeline-previous-day')));
        await tester.pumpAndSettle();

        expect(find.text('Mar 29, 2026'), findsOneWidget);
        expect(find.text('Late Sunday'), findsOneWidget);
        expect(find.text('Early Monday'), findsNothing);
      },
      skip: !observesBerlinDst,
    );

    testWidgets(
      'fall-back navigation and window keep calendar boundaries',
      (tester) async {
        final now = DateTime(2026, 10, 24, 12);
        await pumpGuide(
          tester,
          clock: () => now,
          epgStartView: EpgStartView.primeTime,
          channels: const [bbcOne],
          epgService: EpgService(clock: () => now)
            ..loadPrograms([
              EpgProgram(
                channelId: 'bbc.one',
                title: 'Late Sunday',
                description: 'Inside Sunday',
                start: DateTime(2026, 10, 25, 23, 30),
                end: DateTime(2026, 10, 25, 23, 50),
              ),
            ]),
        );

        await tester.tap(find.byKey(const ValueKey('timeline-next-day')));
        await tester.pumpAndSettle();
        expect(find.text('Oct 25, 2026'), findsOneWidget);
        expect(find.text('Late Sunday'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('timeline-next-day')));
        await tester.pumpAndSettle();
        expect(find.text('Oct 26, 2026'), findsOneWidget);
        expect(find.text('Late Sunday'), findsNothing);
      },
      skip: !observesBerlinDst,
    );

    testWidgets('keeps horizontal pointer scrolling available', (tester) async {
      final now = DateTime(2026, 7, 31, 12);
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now),
      );

      final before = _horizontalScrollOffset(tester);
      await tester.drag(find.byType(TimelineEpgView), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(_horizontalScrollOffset(tester), greaterThan(before));
    });

    testWidgets(
      'desktop hover arrows page through time clear of the channel column',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        try {
          final now = DateTime(2026, 7, 31, 12);
          await pumpGuide(
            tester,
            clock: () => now,
            channels: const [bbcOne],
            epgService: EpgService(clock: () => now),
          );

          final gesture = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await gesture.addPointer(
            location: tester.getCenter(find.byType(TimelineEpgView)),
          );
          addTearDown(gesture.removePointer);
          await tester.pumpAndSettle();

          // The day toolbar has its own chevrons; the hover arrows are the
          // ones inside the guide body.
          final arrows = find.descendant(
            of: find.byType(HoverScrollArrows),
            matching: find.byType(InkWell),
          );
          expect(arrows, findsNWidgets(2));
          // Logo-only channel column at 800px wide is 132px.
          expect(tester.getRect(arrows.first).left, greaterThan(132));

          final before = _horizontalScrollOffset(tester);
          await tester.tap(arrows.last);
          await tester.pumpAndSettle();

          // 80% of the 656px programme area (800px less the 132px channel
          // column and the 12px desktop channel scrollbar gutter), not of
          // the full 800px width.
          expect(
            _horizontalScrollOffset(tester) - before,
            closeTo(0.8 * (800 - 132 - 12), 1),
          );
          expect(
            FocusManager.instance.primaryFocus?.debugLabel,
            'epg-guide',
            reason: 'the arrows never take focus from the grid',
          );
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets('date controls traverse and activate with D-pad keys', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      await pumpGuide(
        tester,
        clock: () => now,
        inRegion: true,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now),
      );

      // The programme grid is the default landing focus; move to the day
      // toolbar explicitly before exercising its key sequences.
      _dateControlFocusable(
        tester,
        const ValueKey('timeline-previous-day'),
      ).focusNode?.requestFocus();
      await tester.pump();

      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Jul 30, 2026'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Jul 31, 2026'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Aug 1, 2026'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Jul 31, 2026'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Aug 1, 2026'), findsOneWidget);
    });

    testWidgets('D-pad skips disabled previous control at catchup boundary', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      await pumpGuide(
        tester,
        clock: () => now,
        inRegion: true,
        channels: const [
          Channel(
            id: 101,
            name: 'BBC One',
            streamUrl: 'https://streams.example/live/101.m3u8',
            catchupSupported: true,
            catchupDays: 0,
          ),
        ],
        epgService: EpgService(clock: () => now),
      );

      expect(
        _dateControlFocusable(
          tester,
          const ValueKey('timeline-previous-day'),
        ).enabled,
        isFalse,
      );
      final next = _dateControlFocusable(
        tester,
        const ValueKey('timeline-next-day'),
      );
      next.focusNode?.requestFocus();
      await tester.pump();

      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(next.focusNode?.hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Aug 1, 2026'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(
        _dateControlFocusable(
          tester,
          const ValueKey('timeline-now'),
        ).focusNode?.hasFocus,
        isTrue,
      );
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Jul 31, 2026'), findsOneWidget);
    });

    testWidgets('D-pad skips disabled next control at future boundary', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      await pumpGuide(
        tester,
        clock: () => now,
        inRegion: true,
        futureDays: 0,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now),
      );

      expect(
        _dateControlFocusable(
          tester,
          const ValueKey('timeline-next-day'),
        ).enabled,
        isFalse,
      );
      _dateControlFocusable(
        tester,
        const ValueKey('timeline-previous-day'),
      ).focusNode?.requestFocus();
      await tester.pump();

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(
        _dateControlFocusable(
          tester,
          const ValueKey('timeline-now'),
        ).focusNode?.hasFocus,
        isTrue,
      );
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Jul 31, 2026'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text('Jul 30, 2026'), findsOneWidget);
    });

    testWidgets('replay stays bounded by each channel catchup range', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 12);
      final shortProgram = EpgProgram(
        channelId: 'short',
        title: 'Short Archive',
        description: 'Outside one-day archive',
        start: DateTime(2026, 7, 28, 10),
        end: DateTime(2026, 7, 28, 11),
      );
      final longProgram = EpgProgram(
        channelId: 'long',
        title: 'Long Archive',
        description: 'Inside seven-day archive',
        start: DateTime(2026, 7, 28, 10),
        end: DateTime(2026, 7, 28, 11),
      );
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [
          Channel(
            id: 101,
            name: 'Short',
            streamUrl: 'https://streams.example/live/101.m3u8',
            epgChannelId: 'short',
            catchupSupported: true,
            catchupDays: 1,
          ),
          Channel(
            id: 102,
            name: 'Long',
            streamUrl: 'https://streams.example/live/102.m3u8',
            epgChannelId: 'long',
            catchupSupported: true,
            catchupDays: 7,
          ),
        ],
        epgService: EpgService(clock: () => now)
          ..loadPrograms([shortProgram, longProgram]),
      );
      for (var day = 0; day < 3; day += 1) {
        await tester.tap(find.byKey(const ValueKey('timeline-previous-day')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: programCell(shortProgram),
          matching: find.byIcon(Icons.replay_rounded),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: programCell(longProgram),
          matching: find.byIcon(Icons.replay_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      're-initializes horizontal scroll offset when epgStartView prop changes',
      (tester) async {
        final now = DateTime(2026, 7, 31, 14, 30);
        await pumpGuide(
          tester,
          clock: () => now,
          channels: const [bbcOne],
          epgService: EpgService(clock: () => now),
        );
        final currentOffset = _horizontalScrollOffset(tester);

        await pumpGuide(
          tester,
          clock: () => now,
          epgStartView: EpgStartView.primeTime,
          channels: const [bbcOne],
          epgService: EpgService(clock: () => now),
        );

        expect(_horizontalScrollOffset(tester), isNot(currentOffset));
      },
    );

    testWidgets('day navigation keeps the prime-time scroll offset', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 31, 14, 30);
      await pumpGuide(
        tester,
        clock: () => now,
        epgStartView: EpgStartView.primeTime,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now),
      );
      final initialOffset = _horizontalScrollOffset(tester);

      await tester.tap(find.byKey(const ValueKey('timeline-next-day')));
      await tester.pumpAndSettle();

      expect(_horizontalScrollOffset(tester), initialOffset);
    });
  });

  group('TimelineEpgView D-pad cursor', () {
    final now = DateTime(2026, 7, 31, 12);
    const channelA = Channel(
      id: 1,
      name: 'Alpha',
      streamUrl: 'https://streams.example/live/1.m3u8',
      epgChannelId: 'alpha',
    );
    const channelB = Channel(
      id: 2,
      name: 'Bravo',
      streamUrl: 'https://streams.example/live/2.m3u8',
      epgChannelId: 'bravo',
    );
    const channelC = Channel(
      id: 3,
      name: 'Charlie',
      streamUrl: 'https://streams.example/live/3.m3u8',
      epgChannelId: 'charlie',
    );
    EpgProgram program(String channel, String title, DateTime s, DateTime e) =>
        EpgProgram(
          channelId: channel,
          title: title,
          description: '$title description',
          start: s,
          end: e,
        );
    DateTime at(int hour, [int minute = 0]) =>
        DateTime(2026, 7, 31, hour, minute);

    final a1 = program('alpha', 'A1', at(11, 30), at(12, 30));
    final a2 = program('alpha', 'A2', at(12, 30), at(13));
    final b1 = program('bravo', 'B1', at(11), at(12, 10));
    final b2 = program('bravo', 'B2', at(12, 10), at(13));
    final c1 = program('charlie', 'C1', at(11, 50), at(12, 40));

    EpgService service() =>
        EpgService(clock: () => now)..loadPrograms([a1, a2, b1, b2, c1]);

    testWidgets('lands on the channel, then steps through programmes', (
      tester,
    ) async {
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [channelA, channelB, channelC],
        epgService: service(),
      );

      expect(cursorOnChannelCell(), isTrue);

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(a1)), isTrue, reason: 'enters on "now"');

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(a2)), isTrue);

      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(cursorOn(programCell(a1)), isTrue);

      // The morning before A1 has no data: left walks its filler blocks
      // back to the channel cell.
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(cursorOn(programCell(a1)), isFalse);
      expect(cursorOnChannelCell(), isFalse);
      await pressUntil(
        tester,
        LogicalKeyboardKey.arrowLeft,
        cursorOnChannelCell,
      );
    });

    testWidgets('up and down keep the same time column', (tester) async {
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [channelA, channelB, channelC],
        epgService: service(),
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(a1)), isTrue);

      // Anchored on "now" (12:00) while on live programmes.
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(cursorOn(programCell(b1)), isTrue);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(cursorOn(programCell(c1)), isTrue);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(cursorOn(programCell(b1)), isTrue);

      // Moving right re-anchors on B2's start (12:10), which A1 covers.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(b2)), isTrue);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(cursorOn(programCell(a1)), isTrue);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(cursorOn(programCell(b2)), isTrue);
    });

    testWidgets('OK plays live, replays catchup and opens upcoming options', (
      tester,
    ) async {
      final selected = <Channel>[];
      final options = <EpgProgram>[];
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [channelA, channelB, channelC],
        epgService: service(),
        onChannelSelect: selected.add,
        onChannelLongPress: (_, program) => options.add(program),
      );

      // On the channel cell: tune the channel.
      await press(tester, LogicalKeyboardKey.select);
      expect(selected, [channelA]);

      // On a live programme: tune the channel.
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.select);
      expect(selected, [channelA, channelA]);

      // On an upcoming programme: open its options instead of playing.
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.select);
      expect(options, [a2]);
      expect(selected, hasLength(2));
    });

    testWidgets('pause to play starts a live programme once the cursor rests', (
      tester,
    ) async {
      final preview = _FakePreviewPlayer();
      addTearDown(preview.dispose);
      final selected = <Channel>[];
      await pumpGuide(
        tester,
        clock: () => now,
        showPreview: true,
        width: 1200,
        height: 800,
        channels: const [channelA, channelB, channelC],
        epgService: service(),
        onChannelSelect: selected.add,
        previewPlayer: preview,
        previewPlayback: EpgPreviewPlayback.pauseToPlay,
        previewDelay: const Duration(seconds: 3),
      );

      // Landing on the guide doesn't start anything by itself.
      await tester.pump(const Duration(seconds: 4));
      expect(preview.played, isEmpty);

      // Moving on before the delay restarts the countdown.
      await press(tester, LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(seconds: 2));
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(seconds: 2));
      expect(preview.played, isEmpty);
      await tester.pump(const Duration(seconds: 2));
      expect(preview.played, [channelB]);

      // An upcoming programme never starts the preview.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(b2)), isTrue);
      await tester.pump(const Duration(seconds: 4));
      expect(preview.played, [channelB]);

      // OK on a live programme still goes full-screen.
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.select);
      expect(selected, [channelC]);
    });

    testWidgets('click to preview: OK previews, OK again goes full-screen', (
      tester,
    ) async {
      final preview = _FakePreviewPlayer();
      addTearDown(preview.dispose);
      final selected = <Channel>[];
      await pumpGuide(
        tester,
        clock: () => now,
        showPreview: true,
        width: 1200,
        height: 800,
        channels: const [channelA, channelB, channelC],
        epgService: service(),
        onChannelSelect: selected.add,
        previewPlayer: preview,
        previewPlayback: EpgPreviewPlayback.clickToPreview,
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('Preview'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.select);
      expect(preview.played, [channelA]);
      expect(selected, isEmpty);

      expect(find.text('Watch live'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.select);
      expect(selected, [channelA]);

      // Another live channel replaces the preview rather than opening.
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.select);
      expect(preview.played, [channelA, channelB]);
      expect(selected, [channelA]);
    });

    testWidgets('right past the last programme moves to the next day', (
      tester,
    ) async {
      final lateNow = DateTime(2026, 7, 31, 21, 30);
      final tonight = program('alpha', 'Tonight', at(22), DateTime(2026, 8));
      final tomorrow = program(
        'alpha',
        'Tomorrow Early',
        DateTime(2026, 8),
        DateTime(2026, 8, 1, 1),
      );
      await pumpGuide(
        tester,
        clock: () => lateNow,
        channels: const [channelA],
        epgService: EpgService(clock: () => lateNow)
          ..loadPrograms([tonight, tomorrow]),
      );

      await pressUntil(
        tester,
        LogicalKeyboardKey.arrowRight,
        () => cursorOn(programCell(tonight)),
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('Aug 1, 2026'), findsOneWidget);
      expect(cursorOn(programCell(tomorrow)), isTrue);
    });

    testWidgets('next day skips the programme running over midnight', (
      tester,
    ) async {
      final lateNow = DateTime(2026, 7, 31, 22);
      final overnight = program(
        'alpha',
        'Overnight',
        at(23, 30),
        DateTime(2026, 8, 1, 0, 30),
      );
      final afterMidnight = program(
        'alpha',
        'After Midnight',
        DateTime(2026, 8, 1, 0, 30),
        DateTime(2026, 8, 1, 1, 30),
      );
      var moves = 0;
      await pumpGuide(
        tester,
        clock: () => lateNow,
        channels: const [channelA],
        epgService: EpgService(clock: () => lateNow)
          ..loadPrograms([overnight, afterMidnight]),
        onCursorMove: () => moves += 1,
      );

      await pressUntil(
        tester,
        LogicalKeyboardKey.arrowRight,
        () => cursorOn(programCell(overnight)),
      );
      final movesBefore = moves;

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('Aug 1, 2026'), findsOneWidget);
      expect(cursorOn(programCell(afterMidnight)), isTrue);
      expect(moves, movesBefore + 1, reason: 'the day change is a real move');
    });

    testWidgets('a filler block tunes on OK and opens the channel menu', (
      tester,
    ) async {
      final filler = EpgProgram(
        channelId: 'alpha',
        title: 'Alpha',
        description: '',
        start: at(12, 30),
        end: at(13, 30),
        isPlaceholder: true,
      );
      final selected = <Channel>[];
      final programOptions = <EpgProgram>[];
      final channelOptions = <Channel>[];
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [channelA],
        epgService: EpgService(clock: () => now)..loadPrograms([a1, filler]),
        onChannelSelect: selected.add,
        onChannelLongPress: (_, program) => programOptions.add(program),
        onChannelColumnLongPress: channelOptions.add,
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(filler)), isTrue);

      await press(tester, LogicalKeyboardKey.select);
      expect(selected, [channelA]);

      await hold(tester, LogicalKeyboardKey.select);
      expect(channelOptions, [channelA]);
      expect(programOptions, isEmpty);
      expect(selected, [channelA]);
    });

    testWidgets('reports cursor moves, but not presses that go nowhere', (
      tester,
    ) async {
      var moves = 0;
      await pumpGuide(
        tester,
        clock: () => now,
        channels: const [channelA, channelB],
        epgService: service(),
        onCursorMove: () => moves += 1,
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(moves, 2);

      // Already on the last row: consumed, but nothing moved.
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(moves, 2);
    });

    testWidgets('Back returns to the channel, then falls through', (
      tester,
    ) async {
      final key = GlobalKey<TimelineEpgViewState>();
      await pumpGuide(
        tester,
        guideKey: key,
        clock: () => now,
        channels: const [channelA, channelB],
        epgService: service(),
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(a1)), isTrue);

      expect(key.currentState!.handleBack(), isTrue);
      await tester.pumpAndSettle();
      expect(cursorOnChannelCell(), isTrue);

      // Already on the channel: let the shell handle Back (sidebar/exit).
      expect(key.currentState!.handleBack(), isFalse);
    });

    testWidgets('up on the day toolbar stays put under the preview panel', (
      tester,
    ) async {
      await pumpGuide(
        tester,
        clock: () => now,
        inRegion: true,
        showPreview: true,
        height: 600,
        channels: const [channelA, channelB],
        epgService: service(),
      );

      final nowButton = _dateControlFocusable(
        tester,
        const ValueKey('timeline-now'),
      );
      nowButton.focusNode?.requestFocus();
      await tester.pump();

      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(nowButton.focusNode?.hasFocus, isTrue);

      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(cursorOnChannelCell(), isTrue);
    });

    testWidgets('up from the top row moves focus to the day toolbar', (
      tester,
    ) async {
      await pumpGuide(
        tester,
        clock: () => now,
        inRegion: true,
        channels: const [channelA, channelB],
        epgService: service(),
      );

      await press(tester, LogicalKeyboardKey.arrowUp);

      final toolbarFocused =
          [
            const ValueKey('timeline-previous-day'),
            const ValueKey('timeline-now'),
            const ValueKey('timeline-next-day'),
          ].any(
            (key) =>
                _dateControlFocusable(tester, key).focusNode?.hasFocus ?? false,
          );
      expect(toolbarFocused, isTrue);
    });
  });

  group('TimelineEpgView details', () {
    final now = DateTime(2026, 7, 31, 12);
    final richProgram = EpgProgram(
      channelId: 'bbc.one',
      title: 'Detective Show',
      subtitle: 'The Final Clue',
      description: 'Our heroes crack the case at last.',
      start: DateTime(2026, 7, 31, 11, 30),
      end: DateTime(2026, 7, 31, 12, 30),
      category: 'Drama',
      rating: 'TV-14',
      season: 2,
      episode: 5,
      isNew: true,
    );

    testWidgets('preview panel shows the programme under the cursor', (
      tester,
    ) async {
      await pumpGuide(
        tester,
        clock: () => now,
        showPreview: true,
        width: 1200,
        height: 800,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)..loadPrograms([richProgram]),
      );

      expect(find.text('Detective Show'), findsOneWidget);
      expect(find.text('S2 E5 · The Final Clue'), findsOneWidget);
      expect(find.text('Our heroes crack the case at last.'), findsOneWidget);
      expect(find.text('Drama'), findsOneWidget);
      expect(find.text('TV-14'), findsOneWidget);
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.text('NEW'), findsWidgets);
      expect(find.byType(ImageFiltered), findsNothing);
      expect(
        find.ancestor(
          of: find.text('Our heroes crack the case at last.'),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
        reason: 'a description that fits is plain text',
      );
    });

    testWidgets(
      'a long description shows whole lines and scrolls once rested',
      (
        tester,
      ) async {
        final synopsis = List.filled(
          40,
          'A long synopsis that keeps on going.',
        ).join(' ');
        final wordy = EpgProgram(
          channelId: 'bbc.one',
          title: 'Wordy Show',
          description: synopsis,
          start: DateTime(2026, 7, 31, 11, 30),
          end: DateTime(2026, 7, 31, 12, 30),
        );
        await pumpGuide(
          tester,
          clock: () => now,
          showPreview: true,
          width: 1200,
          height: 800,
          channels: const [bbcOne],
          epgService: EpgService(clock: () => now)..loadPrograms([wordy]),
        );

        final scrollable = find.ancestor(
          of: find.text(synopsis),
          matching: find.byType(Scrollable),
        );
        expect(scrollable, findsOneWidget);
        final position = tester.state<ScrollableState>(scrollable).position;
        expect(position.maxScrollExtent, greaterThan(0));

        await tester.pump(const Duration(seconds: 2));
        expect(position.pixels, 0, reason: 'waits for the cursor to rest');

        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 1));
        expect(position.pixels, greaterThan(0));

        await tester.pump(const Duration(minutes: 3));
        expect(position.pixels, position.maxScrollExtent);

        // Pauses at the end, then returns to the top.
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 1));
        expect(position.pixels, 0);
      },
    );

    testWidgets('preview artwork sits over a blurred fill of itself', (
      tester,
    ) async {
      final withArt = EpgProgram(
        channelId: 'bbc.one',
        title: 'Square Art',
        description: '',
        start: DateTime(2026, 7, 31, 11, 30),
        end: DateTime(2026, 7, 31, 12, 30),
        iconUrl: 'http://example.com/square.jpg',
      );
      await pumpGuide(
        tester,
        clock: () => now,
        showPreview: true,
        width: 1200,
        height: 800,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)..loadPrograms([withArt]),
      );

      expect(find.byType(ImageFiltered), findsOneWidget);
      expect(
        find.byKey(const ValueKey('http://example.com/square.jpg')),
        findsOneWidget,
      );
    });

    testWidgets('key hints only offer what OK and hold-OK actually do', (
      tester,
    ) async {
      final upcoming = EpgProgram(
        channelId: 'bbc.one',
        title: 'Later Show',
        description: 'Coming up.',
        start: DateTime(2026, 7, 31, 12, 30),
        end: DateTime(2026, 7, 31, 13, 30),
      );
      Future<void> pump({
        CatchupProgramSelect? onChannelLongPress,
        void Function(Channel)? onChannelColumnLongPress,
      }) => pumpGuide(
        tester,
        clock: () => now,
        showPreview: true,
        width: 1200,
        height: 800,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)..loadPrograms([upcoming]),
        onChannelLongPress: onChannelLongPress,
        onChannelColumnLongPress: onChannelColumnLongPress,
        // Fresh state each time, so the cursor starts on the channel cell.
        guideKey: UniqueKey(),
      );

      // On the channel cell OK tunes, though the preview shows the next
      // programme; and nothing is wired to hold-OK.
      await pump();
      expect(find.text('Coming up.'), findsOneWidget);
      expect(find.text('Watch live'), findsOneWidget);
      expect(find.text('Hold OK'), findsNothing);
      expect(find.text('More options'), findsNothing);

      // Programme options alone don't make hold-OK work on the channel cell.
      await pump(onChannelLongPress: (_, _) {});
      expect(find.text('Hold OK'), findsNothing);

      await pump(onChannelColumnLongPress: (_) {});
      expect(find.text('Hold OK'), findsOneWidget);

      // On the "now" filler before it OK still tunes.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(upcoming)), isFalse);
      expect(find.text('Watch live'), findsOneWidget);

      // On the upcoming programme OK opens its options, when there are any.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursorOn(programCell(upcoming)), isTrue);
      expect(find.text('Watch live'), findsNothing);
      expect(find.text('More options'), findsNothing);

      await pump(onChannelLongPress: (_, _) {});
      await pressUntil(
        tester,
        LogicalKeyboardKey.arrowRight,
        () => cursorOn(programCell(upcoming)),
      );
      expect(find.text('More options'), findsOneWidget);
      expect(find.text('Hold OK'), findsNothing);
    });

    testWidgets('artwork settles on the wanted image after a quick return', (
      tester,
    ) async {
      const first = 'http://example.com/first.jpg';
      const second = 'http://example.com/second.jpg';
      Future<void> show(String url) => tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 320,
              height: 180,
              child: EpgProgramArtwork(
                selection: EpgGuideSelection(
                  channel: bbcOne,
                  program: EpgProgram(
                    channelId: 'bbc.one',
                    title: url,
                    description: '',
                    start: DateTime(2026, 7, 31, 11, 30),
                    end: DateTime(2026, 7, 31, 12, 30),
                    iconUrl: url,
                  ),
                  now: now,
                ),
              ),
            ),
          ),
        ),
      );

      await show(first);
      await show(second);
      await tester.pump(const Duration(milliseconds: 100));
      await show(first);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const ValueKey(first)), findsOneWidget);
    });

    testWidgets('the details sheet treats a filler block as no programme', (
      tester,
    ) async {
      final filler = EpgProgram(
        channelId: 'bbc.one',
        title: 'BBC One',
        description: '',
        start: DateTime(2026, 7, 31, 12, 30),
        end: DateTime(2026, 7, 31, 13, 30),
        isPlaceholder: true,
      );
      final selected = <Channel>[];
      final programOptions = <EpgProgram>[];
      final channelOptions = <Channel>[];
      await pumpGuide(
        tester,
        clock: () => now,
        tapOpensDetails: true,
        width: 400,
        height: 700,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)..loadPrograms([filler]),
        onChannelSelect: selected.add,
        onChannelLongPress: (_, program) => programOptions.add(program),
        onChannelColumnLongPress: channelOptions.add,
      );

      await tester.tap(programCell(filler));
      await tester.pumpAndSettle();
      expect(find.text('Watch live'), findsOneWidget);

      await tester.tap(find.text('More options'));
      await tester.pumpAndSettle();
      expect(channelOptions, [bbcOne]);
      expect(programOptions, isEmpty);
    });

    testWidgets('preview panel is skipped when the guide is too short', (
      tester,
    ) async {
      await pumpGuide(
        tester,
        clock: () => now,
        showPreview: true,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)..loadPrograms([richProgram]),
      );

      expect(find.text('Our heroes crack the case at last.'), findsNothing);
    });

    testWidgets('tap opens a details sheet on touch devices', (tester) async {
      final selected = <Channel>[];
      await pumpGuide(
        tester,
        clock: () => now,
        tapOpensDetails: true,
        width: 400,
        height: 700,
        channels: const [bbcOne],
        epgService: EpgService(clock: () => now)..loadPrograms([richProgram]),
        onChannelSelect: selected.add,
      );

      await tester.tap(programCell(richProgram));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('epg-program-details-sheet')),
        findsOneWidget,
      );
      expect(find.text('Our heroes crack the case at last.'), findsOneWidget);
      expect(selected, isEmpty);

      await tester.tap(find.text('Watch live'));
      await tester.pumpAndSettle();
      expect(selected, [bbcOne]);
      expect(
        find.byKey(const ValueKey('epg-program-details-sheet')),
        findsNothing,
      );
    });
  });
}

DpadFocusable _dateControlFocusable(WidgetTester tester, ValueKey<String> key) {
  return tester.widget<DpadFocusable>(
    find.descendant(of: find.byKey(key), matching: find.byType(DpadFocusable)),
  );
}

double _horizontalScrollOffset(WidgetTester tester) {
  final scrollable = tester.widget<Scrollable>(
    find
        .byWidgetPredicate(
          (widget) => widget is Scrollable && widget.axis == Axis.horizontal,
        )
        .first,
  );
  return scrollable.controller!.offset;
}

/// Records what the guide asks the preview to play; never builds a player.
class _FakePreviewPlayer extends EpgPreviewPlayerController {
  _FakePreviewPlayer() : super(buildPlayer: () => throw UnimplementedError());

  final played = <Channel>[];
  Channel? _playing;
  bool _isDisposed = false;

  @override
  Channel? get channel => _playing;

  @override
  bool isPlaying(Channel channel) => _playing?.id == channel.id;

  @override
  Future<void> play(Channel channel) async {
    played.add(channel);
    _playing = channel;
    notifyListeners();
  }

  @override
  Future<void> stop({bool keepStreamWarm = false}) async {
    _playing = null;
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// Rows where a null entry is still loading; records what was asked for.
class _PartialRows implements ChannelRows {
  _PartialRows(this.rows);

  final List<Channel?> rows;
  final Set<int> requested = {};

  @override
  int get length => rows.length;

  @override
  Channel? operator [](int index) => rows[index];

  @override
  void ensureLoaded(int index, int count) {
    for (var i = index; i < index + count && i < rows.length; i++) {
      if (rows[i] == null) requested.add(i);
    }
  }

  @override
  int get maxCatchupDays => 0;
}
