import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/services/persistent_store.dart';
import 'package:m3u_tv/services/saved_multiviews_service.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('saved_multiviews');
  });

  tearDown(() => directory.delete(recursive: true));

  SavedMultiviewsService open([String file = 'state.json']) =>
      SavedMultiviewsService(
        store: PersistentJsonStore(file: File('${directory.path}/$file')),
      );

  test('keeps names, channels and their order across restarts', () async {
    await open().create(' Sunday Football ', [7, 3, 5]);

    final views = await open().all();

    expect(views.single.name, 'Sunday Football');
    expect(views.single.channelIds, [7, 3, 5]);
  });

  test('renames, changes channels and deletes one view only', () async {
    final service = open();
    await service.create('One', [1]);
    await service.create('Two', [2]);
    final [one, two] = await service.all();
    expect(one.id, isNot(two.id));

    await service.rename(one.id, 'First');
    await service.updateChannels(one.id, (ids) => [...ids, 9]);
    var views = await service.all();
    expect(views.map((view) => view.name), ['First', 'Two']);
    expect(views.first.channelIds, [1, 9]);

    await service.delete(one.id);
    views = await service.all();
    expect(views.map((view) => view.name), ['Two']);
  });

  test('finds a view by name in any case', () async {
    final service = open();
    await service.create('News Wall', [1]);

    expect((await service.findByName(' news wall '))?.name, 'News Wall');
    expect(await service.findByName('news'), isNull);
  });

  test('keeps each playlist apart', () async {
    var scope = 'a';
    final service = open()..playlistScope = () => scope;
    await service.create('A', [1]);
    scope = 'b';
    expect(await service.all(), isEmpty);
    await service.create('B', [2]);

    await service.clearPlaylistState('b');
    expect(await service.all(), isEmpty);
    scope = 'a';
    expect((await service.all()).single.name, 'A');
  });
}
