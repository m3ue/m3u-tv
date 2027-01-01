import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

enum DeepLinkContentType { live, vod, series }

/// A parsed `m3utv://` link.
@immutable
sealed class DeepLink {
  const DeepLink();

  static const scheme = 'm3utv';

  /// Null for anything that isn't a well-formed link the app supports.
  static DeepLink? parse(String link) {
    final uri = Uri.tryParse(link.trim());
    if (uri == null || uri.scheme.toLowerCase() != scheme) return null;
    final action = uri.host.isNotEmpty
        ? uri.host
        : uri.pathSegments.firstOrNull ?? '';
    final Map<String, String> query;
    try {
      query = {
        for (final entry in uri.queryParameters.entries)
          entry.key.toLowerCase(): entry.value,
      };
    } on FormatException {
      // Percent-encoding that isn't UTF-8.
      return null;
    }
    return switch (action.toLowerCase()) {
      'play' => DeepLinkRequest._fromQuery(query),
      'multiview' => MultiviewDeepLink._fromQuery(query),
      _ => null,
    };
  }
}

/// `m3utv://multiview?name=Sunday%20Football` opens a saved multiview,
/// `m3utv://multiview?stream_ids=1,2,3` these live channels.
class MultiviewDeepLink extends DeepLink {
  const MultiviewDeepLink.named(String this.name) : channelIds = const [];

  const MultiviewDeepLink.channels(this.channelIds) : name = null;

  static MultiviewDeepLink? _fromQuery(Map<String, String> query) {
    final name = query['name']?.trim() ?? '';
    if (name.isNotEmpty) return MultiviewDeepLink.named(name);
    final ids = <int>{
      for (final raw in (query['stream_ids'] ?? '').split(','))
        if (int.tryParse(raw.trim()) case final id? when id > 0) id,
    };
    return ids.isEmpty ? null : MultiviewDeepLink.channels([...ids]);
  }

  final String? name;
  final List<int> channelIds;

  @override
  bool operator ==(Object other) =>
      other is MultiviewDeepLink &&
      other.name == name &&
      listEquals(other.channelIds, channelIds);

  @override
  int get hashCode => Object.hash(name, Object.hashAll(channelIds));

  @override
  String toString() => 'MultiviewDeepLink($name, $channelIds)';
}

/// A play link, `m3utv://play?type=live&stream_id=16777`. The ids are the
/// ones the Xtream API hands out (`stream_id`, `series_id`).
class DeepLinkRequest extends DeepLink {
  const DeepLinkRequest({required this.type, required this.id});

  final DeepLinkContentType type;
  final int id;

  /// `type` defaults to live; `id` and (for series) `series_id` are accepted
  /// for `stream_id`. A `url` stands in for both when it is an Xtream stream
  /// address, the only thing some senders can fill in.
  static DeepLinkRequest? _fromQuery(Map<String, String> query) {
    if (query['url'] case final url?) return _fromStreamUrl(url);
    final type = switch ((query['type'] ?? 'live').toLowerCase()) {
      'live' || 'channel' => DeepLinkContentType.live,
      'vod' || 'movie' => DeepLinkContentType.vod,
      'series' => DeepLinkContentType.series,
      _ => null,
    };
    if (type == null) return null;
    final rawId =
        query['stream_id'] ??
        (type == DeepLinkContentType.series ? query['series_id'] : null) ??
        query['id'];
    final id = int.tryParse(rawId ?? '');
    if (id == null || id <= 0) return null;
    return DeepLinkRequest(type: type, id: id);
  }

  /// Only the id is taken from [url]: what plays always comes from the
  /// active playlist, never from an address a link brings along.
  static DeepLinkRequest? _fromStreamUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    final segments = uri.path.split('/').where((s) => s.isNotEmpty).toList();
    // [prefix/]user/password/id[.ext]
    if (segments.length < 3) return null;
    final id = int.tryParse(segments.last.split('.').first);
    if (id == null || id <= 0) return null;
    final type = switch (segments.length > 3
        ? segments[segments.length - 4].toLowerCase()
        : 'live') {
      'movie' => DeepLinkContentType.vod,
      // The id is an episode's there, which the catalog doesn't list.
      'series' => null,
      _ => DeepLinkContentType.live,
    };
    return type == null ? null : DeepLinkRequest(type: type, id: id);
  }

  @override
  bool operator ==(Object other) =>
      other is DeepLinkRequest && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);

  @override
  String toString() => 'DeepLinkRequest(${type.name}, $id)';
}

/// Keeps `m3utv://` links away from the router. Flutter's own deep linking
/// also offers a link as a page address, and go_router replaces the whole app
/// with its "Page Not Found" for one. The platforms' manifests turn that off;
/// this covers an engine that does it anyway.
class DeepLinkRouteGuard with WidgetsBindingObserver {
  DeepLinkRouteGuard._();

  static final DeepLinkRouteGuard _instance = DeepLinkRouteGuard._();

  /// Call before the router is built: the first observer to claim a route
  /// wins.
  static void install() {
    WidgetsBinding.instance
      ..removeObserver(_instance)
      ..addObserver(_instance);
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) =>
      SynchronousFuture(
        routeInformation.uri.scheme.toLowerCase() == DeepLink.scheme,
      );
}

/// Receives `m3utv://` links the system opened the app with (tvOS, iOS,
/// Android); a no-op where the native side has no channel.
///
/// Channel: `m3u_tv/deep_link`
///   Dart -> native: `getInitialLink` (the link that arrived before Dart
///   was listening, handed over once)
///   Native -> Dart: `onLink` (url)
class DeepLinkService {
  DeepLinkService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'm3u_tv/deep_link';

  static final DeepLinkService instance = DeepLinkService();

  final MethodChannel _channel;
  ValueChanged<DeepLink>? _onLink;

  /// Starts delivering links to [onLink], beginning with the one that
  /// launched the app, if any. One listener at a time.
  Future<void> start(ValueChanged<DeepLink> onLink) async {
    _onLink = onLink;
    _channel.setMethodCallHandler(_handleCall);
    try {
      _deliver(await _channel.invokeMethod<String>('getInitialLink'));
    } on MissingPluginException {
      // Desktop, web, and native builds that predate the channel.
    } on PlatformException catch (error) {
      debugPrint('[DeepLink] getInitialLink failed: ${error.message}');
    }
  }

  void stop(ValueChanged<DeepLink> onLink) {
    if (_onLink != onLink) return;
    _onLink = null;
    _channel.setMethodCallHandler(null);
  }

  Future<void> _handleCall(MethodCall call) async {
    if (call.method != 'onLink') throw MissingPluginException();
    final arguments = call.arguments;
    _deliver(arguments is String ? arguments : null);
  }

  void _deliver(String? link) {
    final onLink = _onLink;
    if (link == null || onLink == null) return;
    final request = DeepLink.parse(link);
    if (request == null) {
      debugPrint('[DeepLink] Ignored unsupported link');
      return;
    }
    onLink(request);
  }
}
