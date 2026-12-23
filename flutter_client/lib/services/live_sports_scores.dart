import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/sports_channel_lookup.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/services/sports_service.dart';
import 'package:m3u_tv/services/sports_settings.dart';

/// A live game a followed team plays, and the channel showing it.
typedef FollowedLiveGame = ({SportsFixture fixture, Channel channel});

/// The live scores the player shows over a live channel: the game the
/// editor's guide places on [channelId], and the other live games of the
/// viewer's followed teams that one of their channels carries.
///
/// Polls only while [channelId] is set, which the player does while it shows
/// a live channel. The editor caches its providers for every client, so this
/// costs it what Home's Sports row does.
class LiveSportsScores extends ChangeNotifier {
  LiveSportsScores({
    required this._service,
    required this._repository,
    required this._settings,
    required this._capability,
  });

  /// How often scores refresh while a game is live, as on the game details
  /// screen.
  static const Duration liveRefreshInterval = Duration(seconds: 30);

  /// How often to look again while nothing is live, as Home's Sports row.
  static const Duration idleRefreshInterval = Duration(minutes: 2);

  /// The most followed games offered at once.
  static const int maxFollowedGames = 3;

  final SportsService _service;
  final CatalogRepository _repository;
  final SportsSettings _settings;
  final SportsCapability? Function() _capability;

  int? _channelId;
  Timer? _timer;
  int _generation = 0;
  bool _disposed = false;

  Map<String, List<SportsChannelMatch>> _matches = const {};
  String? _matchesFor;
  DateTime? _matchesFetchedAt;

  SportsFixture? _current;
  List<FollowedLiveGame> _followed = const [];

  /// The live game on [channelId]; null when the guide places none there.
  SportsFixture? get current => _current;

  /// Other live games of followed teams, each with a channel showing it.
  List<FollowedLiveGame> get followed => _followed;

  /// The live channel playing, or null to stop polling.
  int? get channelId => _channelId;
  set channelId(int? id) {
    if (id == _channelId) return;
    _channelId = id;
    _timer?.cancel();
    final hadScores = _current != null || _followed.isNotEmpty;
    _current = null;
    _followed = const [];
    if (hadScores) notifyListeners();
    if (id != null) unawaited(refresh());
  }

  /// Fetches the scores now. The player calls it through [channelId].
  @visibleForTesting
  Future<void> refresh() async {
    final generation = ++_generation;
    _timer?.cancel();
    final channelId = _channelId;
    final capability = _capability();
    if (channelId == null || capability == null) return;
    final leagues = _settings.enabledLeagues(capability.leagues);
    var anyLive = false;
    try {
      // Home's window, so the editor answers both from the same cache.
      final (:from, :to) = homeSportsWindow(clock.now());
      final fixtures = await _service.fixtures(
        capability: capability,
        leagues: leagues,
        from: from,
        to: to,
      );
      final live = fixtures.where(_isScoredLive).toList();
      if (_stale(generation)) return;
      anyLive = live.isNotEmpty;
      final matchesFor = [
        from.millisecondsSinceEpoch,
        for (final league in leagues) league.id,
      ].join(',');
      final fetchedAt = _matchesFetchedAt;
      if (anyLive &&
          (matchesFor != _matchesFor ||
              fetchedAt == null ||
              clock.now().difference(fetchedAt) >= kSportsChannelsMaxAge)) {
        final matches = await loadSportsChannelMatches(
          service: _service,
          repository: _repository,
          capability: capability,
          leagues: leagues,
          from: from,
          to: to,
        );
        if (_stale(generation)) return;
        _matches = matches;
        _matchesFor = matchesFor;
        _matchesFetchedAt = clock.now();
      }
      _apply(fixtures, live, channelId);
    } on Object catch (error) {
      // Keep the last scores; the next refresh tries again.
      debugPrint('[Sports] live scores refresh failed: $error');
      if (_stale(generation)) return;
      anyLive = _current != null || _followed.isNotEmpty;
    }
    _timer = Timer(
      anyLive ? liveRefreshInterval : idleRefreshInterval,
      () => unawaited(refresh()),
    );
  }

  /// Live with both sides scored: what a score line can show.
  static bool _isScoredLive(SportsFixture fixture) =>
      fixture.state == SportsFixtureState.live &&
      fixture.home?.score != null &&
      fixture.away?.score != null;

  bool _stale(int generation) => _disposed || generation != _generation;

  void _apply(
    List<SportsFixture> fixtures,
    List<SportsFixture> live,
    int channelId,
  ) {
    final followedKeys = _settings.followedTeamKeys;
    // A game missing from the answer hasn't ended: the editor lists a day as
    // empty while its provider is unreachable. Only its own finished or
    // postponed state (or a channel change) takes a score away.
    final listed = {for (final fixture in fixtures) fixture.key};
    bool unlisted(SportsFixture fixture) => !listed.contains(fixture.key);
    bool onChannel(SportsFixture fixture) => (_matches[fixture.key] ?? const [])
        .any((match) => match.channel.id == channelId);
    final here = live.where(onChannel).toList()
      ..sort((a, b) {
        // A channel showing two games at once is most likely showing yours.
        final byFollowed = (b.involves(followedKeys) ? 1 : 0).compareTo(
          a.involves(followedKeys) ? 1 : 0,
        );
        return byFollowed != 0 ? byFollowed : a.start.compareTo(b.start);
      });
    final previous = _current;
    final current =
        here.firstOrNull ??
        (previous != null && unlisted(previous) ? previous : null);
    final followed = <FollowedLiveGame>[
      for (final fixture in live)
        if (fixture.key != current?.key &&
            fixture.involves(followedKeys) &&
            !onChannel(fixture))
          if ((_matches[fixture.key] ?? const []).firstOrNull case final match?)
            (fixture: fixture, channel: match.channel),
      for (final game in _followed)
        if (unlisted(game.fixture) && game.fixture.key != current?.key) game,
    ].take(maxFollowedGames).toList();
    _current = current;
    _followed = followed;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
