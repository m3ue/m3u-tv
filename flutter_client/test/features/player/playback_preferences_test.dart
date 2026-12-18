import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/player/playback_preferences.dart';
import 'package:m3u_tv/features/player/player_skip_segments.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/services/comskip_service.dart';
import 'package:m3u_tv/services/introdb_service.dart';

void main() {
  test('passthrough prefers Dolby/DTS within the same language and layout', () {
    const tracks = [
      PlaybackTrack(
        id: 'aac',
        label: 'English',
        language: 'eng',
        channelCount: 6,
        codec: 'aac',
      ),
      PlaybackTrack(
        id: 'ac3',
        label: 'English Dolby',
        language: 'eng',
        channelCount: 6,
        codec: 'ac3',
      ),
      PlaybackTrack(
        id: 'dts',
        label: 'English DTS',
        language: 'eng',
        channelCount: 6,
        codec: 'dts',
      ),
    ];
    expect(preferredAudioTrack(tracks, 'eng', preferSurround: true)?.id, 'aac');
    expect(
      preferredAudioTrack(
        tracks,
        'eng',
        preferSurround: true,
        preferPassthrough: true,
      )?.id,
      'ac3',
    );
    expect(
      preferredAudioTrack(
        [tracks.first, tracks.last],
        'eng',
        preferSurround: true,
        preferPassthrough: true,
      )?.id,
      'dts',
    );
  });

  test('uses the series language rather than the playlist language', () {
    PlayerArgs args(
      String seriesName, {
      String? language,
      String type = 'series',
    }) => PlayerArgs(
      streamUrl: 'https://example.test/episode.mkv',
      title: 'Episode 3',
      type: type,
      metadata: {'series_name': seriesName, 'original_language': language},
    );

    expect(preferredAudioLanguageFor(args('Die Flodders (2026) (NL)')), 'nld');
    expect(
      preferredAudioLanguageFor(args('Anoniem', language: 'nl-NL')),
      'nld',
    );
    expect(
      preferredAudioLanguageFor(args('Tell Me a Story (2018) (US)')),
      'eng',
    );
    expect(preferredAudioLanguageFor(args('Example', type: 'live')), isNull);
  });

  test('prefers the requested language and ignores commentary tracks', () {
    const tracks = [
      PlaybackTrack(id: '1', label: 'Czech', language: 'ces'),
      PlaybackTrack(id: '2', label: 'English commentary', language: 'eng'),
      PlaybackTrack(id: '3', label: 'English', language: 'en-US'),
      PlaybackTrack(id: '4', label: 'Nederlands', language: 'dut'),
    ];
    expect(preferredAudioTrack(tracks, 'eng')?.id, '3');
    expect(preferredAudioTrack(tracks, 'nld')?.id, '4');
    expect(preferredAudioTrack(tracks, 'fra'), isNull);
    expect(
      preferredAudioTrack(const [
        PlaybackTrack(id: '5', label: 'English (US) 5.1', language: 'und'),
      ], 'eng')?.id,
      '5',
    );
  });

  test('HDMI prefers 5.1 in the requested language over stereo and 7.1', () {
    const tracks = [
      PlaybackTrack(id: 'nl', label: 'Dutch', language: 'nld', channelCount: 6),
      PlaybackTrack(
        id: 'stereo',
        label: 'English',
        language: 'eng',
        channelCount: 2,
      ),
      PlaybackTrack(
        id: 'wide',
        label: 'English',
        language: 'eng',
        channelCount: 8,
      ),
      PlaybackTrack(
        id: 'surround',
        label: 'English',
        language: 'eng',
        channelCount: 6,
      ),
    ];
    expect(preferredAudioTrack(tracks, 'eng')?.id, 'stereo');
    expect(
      preferredAudioTrack(tracks, 'eng', preferSurround: true)?.id,
      'surround',
    );
    expect(preferredAudioTrack(tracks, 'nld', preferSurround: true)?.id, 'nl');
  });

  test(
    'HDMI skips commentary and audio description, even with more channels',
    () {
      const tracks = [
        PlaybackTrack(
          id: 'comment',
          label: 'English commentary 5.1',
          language: 'eng',
        ),
        PlaybackTrack(
          id: 'description',
          label: 'English',
          language: 'eng',
          channelCount: 8,
          isVisualImpaired: true,
        ),
        PlaybackTrack(
          id: 'main',
          label: 'English',
          language: 'eng',
          channelCount: 2,
        ),
      ];
      expect(
        preferredAudioTrack(tracks, 'eng', preferSurround: true)?.id,
        'main',
      );
    },
  );

  test(
    'HDMI preserves the playing language when the preferred dub is absent',
    () {
      const tracks = [
        PlaybackTrack(
          id: 'de-surround',
          label: 'German',
          language: 'deu',
          channelCount: 6,
        ),
        PlaybackTrack(
          id: 'fr-stereo',
          label: 'French',
          language: 'fra',
          channelCount: 2,
        ),
        PlaybackTrack(
          id: 'fr-surround',
          label: 'French',
          language: 'fra',
          channelCount: 6,
        ),
      ];
      expect(
        preferredAudioTrack(
          tracks,
          'eng',
          preferSurround: true,
          currentTrackId: 'fr-stereo',
        )?.id,
        'fr-surround',
      );
      expect(
        preferredAudioTrack(
          tracks,
          null,
          preferSurround: true,
          currentTrackId: 'fr-stereo',
        )?.id,
        'fr-surround',
      );
      expect(preferredAudioTrack(tracks, 'eng', preferSurround: true), isNull);
    },
  );

  test('HDMI reads legacy labels but trusts an explicit channel count', () {
    const tracks = [
      PlaybackTrack(
        id: 'mislabelled',
        label: 'English 5.1',
        language: 'eng',
        channelCount: 2,
      ),
      PlaybackTrack(id: 'wide', label: 'English 7.1', language: 'eng'),
      PlaybackTrack(id: 'surround', label: 'English 5.1', language: 'eng'),
    ];
    expect(
      preferredAudioTrack(tracks, 'eng', preferSurround: true)?.id,
      'surround',
    );
    expect(
      preferredAudioTrack(
        tracks.sublist(0, 2),
        'eng',
        preferSurround: true,
      )?.id,
      'wide',
    );
  });

  test('HDMI keeps unknown-language and stereo-only main tracks', () {
    const tracks = [
      PlaybackTrack(id: 'main', label: 'Track 1', channelCount: 2),
      PlaybackTrack(id: 'other', label: 'Track 2', channelCount: 6),
    ];
    expect(
      preferredAudioTrack(
        tracks,
        null,
        preferSurround: true,
        currentTrackId: 'main',
      )?.id,
      'main',
    );
    expect(
      preferredAudioTrack(
        const [
          PlaybackTrack(
            id: 'stereo',
            label: 'English',
            language: 'eng',
            channelCount: 2,
          ),
        ],
        'eng',
        preferSurround: true,
      )?.id,
      'stereo',
    );
  });

  test('skips an intro once when playing and leaves credits manual', () async {
    var position = const Duration(seconds: 3);
    var playing = false;
    final seeks = <Duration>[];
    final skips = PlayerSkipSegments(
      position: () => position,
      duration: () => const Duration(seconds: 45),
      bumpPosition: (_) {},
      seek: (target) async => seeks.add(target),
      comskipService: ComskipService(),
      autoSkipEnabled: () => false,
      introDbEnabled: () => true,
      canAutoSkipIntro: () => playing,
      introDbService: _TestIntroDbService(),
    );
    addTearDown(skips.dispose);
    await skips.loadIntroDb(
      const PlayerArgs(
        streamUrl: 'https://example.test/episode.mkv',
        title: 'Episode 3',
        type: 'series',
        seasonNumber: 1,
        metadata: {'tmdb_id': 1100, 'episode_number': 3},
      ),
      isCurrent: () => true,
    );

    skips.check();
    expect(seeks, isEmpty);
    expect(skips.introDbMatchedKind, IntroDbSegmentKind.intro);

    playing = true;
    skips
      ..check()
      ..check();
    expect(seeks, [const Duration(seconds: 8)]);
    expect(skips.introDbMatchedKind, isNull);

    position = const Duration(seconds: 9);
    skips.check();
    position = const Duration(seconds: 3);
    skips.check();
    expect(seeks, hasLength(1));
    expect(skips.introDbMatchedKind, IntroDbSegmentKind.intro);

    position = const Duration(seconds: 40);
    skips.check();
    expect(seeks, hasLength(1));
    expect(skips.introDbMatchedKind, IntroDbSegmentKind.credits);
  });

  test('skips movie credits once and preserves a post-credits scene', () async {
    var position = const Duration(seconds: 39);
    var playing = false;
    final seeks = <Duration>[];
    final skips = PlayerSkipSegments(
      position: () => position,
      duration: () => const Duration(seconds: 60),
      bumpPosition: (_) {},
      seek: (target) async => seeks.add(target),
      comskipService: ComskipService(),
      autoSkipEnabled: () => false,
      introDbEnabled: () => true,
      canAutoSkipCredits: () => playing,
      introDbService: _TestIntroDbService(creditsEndMs: 48000),
    );
    addTearDown(skips.dispose);
    await skips.loadIntroDb(
      const PlayerArgs(
        streamUrl: 'https://example.test/movie.mkv',
        title: 'Movie',
        type: 'vod',
        metadata: {'tmdb_id': 50},
      ),
      isCurrent: () => true,
    );

    skips.check();
    expect(seeks, isEmpty);
    playing = true;
    skips.check();
    expect(seeks, [const Duration(seconds: 48)]);
    position = const Duration(seconds: 49);
    skips.check();
    position = const Duration(seconds: 40);
    skips.check();
    expect(seeks, hasLength(1));
    expect(skips.introDbMatchedKind, IntroDbSegmentKind.credits);
  });
}

class _TestIntroDbService extends IntroDbService {
  _TestIntroDbService({this.creditsEndMs});

  final int? creditsEndMs;

  @override
  Future<IntroDbSegments?> getSegments({
    int? tmdbId,
    String? imdbId,
    required bool isSeries,
    int? season,
    int? episode,
  }) async => IntroDbSegments(
    intro: const IntroDbSegment(startMs: 2000, endMs: 8000),
    credits: IntroDbSegment(startMs: 38000, endMs: creditsEndMs),
  );
}
