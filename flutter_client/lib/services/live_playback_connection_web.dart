import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

class LivePlaybackConnection {
  static const int _sampleBytes = 128 * 1024;
  static const _sampleInterval = Duration(minutes: 2);
  DateTime? _lastAttempt;
  bool _measuring = false;
  int? _bitsPerSecond;

  bool _isSameOrigin(String? server) {
    final uri = Uri.tryParse(server ?? '');
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.origin == Uri.base.origin;
  }

  void warmUp(String? server) {
    if (!_isSameOrigin(server) || _measuring) return;
    final now = DateTime.now();
    final lastAttempt = _lastAttempt;
    if (lastAttempt != null && now.difference(lastAttempt) < _sampleInterval) {
      return;
    }
    _lastAttempt = now;
    _measuring = true;
    unawaited(_measure());
  }

  Map<String, String> hints(String server) {
    if (!_isSameOrigin(server)) return const {};
    warmUp(server);
    final video = web.document.createElement('video') as web.HTMLVideoElement;
    final hevc = video.canPlayType('video/mp4; codecs="hvc1.1.6.L120.B0"');
    final hdr = web.window.matchMedia('(dynamic-range: high)').matches;
    return {
      if (_bitsPerSecond case final speed?) 'client_downlink': '$speed',
      'client_hevc': hevc.isEmpty ? '0' : '1',
      'client_hdr': hdr ? '1' : '0',
    };
  }

  Future<void> _measure() async {
    final client = http.Client();
    try {
      final asset = Uri.base
          .resolve('js/hls.min.js')
          .replace(
            queryParameters: {
              'link-sample': '${DateTime.now().millisecondsSinceEpoch}',
            },
          );
      final request = http.Request('GET', asset)
        ..headers['Range'] = 'bytes=0-${_sampleBytes - 1}';
      final stopwatch = Stopwatch()..start();
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 3));
      if (response.statusCode != 206 ||
          response.contentLength != _sampleBytes) {
        return;
      }
      var firstChunkAt = 0;
      var bytes = 0;
      var firstChunkBytes = 0;
      await response.stream
          .forEach((chunk) {
            if (bytes == 0) {
              firstChunkAt = stopwatch.elapsedMicroseconds;
              firstChunkBytes = chunk.length;
            }
            bytes += chunk.length;
          })
          .timeout(const Duration(seconds: 4));
      final duration = stopwatch.elapsedMicroseconds - firstChunkAt;
      if (bytes != _sampleBytes || _sampleBytes - firstChunkBytes < 32768) {
        return;
      }
      // Exclude the initial request latency. The proxy needs the connection's
      // sustained rate, even when the viewer is geographically further away.
      final sampleTime = duration < 1000 ? 1000 : duration;
      _bitsPerSecond = ((bytes - firstChunkBytes) * 8000000 ~/ sampleTime)
          .clamp(100000, 1000000000);
    } on Exception {
      // Keep direct playback available if the speed sample is inconclusive.
    } finally {
      client.close();
      _measuring = false;
    }
  }
}
