// ignore_for_file: sort_constructors_first

import 'package:m3u_tv/shared/formatters.dart';

enum ContentType { live, vod, episode, aiostreams, dvrRecording }

final RegExp _schemePattern = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]*://');

/// Strips trailing slashes and, if [server] has no explicit URI scheme
/// (e.g. a bare `192.168.1.10:8080` typed on a TV remote), prefixes it with
/// `http://` so it can be parsed as an absolute URI downstream.
String normalizeServerUrl(String server) {
  final trimmed = server.trim().replaceAll(RegExp(r'/+$'), '');
  if (trimmed.isEmpty || _schemePattern.hasMatch(trimmed)) return trimmed;
  return 'http://$trimmed';
}

class UserCredentials {
  const UserCredentials({
    required this.server,
    required this.username,
    required this.password,
  });

  final String server;
  final String username;
  final String password;

  UserCredentials normalized() {
    final normalizedServer = normalizeServerUrl(server);
    if (normalizedServer == server) return this;
    return UserCredentials(
      server: normalizedServer,
      username: username,
      password: password,
    );
  }
}

class Category {
  const Category({required this.id, required this.name, this.parentId = 0});

  final String id;
  final String name;
  final int parentId;

  factory Category.fromXtream(Map<String, Object?> json) => Category(
    id: '${json['category_id'] ?? ''}',
    name: '${json['category_name'] ?? ''}',
    parentId: _asInt(json['parent_id']),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Category &&
          id == other.id &&
          name == other.name &&
          parentId == other.parentId;

  @override
  int get hashCode => Object.hash(id, name, parentId);

  @override
  String toString() => 'Category(id: $id, name: $name)';
}

class Channel {
  const Channel({
    required this.id,
    required this.name,
    required this.streamUrl,
    this.logoUrl,
    this.categoryId,
    this.groupTitle,
    this.epgChannelId,
    this.tvgName,
    this.headers = const {},
    this.catchupSupported = false,
    this.catchupDays,
    this.catchupSource,
    this.channelNumber,
  });

  final int id;
  final String name;
  final String streamUrl;
  final String? logoUrl;
  final String? categoryId;
  final String? groupTitle;
  final String? epgChannelId;
  final String? tvgName;
  final Map<String, String> headers;
  final bool catchupSupported;
  final int? catchupDays;
  final String? catchupSource;

  /// The provider's channel number (Xtream `num`), e.g. for remote-control
  /// direct entry or a "Channel Number" sort. Distinct from [id]
  /// (`stream_id`) - providers commonly renumber channels independently of
  /// their internal stream id, and can leave this unset or `0` entirely.
  final int? channelNumber;

  factory Channel.fromXtream(Map<String, Object?> json, String streamUrl) {
    final catchupSource = _asNullableString(json['catchup_source']);
    final catchupDays = _asIntOrNull(
      json['tv_archive_duration'] ??
          json['catchup_days'] ??
          json['catchup-days'],
    );
    final catchupType = _asNullableString(json['catchup']);
    final hasCatchupType = catchupType != null && catchupType != '0';
    final catchupSupported =
        _asBool(json['tv_archive']) || hasCatchupType || catchupSource != null;
    return Channel(
      id: _asInt(json['stream_id']),
      name: '${json['name'] ?? ''}',
      streamUrl: streamUrl,
      logoUrl: _asNullableString(json['stream_icon']),
      categoryId: _asNullableString(json['category_id']),
      epgChannelId: _asNullableString(json['epg_channel_id']),
      catchupSupported: catchupSupported,
      catchupDays: catchupDays,
      catchupSource: catchupSource,
      channelNumber: _asIntOrNull(json['num']),
    );
  }
}

class VodItem {
  const VodItem({
    required this.id,
    required this.name,
    required this.streamUrl,
    required this.containerExtension,
    this.logoUrl,
    this.categoryId,
    this.categoryIds = const [],
    this.rating,
    this.year,
    this.addedAt,
  });

  final int id;
  final String name;
  final String streamUrl;
  final String containerExtension;
  final String? logoUrl;
  final String? categoryId;

  /// Extra category memberships from the Xtream `category_ids` array.
  /// m3u-editor's dynamic TMDB categories (Trending, Top Genre, …) overlap
  /// the regular group, so an item can belong to several categories at once
  /// while [categoryId] stays the primary group.
  final List<String> categoryIds;

  final double? rating;

  /// Four-digit release year from m3u-editor's `get_vod_streams` `year` field
  /// (emitted as an int by `VodFileNameService::resolveMovieYearAsInt`).
  final String? year;

  /// When the title was added to the provider's catalog, as Unix seconds
  /// (Xtream `added`). Drives the "Recently Added" sort.
  final int? addedAt;

  factory VodItem.fromXtream(Map<String, Object?> json, String streamUrl) =>
      VodItem(
        id: _asInt(json['stream_id']),
        name: '${json['name'] ?? ''}',
        streamUrl: streamUrl,
        containerExtension: '${json['container_extension'] ?? 'mp4'}',
        logoUrl: _asNullableString(json['stream_icon']),
        categoryId: _asNullableString(json['category_id']),
        categoryIds: _asStringList(json['category_ids']),
        rating: _asDoubleOrNull(json['rating']),
        year: _yearString(json['year']),
        addedAt: _epochSeconds(json['added']),
      );
}

class VodInfo {
  const VodInfo({
    required this.id,
    required this.name,
    this.plot,
    this.genre,
    this.director,
    this.cast,
    this.richCast,
    this.releaseDate,
    this.year,
    this.duration,
    this.rating,
    this.contentRating,
    this.coverUrl,
    this.backdropUrl,
    this.clearLogoUrl,
    this.containerExtension,
    this.tmdbId,
    this.imdbId,
    this.edlUrl,
    this.related,
    this.trailerUrl,
    this.recordedAt,
    this.recordedChannelName,
    this.isDvrRecording = false,
    this.dvrUuid,
  });

  final int id;
  final String name;
  final String? plot;
  final String? genre;
  final String? director;
  final String? cast;
  final List<CastMember>? richCast;
  final String? releaseDate;
  final String? year;
  final String? duration;
  final double? rating;

  /// Content rating / certification (e.g. "PG-13"). m3u-editor sends the
  /// provider's value with TMDB's US certification as the fallback in
  /// `mpaa_rating`; other Xtream panels often only fill `age`.
  final String? contentRating;
  final String? coverUrl;
  final String? backdropUrl;

  /// TMDB recommendations already in the user's library. Rendered as the
  /// "Related" row below the cast row.
  final List<RelatedItem>? related;

  /// Transparent title logo (clearlogo). m3u-editor emits this as a `clearlogo`
  /// wire key in `get_vod_info`, distinct from the poster `cover_big`.
  final String? clearLogoUrl;
  final String? containerExtension;
  final int? tmdbId;

  /// From `get_vod_info`. Older editors don't send it.
  final String? imdbId;
  final String? edlUrl;

  /// YouTube trailer watch URL (`youtube_trailer`), opened externally - see
  /// `openTrailer`.
  final String? trailerUrl;

  /// When and from which channel a DVR recording in the library was made
  /// (`dvr_recorded_at` / `dvr_channel_name`). Null for ordinary movies.
  final DateTime? recordedAt;
  final String? recordedChannelName;

  /// Added to the library from a DVR recording (`dvr_recording`), sent for
  /// every viewer even when [recordedAt] is withheld.
  final bool isDvrRecording;

  /// The DVR recording behind this movie (`dvr_uuid`), present only for the
  /// viewer who may manage it (e.g. delete it).
  final String? dvrUuid;

  factory VodInfo.fromXtream(Map<String, Object?> json) {
    final info = _asMap(json['info']);
    final movieData = _asMap(json['movie_data']);

    Object? pick(List<String> keys) {
      for (final source in [info, movieData, json]) {
        for (final key in keys) {
          if (source.containsKey(key)) return source[key];
        }
      }
      return null;
    }

    final releaseDate = _asNullableString(
      pick(['release_date', 'releasedate', 'releaseDate']),
    );
    final year =
        _asNullableString(pick(['year'])) ?? _yearFromDate(releaseDate);

    return VodInfo(
      id: _asInt(pick(['stream_id', 'vod_id', 'id'])),
      name: _asNullableString(pick(['name', 'title'])) ?? '',
      plot: _asNullableString(pick(['plot', 'description', 'desc'])),
      genre: _asNullableString(pick(['genre'])),
      director: _asNullableString(pick(['director'])),
      cast: _asNullableString(pick(['cast', 'actors'])),
      richCast: _parseCastList(pick(['cast_list'])),
      releaseDate: releaseDate,
      year: year,
      duration: _durationText(
        pick([
          'duration',
          'duration_secs',
          'duration_seconds',
          'episode_run_time',
        ]),
      ),
      rating: _asDoubleOrNull(info['rating']),
      contentRating: _contentRating([info['mpaa_rating'], info['age']]),
      coverUrl: _asNullableString(
        pick(['cover_big', 'movie_image', 'stream_icon', 'cover']),
      ),
      backdropUrl: _asNullableString(_firstListItem(info['backdrop_path'])),
      clearLogoUrl: _asNullableString(pick(['clearlogo'])),
      containerExtension: _asNullableString(
        pick(['container_extension', 'containerExtension']),
      ),
      tmdbId: _asIntOrNull(pick(['tmdb_id', 'tmdb'])),
      imdbId: _asNullableString(pick(['imdb_id', 'imdb'])),
      edlUrl: _asNullableString(pick(['edl_url'])),
      related: _parseRelatedList(pick(['related'])),
      trailerUrl: _youtubeTrailerUrl(pick(['youtube_trailer'])),
      recordedAt: _asDateTimeOrNull(pick(['dvr_recorded_at'])),
      recordedChannelName: _asNullableString(pick(['dvr_channel_name'])),
      isDvrRecording:
          _asBool(pick(['dvr_recording'])) || pick(['dvr_recorded_at']) != null,
      dvrUuid: _asNullableString(pick(['dvr_uuid'])),
    );
  }
}

/// A single cast member on a VOD movie or series.
///
/// Mirrors m3u-editor's `cast_list` payload emitted by `get_vod_info` /
/// `get_series_info` when the server can resolve a TMDB id for the title.
/// Shape: `{id?: int, name: String, character?: String, photo?: String}`.
///
/// `cast_list` is a separate wire key from the existing string `cast`
/// (comma-joined names). Keeping the keys distinct preserves backward
/// compatibility for old m3u-tv clients that read `cast` via
/// `_asNullableString(...)` - see plan `.omo/plans/cast-rich.md`.
class CastMember {
  const CastMember({
    required this.name,
    this.id,
    this.character,
    this.photo,
  });

  final String name;
  final int? id;
  final String? character;
  final String? photo;

  /// A static method rather than a `factory` because it returns null for
  /// a malformed or nameless entry instead of throwing - callers filter
  /// those out with `whereType<CastMember>()`.
  static CastMember? fromXtream(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    final rawName = _asNullableString(map['name']);
    final trimmedName = rawName?.trim();
    if (trimmedName == null || trimmedName.isEmpty) return null;
    return CastMember(
      id: _asIntOrNull(map['id']),
      name: trimmedName,
      character: _asNullableString(map['character']),
      photo: _asNullableString(map['photo']),
    );
  }
}

List<CastMember>? _parseCastList(Object? raw) {
  if (raw is! List) return null;
  final parsed = raw
      .whereType<Map<Object?, Object?>>()
      .map(CastMember.fromXtream)
      .whereType<CastMember>()
      .toList(growable: false);
  return parsed.isEmpty ? null : parsed;
}

/// A recommended title shown in the "Related" row below the cast row on a
/// VOD/series detail screen.
///
/// Two wire shapes carry this, both keyed on m3u-editor's TMDB
/// recommendations filtered down to titles already in the user's library:
///  * Xtream `get_vod_info` / `get_series_info` `related`: `{type, id, name,
///    cover, tmdb_id?}`, where `id` is the library's own Channel/Series id -
///    exactly what VodDetailsScreen/SeriesDetailsScreen already navigate
///    with. See [fromXtream].
///  * AIOStreams meta `related`: `{id, type, name, poster}`, where `id` is a
///    Stremio-style `tmdb:{id}` string - exactly what AIOStreamsDetailScreen
///    already navigates with. See [fromAiostreams].
///
/// [id] is kept opaque here; the caller (not this class) knows which
/// navigation scheme applies to it.
class RelatedItem {
  const RelatedItem({
    required this.id,
    required this.type,
    required this.title,
    this.posterUrl,
  });

  final String id;

  /// `"movie"` or `"series"`.
  final String type;
  final String title;
  final String? posterUrl;

  bool get isSeries => type == 'series';

  /// Xtream `related` entry: `{type, id, name, cover}`.
  static RelatedItem? fromXtream(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    final id = _asIntOrNull(map['id']);
    final type = _asNullableString(map['type']);
    final title = _asNullableString(map['name'])?.trim();
    if (id == null || type == null || title == null || title.isEmpty) {
      return null;
    }
    return RelatedItem(
      id: '$id',
      type: type,
      title: title,
      posterUrl: _asNullableString(map['cover']),
    );
  }

  /// AIOStreams `related` entry: `{id, type, name, poster}`. `id` is already
  /// the Stremio-style `tmdb:{id}` string other AIOStreams items use.
  static RelatedItem? fromAiostreams(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    final id = _asNullableString(map['id']);
    final type = _asNullableString(map['type']);
    final title = _asNullableString(map['name'])?.trim();
    if (id == null ||
        id.isEmpty ||
        title == null ||
        title.isEmpty ||
        (type != 'movie' && type != 'series')) {
      return null;
    }
    return RelatedItem(
      id: id,
      type: type!,
      title: title,
      posterUrl: _asNullableString(map['poster']),
    );
  }
}

List<RelatedItem>? _parseRelatedList(Object? raw) {
  if (raw is! List) return null;
  final parsed = raw
      .whereType<Map<Object?, Object?>>()
      .map(RelatedItem.fromXtream)
      .whereType<RelatedItem>()
      .toList(growable: false);
  return parsed.isEmpty ? null : parsed;
}

/// The `person` object in m3u-editor's `get_actor_filmography` response:
/// `{name, photo?, bio?}`.
class PersonDetails {
  const PersonDetails({required this.name, this.photo, this.bio});

  final String name;
  final String? photo;
  final String? bio;

  static PersonDetails? fromXtream(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    final name = _asNullableString(map['name'])?.trim();
    if (name == null || name.isEmpty) return null;
    return PersonDetails(
      name: name,
      photo: _asNullableString(map['photo']),
      bio: _asNullableString(map['bio']),
    );
  }
}

/// A single entry in an actor's filmography, from m3u-editor's
/// `get_actor_filmography` `credits` list: `{tmdb_id, title, media_type,
/// character?, year?, poster_url?, in_library, local_id?}`.
///
/// `inLibrary`/`localId` tell the client whether this credit already exists
/// as a VOD/Series item in the current playlist - when true, `localId` is
/// that item's id and can be navigated to directly without another lookup.
class FilmographyCredit {
  const FilmographyCredit({
    required this.tmdbId,
    required this.title,
    required this.mediaType,
    this.character,
    this.year,
    this.posterUrl,
    this.inLibrary = false,
    this.localId,
  });

  final int tmdbId;
  final String title;

  /// `"movie"` or `"tv"`.
  final String mediaType;
  final String? character;
  final String? year;
  final String? posterUrl;
  final bool inLibrary;
  final int? localId;

  bool get isSeries => mediaType == 'tv';

  static FilmographyCredit? fromXtream(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    final tmdbId = _asIntOrNull(map['tmdb_id']);
    final title = _asNullableString(map['title'])?.trim();
    if (tmdbId == null || title == null || title.isEmpty) return null;
    return FilmographyCredit(
      tmdbId: tmdbId,
      title: title,
      mediaType: _asNullableString(map['media_type']) ?? 'movie',
      character: _asNullableString(map['character']),
      year: _asNullableString(map['year']),
      posterUrl: _asNullableString(map['poster_url']),
      inLibrary: map['in_library'] == true,
      localId: _asIntOrNull(map['local_id']),
    );
  }
}

List<FilmographyCredit> _parseFilmographyCreditList(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<Object?, Object?>>()
      .map(FilmographyCredit.fromXtream)
      .whereType<FilmographyCredit>()
      .toList(growable: false);
}

/// m3u-editor's `get_actor_filmography` response: the actor's TMDB details
/// plus their filmography credits, annotated with local-library presence.
class ActorFilmography {
  const ActorFilmography({required this.credits, this.person});

  final PersonDetails? person;
  final List<FilmographyCredit> credits;

  static ActorFilmography? fromXtream(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    return ActorFilmography(
      person: PersonDetails.fromXtream(map['person']),
      credits: _parseFilmographyCreditList(map['credits']),
    );
  }
}

class Series {
  const Series({
    required this.id,
    required this.name,
    this.coverUrl,
    this.backdropUrl,
    this.clearLogoUrl,
    this.categoryId,
    this.categoryIds = const [],
    this.plot,
    this.rating,
    this.contentRating,
    this.tmdbId,
    this.imdbId,
    this.richCast,
    this.year,
    this.genre,
    this.episodeRunTime,
    this.related,
    this.trailerUrl,
    this.lastModifiedAt,
  });

  final int id;
  final String name;
  final String? coverUrl;
  final String? backdropUrl;

  /// Transparent title logo (clearlogo). m3u-editor emits this as a `clearlogo`
  /// wire key on `get_series` rows and in `get_series_info`, distinct from the
  /// poster `cover`.
  final String? clearLogoUrl;
  final String? categoryId;

  /// Extra category memberships from the Xtream `category_ids` array - see
  /// [VodItem.categoryIds].
  final List<String> categoryIds;

  final String? plot;
  final double? rating;

  /// Content rating (e.g. "TV-MA"), from the same `mpaa_rating` wire key
  /// m3u-editor uses for movies - see [VodInfo.contentRating].
  final String? contentRating;
  final int? tmdbId;

  /// From `get_series_info` only, not stored in the catalog. Older editors
  /// don't send it.
  final String? imdbId;
  final List<CastMember>? richCast;

  /// Four-digit release year, derived from m3u-editor's `get_series`
  /// `releaseDate` field (a date string) or a bare `year` when present.
  final String? year;

  final String? genre;

  /// Typical episode length, from the `episode_run_time` wire key (minutes;
  /// the editor sends "0" when unknown).
  final int? episodeRunTime;

  /// TMDB recommendations already in the user's library. Rendered as the
  /// "Related" row below the cast row.
  final List<RelatedItem>? related;

  /// YouTube trailer watch URL (`youtube_trailer`) for the show as a whole.
  /// [Season.trailerUrl] takes precedence on the detail page when present.
  final String? trailerUrl;

  /// When the show last changed upstream (typically a new episode), as Unix
  /// seconds (Xtream `last_modified`). Drives the "Recently Updated" sort.
  final int? lastModifiedAt;

  factory Series.fromXtream(Map<String, Object?> json) => Series(
    id: _asInt(json['series_id']),
    name: '${json['name'] ?? ''}',
    coverUrl: _asNullableString(json['cover']),
    backdropUrl: _asNullableString(_firstListItem(json['backdrop_path'])),
    clearLogoUrl: _asNullableString(json['clearlogo']),
    categoryId: _asNullableString(json['category_id']),
    categoryIds: _asStringList(json['category_ids']),
    plot: _asNullableString(json['plot']),
    rating: _asDoubleOrNull(json['rating'] ?? json['rating_5based']),
    contentRating: _contentRating([json['mpaa_rating'], json['age']]),
    tmdbId: _asIntOrNull(json['tmdb_id'] ?? json['tmdb']),
    imdbId: _asNullableString(json['imdb_id']),
    richCast: _parseCastList(json['cast_list']),
    year: _yearString(
      json['releaseDate'] ?? json['release_date'] ?? json['year'],
    ),
    genre: nullIfBlank(_asNullableString(json['genre'])),
    episodeRunTime: switch (_asIntOrNull(json['episode_run_time'])) {
      final minutes? when minutes > 0 => minutes,
      _ => null,
    },
    related: _parseRelatedList(json['related']),
    trailerUrl: _youtubeTrailerUrl(json['youtube_trailer']),
    lastModifiedAt: _epochSeconds(json['last_modified']),
  );
}

class Season {
  const Season({
    required this.number,
    required this.name,
    this.episodeCount = 0,
    this.coverUrl,
    this.overview,
    this.releaseDate,
    this.trailerUrl,
  });

  final int number;
  final String name;
  final int episodeCount;

  /// Season-specific poster, when the provider supplies one. Falls back to the
  /// series cover at the call site.
  final String? coverUrl;

  /// Season-specific synopsis; falls back to the series plot at the call site.
  final String? overview;
  final String? releaseDate;

  /// Season-specific YouTube trailer watch URL (`youtube_trailer`), from
  /// m3u-editor's TMDB season fetch.
  final String? trailerUrl;

  factory Season.fromXtream(Map<String, Object?> json) {
    final number = _asInt(json['season_number']);
    return Season(
      number: number,
      name: '${json['name'] ?? 'Season $number'}',
      episodeCount: _asInt(json['episode_count']),
      coverUrl: _asNullableString(
        json['cover_big'] ?? json['cover'] ?? json['cover_tmdb'],
      ),
      overview: _asNullableString(json['overview']),
      releaseDate: _asNullableString(
        json['releaseDate'] ?? json['air_date'],
      ),
      trailerUrl: _youtubeTrailerUrl(json['youtube_trailer']),
    );
  }
}

class Episode {
  const Episode({
    required this.id,
    required this.episodeNumber,
    required this.title,
    required this.containerExtension,
    required this.seasonNumber,
    this.plot,
    this.thumbnailUrl,
    this.rating,
    this.duration,
    this.releaseDate,
    this.streamUrl,
    this.edlUrl,
    this.isDvrRecording = false,
    this.dvrUuid,
  });

  final String id;
  final int episodeNumber;
  final String title;
  final String containerExtension;
  final int seasonNumber;
  final String? plot;
  final String? thumbnailUrl;
  final double? rating;
  final String? duration;
  final String? releaseDate;
  final String? streamUrl;
  final String? edlUrl;

  /// Added to the library from a DVR recording (`dvr_recording`).
  final bool isDvrRecording;

  /// The DVR recording behind this episode (`dvr_uuid`), present only for the
  /// viewer who may manage it (e.g. delete it).
  final String? dvrUuid;

  factory Episode.fromXtream(Map<String, Object?> json, {String? streamUrl}) {
    final info =
        (json['info'] as Map?)?.cast<String, Object?>() ??
        const <String, Object?>{};
    Object? pick(List<String> keys) {
      for (final k in keys) {
        final v = info[k] ?? json[k];
        if (v != null && v != '') return v;
      }
      return null;
    }

    return Episode(
      id: '${json['id'] ?? ''}',
      episodeNumber: _asInt(json['episode_num']),
      title: '${json['title'] ?? ''}',
      containerExtension: '${json['container_extension'] ?? 'mp4'}',
      seasonNumber: _asInt(json['season'] ?? info['season']),
      plot: _asNullableString(pick(['plot', 'description', 'desc'])),
      thumbnailUrl: _asNullableString(
        pick(['movie_image', 'cover_big', 'cover', 'thumbnail']),
      ),
      rating: _asDoubleOrNull(pick(['rating'])),
      duration: _durationText(
        pick(['duration', 'duration_secs', 'duration_seconds']),
      ),
      releaseDate: _asNullableString(
        pick(['release_date', 'releasedate', 'air_date']),
      ),
      streamUrl: streamUrl,
      edlUrl: _asNullableString(pick(['edl_url'])),
      isDvrRecording: _asBool(json['dvr_recording']),
      dvrUuid: _asNullableString(json['dvr_uuid']),
    );
  }
}

class SeriesInfo {
  const SeriesInfo({
    required this.series,
    required this.seasons,
    required this.episodesBySeason,
    this.isDvrRecording = false,
  });

  final Series series;
  final List<Season> seasons;
  final Map<int, List<Episode>> episodesBySeason;

  /// A series the DVR created from recordings (`dvr_recording`). Kept here
  /// rather than on [Series], which the catalog stores.
  final bool isDvrRecording;
}

enum DvrRecordingStatus {
  scheduled,
  recording,
  postProcessing,
  completed,
  failed,
  cancelled,
  // Not a real server-side recording status - only ever seen on a `dvr.status`
  // push signalling the recording was deleted. See _onDvrStatusPush, which
  // removes the recording locally instead of rendering this state.
  deleted,
  unknown,
}

DvrRecordingStatus dvrRecordingStatusFromWire(String value) {
  return switch (value.trim().toLowerCase()) {
    'scheduled' => DvrRecordingStatus.scheduled,
    'recording' ||
    'in_progress' ||
    'in-progress' => DvrRecordingStatus.recording,
    'post_processing' ||
    'post-processing' ||
    'postprocessing' => DvrRecordingStatus.postProcessing,
    'completed' || 'complete' => DvrRecordingStatus.completed,
    'failed' || 'error' => DvrRecordingStatus.failed,
    'cancelled' || 'canceled' => DvrRecordingStatus.cancelled,
    'deleted' => DvrRecordingStatus.deleted,
    _ => DvrRecordingStatus.unknown,
  };
}

/// The `status` filter value m3u-editor's `get_dvr_recordings` accepts, or
/// null for the local-only states the server has no filter for. The enum
/// names don't match the wire (`postProcessing` vs `post_processing`), and an
/// unrecognised filter makes the server return every status.
String? dvrRecordingStatusToWire(DvrRecordingStatus status) {
  return switch (status) {
    DvrRecordingStatus.scheduled => 'scheduled',
    DvrRecordingStatus.recording => 'recording',
    DvrRecordingStatus.postProcessing => 'post_processing',
    DvrRecordingStatus.completed => 'completed',
    DvrRecordingStatus.failed => 'failed',
    DvrRecordingStatus.cancelled => 'cancelled',
    DvrRecordingStatus.deleted || DvrRecordingStatus.unknown => null,
  };
}

/// How the last full load of the DVR library went, so the Recordings screen
/// can tell "nothing recorded" apart from "couldn't load".
enum DvrRecordingsLoadState {
  /// No load has finished yet for this playlist.
  notLoaded,

  /// A load is in flight. The list may still hold the previous result.
  loading,

  /// Every page loaded.
  loaded,

  /// The first pages loaded but a later one failed, so older recordings are
  /// missing from the list.
  partial,

  /// The server answered with an error.
  error,

  /// The server couldn't be reached (network error or timeout).
  offline,
}

/// Result of loading the whole DVR library page by page
/// (`XtreamService.getAllDvrRecordings`).
class DvrRecordingsFetch {
  const DvrRecordingsFetch(
    this.recordings, {
    this.state = DvrRecordingsLoadState.loaded,
  });

  /// A load whose first page failed: nothing usable came back.
  const DvrRecordingsFetch.failed(this.state)
    : recordings = const <DvrRecording>[];

  final List<DvrRecording> recordings;
  final DvrRecordingsLoadState state;

  bool get failed =>
      state == DvrRecordingsLoadState.error ||
      state == DvrRecordingsLoadState.offline;
}

class DvrRecording {
  const DvrRecording({
    required this.uuid,
    required this.title,
    required this.status,
    this.id,
    this.elapsedSeconds,
    this.subtitle,
    this.channelId,
    this.channelName,
    this.channelIconUrl,
    this.posterUrl,
    this.scheduledStart,
    this.scheduledEnd,
    this.actualStart,
    this.actualEnd,
    this.durationSeconds,
    this.fileSizeBytes,
    this.seasonNumber,
    this.episodeNumber,
    this.streamUrl,
    this.liveUrl,
    this.edlUrl,
    this.metadata = const <String, Object?>{},
    this.errorMessage,
  });

  final String uuid;

  /// The editor's numeric id, which watch progress is keyed by. Null on
  /// editors that don't send it, where a recording can't be resumed.
  final int? id;

  /// Seconds recorded when the editor answered, while the recording still
  /// serves its live playlist. Null otherwise.
  final int? elapsedSeconds;
  final String title;
  final String? subtitle;
  final DvrRecordingStatus status;
  final int? channelId;
  final String? channelName;
  final String? channelIconUrl;

  /// The library item's poster (the movie poster, or the series cover for
  /// an episode). Null until the recording is added to the library.
  final String? posterUrl;
  final DateTime? scheduledStart;
  final DateTime? scheduledEnd;
  final DateTime? actualStart;
  final DateTime? actualEnd;
  final int? durationSeconds;
  final int? fileSizeBytes;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? streamUrl;
  final String? liveUrl;
  final String? edlUrl;
  final Map<String, Object?> metadata;
  final String? errorMessage;

  bool get isInProgress => status == DvrRecordingStatus.recording;
  bool get isCompleted => status == DvrRecordingStatus.completed;

  /// Whether the HLS playlist written while recording is what plays: during
  /// the recording, and while it is being finalized into a file.
  bool get playsLivePlaylist =>
      liveUrl != null &&
      (isInProgress || status == DvrRecordingStatus.postProcessing);

  String? get playbackUrl {
    if (playsLivePlaylist) return liveUrl;
    if (isCompleted && streamUrl != null) return streamUrl;
    return streamUrl ?? liveUrl;
  }

  bool get isPlayable => playbackUrl != null && playbackUrl!.isNotEmpty;

  factory DvrRecording.fromXtream(Map<String, Object?> json) {
    Object? pick(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value != null && '$value'.isNotEmpty) return value;
      }
      return null;
    }

    final title = _asNullableString(pick(['title', 'name'])) ?? 'Recording';
    return DvrRecording(
      uuid: _asNullableString(pick(['uuid', 'id'])) ?? '',
      id: _asIntOrNull(json['id']),
      elapsedSeconds: _asIntOrNull(json['elapsed_seconds']),
      title: title,
      subtitle: _asNullableString(
        pick(['subtitle', 'episode_title', 'description']),
      ),
      status: dvrRecordingStatusFromWire('${pick(['status', 'state']) ?? ''}'),
      channelId: _asIntOrNull(pick(['channel_id', 'stream_id'])),
      channelName: _asNullableString(
        pick(['channel_name', 'channel', 'stream_name']),
      ),
      channelIconUrl: _asNullableString(
        pick(['channel_icon', 'channel_logo', 'stream_icon']),
      ),
      posterUrl: _asNullableString(pick(['poster', 'cover'])),
      scheduledStart: _asDateTimeOrNull(
        pick(['scheduled_start', 'start_time', 'starts_at']),
      ),
      scheduledEnd: _asDateTimeOrNull(
        pick(['scheduled_end', 'end_time', 'ends_at']),
      ),
      actualStart: _asDateTimeOrNull(pick(['actual_start', 'started_at'])),
      actualEnd: _asDateTimeOrNull(pick(['actual_end', 'ended_at'])),
      durationSeconds: _asIntOrNull(
        pick(['duration_seconds', 'duration_secs', 'duration']),
      ),
      fileSizeBytes: _asIntOrNull(
        pick(['file_size_bytes', 'file_size', 'size_bytes']),
      ),
      seasonNumber: _asIntOrNull(pick(['season_number', 'season'])),
      episodeNumber: _asIntOrNull(pick(['episode_number', 'episode'])),
      streamUrl: _asNullableString(pick(['stream_url'])),
      liveUrl: _asNullableString(pick(['live_url'])),
      edlUrl: _asNullableString(pick(['edl_url'])),
      metadata: _asMap(pick(['metadata', 'meta'])),
      errorMessage: _asNullableString(
        pick(['error', 'error_message', 'message']),
      ),
    );
  }
}

/// DVR storage usage for the current playlist/guest, from m3u-editor's
/// `get_dvr_storage` action. `quotaBytes` and `percentUsed` are null when
/// the account/guest has no configured quota (unlimited storage).
class DvrStorageInfo {
  const DvrStorageInfo({
    required this.usedBytes,
    required this.recordingCount,
    required this.scope,
    this.quotaBytes,
    this.percentUsed,
  });

  final int usedBytes;
  final int? quotaBytes;
  final double? percentUsed;
  final int recordingCount;
  final String scope;

  factory DvrStorageInfo.fromXtream(Map<String, Object?> json) {
    return DvrStorageInfo(
      usedBytes: _asIntOrNull(json['used_bytes']) ?? 0,
      quotaBytes: _asIntOrNull(json['quota_bytes']),
      percentUsed: _asDoubleOrNull(json['percent_used']),
      recordingCount: _asIntOrNull(json['recording_count']) ?? 0,
      scope: _asNullableString(json['scope']) ?? 'account',
    );
  }
}

/// Pushed over Reverb when a favorite is toggled on another device signed
/// into the same viewer, so this device can apply the change immediately
/// instead of waiting for its next `get_favorites` pull.
class FavoriteToggleEvent {
  const FavoriteToggleEvent({
    required this.viewerId,
    required this.contentType,
    required this.favorited,
    this.streamId,
    this.aioItemId,
    this.title,
    this.thumbnailUrl,
    this.itemType,
    this.aioIntegrationId,
  });

  final String viewerId;

  /// 'live' | 'vod' | 'series' | 'aiostreams'
  final String contentType;
  final int? streamId;
  final String? aioItemId;
  final bool favorited;

  /// AIOStreams-only metadata, carried so a favorite pushed from another
  /// device can be rendered immediately without a live re-fetch from the
  /// addon. Always null for live/vod/series.
  final String? title;
  final String? thumbnailUrl;
  final String? itemType;
  final int? aioIntegrationId;

  static FavoriteToggleEvent? tryFromJson(Map<String, Object?> json) {
    final viewerId = json['viewer_id'];
    final contentType = json['content_type'];
    if (viewerId is! String || viewerId.isEmpty) return null;
    if (contentType is! String || contentType.isEmpty) return null;
    return FavoriteToggleEvent(
      viewerId: viewerId,
      contentType: contentType,
      streamId: _asIntOrNull(json['stream_id']),
      aioItemId: _asNullableString(json['aio_item_id']),
      favorited: json['favorited'] == true,
      title: _asNullableString(json['title']),
      thumbnailUrl: _asNullableString(json['thumbnail_url']),
      itemType: _asNullableString(json['item_type']),
      aioIntegrationId: _asIntOrNull(json['aio_integration_id']),
    );
  }
}

enum MediaRequestStatus {
  pendingApproval,
  approved,
  rejected,
  completed,
  unknown,
}

MediaRequestStatus mediaRequestStatusFromWire(String value) {
  return switch (value.trim().toLowerCase()) {
    'pending_approval' || 'pending' => MediaRequestStatus.pendingApproval,
    'rejected' => MediaRequestStatus.rejected,
    'completed' || 'imported' => MediaRequestStatus.completed,
    'approved' ||
    'monitored' ||
    'grabbing' ||
    'downloading' ||
    'import_pending' ||
    'importing' ||
    'queued' ||
    'paused' => MediaRequestStatus.approved,
    _ => MediaRequestStatus.unknown,
  };
}

/// Structured rating forwarded by `request_search`
/// (`ContentRequestService::search()`'s `rating` field - sourced from
/// Sonarr/Radarr's `ratings.imdb`/`ratings.tmdb`).
class ContentRequestRating {
  const ContentRequestRating({required this.value, this.votes, this.source});

  final double value;
  final int? votes;
  final String? source;

  static ContentRequestRating? fromJson(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    final value = _asDoubleOrNull(map['value']);
    if (value == null) return null;
    return ContentRequestRating(
      value: value,
      votes: _asIntOrNull(map['votes']),
      source: _asNullableString(map['source']),
    );
  }
}

/// A single season of a series search result, mirroring
/// `ContentRequestService::search()`'s per-season shape - enough to let the
/// TV app pre-select missing seasons and show which ones the library already
/// has (`has_file`), without exposing Sonarr's full monitored/statistics shape.
class ContentRequestSeason {
  const ContentRequestSeason({
    required this.seasonNumber,
    this.episodeCount,
    this.episodeFileCount,
    this.hasFile = false,
  });

  final int seasonNumber;
  final int? episodeCount;
  final int? episodeFileCount;
  final bool hasFile;

  factory ContentRequestSeason.fromJson(Map<String, Object?> json) =>
      ContentRequestSeason(
        seasonNumber: _asInt(json['season_number']),
        episodeCount: _asIntOrNull(json['episode_count']),
        episodeFileCount: _asIntOrNull(json['episode_file_count']),
        hasFile: json['has_file'] == true,
      );
}

/// A single search result from `request_search`, combining a title's Arr
/// metadata with the guest-enabled ArrIntegration that can fulfil it.
class ContentRequestSearchResult {
  const ContentRequestSearchResult({
    required this.type,
    required this.externalId,
    required this.integrationId,
    required this.integrationName,
    required this.title,
    this.year,
    this.overview,
    this.poster,
    this.fanart,
    this.genres = const <String>[],
    this.rating,
    this.runtimeMinutes,
    this.certification,
    this.seasons = const <ContentRequestSeason>[],
    this.alreadyAvailable = false,
    this.clearLogo,
    this.castList = const <CastMember>[],
    this.directors = const <String>[],
    this._providers,
  });

  final String type;
  final String externalId;

  /// The default integration to request from: m3u-editor points it at the
  /// first one that doesn't already have the title. See [providers] for all.
  final int integrationId;
  final String integrationName;
  final String title;
  final String? year;
  final String? overview;
  final String? poster;
  final String? fanart;
  final List<String> genres;
  final ContentRequestRating? rating;
  final int? runtimeMinutes;
  final String? certification;
  final List<ContentRequestSeason> seasons;

  /// True only when every integration already has the title.
  final bool alreadyAvailable;

  final List<ContentRequestProvider>? _providers;

  /// Every integration that returned this title, each with its own
  /// availability and seasons (m3u-tv #137). Editors that predate the
  /// `providers` field only send the one, so it is rebuilt from the
  /// top-level fields.
  List<ContentRequestProvider> get providers {
    final providers = _providers;
    if (providers != null && providers.isNotEmpty) return providers;
    return <ContentRequestProvider>[
      ContentRequestProvider(
        integrationId: integrationId,
        integrationName: integrationName,
        alreadyAvailable: alreadyAvailable,
        seasons: seasons,
      ),
    ];
  }

  /// The active request this guest already made for [provider]. A request
  /// without an integration id (older editors) counts against every one.
  MediaRequestSummary? requestFor(
    ContentRequestProvider provider,
    Iterable<MediaRequestSummary> requests,
    Set<MediaRequestStatus> statuses,
  ) {
    for (final request in requests) {
      if (request.type != type || request.externalId != externalId) continue;
      if (!statuses.contains(request.status)) continue;
      final integrationId = request.integrationId;
      if (integrationId == null || integrationId == provider.integrationId) {
        return request;
      }
    }
    return null;
  }

  /// Integrations that can still take a request: they don't have the title
  /// and this guest hasn't already asked them for it.
  List<ContentRequestProvider> requestableProviders(
    Iterable<MediaRequestSummary> requests,
    Set<MediaRequestStatus> statuses,
  ) => [
    for (final provider in providers)
      if (!provider.alreadyAvailable &&
          requestFor(provider, requests, statuses) == null)
        provider,
  ];

  /// Transparent title logo and rich cast, TMDB-enriched server-side (best
  /// effort - empty/null when TMDB isn't configured or the lookup fails).
  /// Same shapes/wire keys as the AIOStreams/Xtream detail screens.
  final String? clearLogo;
  final List<CastMember> castList;
  final List<String> directors;

  factory ContentRequestSearchResult.fromJson(Map<String, Object?> json) =>
      ContentRequestSearchResult(
        type: '${json['type'] ?? ''}',
        externalId: '${json['external_id'] ?? ''}',
        integrationId: _asInt(json['integration_id']),
        integrationName: '${json['integration_name'] ?? ''}',
        title: '${json['title'] ?? ''}',
        year: _asNullableString(json['year']),
        overview: _asNullableString(json['overview']),
        poster: _asNullableString(json['poster']),
        fanart: _asNullableString(json['fanart']),
        genres: _asList(
          json['genres'],
        ).map((genre) => '$genre').toList(growable: false),
        rating: ContentRequestRating.fromJson(json['rating']),
        runtimeMinutes: _asIntOrNull(json['runtime']),
        certification: _asNullableString(json['certification']),
        seasons: _asList(json['seasons'])
            .whereType<Map<String, dynamic>>()
            .map((season) => ContentRequestSeason.fromJson(_asMap(season)))
            .toList(growable: false),
        alreadyAvailable: json['already_available'] == true,
        clearLogo: _asNullableString(json['clearlogo']),
        castList: _asList(json['cast_list'])
            .map(CastMember.fromXtream)
            .whereType<CastMember>()
            .toList(growable: false),
        directors: _asList(
          json['director'],
        ).map((name) => '$name').toList(growable: false),
        providers: _asList(json['providers'])
            .whereType<Map<String, dynamic>>()
            .map(
              (provider) => ContentRequestProvider.fromJson(_asMap(provider)),
            )
            .toList(growable: false),
      );
}

/// One integration (Radarr/Sonarr instance) that can fulfil a request search
/// result, with its own availability and season list.
class ContentRequestProvider {
  const ContentRequestProvider({
    required this.integrationId,
    required this.integrationName,
    this.alreadyAvailable = false,
    this.seasons = const <ContentRequestSeason>[],
  });

  final int integrationId;
  final String integrationName;
  final bool alreadyAvailable;
  final List<ContentRequestSeason> seasons;

  factory ContentRequestProvider.fromJson(Map<String, Object?> json) =>
      ContentRequestProvider(
        integrationId: _asInt(json['integration_id']),
        integrationName: '${json['integration_name'] ?? ''}',
        alreadyAvailable: json['already_available'] == true,
        seasons: _asList(json['seasons'])
            .whereType<Map<String, dynamic>>()
            .map((season) => ContentRequestSeason.fromJson(_asMap(season)))
            .toList(growable: false),
      );
}

/// A guest's content request, mirroring m3u-editor's
/// `ContentRequestService::formatRequest()` wire shape. Also the shape of the
/// `request.status` Reverb push (see MediaRequestStatusEvent on the server).
class MediaRequestSummary {
  const MediaRequestSummary({
    required this.id,
    required this.type,
    required this.title,
    required this.status,
    this.externalId,
    this.integrationId,
    this.integrationName,
    this.seasonNumber,
    this.episodeNumber,
    this.requestedAt,
    this.canDismiss = false,
    this.progress,
    this.quality,
    this.sizeBytes,
    this.timeLeft,
  });

  final int id;
  final String type;
  final String title;
  final MediaRequestStatus status;
  final String? externalId;
  final int? integrationId;
  final String? integrationName;
  final int? seasonNumber;
  final int? episodeNumber;
  final DateTime? requestedAt;
  final bool canDismiss;
  final int? progress;
  final String? quality;
  final int? sizeBytes;
  final String? timeLeft;

  factory MediaRequestSummary.fromJson(Map<String, Object?> json) =>
      MediaRequestSummary(
        id: _asInt(json['id']),
        type: '${json['type'] ?? ''}',
        title: '${json['title'] ?? ''}',
        status: mediaRequestStatusFromWire('${json['status'] ?? ''}'),
        externalId: _asNullableString(json['external_id']),
        integrationId: _asIntOrNull(json['integration_id']),
        integrationName: _asNullableString(json['integration_name']),
        seasonNumber: _asIntOrNull(json['season_number']),
        episodeNumber: _asIntOrNull(json['episode_number']),
        requestedAt: _asDateTimeOrNull(json['requested_at']),
        canDismiss: json['can_dismiss'] == true,
        progress: _asIntOrNull(json['progress']),
        quality: _asNullableString(json['quality']),
        sizeBytes: _asIntOrNull(json['size']),
        timeLeft: _asNullableString(json['time_left']),
      );
}

class EpgProgram {
  const EpgProgram({
    required this.channelId,
    required this.title,
    required this.description,
    required this.start,
    required this.end,
    this.subtitle,
    this.iconUrl,
    this.posterUrl,
    this.backdropUrl,
    this.category,
    this.rating,
    this.season,
    this.episode,
    this.year,
    this.isNew = false,
    this.isPremiere = false,
    this.isRepeat = false,
    this.isPlaceholder = false,
  });

  final String channelId;
  final String title;
  final String description;
  final DateTime start;
  final DateTime end;

  /// Episode-name / programme-episode subtitle, when the upstream source
  /// exposes one (see m3u-editor #1410). Distinct from [title]; null when
  /// absent so display sites can fall back to [title].
  final String? subtitle;

  // Extended guide metadata, only sent by m3u-editor's `get_epg_batch` when
  // the client asks for it (`details=1`). All optional: sources that don't
  // carry a value leave it null/false.
  final String? iconUrl;

  /// Role-specific programme artwork (m3u-editor #1568): a portrait poster
  /// and a landscape backdrop, each only when the source EPG actually
  /// carries one. [iconUrl] stays the guide's 16:9-preferred pick.
  final String? posterUrl;
  final String? backdropUrl;
  final String? category;
  final String? rating;
  final int? season;
  final int? episode;
  final int? year;
  final bool isNew;
  final bool isPremiere;

  /// XMLTV `<previously-shown>`: a rerun.
  final bool isRepeat;

  /// m3u-editor's synthetic gap-fill row (`dummy-` id, titled with the
  /// channel name) rather than a real scheduled programme.
  final bool isPlaceholder;

  /// The show title, kept intact, with the episode / segment [subtitle]
  /// appended as "Title - Subtitle" when the source exposes a distinct one
  /// (see m3u-tv #263 - the sub-title must never replace the show title).
  /// Falls back to [subtitle] alone only when [title] is blank. Prefer this
  /// over reading [title] directly at any display or persistence site.
  String get displayTitle {
    final show = title.trim();
    final segment = subtitle?.trim() ?? '';
    if (segment.isEmpty || segment == show) return show;
    if (show.isEmpty) return segment;
    return '$show - $segment';
  }
}

class EpgCurrentNext {
  const EpgCurrentNext({
    required this.current,
    this.next,
    required this.progress,
  });

  final EpgProgram current;
  final EpgProgram? next;
  final double progress;
}

class Viewer {
  const Viewer({
    required this.id,
    required this.ulid,
    required this.name,
    required this.isAdmin,
  });

  final int id;
  final String ulid;
  final String name;
  final bool isAdmin;

  factory Viewer.fromJson(Map<String, Object?> json) => Viewer(
    id: _asInt(json['id']),
    ulid: '${json['ulid'] ?? ''}',
    name: '${json['name'] ?? ''}',
    isAdmin: json['is_admin'] == true,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'ulid': ulid,
    'name': name,
    'is_admin': isAdmin,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Viewer &&
          id == other.id &&
          ulid == other.ulid &&
          name == other.name &&
          isAdmin == other.isAdmin;

  @override
  int get hashCode => Object.hash(id, ulid, name, isAdmin);
}

class Progress {
  const Progress({
    required this.viewerId,
    required this.contentType,
    required this.streamId,
    required this.positionSeconds,
    this.durationSeconds,
    this.completed = false,
    this.seriesId,
    this.seasonNumber,
    this.episodeNumber,
    this.title,
    this.episodeTitle,
    this.seriesName,
    this.thumbnailUrl,
    this.backdropUrl,
    this.rating,
    this.runtime,
    this.tmdbId,
    this.plot,
    this.genre,
    this.year,
    this.aioItemId,
    this.aioIntegrationId,
    this.upNext = false,
  });

  final String viewerId;
  final ContentType contentType;
  final int streamId;
  final int positionSeconds;
  final int? durationSeconds;
  final bool completed;

  /// Synthetic entry from the editor (`get_recently_watched&include_up_next=1`):
  /// the next unwatched episode of a series whose last-watched episode is
  /// finished. Has `positionSeconds == 0` and no progress row of its own.
  final bool upNext;
  final int? seriesId;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? title;
  final String? episodeTitle;
  final String? seriesName;
  final String? thumbnailUrl;
  final String? backdropUrl;
  final String? rating;
  final String? runtime;
  final int? tmdbId;
  final String? plot;
  final String? genre;
  final String? year;
  // AIOStreams-specific identity (IMDb ID like tt1234567)
  final String? aioItemId;
  final int? aioIntegrationId;

  factory Progress.fromJson(
    Map<String, Object?> json, {
    String? viewerId,
  }) => Progress(
    viewerId: viewerId ?? '${json['viewer_id'] ?? ''}',
    contentType: contentTypeFromWire('${json['content_type'] ?? 'vod'}'),
    streamId: _asInt(json['stream_id']),
    positionSeconds: _asInt(json['position_seconds']),
    durationSeconds: json.containsKey('duration_seconds')
        ? _asInt(json['duration_seconds'])
        : null,
    completed: json['completed'] == true || json['completed'] == 1,
    seriesId: json.containsKey('series_id') ? _asInt(json['series_id']) : null,
    seasonNumber: json.containsKey('season_number')
        ? _asIntOrNull(json['season_number'])
        : null,
    episodeNumber: json.containsKey('episode_number')
        ? _asIntOrNull(json['episode_number'])
        : null,
    title: json['title'] as String?,
    episodeTitle: json['episode_title'] as String?,
    seriesName: json['series_name'] as String?,
    thumbnailUrl: json['thumbnail_url'] as String?,
    backdropUrl: json['backdrop_url'] as String?,
    rating: json['rating'] != null ? '${json['rating']}' : null,
    runtime: json['runtime'] as String?,
    tmdbId: json.containsKey('tmdb_id') ? _asIntOrNull(json['tmdb_id']) : null,
    plot: json['plot'] as String?,
    genre: json['genre'] as String?,
    year: json['year'] != null ? '${json['year']}' : null,
    aioItemId: json['aio_item_id'] as String?,
    aioIntegrationId: json.containsKey('aio_integration_id')
        ? _asIntOrNull(json['aio_integration_id'])
        : null,
    upNext: json['up_next'] == true || json['up_next'] == 1,
  );

  Map<String, Object?> toJson() => {
    'viewer_id': viewerId,
    'content_type': contentType.wireName,
    'stream_id': streamId,
    'position_seconds': positionSeconds,
    if (durationSeconds != null) 'duration_seconds': durationSeconds,
    'completed': completed,
    if (seriesId != null) 'series_id': seriesId,
    if (seasonNumber != null) 'season_number': seasonNumber,
    if (episodeNumber != null) 'episode_number': episodeNumber,
    if (title != null) 'title': title,
    if (episodeTitle != null) 'episode_title': episodeTitle,
    if (seriesName != null) 'series_name': seriesName,
    if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
    if (backdropUrl != null) 'backdrop_url': backdropUrl,
    if (rating != null) 'rating': rating,
    if (runtime != null) 'runtime': runtime,
    if (tmdbId != null) 'tmdb_id': tmdbId,
    if (plot != null) 'plot': plot,
    if (genre != null) 'genre': genre,
    if (year != null) 'year': year,
    if (aioItemId != null) 'aio_item_id': aioItemId,
    if (aioIntegrationId != null) 'aio_integration_id': aioIntegrationId,
    if (upNext) 'up_next': true,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Progress &&
          viewerId == other.viewerId &&
          contentType == other.contentType &&
          // AIO items are keyed by aioItemId, not streamId.
          (contentType == ContentType.aiostreams
              ? aioItemId == other.aioItemId
              : streamId == other.streamId) &&
          positionSeconds == other.positionSeconds &&
          durationSeconds == other.durationSeconds &&
          completed == other.completed &&
          seriesId == other.seriesId &&
          seasonNumber == other.seasonNumber;

  @override
  int get hashCode => Object.hash(
    viewerId,
    contentType,
    contentType == ContentType.aiostreams ? aioItemId : streamId,
    positionSeconds,
    durationSeconds,
    completed,
    seriesId,
    seasonNumber,
  );
}

extension ContentTypeWire on ContentType {
  String get wireName => switch (this) {
    ContentType.live => 'live',
    ContentType.vod => 'vod',
    ContentType.episode => 'episode',
    ContentType.aiostreams => 'aiostreams',
    ContentType.dvrRecording => 'dvr_recording',
  };
}

ContentType contentTypeFromWire(String value) => switch (value) {
  'live' => ContentType.live,
  'episode' => ContentType.episode,
  'aiostreams' => ContentType.aiostreams,
  'dvr_recording' => ContentType.dvrRecording,
  _ => ContentType.vod,
};

enum DvrSeriesMode { all, newFlag, uniqueSe }

extension DvrSeriesModeWire on DvrSeriesMode {
  String get wireValue => switch (this) {
    DvrSeriesMode.all => 'all',
    DvrSeriesMode.newFlag => 'new_flag',
    DvrSeriesMode.uniqueSe => 'unique_se',
  };
}

/// Parses `DvrSeriesMode` from its m3u-editor wire value. `null` falls back to
/// `uniqueSe` - the server's column default (`dvr_setting.default_series_mode`).
/// Tolerates the legacy `new_only` / `new` spellings that earlier client
/// releases sent before the wire values were corrected.
DvrSeriesMode dvrSeriesModeFromWire(String? value) {
  switch (value) {
    case 'all':
      return DvrSeriesMode.all;
    case 'new_flag':
    case 'new_only':
    case 'new':
      return DvrSeriesMode.newFlag;
    case 'unique_se':
    case null:
      return DvrSeriesMode.uniqueSe;
    default:
      return DvrSeriesMode.uniqueSe;
  }
}

enum DvrMatchMode { contains, exact, startsWith, tmdb }

extension DvrMatchModeWire on DvrMatchMode {
  String get wireValue => switch (this) {
    DvrMatchMode.contains => 'contains',
    DvrMatchMode.exact => 'exact',
    DvrMatchMode.startsWith => 'starts_with',
    DvrMatchMode.tmdb => 'tmdb',
  };
}

DvrMatchMode dvrMatchModeFromWire(String? value) {
  switch (value) {
    case 'exact':
      return DvrMatchMode.exact;
    case 'starts_with':
      return DvrMatchMode.startsWith;
    case 'tmdb':
      return DvrMatchMode.tmdb;
    case 'contains':
    case null:
      return DvrMatchMode.contains;
    default:
      return DvrMatchMode.contains;
  }
}

class DvrSeriesRule {
  const DvrSeriesRule({
    required this.id,
    required this.channelId,
    this.channelName,
    required this.seriesTitle,
    required this.matchMode,
    required this.seriesMode,
    this.keepLast,
    this.priority,
    required this.enabled,
    required this.enableComskip,
    this.startEarlySeconds,
    this.endLateSeconds,
    this.createdAt,
    this.updatedAt,
    this.recordingCount = 0,
  });

  final int id;

  /// The channel the rule is pinned to; null means "any channel".
  final int? channelId;
  final String? channelName;
  final String seriesTitle;
  final DvrMatchMode matchMode;
  final DvrSeriesMode seriesMode;
  final int? keepLast;
  final int? priority;
  final bool enabled;
  final bool enableComskip;
  final int? startEarlySeconds;
  final int? endLateSeconds;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int recordingCount;

  factory DvrSeriesRule.fromXtream(Map<String, Object?> json) {
    int? asIntOrNull(Object? v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    bool asBool(Object? v) {
      if (v is bool) return v;
      if (v is num) return v != 0;
      if (v is String) return v == '1' || v.toLowerCase() == 'true';
      return false;
    }

    DateTime? asDate(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toUtc() : null;
    return DvrSeriesRule(
      id: asIntOrNull(json['id']) ?? 0,
      // The server sends null for any-channel; older payloads and cached
      // data used 0 for the same thing, so read both as null.
      channelId: switch (asIntOrNull(json['channel_id'])) {
        null || 0 => null,
        final id => id,
      },
      channelName: json['channel_name'] as String?,
      seriesTitle: (json['series_title'] as String?) ?? '',
      matchMode: dvrMatchModeFromWire(json['match_mode'] as String?),
      seriesMode: dvrSeriesModeFromWire(json['series_mode'] as String?),
      keepLast: asIntOrNull(json['keep_last']),
      priority: asIntOrNull(json['priority']),
      enabled: asBool(json['enabled']),
      enableComskip: asBool(json['enable_comskip']),
      startEarlySeconds: asIntOrNull(json['start_early_seconds']),
      endLateSeconds: asIntOrNull(json['end_late_seconds']),
      createdAt: asDate(json['created_at']),
      updatedAt: asDate(json['updated_at']),
      recordingCount: asIntOrNull(json['recording_count']) ?? 0,
    );
  }
}

/// The seven tunable options exposed by the series-rule configure sheet.
/// All fields are nullable - null means "use server default / omit from request".
/// Passed to `XtreamService.createDvrSeriesRule` via AppShell's
/// `_createDvrSeriesRule` callback.
class DvrSeriesRuleOptions {
  const DvrSeriesRuleOptions({
    this.channelId,
    this.matchMode,
    this.seriesMode,
    this.keepLast,
    this.priority,
    this.startEarlySeconds,
    this.endLateSeconds,
  });

  /// Pin to a specific channel; null means "any channel".
  final int? channelId;

  /// null = server default.
  final DvrMatchMode? matchMode;

  /// null = server default (unique_se on this server).
  final DvrSeriesMode? seriesMode;

  /// null = server default. 0 is valid and means "keep nothing".
  final int? keepLast;

  /// null = server default. Server default is typically 50.
  final int? priority;

  /// null = server default. Seconds to start recording early.
  final int? startEarlySeconds;

  /// null = server default. Seconds to end recording late.
  final int? endLateSeconds;
}

/// A channel-scope edit for `XtreamService.updateDvrSeriesRule`. The server
/// treats an omitted `channel_id` as "unchanged" and a blank one as "any
/// channel", so an update needs three states, not a nullable int.
class DvrRuleChannelChange {
  /// Leave the rule's channel scope as it is (`channel_id` omitted).
  const DvrRuleChannelChange.unchanged() : channelId = null, isChange = false;

  /// Switch the rule to any channel (`channel_id` sent blank).
  const DvrRuleChannelChange.anyChannel() : channelId = null, isChange = true;

  /// Pin the rule to [channelId].
  const DvrRuleChannelChange.channel(int this.channelId) : isChange = true;

  /// The change that turns [current] into [selected] (null = any channel),
  /// or [DvrRuleChannelChange.unchanged] when they already match.
  factory DvrRuleChannelChange.between({
    required int? current,
    required int? selected,
  }) {
    if (current == selected) return const DvrRuleChannelChange.unchanged();
    if (selected == null) return const DvrRuleChannelChange.anyChannel();
    return DvrRuleChannelChange.channel(selected);
  }

  final int? channelId;
  final bool isChange;
}

class EpgShowChannel {
  const EpgShowChannel({required this.channelId, this.channelName});

  final int channelId;
  final String? channelName;

  factory EpgShowChannel.fromXtream(Map<String, Object?> json) {
    int? asIntOrNull(Object? v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    return EpgShowChannel(
      channelId: asIntOrNull(json['channel_id']) ?? 0,
      channelName: json['channel_name'] as String?,
    );
  }
}

class EpgShowEpisode {
  const EpgShowEpisode({
    required this.channelId,
    this.channelName,
    required this.title,
    required this.startTime,
    required this.endTime,
    this.season,
    this.episode,
    this.description,
    this.subtitle,
  });

  final int channelId;
  final String? channelName;
  final String title;
  final DateTime startTime;
  final DateTime endTime;
  final int? season;
  final int? episode;
  final String? description;

  /// Episode name from `search_epg_shows.recent_episodes[].subtitle`. Distinct
  /// from [title]; null when absent so display sites can fall back to [title].
  final String? subtitle;

  /// The episode name when available, otherwise the show title. Prefer this
  /// over reading [title] directly at any display or persistence site.
  String get displayTitle => subtitle ?? title;

  factory EpgShowEpisode.fromXtream(Map<String, Object?> json) {
    int? asIntOrNull(Object? v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    DateTime parseDate(Object? v) => v is String
        ? (DateTime.tryParse(v) ?? DateTime.now().toUtc())
        : DateTime.now().toUtc();
    return EpgShowEpisode(
      channelId: asIntOrNull(json['channel_id']) ?? 0,
      channelName: json['channel_name'] as String?,
      title: (json['title'] as String?) ?? '',
      startTime: parseDate(json['start_time']).toUtc(),
      endTime: parseDate(json['end_time']).toUtc(),
      season: asIntOrNull(json['season']),
      episode: asIntOrNull(json['episode']),
      description: json['description'] as String?,
      subtitle: nullIfBlank(_asNullableString(json['subtitle'])),
    );
  }
}

class EpgShow {
  const EpgShow({
    required this.normalizedTitle,
    required this.displayTitle,
    required this.channelCount,
    required this.channels,
    required this.episodeCount,
    this.nextAiringAt,
    required this.recentEpisodes,
    this.airingNow = const <EpgShowEpisode>[],
    this.hasSeriesRule = false,
    this.seriesRuleId,
  });

  final String normalizedTitle;
  final String displayTitle;
  final int channelCount;
  final List<EpgShowChannel> channels;
  final int episodeCount;
  final DateTime? nextAiringAt;
  final List<EpgShowEpisode> recentEpisodes;

  /// Programmes currently in progress, from `search_epg_shows.airing_now`.
  /// Same entry shape as [recentEpisodes] - the server shares one payload
  /// builder for both. Empty (never null) when nothing is airing, and empty
  /// against servers predating m3u-editor #1414.
  final List<EpgShowEpisode> airingNow;

  /// True when a persistent DVR series rule already exists for this show
  /// (mirrors `search_epg_shows.has_series_rule`). Surfaces the
  /// "Series rule active" toggle state on the detail screen without a
  /// separate `listDvrSeriesRules` round-trip.
  final bool hasSeriesRule;

  /// Server id of the existing series rule, when one was found. Lets the
  /// detail screen delete the rule without asking the user to pick which
  /// row. Null when [hasSeriesRule] is false.
  final int? seriesRuleId;

  /// This show without the airings on [channelIds], or null when none of
  /// its channels are left.
  EpgShow? withoutChannels(Set<int> channelIds) {
    if (!channels.any((c) => channelIds.contains(c.channelId))) return this;
    final kept = [
      for (final c in channels)
        if (!channelIds.contains(c.channelId)) c,
    ];
    if (kept.isEmpty) return null;
    List<EpgShowEpisode> keep(List<EpgShowEpisode> episodes) => [
      for (final e in episodes)
        if (!channelIds.contains(e.channelId)) e,
    ];
    return EpgShow(
      normalizedTitle: normalizedTitle,
      displayTitle: displayTitle,
      channelCount: kept.length,
      channels: kept,
      episodeCount: episodeCount,
      nextAiringAt: nextAiringAt,
      recentEpisodes: keep(recentEpisodes),
      airingNow: keep(airingNow),
      hasSeriesRule: hasSeriesRule,
      seriesRuleId: seriesRuleId,
    );
  }

  factory EpgShow.fromXtream(Map<String, Object?> json) {
    int asInt(Object? v, {int fallback = 0}) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? fallback;
      return fallback;
    }

    int? asIntOrNull(Object? v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    DateTime? asDate(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toUtc() : null;
    final channels =
        (json['channels'] as List?)
            ?.whereType<Map<dynamic, dynamic>>()
            .map((m) => EpgShowChannel.fromXtream(m.cast<String, Object?>()))
            .toList() ??
        const <EpgShowChannel>[];
    final episodes =
        (json['recent_episodes'] as List?)
            ?.whereType<Map<dynamic, dynamic>>()
            .map((m) => EpgShowEpisode.fromXtream(m.cast<String, Object?>()))
            .toList() ??
        const <EpgShowEpisode>[];
    final airingNow = _asList(json['airing_now'])
        .whereType<Map<dynamic, dynamic>>()
        .map((m) => EpgShowEpisode.fromXtream(m.cast<String, Object?>()))
        .toList();
    return EpgShow(
      normalizedTitle: (json['normalized_title'] as String?) ?? '',
      displayTitle: (json['display_title'] as String?) ?? '',
      channelCount: asInt(json['channel_count']),
      channels: channels,
      episodeCount: asInt(json['episode_count']),
      nextAiringAt: asDate(json['next_airing_at']),
      recentEpisodes: episodes,
      airingNow: airingNow,
      hasSeriesRule: json['has_series_rule'] == true,
      seriesRuleId: asIntOrNull(json['series_rule_id']),
    );
  }
}

List<Object?> _asList(Object? value) =>
    value is List ? value.cast<Object?>() : const <Object?>[];

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

int? _asIntOrNull(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

double? _asDoubleOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

bool _asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = '$value'.trim().toLowerCase();
  return text == '1' || text == 'true' || text == 'yes' || text == 'default';
}

String? _asNullableString(Object? value) {
  if (value is String) return value.isEmpty ? null : value;
  if (value is num) return '$value';
  return null;
}

List<String> _asStringList(Object? value) => _asList(
  value,
).map(_asNullableString).whereType<String>().toList(growable: false);

Map<String, Object?> _asMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return value.cast<String, Object?>();
  return const <String, Object?>{};
}

String? _durationText(Object? value) {
  if (value == null) return null;
  if (value is num) return formatRuntime(Duration(seconds: value.toInt()));
  final text = '$value'.trim();
  if (text.isEmpty) return null;
  final seconds = int.tryParse(text);
  if (seconds != null && seconds > 300) {
    return formatRuntime(Duration(seconds: seconds));
  }
  return text;
}

Object? _firstListItem(Object? value) {
  if (value is List && value.isNotEmpty) return value.first;
  return value;
}

DateTime? _asDateTimeOrNull(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value.toUtc();
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true);
  }
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(
      value.toInt() * 1000,
      isUtc: true,
    );
  }
  final text = '$value'.trim();
  if (text.isEmpty) return null;
  final parsed = DateTime.tryParse(text);
  return parsed?.toUtc();
}

String? _yearFromDate(String? value) {
  if (value == null || value.length < 4) return null;
  final match = RegExp(r'\d{4}').firstMatch(value);
  return match?.group(0);
}

/// Normalizes the assorted "release year" shapes list endpoints emit - an int
/// year from `get_vod_streams`, a `releaseDate` string from `get_series` - to a
/// bare four-digit string, or null when the value is absent/zero/unparseable.
/// First usable content rating among [candidates]. Panels send a blank
/// string (m3u-editor's `mpaa_rating`) or a bare `0` (common for `age`) when
/// there is no rating, so both count as missing.
String? _contentRating(List<Object?> candidates) {
  for (final candidate in candidates) {
    final text = _asNullableString(candidate)?.trim();
    if (text != null && text.isNotEmpty && text != '0') return text;
  }
  return null;
}

final RegExp _youtubeVideoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// The 11-character YouTube video id in [value]: a bare id, a
/// `youtube.com/watch?v=` link, a `youtu.be/` short link, or an
/// `/embed/` / `/shorts/` path. Null for anything not recognisably YouTube.
String? youtubeVideoId(String? value) {
  final raw = value?.trim() ?? '';
  if (_youtubeVideoIdPattern.hasMatch(raw)) return raw;
  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.hasScheme) return null;
  final host = uri.host.toLowerCase();
  final segments = uri.pathSegments;
  final String? id;
  if (host == 'youtu.be') {
    id = segments.firstOrNull;
  } else if (host == 'youtube.com' ||
      host.endsWith('.youtube.com') ||
      host.endsWith('youtube-nocookie.com')) {
    id =
        uri.queryParameters['v'] ??
        (segments.length >= 2 &&
                const {'embed', 'shorts', 'v', 'live'}.contains(segments[0])
            ? segments[1]
            : null);
  } else {
    id = null;
  }
  return id != null && _youtubeVideoIdPattern.hasMatch(id) ? id : null;
}

/// Canonical `https://www.youtube.com/watch?v=` URL for a `youtube_trailer`
/// wire value. m3u-editor's TMDB fetch stores a full watch URL, while Xtream
/// providers commonly send only the bare video id.
String? _youtubeTrailerUrl(Object? value) {
  final id = youtubeVideoId(_asNullableString(value));
  return id == null ? null : 'https://www.youtube.com/watch?v=$id';
}

/// A positive Unix-seconds timestamp from an Xtream field the provider may
/// send as an int or a numeric string; null for blank, `0`, or garbage.
int? _epochSeconds(Object? value) {
  final seconds = _asIntOrNull(value);
  return seconds != null && seconds > 0 ? seconds : null;
}

String? _yearString(Object? value) {
  if (value == null) return null;
  if (value is num) return value > 0 ? '${value.toInt()}' : null;
  final text = value.toString().trim();
  if (text.isEmpty || text == '0') return null;
  return _yearFromDate(text) ??
      (RegExp(r'^\d{4}$').hasMatch(text) ? text : null);
}

/// A tick of `AppStateController`'s background EPG sweep
/// (`epgSweepProgress`), for driving an in-app "loading guide" indicator.
/// Carries only numbers, not display text, so the UI layer (which has a
/// `BuildContext` for localization) owns the copy.
class EpgSweepProgress {
  const EpgSweepProgress({required this.loaded, required this.total});

  final int loaded;
  final int total;

  double get fraction => total <= 0 ? 1.0 : (loaded / total).clamp(0.0, 1.0);
}
