import 'package:flutter/services.dart';

/// Sparkle manages the signed personal macOS update channel, independently
/// of upstream releases and their Android installer.
class MacUpdateService {
  const MacUpdateService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('m3u_tv/mac_updates');

  final MethodChannel _channel;

  Future<({String version, bool automatic})> info() async {
    final info = await _channel.invokeMapMethod<String, Object?>('info');
    return (
      version: info?['version'] as String? ?? '',
      automatic: info?['automatic'] == true,
    );
  }

  Future<void> checkForUpdates() => _channel.invokeMethod('checkForUpdates');

  Future<void> setAutomatic(bool enabled) =>
      _channel.invokeMethod('setAutomatic', {'enabled': enabled});
}
