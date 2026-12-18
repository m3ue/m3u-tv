import 'package:flutter_test/flutter_test.dart';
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
  for (final type in ['vod', 'series', 'live', 'catchup']) {
    testWidgets('HDMI surround preference is scoped correctly for $type', (
      tester,
    ) async {
      final settings = ViewSettingsService();
      await settings.setSurroundSound(true);
      await settings.setAudioPassthrough(true);
      final adapter = FakePlayerAdapter(
        capabilities: PlaybackCapabilities.desktopLibmpv,
        textureId: 42,
      );
      final orchestrator = PlaybackOrchestrator(
        platform: PlaybackPlatform.desktop,
        adapters: {PlaybackBackend.desktopLibmpv: adapter},
        transcodeGateway: FakeTranscodeGateway(),
      );
      addTearDown(orchestrator.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlayerScreen(
            args: PlayerArgs(
              streamUrl: 'https://example.test/video.mkv',
              title: 'Surround fixture',
              type: type,
            ),
            orchestrator: orchestrator,
            viewSettingsService: settings,
            epgService: EpgService(clock: () => DateTime.utc(2026)),
          ),
        ),
      );
      await tester.pump();
      expect(adapter.loadCalls, hasLength(1));
      final source = adapter.loadCalls.single;
      final onDemand = type == 'vod' || type == 'series';
      expect(source.surroundSound, onDemand);
      expect(source.audioPassthrough, onDemand);
      final state = PlaybackState(
        backend: PlaybackBackend.desktopLibmpv,
        source: source,
        status: PlaybackStatus.playing,
        audioTracks: const [
          PlaybackTrack(
            id: 'stereo',
            label: 'English',
            language: 'eng',
            channelCount: 2,
          ),
          PlaybackTrack(
            id: 'surround',
            label: 'English',
            language: 'eng',
            channelCount: 6,
          ),
        ],
        selectedAudioTrackId: 'stereo',
        isAudioTrackSelectionKnown: true,
      );
      adapter.emitState(state);
      await tester.pump();
      expect(adapter.setAudioTrackCalls, onDemand ? ['surround'] : isEmpty);
      // Repeated native snapshots must not keep switching the soundtrack.
      adapter.emitState(state);
      await tester.pump();
      expect(adapter.setAudioTrackCalls, onDemand ? ['surround'] : isEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
