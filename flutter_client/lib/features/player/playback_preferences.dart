import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/playback/player_adapter.dart';

const preferEnglishAudio = bool.fromEnvironment('M3U_TV_PREFER_ENGLISH_AUDIO');
const autoSkipIntro = bool.fromEnvironment('M3U_TV_AUTO_SKIP_INTRO');

const preferredAudioLanguageKey = 'preferred_audio_language';
final _dutchSeries = RegExp(
  r'\((?:NL|Netherlands)\)\s*$',
  caseSensitive: false,
);
final _alternateAudio = RegExp(
  r'\b(commentary|commentaar|audio description|audiodescriptie)\b',
  caseSensitive: false,
);

String? preferredAudioLanguageFor(PlayerArgs args) {
  if (args.type != 'vod' && args.type != 'series') return null;
  final language = _languageCode(args.metadata['original_language']);
  final seriesName = args.metadata['series_name'];
  final title = seriesName is String ? seriesName : args.title;
  // The provider's country suffix is more specific than the catalog category:
  // Dutch streaming-service categories include English originals and dubs.
  final dutch =
      args.type == 'series' &&
      (language == 'nld' || (language == null && _dutchSeries.hasMatch(title)));
  return dutch ? 'nld' : 'eng';
}

PlaybackTrack? preferredAudioTrack(
  List<PlaybackTrack> tracks,
  String? language, {
  bool preferSurround = false,
  bool preferPassthrough = false,
  String? currentTrackId,
}) {
  final mainTracks = tracks
      .where(
        (track) =>
            !track.isVisualImpaired && !_alternateAudio.hasMatch(track.label),
      )
      .toList();
  var candidates = language == null
      ? <PlaybackTrack>[]
      : mainTracks.where((track) => _trackLanguage(track) == language).toList();
  if (candidates.isEmpty) {
    if (!preferSurround) return null;
    final current = mainTracks
        .where((track) => track.id == currentTrackId)
        .firstOrNull;
    final currentLanguage = current == null ? null : _trackLanguage(current);
    // Unknown languages must not switch a film into an arbitrary dub.
    if (currentLanguage == null) return current;
    candidates = mainTracks
        .where((track) => _trackLanguage(track) == currentLanguage)
        .toList();
  }
  PlaybackTrack? preferred;
  var bestScore = -1;
  for (final track in candidates) {
    if (!preferSurround) return track;
    final channels = track.channelCount ?? _channelsFromLabel(track.label);
    // Prefer a native 5.1 mix over a wider mix that needs downmixing.
    final layoutScore = channels == 6 ? 7 : channels.clamp(0, 6);
    final passthroughScore =
        preferPassthrough && (track.codec == 'ac3' || track.codec == 'dts')
        ? 1
        : 0;
    final score = layoutScore * 10 + passthroughScore;
    if (score > bestScore) {
      preferred = track;
      bestScore = score;
    }
  }
  return preferred;
}

String? _trackLanguage(PlaybackTrack track) {
  final language = _languageCode(track.language);
  if (language != null) return language;
  // Only infer recognized language names from titles. Generic titles such
  // as "Track 1" and "Track 2" do not prove the tracks share a language.
  final labelLanguage = _languageCode(track.label);
  return labelLanguage == 'eng' || labelLanguage == 'nld'
      ? labelLanguage
      : null;
}

int _channelsFromLabel(String label) {
  final layout = RegExp(r'\b([1-9])\.([01])\b').firstMatch(label);
  if (layout != null) {
    return int.parse(layout[1]!) + int.parse(layout[2]!);
  }
  return RegExp(r'\bstereo\b', caseSensitive: false).hasMatch(label) ? 2 : 0;
}

String? _languageCode(Object? raw) {
  if (raw is! String) return null;
  return switch (raw.trim().toLowerCase().split(RegExp('[^a-z]+')).first) {
    'en' || 'eng' || 'english' => 'eng',
    'nl' || 'nld' || 'dut' || 'dutch' || 'nederlands' => 'nld',
    '' || 'und' || 'unknown' => null,
    final other => other,
  };
}
