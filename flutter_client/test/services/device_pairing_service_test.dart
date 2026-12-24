import 'dart:async';
import 'dart:convert';
import 'dart:io' show HandshakeException;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:m3u_tv/services/api_client.dart';
import 'package:m3u_tv/services/device_pairing_service.dart';

void main() {
  group('DevicePairingService', () {
    test('start requests a code and enters pending status', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 3600),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('192.168.1.10:8080');

      expect(service.status, DevicePairingStatus.pending);
      expect(service.pending?.userCode, 'ABCD-1234');
      expect(service.pending?.verificationUri, contains('code=ABCD-1234'));
      expect(transport.requests, hasLength(1));
      expect(transport.requests.single.server, 'https://192.168.1.10:8080');
      expect(transport.requests.single.path, '/api/device/code');
    });

    test('a bare hostname uses HTTPS for pairing, polling and login', () async {
      final transport = _FakeTransport([
        _codeResponse(),
        _approvedResponse(username: 'tv-user', password: 'tv-pass'),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('  iptv.example/  ');
      await service.pollForTesting('iptv.example');

      expect(service.status, DevicePairingStatus.approved);
      expect(
        transport.requests.map((request) => request.server),
        ['https://iptv.example', 'https://iptv.example'],
      );
      expect(service.result?.server, 'https://iptv.example');
    });

    for (final failure in [
      http.ClientException('TLS connection failed'),
      const HandshakeException('HTTPS is unavailable'),
      TimeoutException('No response'),
    ]) {
      test('HTTP fallback survives polling and login after $failure', () async {
        final transport = _FakeTransport([
          failure,
          _codeResponse(),
          _approvedResponse(username: 'tv-user', password: 'tv-pass'),
        ]);
        final service = DevicePairingService(transport: transport.call);
        addTearDown(service.dispose);

        await service.start('192.168.1.10:8080/editor/');
        await service.pollForTesting('192.168.1.10:8080/editor');

        expect(service.status, DevicePairingStatus.approved);
        expect(
          transport.requests.map((request) => request.server),
          [
            'https://192.168.1.10:8080/editor',
            'http://192.168.1.10:8080/editor',
            'http://192.168.1.10:8080/editor',
          ],
        );
        expect(service.result?.server, 'http://192.168.1.10:8080/editor');
      });
    }

    test('failure of both protocols shows an error without polling', () async {
      final transport = _FakeTransport([
        http.ClientException('HTTPS unavailable'),
        http.ClientException('HTTP unavailable'),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('iptv.example');
      await service.pollForTesting('iptv.example');

      expect(service.status, DevicePairingStatus.error);
      expect(service.pending, isNull);
      expect(service.result, isNull);
      expect(transport.requests, hasLength(2));
    });

    for (final scheme in ['http', 'https']) {
      test('an explicit $scheme URL does not try another protocol', () async {
        final transport = _FakeTransport([
          http.ClientException('Connection failed'),
        ]);
        final service = DevicePairingService(transport: transport.call);
        addTearDown(service.dispose);

        await service.start('$scheme://iptv.example');

        expect(service.status, DevicePairingStatus.error);
        expect(transport.requests.single.server, '$scheme://iptv.example');
      });
    }

    for (final status in [301, 308, 401, 404, 429, 500]) {
      test(
        'HTTP $status cannot produce a code or trigger a downgrade',
        () async {
          final transport = _FakeTransport([
            DevicePairingResponse(status, _codeResponse().body),
          ]);
          final service = DevicePairingService(transport: transport.call);
          addTearDown(service.dispose);

          await service.start('iptv.example');

          expect(service.status, DevicePairingStatus.error);
          expect(service.pending, isNull);
          expect(transport.requests.single.server, 'https://iptv.example');
        },
      );
    }

    final invalidCodes = <String, Map<String, Object?>>{
      'empty response': {},
      'missing device code': {..._codeResponse().body}..remove('device_code'),
      'missing user code': {..._codeResponse().body}..remove('user_code'),
      'missing approval URL': {..._codeResponse().body}
        ..remove('verification_uri'),
      'blank user code': {..._codeResponse().body, 'user_code': '  '},
      'numeric device code': {..._codeResponse().body, 'device_code': 123},
      'relative approval URL': {
        ..._codeResponse().body,
        'verification_uri': '/pdt',
      },
      'unsupported approval URL': {
        ..._codeResponse().body,
        'verification_uri': 'javascript:alert(1)',
      },
      'zero poll interval': {..._codeResponse().body, 'interval': 0},
      'negative poll interval': {..._codeResponse().body, 'interval': -1},
      'invalid poll interval': {..._codeResponse().body, 'interval': 'five'},
      'non-finite expiry': {
        ..._codeResponse().body,
        'expires_in': double.infinity,
      },
      'expired code': {..._codeResponse().body, 'expires_in': 0},
    };
    for (final entry in invalidCodes.entries) {
      test('${entry.key} shows an error without polling', () async {
        final transport = _FakeTransport([
          DevicePairingResponse(200, entry.value),
        ]);
        final service = DevicePairingService(transport: transport.call);
        addTearDown(service.dispose);

        await service.start('iptv.example');
        await service.pollForTesting('iptv.example');

        expect(service.status, DevicePairingStatus.error);
        expect(service.pending, isNull);
        expect(transport.requests, hasLength(1));
      });
    }

    test('the editor may return a fractional remaining lifetime', () async {
      final transport = _FakeTransport([
        DevicePairingResponse(200, {
          ..._codeResponse().body,
          'expires_in': 599.36,
        }),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('iptv.example');

      expect(service.status, DevicePairingStatus.pending);
      expect(service.pending?.userCode, 'ABCD-1234');
    });

    for (final reply in [
      http.Response('', 308),
      http.Response('', 200),
      http.Response('<html>Sign in</html>', 200),
      http.Response(jsonEncode(['not', 'a', 'pairing']), 200),
    ]) {
      test(
        'raw HTTP ${reply.statusCode} with body "${reply.body}" fails',
        () async {
          final requests = <http.Request>[];
          final service = DevicePairingService(
            api: ApiClient(
              client: MockClient((request) async {
                requests.add(request);
                return reply;
              }),
            ),
          );
          addTearDown(service.dispose);

          await service.start('iptv.example');

          expect(service.status, DevicePairingStatus.error);
          expect(service.pending, isNull);
          expect(requests.single.url.scheme, 'https');
        },
      );
    }

    test('cancelling a failed HTTPS attempt prevents HTTP fallback', () async {
      final response = Completer<DevicePairingResponse>();
      final requests = <DevicePairingRequest>[];
      final service = DevicePairingService(
        transport: (request) {
          requests.add(request);
          return response.future;
        },
      );
      addTearDown(service.dispose);

      final start = service.start('iptv.example');
      service.cancel();
      response.completeError(http.ClientException('Connection failed'));
      await start;

      expect(service.status, DevicePairingStatus.idle);
      expect(service.pending, isNull);
      expect(requests, hasLength(1));
    });

    test('an older attempt cannot overwrite a newer HTTPS pairing', () async {
      final first = Completer<DevicePairingResponse>();
      final requests = <DevicePairingRequest>[];
      final service = DevicePairingService(
        transport: (request) {
          requests.add(request);
          if (request.server.contains('old.example')) return first.future;
          return Future.value(
            request.path.endsWith('/code')
                ? _codeResponse()
                : _approvedResponse(username: 'tv-user', password: 'tv-pass'),
          );
        },
      );
      addTearDown(service.dispose);

      final oldStart = service.start('old.example');
      await service.start('new.example');
      first.completeError(http.ClientException('Connection failed'));
      await oldStart;
      await service.pollForTesting('old.example');

      expect(service.result?.server, 'https://new.example');
      expect(requests.map((request) => request.server), [
        'https://old.example',
        'https://new.example',
        'https://new.example',
      ]);
    });

    for (final body in [
      <String, Object?>{},
      {'status': 'unknown'},
      {'status': 'approved'},
      {'status': 'approved', 'playlists': 'invalid'},
      {
        'status': 'approved',
        'playlists': [null],
      },
      {
        'status': 'approved',
        'playlists': [
          {'username': 'tv-user', 'password': 123},
        ],
      },
      {'status': 'slow_down', 'interval': 0},
    ]) {
      test('an invalid token response $body shows an error', () async {
        final transport = _FakeTransport([
          _codeResponse(),
          DevicePairingResponse(200, body),
        ]);
        final service = DevicePairingService(transport: transport.call);
        addTearDown(service.dispose);

        await service.start('iptv.example');
        await service.pollForTesting('iptv.example');

        expect(service.status, DevicePairingStatus.error);
        expect(service.result, isNull);
      });
    }

    test(
      'approved poll response yields credentials and stops polling',
      () async {
        final transport = _FakeTransport([
          _codeResponse(interval: 3600),
          _approvedResponse(username: 'tv-user', password: 'tv-pass'),
        ]);
        final service = DevicePairingService(transport: transport.call);
        addTearDown(service.dispose);

        await service.start('http://example.com');
        await service.pollForTesting('http://example.com');

        expect(service.status, DevicePairingStatus.approved);
        expect(service.result?.server, 'http://example.com');
        expect(service.result?.username, 'tv-user');
        expect(service.result?.password, 'tv-pass');
      },
    );

    test('approved poll lists every granted playlist, primary first', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 3600),
        _statusResponse(
          'approved',
          extra: {
            'username': 'kids',
            'password': 'k-pass',
            'playlists': [
              {'name': 'Kids', 'username': 'kids', 'password': 'k-pass'},
              {
                'name': 'Living Room',
                'username': 'living',
                'password': 'l-pass',
              },
            ],
          },
        ),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');
      await service.pollForTesting('http://example.com');

      expect(service.result?.username, 'kids');
      expect(service.pairedPlaylists.map((p) => p.name), [
        'Kids',
        'Living Room',
      ]);
      expect(
        service.pairedPlaylists.map((p) => p.credentials.username),
        ['kids', 'living'],
      );
      expect(
        service.pairedPlaylists.last.credentials.server,
        'http://example.com',
      );
    });

    test('an editor without playlists yields the single credential', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 3600),
        _approvedResponse(username: 'tv-user', password: 'tv-pass'),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');
      await service.pollForTesting('http://example.com');

      final paired = service.pairedPlaylists.single;
      expect(paired.credentials.username, 'tv-user');
      expect(paired.name, isNull);
    });

    test('approved passwords retain their original whitespace', () async {
      final transport = _FakeTransport([
        _codeResponse(),
        _approvedResponse(username: 'tv-user', password: ' tv-pass '),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('iptv.example');
      await service.pollForTesting('iptv.example');

      expect(service.status, DevicePairingStatus.approved);
      expect(service.result?.password, ' tv-pass ');
    });

    test('pending poll response keeps polling state', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 3600),
        _statusResponse('pending'),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');
      await service.pollForTesting('http://example.com');

      expect(service.status, DevicePairingStatus.pending);
    });

    test('slow_down response increases the polling interval', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 10),
        _statusResponse('slow_down', extra: {'interval': 15}),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');
      await service.pollForTesting('http://example.com');

      expect(service.status, DevicePairingStatus.pending);
      expect(service.pollIntervalForTesting, const Duration(seconds: 15));
    });

    test('expired poll response moves to error status', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 10),
        _statusResponse('expired'),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');
      await service.pollForTesting('http://example.com');

      expect(service.status, DevicePairingStatus.error);
    });

    test('denied poll response moves to error status', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 10),
        _statusResponse('denied'),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');
      await service.pollForTesting('http://example.com');

      expect(service.status, DevicePairingStatus.error);
    });

    test('cancel resets to idle and stops further polling', () async {
      final transport = _FakeTransport([
        _codeResponse(interval: 3600),
      ]);
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');
      service.cancel();

      expect(service.status, DevicePairingStatus.idle);
      expect(service.pending, isNull);
    });

    test('a code request failure moves to error status', () async {
      final transport = _FailingTransport();
      final service = DevicePairingService(transport: transport.call);
      addTearDown(service.dispose);

      await service.start('http://example.com');

      expect(service.status, DevicePairingStatus.error);
    });
  });
}

DevicePairingResponse _codeResponse({
  int interval = 5,
  int expiresIn = 600,
}) {
  return DevicePairingResponse(200, <String, Object?>{
    'device_code': 'DEVICE-CODE',
    'user_code': 'ABCD-1234',
    'verification_uri': 'http://example.com/device-pairing?code=ABCD-1234',
    'interval': interval,
    'expires_in': expiresIn,
  });
}

DevicePairingResponse _approvedResponse({
  required String username,
  required String password,
}) {
  return DevicePairingResponse(200, <String, Object?>{
    'status': 'approved',
    'username': username,
    'password': password,
  });
}

DevicePairingResponse _statusResponse(
  String status, {
  Map<String, Object?> extra = const {},
}) {
  return DevicePairingResponse(200, <String, Object?>{
    'status': status,
    ...extra,
  });
}

class _FakeTransport {
  _FakeTransport(this._responses);

  final List<Object> _responses;
  final requests = <DevicePairingRequest>[];

  Future<DevicePairingResponse> call(DevicePairingRequest request) async {
    requests.add(request);
    if (_responses.isEmpty) {
      return const DevicePairingResponse(500, <String, Object?>{});
    }
    final response = _responses.removeAt(0);
    if (response is Exception) throw response;
    return response as DevicePairingResponse;
  }
}

class _FailingTransport {
  Future<DevicePairingResponse> call(DevicePairingRequest request) {
    throw StateError('network error');
  }
}
