// ignore_for_file: prefer_initializing_formals

import 'package:flutter/foundation.dart';
import 'package:m3u_tv/services/async_lifecycle.dart';
import 'package:m3u_tv/services/persistent_store.dart';
import 'package:m3u_tv/services/saved_playlists_service.dart';

/// A named set of live channels, opened together in the Multiview grid.
@immutable
class SavedMultiview {
  const SavedMultiview({
    required this.id,
    required this.name,
    required this.channelIds,
  });

  static SavedMultiview? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final channels = json['channels'];
    if (id is! String || name is! String || channels is! List) return null;
    return SavedMultiview(
      id: id,
      name: name,
      channelIds: List.unmodifiable(
        channels.whereType<num>().map((id) => id.toInt()),
      ),
    );
  }

  final String id;
  final String name;

  /// In grid order. An id stays when its channel is hidden or gone from the
  /// playlist, so the view is whole again once the channel is back.
  final List<int> channelIds;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'channels': channelIds,
  };

  SavedMultiview copyWith({String? name, List<int>? channelIds}) =>
      SavedMultiview(
        id: id,
        name: name ?? this.name,
        channelIds: channelIds ?? this.channelIds,
      );
}

/// The user's saved multiviews, on this device, separately for each saved
/// playlist (channel ids are per editor).
class SavedMultiviewsService extends ChangeNotifier {
  SavedMultiviewsService({PersistentJsonStore? store}) : _store = store;

  static const _storeKey = 'm3ue_tv_saved_multiviews';

  final PersistentJsonStore? _store;
  final SerialQueue _writes = SerialQueue();
  final Map<String, List<SavedMultiview>> _cache = {};

  PlaylistScope? playlistScope;

  Future<List<SavedMultiview>> all() => _readAll(_storageKey());

  /// The view called [name], in any case.
  Future<SavedMultiview?> findByName(String name) async {
    final wanted = _nameKey(name);
    return (await all())
        .where((view) => _nameKey(view.name) == wanted)
        .firstOrNull;
  }

  Future<void> create(String name, List<int> channelIds) => _update(
    (views) => [
      ...views,
      SavedMultiview(
        id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
        name: name.trim(),
        channelIds: List.unmodifiable(channelIds),
      ),
    ],
  );

  Future<void> rename(String id, String name) =>
      _replace(id, (view) => view.copyWith(name: name.trim()));

  /// Changes a view's channels. [change] gets the ids as they are once every
  /// edit before this one is saved, so quick edits never undo each other.
  Future<void> updateChannels(
    String id,
    List<int> Function(List<int> channelIds) change,
  ) => _replace(
    id,
    (view) =>
        view.copyWith(channelIds: List.unmodifiable(change(view.channelIds))),
  );

  Future<void> delete(String id) =>
      _update((views) => [...views.where((view) => view.id != id)]);

  Future<void> _replace(
    String id,
    SavedMultiview Function(SavedMultiview view) change,
  ) => _update(
    (views) => [
      for (final view in views)
        if (view.id == id) change(view) else view,
    ],
  );

  Future<void> _update(
    List<SavedMultiview> Function(List<SavedMultiview> views) change,
  ) {
    final key = _storageKey();
    return _writes.run(() async {
      final next = List<SavedMultiview>.unmodifiable(
        change(await _readAll(key)),
      );
      await _store?.write(key, [for (final view in next) view.toJson()]);
      _cache[key] = next;
      notifyListeners();
    });
  }

  /// Forgets the views of the playlist with [scope].
  Future<void> clearPlaylistState(String? scope) {
    final key = playlistScopedKey(_storeKey, scope);
    return _writes.run(() async {
      await _store?.delete(key);
      _cache.remove(key);
      notifyListeners();
    });
  }

  String _storageKey() => playlistScopedKey(_storeKey, playlistScope?.call());

  Future<List<SavedMultiview>> _readAll(String key) async {
    final cached = _cache[key];
    if (cached != null) return cached;
    final raw = await _store?.read(key);
    // A write may have landed while this was reading.
    return _cache[key] ??= List.unmodifiable([
      if (raw is List) ...raw.map(SavedMultiview.fromJson).nonNulls,
    ]);
  }

  static String _nameKey(String name) => name.trim().toLowerCase();
}
