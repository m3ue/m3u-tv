import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/xtream_service.dart';

typedef WatchingViewer = ({String name, String title, String? avatar});

class TvWatchStatus {
  const TvWatchStatus({
    required this.viewers,
    required this.additional,
    this.used,
    this.limit,
  });

  factory TvWatchStatus.fromJson(Map<String, Object?> data) => TvWatchStatus(
    viewers: [
      if (data['viewers'] case final List<Object?> viewers)
        for (final viewer in viewers)
          if (viewer case {
            'name': final String name,
            'title': final String title,
          })
            (
              name: name,
              title: title,
              avatar: switch (viewer['avatar']) {
                final String value => value,
                _ => null,
              },
            ),
    ],
    additional: switch (data['additional']) {
      int value => value,
      _ => 0,
    },
    used: switch (data['used']) {
      int value => value,
      _ => null,
    },
    limit: switch (data['limit']) {
      int value => value,
      _ => null,
    },
  );

  final List<WatchingViewer> viewers;
  final int additional;
  final int? used;
  final int? limit;

  int get count => viewers.length + additional;
  bool get full => limit != null && limit! > 0 && (used ?? 0) >= limit!;
}

/// Keeps one short-lived presence per player instance. Requests never queue
/// more than one refresh behind playback or account changes.
class TvWatchStatusController extends ValueNotifier<TvWatchStatus?> {
  TvWatchStatusController(this._xtream) : super(null);

  final XtreamService _xtream;
  final String _session = _newSession();
  ({UserCredentials credentials, String? viewer})? _source;
  ({String kind, int streamId})? _item;
  Timer? _timer;
  bool _pending = false;
  bool _running = false;
  bool _disposed = false;

  static String _newSession() {
    final random = Random.secure();
    return base64UrlEncode(
      List.generate(16, (_) => random.nextInt(256)),
    ).substring(0, 22);
  }

  void configure(UserCredentials? credentials, String? viewer) {
    final next = credentials == null
        ? null
        : (credentials: credentials, viewer: viewer);
    if (_source == next) return;
    final previous = _source;
    _source = next;
    // The old viewer's presence expires independently; retaining the item
    // lets the new viewer show the current programme immediately.
    if (previous?.credentials != credentials) _item = null;
    value = null;
    _timer?.cancel();
    if (next != null) {
      _timer = Timer.periodic(const Duration(seconds: 10), (_) => _refresh());
      _refresh();
    }
  }

  void setPlaying(String? kind, int? streamId) {
    final next =
        streamId != null &&
            streamId > 0 &&
            const {'live', 'vod', 'series'}.contains(kind)
        ? (kind: kind!, streamId: streamId)
        : null;
    if (next == _item) return;
    _item = next;
    _refresh();
  }

  void _refresh() {
    if (_source == null || _disposed) return;
    _pending = true;
    if (!_running) unawaited(_drain());
  }

  Future<void> _drain() async {
    _running = true;
    try {
      while (_pending && !_disposed && _source != null) {
        _pending = false;
        final source = _source!;
        final item = _item;
        try {
          final data = await _xtream.getWatchStatus(
            source.credentials,
            session: _session,
            viewer: source.viewer,
            kind: item?.kind,
            streamId: item?.streamId,
          );
          if (!_disposed && _source == source && _item == item) {
            value = TvWatchStatus.fromJson(data);
          }
        } on Object {
          if (!_disposed && _source == source) value = null;
        }
      }
    } finally {
      _running = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
