import 'dart:async';

import 'package:clock/clock.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/sports_matcher.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/services/sports_service.dart';
import 'package:m3u_tv/services/sports_settings.dart';
import 'package:material_ui/material_ui.dart';

/// A shortcut from Sports is exact. A tune from the guide must name both
/// teams, or have a single match on that channel in the editor's guide.
SportsFixture? currentFootballFixture(
  List<SportsFixture> fixtures, {
  String? key,
  String? programme,
  int? channelId,
  Map<String, List<SportsChannelRef>> channels = const {},
}) {
  final candidates = fixtures.where(
    (fixture) =>
        fixture.league.sport == 'soccer' &&
        fixture.hasTeams &&
        (fixture.state == SportsFixtureState.live ||
            fixture.state == SportsFixtureState.scheduled),
  );
  if (key != null) {
    return candidates.where((fixture) => fixture.key == key).firstOrNull;
  }
  if (programme != null) {
    final title = SportsMatcher.normalize(programme);
    final byTitle = candidates.where((fixture) {
      bool mentions(SportsTeam team) =>
          [
            team.displayName,
            team.shortName,
            team.nickname,
            team.abbreviation,
          ].any(
            (name) =>
                name.trim().length >= 3 &&
                title.contains(SportsMatcher.normalize(name)),
          );
      return mentions(fixture.home!.team) && mentions(fixture.away!.team);
    }).toList();
    if (byTitle.length == 1) return byTitle.single;
    if (byTitle.length > 1) return null;
  }
  final byChannel = candidates
      .where(
        (fixture) =>
            channels[fixture.key]?.any(
              (channel) => channel.streamId == channelId,
            ) ??
            false,
      )
      .toList();
  return byChannel.length == 1 ? byChannel.single : null;
}

/// Different competitions use distinct follow keys for the same club.
List<SportsFixture> otherFollowedFootballScores(
  List<SportsFixture> fixtures,
  SportsFixture current,
  List<FollowedSportsTeam> follows,
) {
  final currentNames = current.displayOrder
      .map((side) => SportsMatcher.normalize(side.team.displayName))
      .toSet();
  final followedKeys = follows.map((team) => team.key).toSet();
  final followedNames = follows
      .map((team) => SportsMatcher.normalize(team.name))
      .toSet();
  final seen = <String>{};
  return [
    for (final fixture in fixtures)
      if (fixture.league.sport == 'soccer' &&
          fixture.state == SportsFixtureState.live &&
          fixture.key != current.key &&
          fixture.home?.score != null &&
          fixture.away?.score != null &&
          !fixture.displayOrder.any(
            (side) => currentNames.contains(
              SportsMatcher.normalize(side.team.displayName),
            ),
          ) &&
          (fixture.involves(followedKeys) ||
              fixture.displayOrder.any(
                (side) => followedNames.contains(
                  SportsMatcher.normalize(side.team.displayName),
                ),
              )) &&
          seen.add(_matchTeams(fixture)))
        fixture,
  ];
}

String _matchTeams(SportsFixture fixture) {
  final teams =
      fixture.displayOrder
          .map((side) => SportsMatcher.normalize(side.team.displayName))
          .toList()
        ..sort();
  return teams.join('|');
}

/// Polls only while playing a recognised match. The editor keeps watching
/// the half after the player closes and sends its normal TV notification.
class LiveFootballScores extends StatefulWidget {
  const LiveFootballScores({
    required this.service,
    required this.capability,
    required this.settings,
    required this.channelId,
    required this.programme,
    required this.playing,
    this.fixtureKey,
    this.onWatch,
    super.key,
  });

  final SportsService service;
  final SportsCapability capability;
  final SportsSettings settings;
  final int? channelId;
  final String? programme;
  final bool playing;
  final String? fixtureKey;
  final void Function(SportsFixture fixture, List<int> channelIds)? onWatch;

  @override
  State<LiveFootballScores> createState() => _LiveFootballScoresState();
}

class _LiveFootballScoresState extends State<LiveFootballScores> {
  static const _refreshInterval = Duration(seconds: 20);
  Timer? _timer;
  int _revision = 0;
  SportsFixture? _current;
  List<SportsFixture> _fixtures = const [];
  Map<String, List<SportsChannelRef>> _channels = const {};
  DateTime? _channelsFetchedAt;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didUpdateWidget(LiveFootballScores oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.channelId != widget.channelId ||
        oldWidget.fixtureKey != widget.fixtureKey ||
        oldWidget.programme != widget.programme ||
        oldWidget.capability != widget.capability) {
      _current = null;
      _fixtures = const [];
      if (oldWidget.capability != widget.capability) {
        _channels = const {};
        _channelsFetchedAt = null;
      }
      _restart();
    } else if (oldWidget.playing != widget.playing) {
      _restart();
    }
  }

  void _restart() {
    _timer?.cancel();
    final revision = ++_revision;
    if (widget.playing) unawaited(_refresh(revision));
  }

  Future<void> _refresh(int revision) async {
    final service = widget.service;
    final capability = widget.capability;
    final leagues = capability.leagues
        .where((league) => league.sport == 'soccer')
        .toList();
    if (leagues.isEmpty) return;
    final from = clock.now().subtract(const Duration(hours: 4));
    final to = clock.now().add(const Duration(minutes: 25));
    final key = widget.fixtureKey ?? _current?.key;
    final programme = widget.programme;
    final channelId = widget.channelId;
    try {
      final fixtures = await service.fixtures(
        capability: capability,
        leagues: leagues,
        from: from,
        to: to,
      );
      if (!mounted || revision != _revision) return;
      var current = currentFootballFixture(
        fixtures,
        key: key,
        programme: programme,
      );
      final needCurrentChannel =
          current == null && key == null && channelId != null;
      final hasOtherScores =
          widget.onWatch != null &&
          current != null &&
          otherFollowedFootballScores(
            fixtures,
            current,
            widget.settings.followedTeams,
          ).isNotEmpty;
      if (fixtures.isNotEmpty && (needCurrentChannel || hasOtherScores)) {
        final now = clock.now().toUtc();
        if (_channelsFetchedAt == null ||
            now.difference(_channelsFetchedAt!) >= const Duration(minutes: 2)) {
          // Share the guide window across viewers and scoreboard refreshes.
          const bucketMs = 5 * 60 * 1000;
          final windowEnd = DateTime.fromMillisecondsSinceEpoch(
            (now.millisecondsSinceEpoch ~/ bucketMs + 1) * bucketMs,
            isUtc: true,
          ).add(const Duration(minutes: 25));
          try {
            final channels = await service.channels(
              capability: capability,
              leagues: leagues,
              from: windowEnd.subtract(const Duration(hours: 5)),
              to: windowEnd,
            );
            if (!mounted || revision != _revision) return;
            _channels = channels;
          } on Object {
            // Text scores can still update if the guide is unavailable.
          }
          if (!mounted || revision != _revision) return;
          _channelsFetchedAt = now;
        }
        current =
            currentFootballFixture(
              fixtures,
              key: key,
              programme: programme,
              channelId: channelId,
              channels: _channels,
            ) ??
            current;
      }
      setState(() {
        _current = current;
        _fixtures = fixtures;
      });
      if (current == null &&
          key != null &&
          fixtures.any(
            (fixture) =>
                fixture.key == key &&
                (fixture.state == SportsFixtureState.finished ||
                    fixture.state == SportsFixtureState.postponed),
          )) {
        return;
      }
      if (current?.state == SportsFixtureState.live) {
        unawaited(
          service.watchHalftime(capability, current!).catchError((Object _) {}),
        );
      }
    } on Object {
      if (!mounted || revision != _revision) return;
      setState(() => _fixtures = const []);
    }
    if (mounted &&
        revision == _revision &&
        (_current != null || widget.fixtureKey != null)) {
      _timer = Timer(_refreshInterval, () => unawaited(_refresh(revision)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    if (!widget.playing ||
        current == null ||
        current.state != SportsFixtureState.live) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final scores = [
          if (current.home?.score != null && current.away?.score != null)
            current,
          ...otherFollowedFootballScores(
            _fixtures,
            current,
            widget.settings.followedTeams,
          ),
        ];
        if (scores.isEmpty) return const SizedBox.shrink();
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final fixture in scores)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _score(
                    context,
                    fixture,
                    isCurrent: fixture.key == current.key,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _score(
    BuildContext context,
    SportsFixture fixture, {
    required bool isCurrent,
  }) {
    final channels = [
      for (final channel
          in _channels[fixture.key] ?? const <SportsChannelRef>[])
        if (channel.streamId != widget.channelId) channel.streamId,
    ];
    final watch = isCurrent ? null : widget.onWatch;
    final canWatch = watch != null && channels.isNotEmpty;
    final l10n = AppLocalizations.of(context);
    return Tooltip(
      message: isCurrent
          ? fixture.statusDetail
          : canWatch
          ? l10n.sportsWatch
          : l10n.sportsNoChannel,
      child: Material(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: canWatch ? () => watch(fixture, channels) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canWatch)
                  const Icon(Icons.play_arrow, size: 15, color: Colors.white),
                Text(
                  '${fixture.home!.team.shortName} ${fixture.home!.score}–${fixture.away!.score} ${fixture.away!.team.shortName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
