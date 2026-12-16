// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:m3u_tv/services/async_lifecycle.dart';
import 'package:m3u_tv/services/cache_service.dart';
import 'package:m3u_tv/services/client_config.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/home_screen_config.dart';
import 'package:m3u_tv/services/json_isolate.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/services/xtream_http_transport_stub.dart'
    if (dart.library.io) 'xtream_http_transport_io.dart'
    if (dart.library.js_interop) 'xtream_http_transport_web.dart';
import 'package:m3u_tv/shared/formatters.dart';
import 'package:timezone/timezone.dart' as tz;

typedef XtreamTransport = Future<Object?> Function(XtreamRequest request);

enum AuthErrorCode { invalidCredentials, expired, serverError, notM3UEditor }

const serverUnavailableMessage = 'Server is currently unavailable.';

class XtreamAuthException implements Exception {
  const XtreamAuthException(this.code, this.message);

  final AuthErrorCode code;
  final String message;

  @override
  String toString() => message;
}

class XtreamHttpException implements Exception {
  const XtreamHttpException({
    required this.statusCode,
    required this.method,
    required this.uri,
    this.reasonPhrase,
    this.serverMessage,
    this.bodyJson,
  });

  final int statusCode;
  final String method;
  final Uri uri;
  final String? reasonPhrase;
  final String? serverMessage;

  /// Parsed JSON body of the error response, when the server replied with a
  /// parseable body and `statusCode >= 400`. Null when the body was empty,
  /// non-JSON (e.g. an HTML error page), or when no body was parsed. Callers
  /// that need typed fields (e.g. `create_dvr_series_rule`'s 409 `rule_id`)
  /// should key off `statusCode` first and treat `bodyJson` as a best-effort
  /// enrichment — never trust its shape.
  final Object? bodyJson;

  @override
  String toString() {
    final action = uri.queryParameters['action'];
    final safeUri = uri.replace(
      queryParameters: <String, String>{'action': ?action},
    );
    final serverDetail = serverMessage == null || serverMessage!.isEmpty
        ? ''
        : ': $serverMessage';
    final reason = reasonPhrase == null || reasonPhrase!.isEmpty
        ? ''
        : ' $reasonPhrase';
    return 'Xtream HTTP $statusCode$reason for $method $safeUri$serverDetail';
  }
}

String userFacingXtreamError(Object error) {
  if (error is TimeoutException) return serverUnavailableMessage;
  if (error is XtreamHttpException && error.isServerUnavailable) {
    return serverUnavailableMessage;
  }
  final message = error.toString();
  final lower = message.toLowerCase();
  if (lower.contains('connection refused') ||
      lower.contains('connection timed out') ||
      lower.contains('failed host lookup') ||
      lower.contains('network is unreachable')) {
    return serverUnavailableMessage;
  }
  return message;
}

/// Whether a failed DVR library load means the server answered with an error
/// or couldn't be reached at all.
DvrRecordingsLoadState dvrRecordingsLoadStateFor(Object error) {
  if (error is XtreamHttpException) {
    return error.isServerUnavailable
        ? DvrRecordingsLoadState.offline
        : DvrRecordingsLoadState.error;
  }
  if (error is XtreamResponseException ||
      error is XtreamAuthException ||
      error is FormatException ||
      error is TypeError) {
    return DvrRecordingsLoadState.error;
  }
  return DvrRecordingsLoadState.offline;
}

extension XtreamHttpExceptionClassification on XtreamHttpException {
  bool get isServerUnavailable =>
      statusCode == 502 || statusCode == 503 || statusCode == 504;
}

class XtreamResponseException implements Exception {
  const XtreamResponseException({
    required this.method,
    required this.uri,
    this.serverMessage,
  });

  final String method;
  final Uri uri;
  final String? serverMessage;

  @override
  String toString() {
    final detail = serverMessage == null || serverMessage!.isEmpty
        ? 'Server returned an invalid Xtream response.'
        : 'Server returned an invalid Xtream response: $serverMessage';
    final action = uri.queryParameters['action'];
    final safeUri = uri.replace(
      queryParameters: <String, String>{'action': ?action},
    );
    return '$detail ($method $safeUri)';
  }
}

/// Thrown when the m3u-editor `schedule_dvr` endpoint reports a scheduling
/// failure (DVR disabled, channel not found, invalid window, etc.) or returns
/// a response shape that does not match the documented envelope.
///
/// Surfaced via `toString()` so the UI can render the server's message
/// directly through `appRecordingFailed(error.toString())`.
class XtreamDvrScheduleException implements Exception {
  const XtreamDvrScheduleException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown by `XtreamService.createDvrSeriesRule` when the server rejects a
/// `create_dvr_series_rule` call because a series rule for the same
/// normalized title already exists on this playlist/DVR setting (the A3
/// duplicate guard — HTTP 409). Carries the existing rule's id when the
/// server returned one, so the caller can flip straight to the "rule exists"
/// state instead of asking the user to confirm another create.
class DvrSeriesRuleExistsException implements Exception {
  const DvrSeriesRuleExistsException(this.message, {this.ruleId});

  final String message;
  final int? ruleId;

  @override
  String toString() => message;
}

/// Outcome of `XtreamService.createDvrSeriesRule`, surfaced by the AppShell
/// wrapper that owns the refresh-rules-on-mutation pattern. The UI layers
/// (`ShowDetailScreen`, `LiveTvScreen`) branch on this rather than the raw
/// exception so duplicate vs failed stays distinguishable all the way to the
/// SnackBar.
enum CreateDvrSeriesRuleOutcome {
  /// Rule was created on the server.
  created,

  /// Server rejected the create as a duplicate of an existing rule
  /// (HTTP 409). The local rules cache has been refreshed so the UI can
  /// show the existing-rule state.
  duplicate,

  /// Create failed for any other reason (network, auth, unknown 4xx/5xx).
  failed,
}

/// Thrown when an m3u-editor `request_*` action returns its documented error
/// envelope (`{ error: { code, message } }`) or a response shape that doesn't
/// match the expected envelope. [code] is one of the values advertised in
/// `m3u_editor.requests.error_codes` (e.g. `already_requested`,
/// `providers_unavailable`, `rate_limited`), letting callers branch on it
/// without string-matching [message].
class XtreamRequestException implements Exception {
  const XtreamRequestException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

class XtreamRequest {
  const XtreamRequest({
    required this.credentials,
    required this.headers,
    this.action,
    this.params = const {},
    this.body = const {},
    this.method = 'GET',
    this.wantsRawText = false,
  });

  final UserCredentials credentials;
  final String? action;
  final Map<String, String> params;
  final Map<String, Object?> body;
  final Map<String, String> headers;
  final String method;

  /// When set, the caller intends to decode and map the JSON body itself on a
  /// background isolate, so a transport that can should return the raw body
  /// wrapped in an [XtreamRawResponse] instead of a decoded structure. It is
  /// advisory: transports that do not honor it (the test fakes, the web stub)
  /// keep returning decoded data and the caller falls back to parsing inline.
  final bool wantsRawText;

  Map<String, Object?> toDebugMap() => {
    'server': credentials.server,
    'action': action,
    'params': params,
    'body': body,
    'method': method,
  };
}

/// Wraps the raw, still-encoded JSON body of a successful response. Returned by
/// the default transports only when [XtreamRequest.wantsRawText] is set, so
/// the caller can run the UTF-8 decode, `jsonDecode` and domain-object mapping
/// in a single background-isolate hop instead of decoding on the UI isolate.
class XtreamRawResponse {
  const XtreamRawResponse(String this.text) : bytes = null;

  /// The undecoded response body, as the real transports hand it over.
  const XtreamRawResponse.bytes(Uint8List this.bytes) : text = null;

  final String? text;
  final Uint8List? bytes;

  /// Body size, the offload threshold's measure.
  int get length => bytes?.length ?? text!.length;

  /// Decodes the body; safe to call from any isolate.
  Object? decode() {
    final bytes = this.bytes;
    return bytes != null ? decodeJsonBytes(bytes) : jsonDecode(text!);
  }
}

class AIOStreamsCatalog {
  const AIOStreamsCatalog({
    required this.id,
    required this.type,
    required this.name,
    this.searchable = false,
  });

  factory AIOStreamsCatalog.fromJson(Map<String, dynamic> json) =>
      AIOStreamsCatalog(
        id: '${json['id'] ?? ''}',
        type: '${json['type'] ?? ''}',
        name: '${json['name'] ?? ''}',
        searchable: json['searchable'] == true,
      );

  final String id;
  final String type;
  final String name;
  final bool searchable;
}

class AIOStreamsIntegration {
  const AIOStreamsIntegration({
    required this.id,
    required this.name,
    required this.catalogs,
    this.logoUrl,
    this.actions,
  });

  factory AIOStreamsIntegration.fromJson(Map<String, dynamic> json) =>
      AIOStreamsIntegration(
        id: _asInt(json['id']),
        name: '${json['name'] ?? ''}',
        logoUrl: json['logo'] as String?,
        catalogs: _asList(json['catalogs'])
            .whereType<Map<String, dynamic>>()
            .map(AIOStreamsCatalog.fromJson)
            .toList(growable: false),
        actions: AIOStreamsActions.fromJson(json['actions']),
      );

  final int id;
  final String name;
  final String? logoUrl;
  final List<AIOStreamsCatalog> catalogs;

  /// Null on editors that only serve the path-style
  /// `/{username}/{password}/aiostreams/` routes.
  final AIOStreamsActions? actions;
}

/// m3u-editor's `player_api.php` actions for AIOStreams lookups. Preferred
/// over the path-style routes, which an auth gateway in front of the server
/// may not let through when it only allows the Xtream paths.
class AIOStreamsActions {
  const AIOStreamsActions({
    required this.catalog,
    required this.meta,
    required this.streams,
  });

  static AIOStreamsActions? fromJson(Object? json) {
    if (json is! Map) return null;
    String? action(String key) {
      final value = json[key];
      return value is String && value.isNotEmpty ? value : null;
    }

    final catalog = action('catalog');
    final meta = action('meta');
    final streams = action('streams');
    if (catalog == null || meta == null || streams == null) return null;
    return AIOStreamsActions(catalog: catalog, meta: meta, streams: streams);
  }

  final String catalog;
  final String meta;
  final String streams;
}

class ProxyStreamProfile {
  const ProxyStreamProfile({
    required this.id,
    required this.name,
    this.description,
    this.format,
    this.automaticLive = false,
  });

  factory ProxyStreamProfile.fromJson(Map<String, dynamic> json) =>
      ProxyStreamProfile(
        id: _asInt(json['id']),
        name: '${json['name'] ?? ''}',
        description: json['description'] as String?,
        format: json['format'] as String?,
        automaticLive: json['automatic_live'] == true,
      );

  final int id;
  final String name;
  final String? description;
  final String? format;
  final bool automaticLive;
}

/// Proxy playback capability advertised by the backend.
///
/// [forced] means the playlist already routes every stream through the proxy,
/// so the proxy cannot be turned off client-side — profile selection still
/// applies. [profiles] is the set of transcoding profiles this user may apply.
class ProxyCapability {
  const ProxyCapability({
    required this.forced,
    this.profiles = const <ProxyStreamProfile>[],
  });

  factory ProxyCapability.fromJson(Map<String, dynamic> json) =>
      ProxyCapability(
        forced: json['forced'] == true,
        profiles: _asList(json['profiles'])
            .whereType<Map<String, dynamic>>()
            .map(ProxyStreamProfile.fromJson)
            .toList(growable: false),
      );

  final bool forced;
  final List<ProxyStreamProfile> profiles;

  ProxyStreamProfile? get automaticLiveProfile =>
      profiles.where((profile) => profile.automaticLive).firstOrNull;
}

/// Content request capability advertised by the backend when guest content
/// requests (Sonarr/Radarr via ArrIntegration) are enabled for this playlist
/// auth. [contentTypes] is which of `movie`/`series` have an enabled,
/// guest-enabled integration behind them; [autoApproval] mirrors whether this
/// guest's requests are sent to Arr immediately or held for admin approval.
class RequestsCapability {
  const RequestsCapability({
    this.contentTypes = const <String>[],
    this.autoApproval = false,
  });

  factory RequestsCapability.fromJson(Map<String, dynamic> json) =>
      RequestsCapability(
        contentTypes: _asList(
          json['content_types'],
        ).map((type) => '$type').toList(growable: false),
        autoApproval: '${json['approval_behavior'] ?? ''}' == 'auto_approval',
      );

  final List<String> contentTypes;
  final bool autoApproval;

  bool supports(String type) => contentTypes.contains(type);
}

/// A Trakt, SIMKL or MDBList account M3U Editor already sends this login's
/// watch progress to (Integrations > Watch Tracking). [account] is the
/// account's display name, when the server knows it.
class ServerWatchHistoryAccount {
  const ServerWatchHistoryAccount({required this.provider, this.account});

  factory ServerWatchHistoryAccount.fromJson(Map<String, dynamic> json) =>
      ServerWatchHistoryAccount(
        provider: '${json['provider'] ?? ''}',
        account: _stringOrNull(json['account']),
      );

  /// `trakt`, `simkl` or `mdblist`.
  final String provider;
  final String? account;
}

class XtreamAuthResponse {
  const XtreamAuthResponse({
    required this.isAuthenticated,
    this.status,
    this.m3uEditorVersion,
    this.features = const <String>[],
    this.aiostreamsIntegrations = const <AIOStreamsIntegration>[],
    this.proxy,
    this.requests,
    this.sports,
    this.watchHistory = const <ServerWatchHistoryAccount>[],
    this.clientConfig,
  });

  final bool isAuthenticated;
  final String? status;
  final String? m3uEditorVersion;
  final List<String> features;
  final List<AIOStreamsIntegration> aiostreamsIntegrations;
  final ProxyCapability? proxy;
  final RequestsCapability? requests;
  final SportsCapability? sports;
  final List<ServerWatchHistoryAccount> watchHistory;

  /// Settings the editor manages for this login; null on editors without
  /// Settings Profiles.
  final ClientConfigCapability? clientConfig;

  bool hasFeature(String feature) => features.contains(feature);

  /// The server-side account for [provider] (`trakt`, `simkl` or `mdblist`), if any.
  ServerWatchHistoryAccount? serverWatchHistory(String provider) {
    for (final account in watchHistory) {
      if (account.provider == provider) return account;
    }
    return null;
  }

  bool get hasAioStreams =>
      hasFeature('aiostreams') && aiostreamsIntegrations.isNotEmpty;
  bool get hasProxy => hasFeature('proxy') && proxy != null;
  bool get hasRequests => hasFeature('requests') && requests != null;
  bool get hasSports => hasFeature('sports') && sports != null;
}

class XtreamSessionSnapshot {
  const XtreamSessionSnapshot._({
    required UserCredentials? credentials,
    required tz.Location serverLocation,
    required bool isM3UEditor,
  }) : _credentials = credentials,
       _serverLocation = serverLocation,
       _isM3UEditor = isM3UEditor;

  final UserCredentials? _credentials;
  final tz.Location _serverLocation;
  final bool _isM3UEditor;
}

class XtreamService {
  XtreamService({
    XtreamTransport? transport,
    CacheService? cache,
    Duration authenticateTimeout = const Duration(seconds: 30),
  }) : _transport = transport ?? createDefaultXtreamTransport(),
       _cache = cache,
       _authenticateTimeout = authenticateTimeout;

  static const _clientHeader = 'X-M3UE-Client';
  static const _clientValue = 'm3u-tv';
  static const _epgBatchSize = 100;

  final XtreamTransport _transport;
  final CacheService? _cache;

  // The shared transport has no response timeout (catalog downloads can be
  // slow), so the handshake bounds its own wait: a server that accepts the
  // socket but never answers (e.g. a host still cold-starting) must surface an
  // error instead of leaving the connect spinner up forever.
  final Duration _authenticateTimeout;
  UserCredentials? _credentials;
  tz.Location _serverLocation = tz.UTC;
  bool _isM3UEditor = false;
  final Generation _sessionGeneration = Generation();
  final Generation _authenticationGeneration = Generation();
  int _liveCategoryCacheSuppressions = 0;

  /// Last `get_vod_info` result per VOD id for this session, so a detail
  /// screen re-entered (or opened after the Home spotlight already fetched
  /// it) can paint immediately instead of waiting on another round trip.
  static const int _vodInfoCacheMaxEntries = 64;
  final LinkedHashMap<int, VodInfo> _vodInfoCache = LinkedHashMap();

  bool get isConfigured => _credentials != null;

  /// The IANA timezone name resolved from the server's `server_info.timezone`
  /// field during the last successful [authenticate] call.
  String get serverTimezone => _serverLocation.name;

  UserCredentials? get credentials => _credentials;

  XtreamSessionSnapshot snapshotSession() => XtreamSessionSnapshot._(
    credentials: _credentials,
    serverLocation: _serverLocation,
    isM3UEditor: _isM3UEditor,
  );

  void restoreSession(XtreamSessionSnapshot snapshot) {
    _credentials = snapshot._credentials;
    _serverLocation = snapshot._serverLocation;
    _isM3UEditor = snapshot._isM3UEditor;
    _vodInfoCache.clear();
    _sessionGeneration.advance();
    _authenticationGeneration.advance();
  }

  Future<XtreamAuthResponse> authenticate(UserCredentials credentials) async {
    final authenticationGeneration = _authenticationGeneration.advance();
    _vodInfoCache.clear();
    _sessionGeneration.advance();
    final normalized = credentials.normalized();
    final response = await _requestWithCredentials(
      normalized,
      null,
      headers: const {_clientHeader: _clientValue},
    ).timeout(_authenticateTimeout);
    final json = _asMap(response);

    if (json.containsKey('error')) {
      throw XtreamAuthException(AuthErrorCode.serverError, '${json['error']}');
    }

    final userInfo = _asMap(json['user_info']);
    final auth = _asInt(userInfo['auth']);
    final status = '${userInfo['status'] ?? userInfo['message'] ?? ''}';
    if (auth != 1) {
      final code = status.toLowerCase().contains('exp')
          ? AuthErrorCode.expired
          : AuthErrorCode.invalidCredentials;
      throw XtreamAuthException(
        code,
        status.isEmpty ? 'Authentication failed' : status,
      );
    }

    final m3uEditor = json['m3u_editor'];
    if (m3uEditor is! Map) {
      throw const XtreamAuthException(
        AuthErrorCode.notM3UEditor,
        'This app requires an m3u-editor backend.',
      );
    }

    final tzName =
        _stringOrNull(_asMap(json['server_info'])['timezone']) ?? 'UTC';
    late final tz.Location serverLocation;
    try {
      serverLocation = tz.getLocation(tzName);
    } on Exception catch (_) {
      serverLocation = tz.UTC;
    }
    final features = _asList(m3uEditor['features'])
        .map((feature) => '$feature')
        .where((feature) => feature.isNotEmpty)
        .toList(growable: false);
    final aiostreamsIntegrations = _asList(m3uEditor['aiostreams'])
        .whereType<Map<String, dynamic>>()
        .map(AIOStreamsIntegration.fromJson)
        .toList(growable: false);
    final proxyJson = m3uEditor['proxy'];
    final proxy = proxyJson is Map<String, dynamic>
        ? ProxyCapability.fromJson(proxyJson)
        : null;
    final requestsJson = m3uEditor['requests'];
    final requests = requestsJson is Map<String, dynamic>
        ? RequestsCapability.fromJson(requestsJson)
        : null;
    final sportsJson = m3uEditor['sports'];
    final sports = sportsJson is Map<String, dynamic>
        ? SportsCapability.fromJson(sportsJson)
        : null;
    final watchHistory = _asList(m3uEditor['watch_history'])
        .whereType<Map<String, dynamic>>()
        .map(ServerWatchHistoryAccount.fromJson)
        .where((account) => account.provider.isNotEmpty)
        .toList(growable: false);
    final clientConfigJson = m3uEditor['client_config'];
    final clientConfig = clientConfigJson is Map<String, dynamic>
        ? ClientConfigCapability.tryFromJson(clientConfigJson)
        : null;
    final authResponse = XtreamAuthResponse(
      isAuthenticated: true,
      status: status,
      m3uEditorVersion: '${m3uEditor['version'] ?? ''}',
      features: features,
      aiostreamsIntegrations: aiostreamsIntegrations,
      proxy: proxy,
      requests: requests,
      sports: sports,
      watchHistory: watchHistory,
      clientConfig: clientConfig,
    );
    if (!_authenticationGeneration.isStale(authenticationGeneration)) {
      _credentials = normalized;
      _isM3UEditor = true;
      _serverLocation = serverLocation;
    }
    return authResponse;
  }

  /// Seeds credentials from disk on boot without a live handshake, so cached
  /// content can be painted before [authenticate] validates them. The next
  /// [authenticate] call overwrites this with the normalized form and fills
  /// in the server location / feature flags.
  void hydrateCredentials(UserCredentials credentials) {
    _credentials ??= credentials.normalized();
  }

  /// Like [hydrateCredentials], replacing a session already open: what the
  /// previous login's handshake resolved no longer applies.
  void replaceCredentialsOffline(UserCredentials credentials) {
    _credentials = credentials.normalized();
    _isM3UEditor = false;
    _serverLocation = tz.UTC;
    _vodInfoCache.clear();
    _sessionGeneration.advance();
    _authenticationGeneration.advance();
  }

  void clearCredentials() {
    _credentials = null;
    _isM3UEditor = false;
    _serverLocation = tz.UTC;
    _vodInfoCache.clear();
    _sessionGeneration.advance();
    _authenticationGeneration.advance();
  }

  Future<List<Category>> getLiveCategories() async =>
      _categories('get_live_categories');
  Future<List<Category>> getLiveCategoriesUncached() async {
    _liveCategoryCacheSuppressions += 1;
    try {
      return await getLiveCategories();
    } finally {
      _liveCategoryCacheSuppressions -= 1;
    }
  }

  Future<List<Category>> getVodCategories() async =>
      _categories('get_vod_categories');
  Future<List<Category>> getSeriesCategories() async =>
      _categories('get_series_categories');

  Future<List<Channel>> getLiveStreams({String? categoryId}) async {
    final response = await _request(
      'get_live_streams',
      params: {'category_id': ?categoryId},
      wantsRawText: true,
    );
    if (response is XtreamRawResponse) {
      final c = _requireCredentials();
      return _parseLiveStreams(
        response,
        c.server,
        c.username,
        c.password,
      );
    }
    return _asList(response)
        .map((item) {
          final json = _asMap(item);
          final id = _asInt(json['stream_id']);
          return Channel.fromXtream(json, getLiveStreamUrl(id));
        })
        .toList(growable: false);
  }

  Future<List<VodItem>> getVodStreams({String? categoryId}) async {
    final response = await _request(
      'get_vod_streams',
      params: {'category_id': ?categoryId},
      wantsRawText: true,
    );
    if (response is XtreamRawResponse) {
      final c = _requireCredentials();
      return _parseVodStreams(response, c.server, c.username, c.password);
    }
    return _asList(response)
        .map((item) {
          final json = _asMap(item);
          final id = _asInt(json['stream_id']);
          final extension = '${json['container_extension'] ?? 'mp4'}';
          return VodItem.fromXtream(json, getVodStreamUrl(id, extension));
        })
        .toList(growable: false);
  }

  Future<VodInfo> getVodInfo(int vodId) async {
    final sessionGeneration = _sessionGeneration.current;
    final response = await _request(
      'get_vod_info',
      params: {'vod_id': '$vodId'},
    );
    final info = VodInfo.fromXtream(_asMap(response));
    if (!_sessionGeneration.isStale(sessionGeneration)) {
      _vodInfoCache
        ..remove(vodId)
        ..[vodId] = info;
      if (_vodInfoCache.length > _vodInfoCacheMaxEntries) {
        _vodInfoCache.remove(_vodInfoCache.keys.first);
      }
    }
    return info;
  }

  /// The last [getVodInfo] result for [vodId] this session, or null when it
  /// hasn't been fetched yet.
  VodInfo? cachedVodInfo(int vodId) => _vodInfoCache[vodId];

  /// Fetches an actor's TMDB details and filmography, annotated with which
  /// credits already exist in the current playlist's library. Prefer
  /// [personId] when known (from `CastMember.id`); [name] is a fallback the
  /// server resolves via a TMDB person search.
  Future<ActorFilmography> fetchActorFilmography({
    int? personId,
    String? name,
  }) async {
    final response = await _request(
      'get_actor_filmography',
      params: {'person_id': ?personId?.toString(), 'name': ?name},
    );
    return ActorFilmography.fromXtream(_asMap(response))!;
  }

  Future<List<Series>> getSeries({String? categoryId}) async {
    final response = await _request(
      'get_series',
      params: {'category_id': ?categoryId},
      wantsRawText: true,
    );
    if (response is XtreamRawResponse) {
      return _parseSeries(response);
    }
    return _asList(
      response,
    ).map((item) => Series.fromXtream(_asMap(item))).toList(growable: false);
  }

  /// Largest page m3u-editor's `get_dvr_recordings` returns (it caps
  /// `limit` at 200).
  static const int dvrRecordingsPageSize = 200;

  /// Upper bound on pages per full load (10,000 recordings), so a server that
  /// keeps returning full pages can't loop forever.
  static const int _dvrRecordingsMaxPages = 50;

  Future<List<DvrRecording>> getDvrRecordings({
    DvrRecordingStatus? status,
    int? limit,
    int? offset,
  }) async {
    final response = await _request(
      'get_dvr_recordings',
      params: _dvrRecordingsParams(status, limit, offset),
    );
    return _asList(response)
        .map((item) => DvrRecording.fromXtream(_asMap(item)))
        .toList(growable: false);
  }

  Future<List<DvrRecording>> getDvrRecordingsFor(
    UserCredentials credentials, {
    DvrRecordingStatus? status,
    int? limit,
    int? offset,
  }) async {
    final response = await _requestWithCredentials(
      credentials,
      'get_dvr_recordings',
      params: _dvrRecordingsParams(status, limit, offset),
    );
    return _asList(response)
        .map((item) => DvrRecording.fromXtream(_asMap(item)))
        .toList(growable: false);
  }

  static Map<String, String> _dvrRecordingsParams(
    DvrRecordingStatus? status,
    int? limit,
    int? offset,
  ) {
    final wireStatus = status == null ? null : dvrRecordingStatusToWire(status);
    return {
      'status': ?wireStatus,
      'limit': ?limit?.toString(),
      if (offset != null && offset > 0) 'offset': offset.toString(),
    };
  }

  /// Loads the whole DVR library (every status), page by page.
  Future<DvrRecordingsFetch> getAllDvrRecordings() => collectDvrRecordingPages(
    (offset) => getDvrRecordings(limit: dvrRecordingsPageSize, offset: offset),
  );

  Future<DvrRecordingsFetch> getAllDvrRecordingsFor(
    UserCredentials credentials,
  ) => collectDvrRecordingPages(
    (offset) => getDvrRecordingsFor(
      credentials,
      limit: dvrRecordingsPageSize,
      offset: offset,
    ),
  );

  /// Fetches pages of [dvrRecordingsPageSize] until a short page comes back.
  /// A failed first page is returned as [DvrRecordingsFetch.failed]; a later
  /// failure keeps what loaded and reports [DvrRecordingsLoadState.partial].
  /// Stops early when a page adds nothing new, which is what a server that
  /// ignores `offset` looks like.
  static Future<DvrRecordingsFetch> collectDvrRecordingPages(
    Future<List<DvrRecording>> Function(int offset) fetchPage,
  ) async {
    final recordings = <DvrRecording>[];
    final seen = <String>{};
    var offset = 0;
    for (var page = 0; page < _dvrRecordingsMaxPages; page++) {
      final List<DvrRecording> batch;
      try {
        batch = await fetchPage(offset);
      } on Object catch (error) {
        if (page == 0) {
          return DvrRecordingsFetch.failed(dvrRecordingsLoadStateFor(error));
        }
        return DvrRecordingsFetch(
          List<DvrRecording>.unmodifiable(recordings),
          state: DvrRecordingsLoadState.partial,
        );
      }
      var added = 0;
      for (final recording in batch) {
        if (seen.add(recording.uuid)) {
          recordings.add(recording);
          added++;
        }
      }
      if (batch.length < dvrRecordingsPageSize || added == 0) {
        return DvrRecordingsFetch(List<DvrRecording>.unmodifiable(recordings));
      }
      offset += batch.length;
    }
    return DvrRecordingsFetch(
      List<DvrRecording>.unmodifiable(recordings),
      state: DvrRecordingsLoadState.partial,
    );
  }

  Future<DvrRecording> getDvrRecording(String uuid) async {
    // m3u-editor's XtreamApiController::getDvrRecording() reads
    // `recording_id`, not `uuid`.
    final params = {'recording_id': uuid};
    final response = await _request('get_dvr_recording', params: params);
    return DvrRecording.fromXtream(_asMap(response));
  }

  Future<DvrRecording> getDvrRecordingFor(
    UserCredentials credentials,
    String uuid,
  ) async {
    final response = await _requestWithCredentials(
      credentials,
      'get_dvr_recording',
      params: {'recording_id': uuid},
    );
    return DvrRecording.fromXtream(_asMap(response));
  }

  /// Fetches DVR storage usage against quota via m3u-editor's
  /// `get_dvr_storage` action. Older servers without this action will
  /// return an error response, which callers should treat as "unsupported"
  /// and hide the feature rather than surfacing an error.
  Future<DvrStorageInfo> getDvrStorage() async {
    final response = await _request('get_dvr_storage');
    return DvrStorageInfo.fromXtream(_asMap(response));
  }

  Future<DvrStorageInfo> getDvrStorageFor(
    UserCredentials credentials,
  ) async {
    final response = await _requestWithCredentials(
      credentials,
      'get_dvr_storage',
    );
    return DvrStorageInfo.fromXtream(_asMap(response));
  }

  /// Schedules a one-shot DVR recording on m3u-editor's `schedule_dvr` action.
  ///
  /// The m3u-editor endpoint responds with an envelope:
  /// - Success: `{ success: true, rule_id: int, message: string }`
  /// - Failure: `{ error: string }` with HTTP 4xx
  ///
  /// Returns the created rule's id on success. Throws [XtreamDvrScheduleException]
  /// on failure so callers can surface the server's error message to the user
  /// instead of silently treating the failure as a successful schedule.
  Future<int> scheduleDvr({
    required int channelId,
    required String title,
    required DateTime startTime,
    required DateTime endTime,
  }) => scheduleDvrFor(
    _requireCredentials(),
    channelId: channelId,
    title: title,
    startTime: startTime,
    endTime: endTime,
  );

  Future<int> scheduleDvrFor(
    UserCredentials credentials, {
    required int channelId,
    required String title,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    final response = await _requestWithCredentials(
      credentials,
      'schedule_dvr',
      method: 'POST',
      body: {
        'channel_id': '$channelId',
        'title': title,
        'start_time': startTime.toUtc().toIso8601String(),
        'end_time': endTime.toUtc().toIso8601String(),
      },
    );
    final map = _asMap(response);
    final errorMessage = map['error'];
    if (errorMessage != null && '$errorMessage'.trim().isNotEmpty) {
      throw XtreamDvrScheduleException('$errorMessage');
    }
    final ruleId = int.tryParse('${map['rule_id'] ?? ''}');
    if (ruleId != null && ruleId > 0) {
      return ruleId;
    }
    throw const XtreamDvrScheduleException(
      'm3u-editor returned an unexpected response for schedule_dvr.',
    );
  }

  /// Cancels a scheduled or in-progress DVR recording on
  /// m3u-editor's `cancel_dvr_recording` action.
  ///
  /// Valid for statuses `scheduled` and `recording`. Server returns
  /// `{ success: true }` on success or HTTP 404 with `{ error }` if the
  /// recording is not found or no longer cancellable. Throws the standard
  /// request exception on failure so callers can surface the error message.
  Future<void> cancelDvrRecording(String uuid) =>
      cancelDvrRecordingFor(_requireCredentials(), uuid);

  Future<void> cancelDvrRecordingFor(
    UserCredentials credentials,
    String uuid,
  ) async {
    try {
      final response = await _requestWithCredentials(
        credentials,
        'cancel_dvr_recording',
        method: 'POST',
        body: {'recording_id': uuid},
      );
      final map = _asMap(response);
      final errorMessage = map['error'];
      if (errorMessage != null && '$errorMessage'.trim().isNotEmpty) {
        throw XtreamDvrScheduleException('$errorMessage');
      }
    } on XtreamHttpException catch (e) {
      throw XtreamDvrScheduleException(
        e.serverMessage ?? 'Recording not found or not cancellable',
      );
    }
  }

  /// Deletes a completed/failed/cancelled DVR recording on
  /// m3u-editor's `delete_dvr_recording` action.
  ///
  /// Server returns `{ success: true }` on success or HTTP 404 with
  /// `{ error }` if the recording is not found or not in a deletable
  /// state. Throws the standard request exception on failure.
  Future<void> deleteDvrRecording(String uuid) =>
      deleteDvrRecordingFor(_requireCredentials(), uuid);

  Future<void> deleteDvrRecordingFor(
    UserCredentials credentials,
    String uuid,
  ) async {
    try {
      final response = await _requestWithCredentials(
        credentials,
        'delete_dvr_recording',
        method: 'POST',
        body: {'recording_id': uuid},
      );
      final map = _asMap(response);
      final errorMessage = map['error'];
      if (errorMessage != null && '$errorMessage'.trim().isNotEmpty) {
        throw XtreamDvrScheduleException('$errorMessage');
      }
    } on XtreamHttpException catch (e) {
      throw XtreamDvrScheduleException(
        e.serverMessage ?? 'Recording not found or not deletable',
      );
    }
  }

  /// Searches every guest-enabled Arr integration for [query] via
  /// `request_search`. [type] restricts to `movie` or `series`; omit to
  /// search both. Throws [XtreamRequestException] on the documented error
  /// envelope (e.g. `providers_unavailable` when every provider failed).
  Future<List<ContentRequestSearchResult>> searchContentRequests(
    String query, {
    String? type,
    int page = 1,
    int perPage = 20,
  }) => searchContentRequestsFor(
    _requireCredentials(),
    query,
    type: type,
    page: page,
    perPage: perPage,
  );

  Future<List<ContentRequestSearchResult>> searchContentRequestsFor(
    UserCredentials credentials,
    String query, {
    String? type,
    int page = 1,
    int perPage = 20,
  }) async {
    final response = await _requestAction(
      () => _requestWithCredentials(
        credentials,
        'request_search',
        params: {
          'query': query,
          'type': ?type,
          'page': '$page',
          'per_page': '$perPage',
        },
      ),
    );
    final data = _asMap(_unwrapRequestEnvelope(response)['data']);
    return _asList(data['results'])
        .map((item) => ContentRequestSearchResult.fromJson(_asMap(item)))
        .toList(growable: false);
  }

  /// Submits a content request via `request_submit`. Requests the whole
  /// series for `type: 'series'` — m3u-editor monitors every season when no
  /// `seasons` selection is sent, so there's no per-season picker to wire up.
  ///
  /// Returns the created [MediaRequestSummary], whose `status` is either
  /// `pendingApproval` or `approved` depending on the guest's
  /// `auto_approve_requests` setting. Throws [XtreamRequestException] on
  /// failure (e.g. `already_requested`, `already_available`).
  Future<MediaRequestSummary> submitContentRequest({
    required String type,
    required int integrationId,
    required String externalId,
    List<int>? seasons,
  }) => submitContentRequestFor(
    _requireCredentials(),
    type: type,
    integrationId: integrationId,
    externalId: externalId,
    seasons: seasons,
  );

  Future<MediaRequestSummary> submitContentRequestFor(
    UserCredentials credentials, {
    required String type,
    required int integrationId,
    required String externalId,
    List<int>? seasons,
  }) async {
    final response = await _requestAction(
      () => _requestWithCredentials(
        credentials,
        'request_submit',
        method: 'POST',
        body: {
          'type': type,
          'integration_id': '$integrationId',
          'external_id': externalId,
          'seasons': ?seasons,
        },
      ),
    );
    final data = _asMap(_unwrapRequestEnvelope(response)['data']);
    return MediaRequestSummary.fromJson(_asMap(data['request']));
  }

  /// The requesting guest's own request history via `request_history`.
  Future<List<MediaRequestSummary>> getMediaRequests({
    int page = 1,
    int perPage = 50,
  }) async {
    final response = await _requestAction(
      () => _request(
        'request_history',
        params: {'page': '$page', 'per_page': '$perPage'},
      ),
    );
    final data = _asMap(_unwrapRequestEnvelope(response)['data']);
    return _asList(data['requests'])
        .map((item) => MediaRequestSummary.fromJson(_asMap(item)))
        .toList(growable: false);
  }

  /// Refreshes a single request's status via `request_status`, including
  /// live download progress once approved.
  Future<MediaRequestSummary> getMediaRequestStatus(int requestId) async {
    final response = await _requestAction(
      () => _request(
        'request_status',
        params: {'request_id': '$requestId'},
      ),
    );
    final data = _asMap(_unwrapRequestEnvelope(response)['data']);
    return MediaRequestSummary.fromJson(_asMap(data['request']));
  }

  /// Dismisses a completed or rejected request via `request_dismiss`.
  Future<void> dismissMediaRequest(int requestId) async {
    final response = await _requestAction(
      () => _request(
        'request_dismiss',
        method: 'POST',
        body: {'request_id': '$requestId'},
      ),
    );
    _unwrapRequestEnvelope(response);
  }

  /// Runs a `request_*` call, surfacing the documented error envelope as an
  /// [XtreamRequestException] even when m3u-editor sends it with an error
  /// status (409 `already_requested`, 429 `rate_limited`, 503
  /// `provider_unavailable`, ...), which the transport raises as an
  /// [XtreamHttpException]. Error responses without the envelope rethrow.
  Future<Object?> _requestAction(Future<Object?> Function() send) async {
    try {
      return await send();
    } on XtreamHttpException catch (error) {
      final body = error.bodyJson;
      if (body is Map && body['error'] is Map) _unwrapRequestEnvelope(body);
      rethrow;
    }
  }

  /// Unwraps the shared `request_*` action envelope
  /// (`{ api_version, data, meta? }` / `{ api_version, error: { code, message } }`),
  /// throwing [XtreamRequestException] on the error shape.
  Map<String, Object?> _unwrapRequestEnvelope(Object? response) {
    final envelope = _asMap(response);
    final error = envelope['error'];
    if (error != null) {
      final errorMap = _asMap(error);
      throw XtreamRequestException(
        '${errorMap['code'] ?? 'unknown'}',
        '${errorMap['message'] ?? 'The request could not be completed.'}',
      );
    }
    return envelope;
  }

  Future<SeriesInfo> getSeriesInfo(int seriesId) async {
    final response = await _request(
      'get_series_info',
      params: {'series_id': '$seriesId'},
    );
    final json = _asMap(response);
    final series = Series.fromXtream(_asMap(json['info']));
    final seasons = _asList(
      json['seasons'],
    ).map((item) => Season.fromXtream(_asMap(item))).toList();
    final episodeMap = <int, List<Episode>>{};
    final rawEpisodes = _asMap(json['episodes']);
    for (final entry in rawEpisodes.entries) {
      final seasonNumber = int.tryParse(entry.key) ?? 0;
      episodeMap[seasonNumber] = _asList(entry.value)
          .map((item) {
            final map = _asMap(item);
            final episode = Episode.fromXtream(
              map,
              streamUrl: getSeriesStreamUrl(
                '${map['id'] ?? ''}',
                '${map['container_extension'] ?? 'mp4'}',
              ),
            );
            if (episode.seasonNumber != 0) return episode;
            return Episode(
              id: episode.id,
              episodeNumber: episode.episodeNumber,
              title: episode.title,
              containerExtension: episode.containerExtension,
              seasonNumber: seasonNumber,
              plot: episode.plot,
              thumbnailUrl: episode.thumbnailUrl,
              rating: episode.rating,
              duration: episode.duration,
              releaseDate: episode.releaseDate,
              streamUrl: episode.streamUrl,
              edlUrl: episode.edlUrl,
              isDvrRecording: episode.isDvrRecording,
              dvrUuid: episode.dvrUuid,
            );
          })
          .toList(growable: false);
    }
    final resolvedSeasons = seasons.isNotEmpty
        ? seasons
        : episodeMap.keys
              .map(
                (number) => Season(
                  number: number,
                  name: 'Season $number',
                  episodeCount: episodeMap[number]!.length,
                ),
              )
              .toList();
    return SeriesInfo(
      series: series,
      seasons: resolvedSeasons,
      episodesBySeason: episodeMap,
      isDvrRecording: _asMap(json['info'])['dvr_recording'] == true,
    );
  }

  Future<List<Viewer>> getViewers() async => _asList(
    await _request('get_viewers'),
  ).map((item) => Viewer.fromJson(_asMap(item))).toList(growable: false);

  Future<Map<String, Object?>> getWatchStatus(
    UserCredentials credentials, {
    required String session,
    String? viewer,
    String? kind,
    int? streamId,
  }) async => _asMap(
    await _requestWithCredentials(
      credentials,
      'tv_watch_status',
      method: 'POST',
      body: {
        'session': session,
        if (viewer != null && viewer.isNotEmpty) 'viewer_id': viewer,
        if (kind != null && streamId != null) 'kind': kind,
        if (kind != null && streamId != null) 'stream_id': streamId,
      },
    ),
  );

  Future<Viewer> createViewer(String name) =>
      createViewerFor(_requireCredentials(), name);

  Future<Viewer> createViewerFor(
    UserCredentials credentials,
    String name,
  ) async => Viewer.fromJson(
    _asMap(
      await _requestWithCredentials(
        credentials,
        'create_viewer',
        method: 'POST',
        body: {'name': name},
      ),
    ),
  );

  Future<Progress?> getProgress(
    String viewerId,
    ContentType contentType,
    int streamId,
  ) async {
    final response = await _request(
      'get_progress',
      params: {
        'viewer_id': viewerId,
        'content_type': contentType.wireName,
        'stream_id': '$streamId',
      },
    );
    if (response == null) return null;
    return Progress.fromJson(_asMap(response), viewerId: viewerId);
  }

  /// The watch-history providers (`trakt`, `simkl`, `mdblist`) this device
  /// scrobbles to itself. Sent with every progress save so the server skips
  /// sending the same playback to its own account for that provider.
  List<String> Function()? clientScrobblers;

  Future<void> updateProgress(Progress progress) async =>
      _updateProgressFor(_requireCredentials(), progress);

  Future<void> _updateProgressFor(
    UserCredentials credentials,
    Progress progress,
  ) async {
    final scrobblers = clientScrobblers?.call() ?? const <String>[];
    await _requestWithCredentials(
      credentials,
      'update_progress',
      method: 'POST',
      body: {
        ...progress.toJson().map((key, value) => MapEntry(key, '$value')),
        if (scrobblers.isNotEmpty) 'client_scrobblers': scrobblers.join(','),
      },
    );
  }

  Future<void>? _playbackProgressInFlight;
  final _queuedPlaybackProgress =
      <(UserCredentials, String, ContentType, Object), Progress>{};

  /// The player's periodic progress report. While the previous one is still
  /// pending, the new report is queued instead (resolving `false`) and sent
  /// once that one settles; a newer report only replaces one for the same
  /// item. If the editor stops answering, a report every few seconds would
  /// otherwise pile up in the connection pool (Plezy a63c80ced), but dropping
  /// it outright could lose the position a closing player reports last.
  /// Explicit writes such as mark watched go through [updateProgress] and are
  /// never queued.
  Future<bool> reportPlaybackProgress(Progress progress) async {
    final credentials = _requireCredentials();
    if (_playbackProgressInFlight != null) {
      _queuedPlaybackProgress[(
            credentials,
            progress.viewerId,
            progress.contentType,
            progress.aioItemId ?? progress.streamId,
          )] =
          progress;
      return false;
    }
    final inFlight = _sendPlaybackProgress(credentials, progress);
    _playbackProgressInFlight = inFlight;
    await inFlight;
    return true;
  }

  /// Sends [first], then whatever report was queued meanwhile, until the
  /// queue is empty. Only [first]'s failure reaches its caller.
  Future<void> _sendPlaybackProgress(
    UserCredentials credentials,
    Progress first,
  ) async {
    Object? firstError;
    StackTrace? firstStack;
    var current = first;
    var currentCredentials = credentials;
    try {
      while (true) {
        try {
          await _updateProgressFor(currentCredentials, current);
        } on Object catch (error, stack) {
          if (identical(current, first)) {
            firstError = error;
            firstStack = stack;
          }
        }
        final queued = _queuedPlaybackProgress.entries.firstOrNull;
        if (queued == null) break;
        _queuedPlaybackProgress.remove(queued.key);
        currentCredentials = queued.key.$1;
        current = queued.value;
      }
    } finally {
      _playbackProgressInFlight = null;
    }
    if (firstError != null) Error.throwWithStackTrace(firstError, firstStack!);
  }

  /// Resolves once every pending playback report (including a queued one)
  /// has been sent, so a read right after playback sees the final position.
  Future<void> playbackProgressSettled() async {
    final inFlight = _playbackProgressInFlight;
    if (inFlight == null) return;
    try {
      await inFlight;
    } on Object {
      // The reporter already surfaced it; settling only waits.
    }
  }

  Future<List<Progress>> getSeriesProgress(
    String viewerId,
    int seriesId,
  ) async {
    final response = await _request(
      'get_series_progress',
      params: {'viewer_id': viewerId, 'series_id': '$seriesId'},
    );
    return _asList(response)
        .map((item) => Progress.fromJson(_asMap(item), viewerId: viewerId))
        .toList(growable: false);
  }

  Future<List<Progress>> getRecentlyWatched(
    String viewerId, {
    ContentType? type,
    int limit = 20,
  }) async {
    final response = await _request(
      'get_recently_watched',
      params: {
        'viewer_id': viewerId,
        'limit': '$limit',
        if (type != null) 'type': type.wireName,
        // Opt in to synthetic "up next" episode entries (editor >= v0.12.53; older editors ignore the param).
        'include_up_next': '1',
      },
    );
    return _asList(response)
        .map((item) => Progress.fromJson(_asMap(item), viewerId: viewerId))
        .toList(growable: false);
  }

  /// Server-authoritative favorites for a viewer. Each entry is a raw map with
  /// `content_type`, `stream_id`, `aio_item_id`, `imdb_id`, `tmdb_id`, and (for
  /// aiostreams entries) `title`, `thumbnail_url`, `item_type`,
  /// `aio_integration_id`, `favorited_at`.
  ///
  /// Pass [imdbId] instead of/alongside [contentType] to cross-reference: find
  /// every favorite of a title regardless of which content_type or source it
  /// was favorited under (e.g. an AIOStreams favorite showing up as "already
  /// favorited" on the equivalent Xtream VOD entry).
  Future<List<Map<String, Object?>>> getFavorites(
    String viewerId, {
    String? contentType,
    String? imdbId,
  }) async {
    final response = await _request(
      'get_favorites',
      params: {
        'viewer_id': viewerId,
        'content_type': ?contentType,
        'imdb_id': ?imdbId,
      },
    );
    return _asList(response).map(_asMap).toList(growable: false);
  }

  /// [imdbId]/[tmdbId] are only honored by the server for `aiostreams`
  /// favorites (addon content the server can't independently verify) — for
  /// `vod`/`series` the server always resolves cross-reference ids itself
  /// from the local Channel/Series row, ignoring any value passed here.
  Future<void> toggleFavorite({
    required String viewerId,
    required String contentType,
    int? streamId,
    String? aioItemId,
    required bool favorited,
    String? imdbId,
    String? tmdbId,
    String? title,
    String? thumbnailUrl,
    String? itemType,
    int? aioIntegrationId,
  }) async {
    await _request(
      'toggle_favorite',
      method: 'POST',
      body: {
        'viewer_id': viewerId,
        'content_type': contentType,
        'stream_id': ?streamId?.toString(),
        'aio_item_id': ?aioItemId,
        'favorited': '$favorited',
        'imdb_id': ?imdbId,
        'tmdb_id': ?tmdbId,
        'title': ?title,
        'thumbnail_url': ?thumbnailUrl,
        'item_type': ?itemType,
        'aio_integration_id': ?aioIntegrationId?.toString(),
      },
    );
  }

  /// One-time reconciliation of pre-existing local-only favorites into the
  /// account. Returns the merged, now-authoritative server set. Server only
  /// ever adds — never deletes — so this is safe to call speculatively.
  Future<List<Map<String, Object?>>> syncFavorites(
    String viewerId,
    List<Map<String, Object?>> favorites,
  ) async {
    final response = await _request(
      'sync_favorites',
      method: 'POST',
      body: {'viewer_id': viewerId, 'favorites': favorites},
    );
    return _asList(response).map(_asMap).toList(growable: false);
  }

  Future<List<EpgProgram>> getShortEpg(
    int streamId, {
    String? channelId,
    int limit = 8,
  }) async {
    final response = await _request(
      'get_short_epg',
      params: {'stream_id': '$streamId', 'limit': '$limit'},
      wantsRawText: true,
    );
    if (response is XtreamRawResponse) {
      return _parseEpgProgramsFromRaw(
        response,
        fallbackChannelId: channelId ?? '$streamId',
      );
    }
    return _parseEpgPrograms(
      response,
      fallbackChannelId: channelId ?? '$streamId',
    );
  }

  /// [dropPlaceholders] skips m3u-editor's synthetic gap-fill programmes
  /// (`dummy-` ids, titled with the channel name, "No information available").
  /// The catchup dialog asks for this: a retention day with no real cached
  /// EPG otherwise comes back as ~24 hourly placeholder rows, each of which
  /// would start a timeshift stream over dead air.
  Future<List<EpgProgram>> getEpgBatch(
    List<Channel> channels, {
    int limit = 8,
    DateTime? startDate,
    DateTime? endDate,
    bool dropPlaceholders = false,
  }) async {
    if (channels.isEmpty) return const <EpgProgram>[];
    final dates = <DateTime?>[null];
    if (startDate != null) {
      final firstDate = DateTime.utc(
        startDate.year,
        startDate.month,
        startDate.day,
      );
      final lastDate = endDate == null
          ? firstDate
          : DateTime.utc(endDate.year, endDate.month, endDate.day);
      if (lastDate.isBefore(firstDate)) {
        throw ArgumentError.value(
          endDate,
          'endDate',
          'Must not precede startDate',
        );
      }
      dates
        ..clear()
        ..addAll([
          for (
            var date = firstDate;
            !date.isAfter(lastDate);
            date = date.add(const Duration(days: 1))
          )
            date,
        ]);
    }
    final programs = <EpgProgram>[];
    for (var start = 0; start < channels.length; start += _epgBatchSize) {
      final chunk = channels
          .skip(start)
          .take(_epgBatchSize)
          .toList(growable: false);
      final channelIdsByStream = <String, String>{
        for (final channel in chunk)
          '${channel.id}':
              channel.epgChannelId ?? channel.tvgName ?? channel.name,
      };
      for (final date in dates) {
        final response = await _request(
          'get_epg_batch',
          params: {
            'stream_ids': chunk.map((channel) => '${channel.id}').join(','),
            'limit': '$limit',
            if (date != null) 'date': _formatEpgDate(date),
            // Opt-in extended metadata (artwork, category, S/E, rating,
            // new/premiere flags) for the guide preview; older editors
            // ignore the unknown param.
            'details': '1',
          },
          wantsRawText: true,
        );
        if (response is XtreamRawResponse) {
          programs.addAll(
            await _parseEpgProgramsFromRaw(
              response,
              channelIdsByStream: channelIdsByStream,
              dropPlaceholders: dropPlaceholders,
            ),
          );
        } else {
          programs.addAll(
            _parseEpgPrograms(
              response,
              channelIdsByStream: channelIdsByStream,
              dropPlaceholders: dropPlaceholders,
            ),
          );
        }
      }
    }
    programs.sort((a, b) => a.start.compareTo(b.start));
    return programs;
  }

  String getLiveStreamUrl(int streamId, {String format = 'm3u8'}) {
    final c = _requireCredentials();
    return '${c.server}/live/${c.username}/${c.password}/$streamId.$format';
  }

  String getCatchupStreamUrl(
    int streamId,
    DateTime start,
    Duration duration, {
    String extension = 'ts',
  }) {
    final c = _requireCredentials();
    final normalizedStart = tz.TZDateTime.from(start, _serverLocation);
    final startText = _formatTimeshiftStart(normalizedStart);
    final durationMinutes = duration.inMinutes;
    return '${c.server}/timeshift/${c.username}/${c.password}/$durationMinutes/$startText/$streamId.$extension';
  }

  static final RegExp _timeshiftWindowPattern = RegExp(
    r'/timeshift/([^/]+)/([^/]+)/\d+/[^/]+/',
  );

  /// Moves a [getCatchupStreamUrl] URL to a new [start] and [duration],
  /// keeping everything else, including any proxy or profile query the
  /// player appended. Null when [catchupUrl] isn't a timeshift URL.
  String? catchupStreamUrlAt(
    String catchupUrl,
    DateTime start,
    Duration duration,
  ) {
    final match = _timeshiftWindowPattern.firstMatch(catchupUrl);
    if (match == null) return null;
    final startText = _formatTimeshiftStart(
      tz.TZDateTime.from(start, _serverLocation),
    );
    return catchupUrl.replaceRange(
      match.start,
      match.end,
      '/timeshift/${match[1]}/${match[2]}/${duration.inMinutes}/$startText/',
    );
  }

  String getVodStreamUrl(int streamId, [String extension = 'mp4']) {
    final c = _requireCredentials();
    return '${c.server}/movie/${c.username}/${c.password}/$streamId.$extension';
  }

  String getSeriesStreamUrl(String episodeId, [String extension = 'mp4']) {
    final c = _requireCredentials();
    return '${c.server}/series/${c.username}/${c.password}/$episodeId.$extension';
  }

  /// Creates a persistent series recording rule on m3u-editor's
  /// `create_dvr_series_rule` action.
  ///
  /// Returns the new rule's integer id, or `0` if the response did not include
  /// one (treat as failure — callers should fall back to refreshing the rule
  /// list before deciding whether the create succeeded).
  ///
  /// All optional parameters follow **omit-to-inherit**: when a value is
  /// null the corresponding query key is dropped entirely so the server can
  /// fall back to `dvr_setting.default_*` instead of overriding the user's
  /// DVR settings with a guessed default.
  ///
  /// Throws [DvrSeriesRuleExistsException] (carrying the existing rule id
  /// when the server included it) on the A3 duplicate-guard 409. Throws
  /// any other [XtreamHttpException] unchanged.
  Future<int> createDvrSeriesRule({
    int? channelId,
    required String title,
    DvrMatchMode? matchMode,
    DvrSeriesMode? seriesMode,
    int? keepLast,
    int? priority,
    int? startEarlySeconds,
    int? endLateSeconds,
  }) async {
    final params = <String, String>{
      'title': title,
      if (channelId != null) 'channel_id': '$channelId',
      if (matchMode != null) 'match_mode': matchMode.wireValue,
      if (seriesMode != null) 'series_mode': seriesMode.wireValue,
      if (keepLast != null) 'keep_last': '$keepLast',
      if (priority != null) 'priority': '$priority',
      if (startEarlySeconds != null)
        'start_early_seconds': '$startEarlySeconds',
      if (endLateSeconds != null) 'end_late_seconds': '$endLateSeconds',
    };
    try {
      final response = await _request(
        'create_dvr_series_rule',
        params: params,
      );
      final map = _asMap(response);
      final id = map['rule_id'];
      if (id is num) return id.toInt();
      if (id is String) return int.tryParse(id) ?? 0;
      return 0;
    } on XtreamHttpException catch (error) {
      if (error.statusCode != 409) rethrow;
      final body = error.bodyJson;
      final ruleId =
          body is Map &&
              body['rule_id'] is num &&
              (body['duplicate'] == true || body['rule_id'] != null)
          ? (body['rule_id'] as num).toInt()
          : null;
      throw DvrSeriesRuleExistsException(
        error.serverMessage ?? 'Series rule already exists',
        ruleId: ruleId,
      );
    }
  }

  /// Lists every active series recording rule for the current playlist via
  /// m3u-editor's `list_dvr_series_rules` action.
  Future<List<DvrSeriesRule>> listDvrSeriesRules() async =>
      listDvrSeriesRulesFor(_requireCredentials());

  Future<List<DvrSeriesRule>> listDvrSeriesRulesFor(
    UserCredentials credentials,
  ) async {
    final response = await _requestWithCredentials(
      credentials,
      'list_dvr_series_rules',
    );
    return _asList(response)
        .map((item) => DvrSeriesRule.fromXtream(_asMap(item)))
        .toList(growable: false);
  }

  /// Deletes a series recording rule by integer id via m3u-editor's
  /// `delete_dvr_series_rule` action.
  Future<void> deleteDvrSeriesRule(int id) async {
    await _request(
      'delete_dvr_series_rule',
      params: {'rule_id': '$id'},
    );
  }

  /// Updates an existing series recording rule via m3u-editor's
  /// `update_dvr_series_rule` action.
  ///
  /// Omit-to-inherit ON UPDATE differs from create: absent fields keep their
  /// current value (they are never nulled out). Only fields the caller passes
  /// here are sent. [channel] follows the same rule: unchanged omits
  /// `channel_id`, any-channel sends it blank, and a pinned channel sends its id.
  Future<void> updateDvrSeriesRule({
    required int ruleId,
    DvrRuleChannelChange channel = const DvrRuleChannelChange.unchanged(),
    DvrMatchMode? matchMode,
    DvrSeriesMode? seriesMode,
    int? keepLast,
    int? priority,
    int? startEarlySeconds,
    int? endLateSeconds,
  }) async {
    final params = <String, String>{
      'rule_id': '$ruleId',
      if (channel.isChange) 'channel_id': '${channel.channelId ?? ''}',
      if (matchMode != null) 'match_mode': matchMode.wireValue,
      if (seriesMode != null) 'series_mode': seriesMode.wireValue,
      if (keepLast != null) 'keep_last': '$keepLast',
      if (priority != null) 'priority': '$priority',
      if (startEarlySeconds != null)
        'start_early_seconds': '$startEarlySeconds',
      if (endLateSeconds != null) 'end_late_seconds': '$endLateSeconds',
    };
    await _request(
      'update_dvr_series_rule',
      params: params,
    );
  }

  /// Searches EPG shows across the playlist's mapped channels via
  /// m3u-editor's `search_epg_shows` action. Returns shows grouped by
  /// normalized title, sorted by next-airing-first. Queries shorter than
  /// two characters short-circuit to an empty list rather than hitting the
  /// server.
  Future<List<EpgShow>> searchEpgShows(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const <EpgShow>[];
    final response = await _request(
      'search_epg_shows',
      params: {'q': trimmed},
    );
    return _asList(
      response,
    ).map((item) => EpgShow.fromXtream(_asMap(item))).toList(growable: false);
  }

  /// Games of [leagueIds] starting in [from, to) from m3u-editor's Sports
  /// integration ([SportsCapability.fixturesAction]), as the raw response.
  Future<Object?> getSportsFixtures(
    SportsCapability capability, {
    required Iterable<String> leagueIds,
    required DateTime from,
    required DateTime to,
  }) => _request(
    capability.fixturesAction,
    params: {
      'leagues': leagueIds.join(','),
      'from': '${from.millisecondsSinceEpoch ~/ 1000}',
      'to': '${to.millisecondsSinceEpoch ~/ 1000}',
    },
  );

  /// The channels showing each game of a day
  /// ([SportsCapability.channelsAction]), raw. A POST, because a device can
  /// list more leagues than fit in a URL.
  Future<Object?> getSportsChannels(
    SportsCapability capability, {
    required Iterable<String> leagueIds,
    required DateTime from,
    required DateTime to,
  }) => _request(
    capability.channelsAction,
    method: 'POST',
    body: {
      'leagues': leagueIds.join(','),
      'from': '${from.millisecondsSinceEpoch ~/ 1000}',
      'to': '${to.millisecondsSinceEpoch ~/ 1000}',
    },
  );

  /// An m3u-editor AIOStreams lookup ([AIOStreamsActions]), as the raw
  /// response.
  Future<Object?> getAioStreams(String action, Map<String, String> params) =>
      _request(action, params: params);

  /// The settings the editor manages for this login
  /// ([ClientConfigCapability.action]).
  Future<ClientConfig> getClientConfig(
    ClientConfigCapability capability,
  ) async {
    final json = await _request(
      capability.action,
      params: {'row_kinds': HomeScreenConfig.supportedRowKinds.join(',')},
    );
    if (json is! Map) {
      throw const FormatException('Unexpected client config response');
    }
    return ClientConfig.fromJson(Map<String, dynamic>.from(json));
  }

  /// One game's details ([SportsCapability.detailsAction]), raw.
  Future<Object?> getSportsFixtureDetails(
    SportsCapability capability, {
    required String leagueId,
    required String fixtureId,
  }) => _request(
    capability.detailsAction,
    params: {'league': leagueId, 'fixture': fixtureId},
  );

  /// Keeps the server's match watch alive while this credential is viewing.
  Future<void> watchFootballHalftime(
    String action,
    SportsFixture fixture,
  ) async {
    await _request(
      action,
      method: 'POST',
      body: {'league': fixture.league.id, 'fixture': fixture.id},
    );
  }

  /// Every team of [leagueId] ([SportsCapability.teamsAction]), raw.
  Future<Object?> getSportsTeams(
    SportsCapability capability,
    String leagueId,
  ) => _request(capability.teamsAction!, params: {'league': leagueId});

  /// [viewerId]'s followed teams.
  Future<List<FollowedSportsTeam>> getSportsFollows(
    SportsCapability capability,
    String viewerId,
  ) async => _sportsFollows(
    await _request(capability.followsAction!, params: {'viewer_id': viewerId}),
  );

  /// Follows [team] for [viewerId], or stops following it; returns the
  /// viewer's whole list.
  Future<List<FollowedSportsTeam>> toggleSportsFollow(
    SportsCapability capability, {
    required String viewerId,
    required FollowedSportsTeam team,
    required bool followed,
  }) async => _sportsFollows(
    await _request(
      capability.toggleFollowAction!,
      method: 'POST',
      body: {
        'viewer_id': viewerId,
        'team_key': team.key,
        'name': team.name,
        'followed': '$followed',
      },
    ),
  );

  /// Unions [follows] into [viewerId]'s (never removing any) and returns the
  /// merged list.
  Future<List<FollowedSportsTeam>> syncSportsFollows(
    SportsCapability capability, {
    required String viewerId,
    required List<FollowedSportsTeam> follows,
  }) async => _sportsFollows(
    await _request(
      capability.syncFollowsAction!,
      method: 'POST',
      body: {
        'viewer_id': viewerId,
        'follows': [
          for (final team in follows) {'team_key': team.key, 'name': team.name},
        ],
      },
    ),
  );

  static List<FollowedSportsTeam> _sportsFollows(Object? response) => [
    for (final raw in _asList(_asMap(response)['follows']))
      ?FollowedSportsTeam.fromServer(raw),
  ];

  Future<List<Category>> _categories(String action) async {
    final sessionGeneration = _sessionGeneration.current;
    final response = await _request(action);
    final categories = _asList(
      response,
    ).map((item) => Category.fromXtream(_asMap(item))).toList(growable: false);
    if (_liveCategoryCacheSuppressions == 0 &&
        action == 'get_live_categories' &&
        !_sessionGeneration.isStale(sessionGeneration)) {
      await _cache?.set('liveCategories', categories);
    }
    return categories;
  }

  Future<Object?> _request(
    String action, {
    Map<String, String> params = const {},
    Map<String, Object?> body = const {},
    String method = 'GET',
    bool wantsRawText = false,
  }) {
    return _requestWithCredentials(
      _requireCredentials(),
      action,
      params: params,
      body: body,
      method: method,
      wantsRawText: wantsRawText,
    );
  }

  Future<Object?> _requestWithCredentials(
    UserCredentials credentials,
    String? action, {
    Map<String, String> params = const {},
    Map<String, Object?> body = const {},
    Map<String, String> headers = const {},
    String method = 'GET',
    bool wantsRawText = false,
  }) {
    final requestHeaders = <String, String>{
      'Accept': 'application/json',
      if (_isM3UEditor) _clientHeader: _clientValue,
      ...headers,
    };
    return _transport(
      XtreamRequest(
        credentials: credentials,
        action: action,
        params: params,
        body: body,
        headers: requestHeaders,
        method: method,
        wantsRawText: wantsRawText,
      ),
    );
  }

  UserCredentials _requireCredentials() {
    final credentials = _credentials;
    if (credentials == null) {
      throw StateError('Xtream credentials not configured');
    }
    return credentials;
  }
}

Map<String, Object?> _asMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return value.cast<String, Object?>();
  return const <String, Object?>{};
}

List<Object?> _asList(Object? value) =>
    value is List ? value.cast<Object?>() : const <Object?>[];

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

// ---------------------------------------------------------------------------
// Off-isolate catalog parsing.
//
// The default IO transport hands back the raw JSON body for the big list
// endpoints (see [XtreamRequest.wantsRawText]). These helpers run `jsonDecode`
// AND the domain-object mapping in one hop so neither the multi-hundred-KB
// decode nor the construction of hundreds of thousands of model objects lands
// on the UI isolate. Below the threshold the spawn/copy overhead outweighs the
// work, so parse inline - mirrors `json_isolate.dart`.
// ---------------------------------------------------------------------------

const int _rawParseOffloadBytes = 32 * 1024;

Future<List<Channel>> _parseLiveStreams(
  XtreamRawResponse raw,
  String server,
  String username,
  String password,
) {
  List<Channel> parse() {
    final decoded = raw.decode();
    if (decoded is! List) return const <Channel>[];
    return decoded
        .map((item) {
          final json = _asMap(item);
          final id = _asInt(json['stream_id']);
          return Channel.fromXtream(
            json,
            '$server/live/$username/$password/$id.m3u8',
          );
        })
        .toList(growable: false);
  }

  return raw.length < _rawParseOffloadBytes
      ? Future.value(parse())
      : runOffMainIsolate(parse);
}

Future<List<VodItem>> _parseVodStreams(
  XtreamRawResponse raw,
  String server,
  String username,
  String password,
) {
  List<VodItem> parse() {
    final decoded = raw.decode();
    if (decoded is! List) return const <VodItem>[];
    return decoded
        .map((item) {
          final json = _asMap(item);
          final id = _asInt(json['stream_id']);
          final extension = '${json['container_extension'] ?? 'mp4'}';
          return VodItem.fromXtream(
            json,
            '$server/movie/$username/$password/$id.$extension',
          );
        })
        .toList(growable: false);
  }

  return raw.length < _rawParseOffloadBytes
      ? Future.value(parse())
      : runOffMainIsolate(parse);
}

Future<List<Series>> _parseSeries(XtreamRawResponse raw) {
  List<Series> parse() {
    final decoded = raw.decode();
    if (decoded is! List) return const <Series>[];
    return decoded
        .map((item) => Series.fromXtream(_asMap(item)))
        .toList(growable: false);
  }

  return raw.length < _rawParseOffloadBytes
      ? Future.value(parse())
      : runOffMainIsolate(parse);
}

// EPG sweep batches recur throughout the background sweep (not a one-time
// startup cost like the catalog lists above), so - unlike
// `_parseLiveStreams`/`_parseVodStreams`/`_parseSeries` - offload
// unconditionally rather than gating on `_rawParseOffloadBytes`: repeated
// small hops off the UI isolate beat repeated inline decodes stacking up as
// visible jank during the sweep. Only takes effect when the transport
// honored `wantsRawText` (the real IO transport); callers still branch on
// `response is XtreamRawResponse` and fall back to calling `_parseEpgPrograms`
// inline exactly as before, matching `getLiveStreams`/`getVodStreams`/
// `getSeries` above - an `await` on this is never inserted into a path that
// used to complete synchronously (an `await`, even of an already-available
// value, always yields a microtask in Dart, which broke callers relying on
// that synchronous completion, e.g. `AppStateController`'s unawaited EPG
// prime finishing before other awaited work in the same call chain).
// One long-lived worker serves the whole sweep instead of a fresh isolate
// per batch; it shuts itself down once the sweep goes quiet.
final BackgroundWorker _epgParseWorker = BackgroundWorker(
  debugName: 'epg-parse',
);

Future<List<EpgProgram>> _parseEpgProgramsFromRaw(
  XtreamRawResponse raw, {
  String? fallbackChannelId,
  Map<String, String> channelIdsByStream = const <String, String>{},
  bool dropPlaceholders = false,
}) => _epgParseWorker.run(
  () => _parseEpgPrograms(
    raw.decode(),
    fallbackChannelId: fallbackChannelId,
    channelIdsByStream: channelIdsByStream,
    dropPlaceholders: dropPlaceholders,
  ),
);

List<EpgProgram> _parseEpgPrograms(
  Object? response, {
  String? fallbackChannelId,
  Map<String, String> channelIdsByStream = const <String, String>{},
  bool dropPlaceholders = false,
}) {
  final programs = <EpgProgram>[];
  void addPrograms(Object? raw, String? channelId) {
    for (final item in _epgListingList(raw)) {
      final program = _epgProgramFromMap(
        _asMap(item),
        channelId,
        channelIdsByStream,
        dropPlaceholders: dropPlaceholders,
      );
      if (program != null) programs.add(program);
    }
  }

  if (response is Map) {
    final json = response.cast<String, Object?>();
    final listings =
        json['epg_listings'] ??
        json['listings'] ??
        json['programmes'] ??
        json['programs'];
    if (listings != null) {
      addPrograms(listings, fallbackChannelId);
    } else {
      for (final entry in json.entries) {
        final resolved = channelIdsByStream[entry.key] ?? entry.key;
        addPrograms(entry.value, resolved);
      }
    }
  } else {
    addPrograms(response, fallbackChannelId);
  }
  programs.sort((a, b) => a.start.compareTo(b.start));
  return programs;
}

List<Object?> _epgListingList(Object? value) {
  if (value is List) return value.cast<Object?>();
  if (value is Map) {
    final json = value.cast<String, Object?>();
    return _asList(
      json['epg_listings'] ??
          json['listings'] ??
          json['programmes'] ??
          json['programs'],
    );
  }
  return const <Object?>[];
}

EpgProgram? _epgProgramFromMap(
  Map<String, Object?> json,
  String? fallbackChannelId,
  Map<String, String> channelIdsByStream, {
  bool dropPlaceholders = false,
}) {
  // m3u-editor fills EPG gaps with synthetic hourly rows whose id is
  // `dummy-<md5>` (see XtreamApiController get_epg_batch).
  final isPlaceholder =
      _stringOrNull(json['id'])?.startsWith('dummy-') ?? false;
  if (dropPlaceholders && isPlaceholder) return null;
  final streamId = _stringOrNull(json['stream_id']);
  // Prefer the caller-resolved key (fallbackChannelId, derived from the
  // stream→channel mapping) so that EpgService stores programs under the same
  // key that lookupForChannel() will later use.  The program's own channel_id
  // field refers to the EPG source's internal ID, which differs from the TVG
  // ID carried in channel.epgChannelId and is therefore useless for lookups.
  final channelId =
      fallbackChannelId ??
      _stringOrNull(json['channel_id']) ??
      _stringOrNull(json['epg_channel_id']) ??
      (streamId == null ? null : channelIdsByStream[streamId]);
  if (channelId == null || channelId.isEmpty) return null;
  final start = _parseEpgTime(
    json['start_timestamp'] ?? json['start'] ?? json['start_time'],
  );
  final end = _parseEpgTime(
    json['stop_timestamp'] ??
        json['end_timestamp'] ??
        json['end'] ??
        json['stop'] ??
        json['end_time'],
  );
  if (start == null || end == null || !end.isAfter(start)) return null;
  return EpgProgram(
    channelId: channelId,
    title: _decodeBase64WhenApplicable(
      _stringOrNull(json['title']) ?? _stringOrNull(json['name']) ?? '',
    ),
    description: _decodeBase64WhenApplicable(
      _stringOrNull(json['description']) ?? _stringOrNull(json['desc']) ?? '',
    ),
    start: start,
    end: end,
    subtitle: _decodedSubtitle(json['subtitle']),
    iconUrl: nullIfBlank(_stringOrNull(json['icon'])),
    posterUrl: nullIfBlank(_stringOrNull(json['poster_url'])),
    // Newer editors no longer reuse an episode still as the backdrop; fall
    // back to `still_url` so the guide keeps landscape art for those rows.
    backdropUrl:
        nullIfBlank(_stringOrNull(json['backdrop_url'])) ??
        nullIfBlank(_stringOrNull(json['still_url'])),
    category: nullIfBlank(_stringOrNull(json['category'])),
    rating: nullIfBlank(_stringOrNull(json['rating'])),
    season: _positiveIntOrNull(json['season']),
    episode: _positiveIntOrNull(json['episode']),
    year: _positiveIntOrNull(json['year']),
    isNew: _isTruthyFlag(json['is_new']),
    isPremiere: _isTruthyFlag(json['premiere']),
    isRepeat: _isTruthyFlag(json['previously_shown']),
    isPlaceholder: isPlaceholder,
  );
}

int? _positiveIntOrNull(Object? value) {
  final parsed = value is num ? value.toInt() : int.tryParse('${value ?? ''}');
  return parsed != null && parsed > 0 ? parsed : null;
}

bool _isTruthyFlag(Object? value) =>
    value == true || value == 1 || value == '1' || value == 'true';

DateTime? _parseEpgTime(Object? value) {
  if (value == null) return null;
  if (value is int) return _fromEpoch(value);
  if (value is num) return _fromEpoch(value.toInt());
  final text = '$value'.trim();
  if (text.isEmpty) return null;
  final numeric = int.tryParse(text);
  if (numeric != null) return _fromEpoch(numeric);
  final parsed = DateTime.tryParse(text);
  if (parsed != null) return parsed.isUtc ? parsed : parsed.toUtc();
  final xtream = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2})$',
  ).firstMatch(text);
  if (xtream == null) return null;
  return DateTime.utc(
    int.parse(xtream.group(1)!),
    int.parse(xtream.group(2)!),
    int.parse(xtream.group(3)!),
    int.parse(xtream.group(4)!),
    int.parse(xtream.group(5)!),
    int.parse(xtream.group(6)!),
  );
}

DateTime _fromEpoch(int value) {
  final milliseconds = value > 9999999999 ? value : value * 1000;
  return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}

final _base64LikeText = RegExp(r'^[A-Za-z0-9+/]+={0,2}$');

/// True if [text] contains a control character other than tab/LF/CR. Real
/// programme text never contains these, but short all-letter plain-text
/// values (e.g. a one-word episode subtitle like "GAME") can coincidentally
/// satisfy the base64 shape check and "decode" into byte garbage, so this
/// gate rejects that outcome and falls back to the original plain text.
bool _hasControlCharacters(String text) => text.codeUnits.any(
  (unit) => unit < 0x20 && unit != 0x09 && unit != 0x0A && unit != 0x0D,
);

String _decodeBase64WhenApplicable(String value) {
  if (value.isEmpty) return value;
  final text = value.trim();
  if (text.length % 4 != 0 || !_base64LikeText.hasMatch(text)) {
    return value;
  }
  try {
    final normalized = base64.normalize(text);
    final decoded = utf8.decode(
      base64.decode(normalized),
      allowMalformed: false,
    );
    if (decoded.isEmpty || _hasControlCharacters(decoded)) return value;
    return decoded;
  } on FormatException {
    return value;
  }
}

String _formatTimeshiftStart(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  final year = value.year.toString().padLeft(4, '0');
  final month = twoDigits(value.month);
  final day = twoDigits(value.day);
  final hour = twoDigits(value.hour);
  final minute = twoDigits(value.minute);
  return '$year-$month-$day:$hour-$minute';
}

String _formatEpgDate(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${value.year.toString().padLeft(4, '0')}-${twoDigits(value.month)}-${twoDigits(value.day)}';
}

String? _stringOrNull(Object? value) {
  if (value == null) return null;
  final text = '$value';
  return text.isEmpty ? null : text;
}

String? _decodedSubtitle(Object? value) {
  final raw = _stringOrNull(value);
  return raw == null ? null : nullIfBlank(_decodeBase64WhenApplicable(raw));
}
