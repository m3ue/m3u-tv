import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/services/mac_update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('m3u_tv/mac_updates');
  const service = MacUpdateService();
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'info'
              ? {'version': '1.4.0+79', 'automatic': true}
              : null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('reads the installed build and Sparkle preference from macOS', () async {
    final info = await service.info();
    expect(info.version, '1.4.0+79');
    expect(info.automatic, isTrue);
  });

  test(
    'manual checks use Sparkle rather than opening a download page',
    () async {
      await service.checkForUpdates();
      expect(calls.single.method, 'checkForUpdates');
    },
  );

  test('automatic installation can be enabled and disabled', () async {
    await service.setAutomatic(true);
    await service.setAutomatic(false);
    expect(calls.map((call) => call.arguments), [
      {'enabled': true},
      {'enabled': false},
    ]);
  });
}
