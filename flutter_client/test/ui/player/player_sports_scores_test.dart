import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/player/epg_overlay.dart';
import 'package:m3u_tv/features/player/player_screen.dart';
import 'package:m3u_tv/features/player/player_sports_scores.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/live_sports_scores.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_player_adapter.dart';
import 'fake_transcode_gateway.dart';

const _league = SportsLeague(
  id: 'soccer/eng.1',
  name: 'Premier League',
  abbreviation: 'EPL',
  soccerStyle: true,
);

SportsCompetitor _side(String abbreviation, String score) => SportsCompetitor(
  team: SportsTeam(
    leagueId: _league.id,
    id: abbreviation,
    displayName: abbreviation,
    shortName: abbreviation,
    nickname: abbreviation,
    abbreviation: abbreviation,
  ),
  score: score,
);

SportsFixture _game(String id, String home, String away) => SportsFixture(
  id: id,
  league: _league,
  start: DateTime.utc(2026),
  state: SportsFixtureState.live,
  statusDetail: "67'",
  home: _side(home, '1'),
  away: _side(away, '0'),
);

const _arsenalChannel = Channel(
  id: 2,
  name: 'Sports 2',
  streamUrl: 'https://example.com/live2.ts',
);

/// Scores as [LiveSportsScores] would have fetched them.
class _FakeScores extends ChangeNotifier implements LiveSportsScores {
  @override
  int? channelId;

  @override
  SportsFixture? current = _game('1', 'CHE', 'TOT');

  @override
  List<FollowedLiveGame> followed = [
    (fixture: _game('2', 'ARS', 'EVE'), channel: _arsenalChannel),
  ];

  @override
  Future<void> refresh() async {}
}

void main() {
  late _FakeScores scores;
  late List<Channel> opened;

  Future<void> pumpPlayer(WidgetTester tester, {String type = 'live'}) async {
    scores = _FakeScores();
    opened = [];
    final adapter = FakePlayerAdapter(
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PlayerScreen(
          args: PlayerArgs(
            streamUrl: 'https://example.com/live1.ts',
            title: 'Sports 1',
            type: type,
            streamId: 1,
          ),
          orchestrator: orchestrator,
          epgService: EpgService(clock: () => DateTime.utc(2026)),
          createSportsScores: () => scores,
          onSportsChannelSelect: opened.add,
          onClose: () {},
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
  }

  testWidgets("shows the channel's score and plays a followed team's game", (
    tester,
  ) async {
    await pumpPlayer(tester);

    expect(scores.channelId, 1);
    expect(
      find.descendant(
        of: find.byType(EpgOverlay),
        matching: find.text('CHE 1 - 0 TOT'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('ARS 1 - 0 EVE'));
    await tester.pump();
    expect(opened, [_arsenalChannel]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a game that ends drops out of the player', (tester) async {
    await pumpPlayer(tester);
    expect(find.byType(LiveSportsScoreLine), findsOneWidget);
    expect(find.byType(FollowedLiveGamesRow), findsOneWidget);

    scores
      ..current = null
      ..followed = const []
      ..notifyListeners();
    await tester.pump();

    expect(find.byType(LiveSportsScoreLine), findsNothing);
    expect(find.byType(FollowedLiveGamesRow), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a recording never polls for scores', (tester) async {
    await pumpPlayer(tester, type: 'vod');

    expect(scores.channelId, isNull);
    expect(find.byType(FollowedLiveGamesRow), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
