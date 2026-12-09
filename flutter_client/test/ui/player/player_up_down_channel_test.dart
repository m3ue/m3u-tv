import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/player/epg_overlay.dart';
import 'package:m3u_tv/features/player/playback_controls.dart';
import 'package:m3u_tv/features/player/player_screen.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_player_adapter.dart';
import 'fake_transcode_gateway.dart';

void main() {
  /// Each channel change: 1 for next, -1 for previous.
  late List<int> changes;
  late FakePlayerAdapter adapter;

  Future<void> pumpPlayer(
    WidgetTester tester, {
    required LiveUpDownKeys upDownKeys,
    bool waitForControlsToHide = true,
  }) async {
    changes = [];
    final viewSettings = ViewSettingsService();
    await viewSettings.setLiveUpDownKeys(upDownKeys);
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
    var channel = 1;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // Opens the neighbouring channel the way AppShell does.
        home: StatefulBuilder(
          builder: (context, setState) {
            void change(int direction) {
              changes.add(direction);
              setState(() => channel += direction);
            }

            return PlayerScreen(
              args: PlayerArgs(
                streamUrl: 'https://example.com/live$channel.ts',
                title: 'Channel $channel',
                type: 'live',
              ),
              orchestrator: orchestrator,
              epgService: EpgService(clock: () => DateTime.utc(2026)),
              viewSettingsService: viewSettings,
              onNextChannel: () => change(1),
              onPreviousChannel: () => change(-1),
              onClose: () {},
            );
          },
        ),
      ),
    );
    await tester.pump();
    adapter.emitState(
      const PlaybackState(
        backend: PlaybackBackend.desktopLibmpv,
        status: PlaybackStatus.playing,
      ),
    );
    await tester.pump();
    expect(find.byType(PlaybackControls), findsOneWidget);
    if (waitForControlsToHide) {
      await tester.pump(const Duration(seconds: 9));
      expect(find.byType(PlaybackControls), findsNothing);
    }
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
    // Past the player's guard against held-down channel keys.
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('Up and Down show the controls by default', (tester) async {
    await pumpPlayer(tester, upDownKeys: LiveUpDownKeys.showControls);

    await press(tester, LogicalKeyboardKey.arrowUp);

    expect(changes, isEmpty);
    expect(find.byType(PlaybackControls), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Up and Down change channel with the controls kept hidden', (
    tester,
  ) async {
    await pumpPlayer(tester, upDownKeys: LiveUpDownKeys.changeChannel);

    await press(tester, LogicalKeyboardKey.arrowUp);

    expect(changes, [1]);
    expect(find.byType(PlaybackControls), findsNothing);
    expect(find.byType(EpgOverlay), findsOneWidget);
    expect(find.text('Channel 2'), findsOneWidget);

    // Still hidden on the new channel, so the next press changes it again.
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);

    expect(changes, [1, -1, -1]);
    expect(find.byType(PlaybackControls), findsNothing);
    expect(find.text('Channel 0'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(EpgOverlay), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reversed, Up goes to the previous channel', (tester) async {
    await pumpPlayer(tester, upDownKeys: LiveUpDownKeys.changeChannelReversed);

    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowDown);

    expect(changes, [-1, 1]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('with the controls up, Up and Down do not change channel', (
    tester,
  ) async {
    await pumpPlayer(
      tester,
      upDownKeys: LiveUpDownKeys.changeChannel,
      waitForControlsToHide: false,
    );

    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowDown);

    expect(changes, isEmpty);
    expect(find.byType(PlaybackControls), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Up and Down change channel from the error screen', (
    tester,
  ) async {
    // Opened with the controls up, so they are still "visible" behind the
    // error screen, which stops their hide timer.
    await pumpPlayer(
      tester,
      upDownKeys: LiveUpDownKeys.changeChannel,
      waitForControlsToHide: false,
    );
    adapter.emitError(
      const PlaybackError(
        backend: PlaybackBackend.desktopLibmpv,
        message: 'Playback failed',
        code: 'playback_failed',
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Playback failed'), findsOneWidget);

    await press(tester, LogicalKeyboardKey.arrowUp);

    expect(changes, [1]);
    expect(find.text('Channel 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('another key after a channel change brings the controls up', (
    tester,
  ) async {
    await pumpPlayer(tester, upDownKeys: LiveUpDownKeys.changeChannel);

    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.select);

    expect(changes, [1]);
    expect(find.byType(PlaybackControls), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
