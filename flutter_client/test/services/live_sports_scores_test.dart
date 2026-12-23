import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/live_sports_scores.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/services/sports_service.dart';
import 'package:m3u_tv/services/sports_settings.dart';
import 'package:m3u_tv/services/xtream_service.dart';

const _league = SportsLeague(
  id: 'soccer/eng.1',
  name: 'Premier League',
  abbreviation: 'EPL',
  soccerStyle: true,
  isDefault: true,
);
const _capability = SportsCapability(leagues: [_league]);

const _arsenal = SportsTeam(
  leagueId: 'soccer/eng.1',
  id: 'ars',
  displayName: 'Arsenal',
  shortName: 'Arsenal',
  nickname: 'Arsenal',
  abbreviation: 'ARS',
);

const _sportsOne = Channel(id: 1, name: 'Sports 1', streamUrl: 'http://x/1');
const _sportsTwo = Channel(id: 2, name: 'Sports 2', streamUrl: 'http://x/2');
const _sportsThree = Channel(id: 3, name: 'Sports 3', streamUrl: 'http://x/3');

Map<String, Object?> _team(String id) => {
  'id': id,
  'display_name': id.toUpperCase(),
  'abbreviation': id.toUpperCase(),
};

Map<String, Object?> _game(
  String id,
  String home,
  String away, {
  String state = 'live',
  String? homeScore = '1',
}) => {
  'id': id,
  'league_id': 'soccer/eng.1',
  'start': DateTime.now().toUtc().toIso8601String(),
  'state': state,
  'status_detail': "67'",
  'home': {'score': homeScore, 'team': _team(home)},
  'away': {'score': '0', 'team': _team(away)},
};

/// An editor with four live games (one unscored) and one to come. Channel 1
/// shows Chelsea's, channel 2 Arsenal's, and Liverpool's is on a channel
/// this device doesn't have.
/// [fixtures], when set, replaces the games the editor answers with.
Future<(XtreamService, List<String?>)> _editor({
  List<Object?>? Function()? fixtures,
}) async {
  final actions = <String?>[];
  final xtream = XtreamService(
    transport: (request) async {
      actions.add(request.action);
      return switch (request.action) {
        null => {
          'user_info': {'auth': 1, 'status': 'Active'},
          'server_info': {'timezone': 'UTC'},
          'm3u_editor': {
            'version': '0.14.0',
            'features': ['sports'],
          },
        },
        'get_sports_channels' => {
          'channels': {
            'soccer/eng.1:1': [
              {'stream_id': 1, 'program_title': 'Chelsea v Spurs'},
            ],
            'soccer/eng.1:2': [
              {'stream_id': 2, 'program_title': 'Arsenal v Everton'},
            ],
            'soccer/eng.1:3': [
              {'stream_id': 99, 'program_title': 'Liverpool v Leeds'},
            ],
            'soccer/eng.1:4': [
              {'stream_id': 3, 'program_title': 'Arsenal U21'},
            ],
          },
        },
        _ => {
          'fixtures':
              fixtures?.call() ??
              [
                _game('1', 'che', 'tot'),
                _game('2', 'ars', 'eve'),
                _game('3', 'liv', 'lee'),
                _game('4', 'ars', 'ful', homeScore: null),
                _game('5', 'ars', 'new', state: 'scheduled'),
              ],
        },
      };
    },
  );
  await xtream.authenticate(
    const UserCredentials(
      server: 'https://editor.example',
      username: 'user',
      password: 'pass',
    ),
  );
  return (xtream, actions);
}

void main() {
  late List<String?> actions;
  late LiveSportsScores scores;
  // What the editor answers for the day; null is its usual games.
  List<Object?>? answer;

  setUp(() async {
    final db = CatalogDatabase.memory();
    addTearDown(db.close);
    final repository = CatalogRepository(db);
    await repository.replaceItems(
      sourceKey: CatalogRepository.defaultSource,
      kind: kCatalogKindLive,
      items: const [_sportsOne, _sportsTwo, _sportsThree],
    );
    final settings = SportsSettings();
    await settings.toggleFollow(_arsenal);
    final XtreamService xtream;
    answer = null;
    (xtream, actions) = await _editor(fixtures: () => answer);
    scores = LiveSportsScores(
      service: SportsService(xtream),
      repository: repository,
      settings: settings,
      capability: () => _capability,
    );
    addTearDown(scores.dispose);
  });

  test('stays idle until a channel is set', () async {
    await scores.refresh();
    expect(actions.where((action) => action != null), isEmpty);
    expect(scores.current, isNull);
  });

  test("finds the channel's game and the followed teams' others", () async {
    scores.channelId = 1;
    await scores.refresh();

    expect(scores.current?.key, 'soccer/eng.1:1');
    // Liverpool isn't followed, the second Arsenal game has no score yet,
    // and the scheduled one isn't live.
    expect(
      scores.followed.map((game) => (game.fixture.key, game.channel.id)),
      [('soccer/eng.1:2', 2)],
    );
  });

  test('leaves out a followed game already on the channel', () async {
    scores.channelId = 2;
    await scores.refresh();

    expect(scores.current?.key, 'soccer/eng.1:2');
    expect(scores.followed, isEmpty);
  });

  test('clears the scores when the channel goes', () async {
    scores.channelId = 1;
    await scores.refresh();
    var notified = false;
    scores
      ..addListener(() => notified = true)
      ..channelId = null;
    expect(notified, isTrue);
    expect(scores.current, isNull);
    expect(scores.followed, isEmpty);
  });

  test('reuses the channels between score refreshes', () async {
    scores.channelId = 1;
    await scores.refresh();
    await scores.refresh();

    expect(
      actions.where((action) => action == 'get_sports_fixtures'),
      hasLength(greaterThanOrEqualTo(2)),
    );
    expect(
      actions.where((action) => action == 'get_sports_channels'),
      hasLength(1),
    );
  });

  test('keeps the score through an answer missing the game', () async {
    scores.channelId = 1;
    await scores.refresh();
    expect(scores.current?.key, 'soccer/eng.1:1');

    // The editor lists the day as empty while ESPN is unreachable
    answer = const [];
    await scores.refresh();
    expect(scores.current?.key, 'soccer/eng.1:1');
    expect(
      scores.followed.map((game) => game.fixture.key),
      ['soccer/eng.1:2'],
    );

    answer = [_game('1', 'che', 'tot', state: 'finished')];
    await scores.refresh();
    expect(scores.current, isNull);
    expect(scores.followed.map((game) => game.fixture.key), [
      'soccer/eng.1:2',
    ]);
  });
}
