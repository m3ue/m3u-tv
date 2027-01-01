import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/services/deep_link_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeepLinkRequest.parse', () {
    test('reads a live channel link', () {
      expect(
        DeepLink.parse('m3utv://play?type=live&stream_id=16777'),
        const DeepLinkRequest(type: DeepLinkContentType.live, id: 16777),
      );
    });

    test('reads vod and series links', () {
      expect(
        DeepLink.parse('m3utv://play?type=vod&stream_id=42'),
        const DeepLinkRequest(type: DeepLinkContentType.vod, id: 42),
      );
      expect(
        DeepLink.parse('m3utv://play?type=series&stream_id=7'),
        const DeepLinkRequest(type: DeepLinkContentType.series, id: 7),
      );
      expect(
        DeepLink.parse('m3utv://play?type=series&series_id=7'),
        const DeepLinkRequest(type: DeepLinkContentType.series, id: 7),
      );
    });

    test('defaults to live and ignores case', () {
      expect(
        DeepLink.parse('M3UTV://PLAY?Stream_ID=5'),
        const DeepLinkRequest(type: DeepLinkContentType.live, id: 5),
      );
      expect(
        DeepLink.parse('m3utv:///play?type=LIVE&id=5'),
        const DeepLinkRequest(type: DeepLinkContentType.live, id: 5),
      );
    });

    test('takes the stream id out of an Xtream address', () {
      DeepLink? parse(String url) =>
          DeepLink.parse('m3utv://play?url=${Uri.encodeComponent(url)}');
      const live = DeepLinkRequest(type: DeepLinkContentType.live, id: 16777);

      expect(parse('http://tv.local:36400/live/me/s%23cret/16777.m3u8'), live);
      expect(parse('https://example.com/me/secret/16777'), live);
      expect(
        parse('https://example.com/movie/me/secret/42.mkv'),
        const DeepLinkRequest(type: DeepLinkContentType.vod, id: 42),
      );
      expect(parse('https://example.com/series/me/secret/9.mkv'), isNull);
      expect(parse('https://example.com/stream.m3u8'), isNull);
      expect(parse('file:///live/me/secret/16777.ts'), isNull);
    });

    test('reads multiview links', () {
      expect(
        DeepLink.parse('m3utv://multiview?name=Sunday%20Football'),
        const MultiviewDeepLink.named('Sunday Football'),
      );
      expect(
        DeepLink.parse('m3utv://multiview?stream_ids=3,1,%203,x,-2'),
        const MultiviewDeepLink.channels([3, 1]),
      );
      expect(DeepLink.parse('m3utv://multiview'), isNull);
      expect(DeepLink.parse('m3utv://multiview?name=%FF'), isNull);
    });

    test('rejects other schemes, actions, types and bad ids', () {
      for (final link in <String>[
        'https://play?type=live&stream_id=1',
        'm3utv://open?type=live&stream_id=1',
        'm3utv://play?type=radio&stream_id=1',
        'm3utv://play?type=live',
        'm3utv://play?type=live&stream_id=abc',
        'm3utv://play?type=live&stream_id=0',
        'm3utv://play?type=live&series_id=3',
        '',
      ]) {
        expect(DeepLink.parse(link), isNull, reason: link);
      }
    });
  });

  group('DeepLinkService', () {
    const channel = MethodChannel('test/deep_link');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Future<void> sendLink(Object? link) => messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall('onLink', link)),
      (_) {},
    );

    test('delivers the launch link, then later ones', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getInitialLink');
        return 'm3utv://play?type=live&stream_id=1';
      });
      final received = <DeepLink>[];
      final service = DeepLinkService(channel: channel);
      await service.start(received.add);
      await sendLink('m3utv://play?type=vod&stream_id=2');
      await sendLink('m3utv://nonsense');

      expect(received, const <DeepLink>[
        DeepLinkRequest(type: DeepLinkContentType.live, id: 1),
        DeepLinkRequest(type: DeepLinkContentType.vod, id: 2),
      ]);
    });

    test('does nothing without a native side', () async {
      final received = <DeepLink>[];
      await DeepLinkService(channel: channel).start(received.add);
      expect(received, isEmpty);
    });

    test('stops delivering after stop', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      final received = <DeepLink>[];
      final service = DeepLinkService(channel: channel);
      await service.start(received.add);
      service.stop(received.add);
      await sendLink('m3utv://play?type=live&stream_id=1');
      expect(received, isEmpty);
    });
  });
}
