import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/player/live_football_scores.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/services/sports_service.dart';
import 'package:m3u_tv/services/sports_settings.dart';
import 'package:m3u_tv/services/xtream_service.dart';
import 'package:material_ui/material_ui.dart';

const _championsLeague = SportsLeague(
  id: 'soccer/uefa.champions',
  name: 'Champions League',
  abbreviation: 'UCL',
  soccerStyle: true,
);

SportsFixture _fixture(String id, String home, String away) {
  SportsCompetitor side(String name) => SportsCompetitor(
    team: SportsTeam(
      leagueId: _championsLeague.id,
      id: name,
      displayName: name,
      shortName: name,
      nickname: name,
      abbreviation: name.substring(0, 3),
    ),
    score: '1',
  );
  return SportsFixture(
    id: id,
    league: _championsLeague,
    start: DateTime.utc(2026, 12, 8, 20),
    state: SportsFixtureState.live,
    statusDetail: 'HT',
    home: side(home),
    away: side(away),
  );
}

void main() {
  final watched = _fixture('watched', 'Barcelona', 'Manchester City');
  final other = _fixture('other', 'Arsenal', 'Ajax');
  final otherCopy = _fixture('duplicate', 'Arsenal', 'Ajax');

  test('matches both names and rejects an ambiguous guide title', () {
    final fixtures = [watched, other];
    expect(
      currentFootballFixture(
        fixtures,
        programme: 'Barcelona - Manchester City - UEFA Champions League',
      ),
      watched,
    );
    expect(
      currentFootballFixture(
        fixtures,
        programme: 'Barcelona, Manchester City, Arsenal en Ajax',
      ),
      isNull,
    );
    expect(currentFootballFixture(fixtures, key: other.key), other);
    expect(
      currentFootballFixture(fixtures, programme: 'Bar - Man'),
      watched,
    );
  });

  test(
    'shows followed clubs across leagues without spoiling the game watched',
    () {
      final matches = otherFollowedFootballScores(
        [watched, other, otherCopy, _fixture('bonus', 'Monaco', 'PSG')],
        watched,
        const [
          FollowedSportsTeam(key: 'soccer/eng.1:Arsenal', name: 'Arsenal'),
          FollowedSportsTeam(key: 'soccer/esp.1:Barcelona', name: 'Barcelona'),
        ],
      );
      expect(matches, [other]);
    },
  );

  testWidgets('shows the match being watched in a narrow player', (
    tester,
  ) async {
    final settings = SportsSettings();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: LiveFootballScores(
              service: _TestSportsService(
                [watched, other],
                {
                  watched.key: [const SportsChannelRef(streamId: 8)],
                },
              ),
              capability: const SportsCapability(leagues: [_championsLeague]),
              settings: settings,
              channelId: 8,
              programme: null,
              playing: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Barcelona 1–1 Manchester City'), findsOneWidget);
    expect(find.text('Arsenal 1–1 Ajax'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('a live score switches only to verified alternate channels', (
    tester,
  ) async {
    final noChannel = _fixture('unmapped', 'PSG', 'Monaco');
    final settings = SportsSettings();
    await settings.toggleFollow(other.home!.team);
    await settings.toggleFollow(noChannel.home!.team);
    final service = _TestSportsService(
      [
        watched,
        other,
        noChannel,
      ],
      {
        other.key: [
          const SportsChannelRef(streamId: 8),
          const SportsChannelRef(streamId: 9),
          const SportsChannelRef(streamId: 12),
        ],
      },
    );
    final selections = <(SportsFixture, List<int>)>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LiveFootballScores(
            service: service,
            capability: const SportsCapability(leagues: [_championsLeague]),
            settings: settings,
            channelId: 8,
            programme: null,
            playing: true,
            fixtureKey: watched.key,
            onWatch: (fixture, ids) => selections.add((fixture, ids)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('PSG 1–1 Monaco'));
    expect(selections, isEmpty);
    await tester.tap(find.text('Arsenal 1–1 Ajax'));
    expect(selections.single.$1, other);
    expect(selections.single.$2, [9, 12]);
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}

class _TestSportsService extends SportsService {
  _TestSportsService(this.games, this.schedule) : super(XtreamService());

  final List<SportsFixture> games;
  final Map<String, List<SportsChannelRef>> schedule;

  @override
  Future<List<SportsFixture>> fixtures({
    required SportsCapability capability,
    required List<SportsLeague> leagues,
    required DateTime from,
    required DateTime to,
  }) async => games;

  @override
  Future<Map<String, List<SportsChannelRef>>> channels({
    required SportsCapability capability,
    required List<SportsLeague> leagues,
    required DateTime from,
    required DateTime to,
  }) async => schedule;
}
