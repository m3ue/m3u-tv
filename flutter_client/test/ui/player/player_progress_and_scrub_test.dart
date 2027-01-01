import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/player/player_screen.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/watch_history_service.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_player_adapter.dart';
import 'fake_transcode_gateway.dart';

void main() {
  late FakePlayerAdapter adapter;
  late List<Progress> reports;

  Future<void> emitPlaying(WidgetTester tester, Duration position) async {
    adapter.emitState(
      PlaybackState(
        backend: PlaybackBackend.desktopLibmpv,
        status: PlaybackStatus.playing,
        position: position,
        duration: const Duration(hours: 1),
      ),
    );
    await tester.pump();
  }

  Future<void> pumpPlayer(
    WidgetTester tester, {
    List<WatchHistoryService> watchHistoryServices = const [],
  }) async {
    reports = <Progress>[];
    adapter = FakePlayerAdapter(
      capabilities: PlaybackCapabilities.desktopLibmpv,
      textureId: 42,
    );
    final orchestrator = PlaybackOrchestrator(
      platform: PlaybackPlatform.desktop,
      adapters: <PlaybackBackend, PlayerAdapter>{
        PlaybackBackend.desktopLibmpv: adapter,
      },
      transcodeGateway: FakeTranscodeGateway(),
    );
    addTearDown(orchestrator.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => Dpad(child: child!),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PlayerScreen(
          args: const PlayerArgs(
            streamUrl: 'https://example.com/movie.mkv',
            title: 'Movie Fixture',
            type: 'vod',
            streamId: 201,
          ),
          orchestrator: orchestrator,
          epgService: EpgService(clock: () => DateTime.utc(2026)),
          viewerId: 'viewer-1',
          progressReporter: reports.add,
          watchHistoryServices: watchHistoryServices,
        ),
      ),
    );
    await tester.pump();
    await emitPlaying(tester, Duration.zero);
    await tester.pump(const Duration(milliseconds: 300));
  }

  bool seekBarFocused() {
    final context = FocusManager.instance.primaryFocus?.context;
    var found = false;
    context?.visitChildElements((element) {
      void visit(Element e) {
        if (e.widget.key == const Key('playback-seekbar-track')) found = true;
        e.visitChildren(visit);
      }

      visit(element);
    });
    return found;
  }

  Future<void> focusSeekBar(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump(const Duration(milliseconds: 100));
    expect(seekBarFocused(), isTrue);
  }

  testWidgets('saves the position regularly while position ticks stream in', (
    tester,
  ) async {
    await pumpPlayer(tester);

    for (var second = 1; second <= 25; second++) {
      await emitPlaying(tester, Duration(seconds: second));
      await tester.pump(const Duration(seconds: 1));
    }

    expect(reports, hasLength(2));
    expect(reports.last.positionSeconds, greaterThanOrEqualTo(19));
  });

  testWidgets('stops reporting while paused, and carries on once resumed', (
    tester,
  ) async {
    final tracker = _FakeWatchHistory();
    await pumpPlayer(tester, watchHistoryServices: [tracker]);
    await emitPlaying(tester, const Duration(seconds: 95));
    adapter.emitState(
      const PlaybackState(
        backend: PlaybackBackend.desktopLibmpv,
        status: PlaybackStatus.paused,
        position: Duration(seconds: 95),
        duration: Duration(hours: 1),
      ),
    );
    await tester.pump();
    reports.clear();
    tracker.actions.clear();

    await tester.pump(const Duration(seconds: 35));
    expect(reports, isEmpty);
    expect(tracker.actions, isEmpty);

    await emitPlaying(tester, const Duration(seconds: 96));
    await tester.pump(const Duration(seconds: 10));
    expect(reports, hasLength(1));
    expect(tracker.actions, ['start', 'start']);
  });

  testWidgets('saves the position when the app goes to the background', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await emitPlaying(tester, const Duration(seconds: 95));
    reports.clear();

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(() {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    expect(reports, hasLength(1));
    expect(reports.single.positionSeconds, 95);
  });

  testWidgets(
    'scrubbing past the controls timeout keeps the timeline focused',
    (
      tester,
    ) async {
      await pumpPlayer(tester);
      await focusSeekBar(tester);

      for (var i = 0; i < 24; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 500));
        expect(seekBarFocused(), isTrue, reason: 'lost focus on press $i');
      }
      await tester.pump(const Duration(seconds: 1));

      expect(adapter.seekCalls, [const Duration(minutes: 12)]);
    },
  );

  testWidgets('a stray vertical swipe while scrubbing stays on the timeline', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await focusSeekBar(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 100));
    expect(seekBarFocused(), isTrue);

    await tester.pump(const Duration(seconds: 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 100));
    expect(seekBarFocused(), isFalse);
  });
}

class _FakeWatchHistory implements WatchHistoryService {
  final actions = <String>[];

  @override
  bool get isConnected => true;

  @override
  bool get wantsProgressHeartbeat => true;

  @override
  Future<void> scrobble({
    required String action,
    required String title,
    String? seriesTitle,
    int? season,
    int? episode,
    int? tmdbId,
    String? imdbId,
    int? year,
    required double progress,
  }) async {
    actions.add(action);
  }
}
