import 'package:m3u_tv/features/sports/sports_fixture_card.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/live_sports_scores.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

/// "ARS 2 - 1 CHE", in [fixture]'s display order; null until both sides
/// have a score.
String? sportsScoreLabel(AppLocalizations l10n, SportsFixture fixture) {
  final sides = fixture.displayOrder;
  if (sides.length != 2) return null;
  final [first, second] = sides;
  final firstScore = first.score;
  final secondScore = second.score;
  if (firstScore == null || secondScore == null) return null;
  return l10n.playerSportsScore(
    _teamLabel(first.team),
    firstScore,
    secondScore,
    _teamLabel(second.team),
  );
}

String _teamLabel(SportsTeam team) =>
    team.abbreviation.isNotEmpty ? team.abbreviation : team.shortName;

/// The live score of the game on the playing channel, for the live info
/// card: both crests around the score, then the game clock.
class LiveSportsScoreLine extends StatelessWidget {
  const LiveSportsScoreLine({super.key, required this.fixture});

  final SportsFixture fixture;

  @override
  Widget build(BuildContext context) {
    final label = sportsScoreLabel(AppLocalizations.of(context), fixture);
    if (label == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final sides = fixture.displayOrder;
    final crest = 20 * scale;
    return Row(
      children: [
        SportsTeamLogo(url: sides.first.team.logoUrl, size: crest),
        SizedBox(width: 6 * scale),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(width: 6 * scale),
        SportsTeamLogo(url: sides.last.team.logoUrl, size: crest),
        SizedBox(width: 10 * scale),
        Flexible(
          child: SportsFixtureStatus(
            fixture: fixture,
            showLeague: false,
            inline: true,
          ),
        ),
      ],
    );
  }
}

/// The other live games of the viewer's followed teams, above the player's
/// controls: selecting one switches to its channel.
class FollowedLiveGamesRow extends StatelessWidget {
  const FollowedLiveGamesRow({
    super.key,
    required this.games,
    required this.onSelect,
  });

  final List<FollowedLiveGame> games;
  final ValueChanged<Channel> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final buttons = [
      for (final game in games)
        if (sportsScoreLabel(l10n, game.fixture) case final label?)
          AppButton(
            icon: Icons.live_tv,
            label: label,
            onPressed: () => onSelect(game.channel),
          ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 8 * scale, runSpacing: 8 * scale, children: buttons);
  }
}
