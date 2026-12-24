// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:m3u_tv/services/api_client.dart';
import 'package:m3u_tv/services/domain_models.dart';

enum DevicePairingStatus { idle, pending, approved, error }

class DevicePairingPending {
  const DevicePairingPending({
    required this.userCode,
    required this.verificationUri,
    required this.deviceCode,
  });

  final String userCode;
  final String verificationUri;
  final String deviceCode;
}

class DevicePairingRequest {
  const DevicePairingRequest({
    required this.server,
    required this.path,
    required this.body,
  });

  final String server;
  final String path;
  final Map<String, Object> body;
}

class DevicePairingResponse {
  const DevicePairingResponse(this.statusCode, this.body);

  final int statusCode;
  final Map<String, Object?> body;
}

/// One credential an admin granted while approving a pairing, with the
/// Playlist Auth's name from the editor.
@immutable
class PairedPlaylist {
  const PairedPlaylist({required this.credentials, this.name});

  final UserCredentials credentials;
  final String? name;
}

typedef DevicePairingTransport =
    Future<DevicePairingResponse> Function(DevicePairingRequest request);

/// Manages a Trakt-style device pairing handshake against the user's own
/// m3u-editor server: request a short-lived code, show it (+ a QR code to the
/// admin panel), and poll until an admin approves it and hands back the
/// username/password of the PlaylistAuth they chose.
///
/// This is a one-shot handshake — on success, `result` holds the credentials
/// for the caller to persist via `AuthNotifier.connect()`. This service does
/// no storage of its own.
class DevicePairingService extends ChangeNotifier {
  DevicePairingService({DevicePairingTransport? transport, ApiClient? api})
    : _transport = transport,
      _apiInstance = api;

  final DevicePairingTransport? _transport;
  ApiClient? _apiInstance;
  ApiClient get _api => _apiInstance ??= ApiClient();

  DevicePairingStatus _status = DevicePairingStatus.idle;
  DevicePairingPending? _pending;
  UserCredentials? _result;
  List<PairedPlaylist> _paired = const <PairedPlaylist>[];
  Timer? _pollTimer;
  Duration _pollInterval = const Duration(seconds: 5);
  DateTime? _codeExpiresAt;
  String? _server;
  var _attempt = 0;
  var _disposed = false;

  DevicePairingStatus get status => _status;
  DevicePairingPending? get pending => _pending;
  UserCredentials? get result => _result;

  /// Every credential the admin granted, in their order; the first is
  /// [result]. Editors that predate multiple credentials send only the one.
  List<PairedPlaylist> get pairedPlaylists => _paired;

  @visibleForTesting
  Duration get pollIntervalForTesting => _pollInterval;

  Future<void> start(String server) async {
    if (_disposed) return;
    _pollTimer?.cancel();
    _pollTimer = null;
    final attempt = ++_attempt;
    _pending = null;
    _result = null;
    _paired = const <PairedPlaylist>[];
    _server = null;
    _codeExpiresAt = null;
    _status = DevicePairingStatus.pending;
    notifyListeners();
    try {
      final response = await _requestCode(server, attempt);
      if (response == null) return;
      if (_disposed || attempt != _attempt) return;
      final (normalizedServer, data) = response;
      final userCode = _requiredText(data, 'user_code');
      final deviceCode = _requiredText(data, 'device_code');
      final verificationUri = _requiredText(data, 'verification_uri');
      _validateServerUri(Uri.parse(verificationUri));
      final interval = _duration(data, 'interval', 5);
      final expiresIn = _duration(data, 'expires_in', 600);
      _server = normalizedServer;
      _pending = DevicePairingPending(
        userCode: userCode,
        verificationUri: verificationUri,
        deviceCode: deviceCode,
      );
      _pollInterval = interval;
      _codeExpiresAt = DateTime.now().add(expiresIn);
      notifyListeners();
      _schedulePoll(attempt, normalizedServer);
    } on Object catch (_) {
      if (_disposed || attempt != _attempt) return;
      _status = DevicePairingStatus.error;
      notifyListeners();
    }
  }

  void cancel() {
    _attempt += 1;
    _pollTimer?.cancel();
    _pollTimer = null;
    _pending = null;
    _server = null;
    _codeExpiresAt = null;
    _status = DevicePairingStatus.idle;
    if (!_disposed) notifyListeners();
  }

  void _schedulePoll(int attempt, String server) {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_disposed ||
        attempt != _attempt ||
        _status != DevicePairingStatus.pending) {
      return;
    }
    final expiresAt = _codeExpiresAt;
    if (expiresAt == null) return;
    final remaining = expiresAt.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _fail(attempt);
      return;
    }
    final delay = remaining < _pollInterval ? remaining : _pollInterval;
    _pollTimer = Timer(delay, () => unawaited(_poll(attempt, server)));
  }

  @visibleForTesting
  Future<void> pollForTesting(String server) =>
      _poll(_attempt, _server ?? normalizeServerUrl(server));

  Future<void> _poll(int attempt, String server) async {
    if (_disposed || attempt != _attempt) return;
    if (_status != DevicePairingStatus.pending) return;
    final expiresAt = _codeExpiresAt;
    if (expiresAt == null || !DateTime.now().isBefore(expiresAt)) {
      _fail(attempt);
      return;
    }
    _pollTimer?.cancel();
    _pollTimer = null;
    final deviceCode = _pending?.deviceCode;
    if (deviceCode == null) return;
    try {
      final data = await _post(server, '/api/device/token', {
        'device_code': deviceCode,
      });
      if (_disposed || attempt != _attempt) return;
      final status = '${data['status'] ?? ''}';
      switch (status) {
        case 'approved':
          _paired = _parsePaired(server, data);
          _result = _paired.first.credentials;
          _pollTimer?.cancel();
          _pollTimer = null;
          _status = DevicePairingStatus.approved;
          notifyListeners();
        case 'slow_down':
          _pollInterval = data.containsKey('interval')
              ? _duration(data, 'interval', 5)
              : _pollInterval + const Duration(seconds: 5);
          _schedulePoll(attempt, server);
        case 'expired':
        case 'denied':
          _fail(attempt);
        case 'pending':
        case 'authorization_pending':
          _schedulePoll(attempt, server);
        default:
          _fail(attempt);
      }
    } on FormatException {
      _fail(attempt);
    } on Object catch (_) {
      if (!_disposed &&
          attempt == _attempt &&
          _status != DevicePairingStatus.approved) {
        _schedulePoll(attempt, server);
      }
    }
  }

  Future<(String, Map<String, Object?>)?> _requestCode(
    String server,
    int attempt,
  ) async {
    final normalized = Uri.parse(normalizeServerUrl(server));
    _validateServerUri(normalized);
    if (normalized.hasQuery || normalized.hasFragment) {
      throw const FormatException('Invalid pairing server URL');
    }
    final explicitScheme = RegExp(
      '^[a-zA-Z][a-zA-Z0-9+.-]*://',
    ).hasMatch(server.trim());
    final servers = explicitScheme
        ? [normalized.toString()]
        : [
            normalized.replace(scheme: 'https').toString(),
            normalized.replace(scheme: 'http').toString(),
          ];
    for (final candidate in servers) {
      if (_disposed || attempt != _attempt) return null;
      try {
        return (candidate, await _post(candidate, '/api/device/code', {}));
      } on Exception catch (error) {
        // Discovery sends no credentials. Keep a reachable server's response
        // errors visible instead of changing protocols after a rejection.
        if (error is FormatException || candidate == servers.last) {
          rethrow;
        }
      }
    }
    return null;
  }

  static void _validateServerUri(Uri uri) {
    if (!const ['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException('Invalid pairing URL');
    }
  }

  static String _requiredText(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Missing pairing field: $field');
    }
    return value;
  }

  static Duration _duration(
    Map<String, Object?> data,
    String field,
    int defaultSeconds,
  ) {
    final value = data.containsKey(field) ? data[field] : defaultSeconds;
    if (value is! num || !value.isFinite || value <= 0) {
      throw FormatException('Invalid pairing duration: $field');
    }
    return Duration(
      microseconds: (value * Duration.microsecondsPerSecond).ceil(),
    );
  }

  static List<PairedPlaylist> _parsePaired(
    String server,
    Map<String, Object?> data,
  ) {
    final entries = data['playlists'] ?? const <Object?>[];
    if (entries is! List<Object?>) {
      throw const FormatException('Invalid paired playlists');
    }
    final listed = <PairedPlaylist>[];
    for (final entry in entries) {
      if (entry is! Map<String, Object?>) {
        throw const FormatException('Invalid paired playlist');
      }
      final name = entry['name'];
      listed.add(
        PairedPlaylist(
          credentials: UserCredentials(
            server: server,
            username: _requiredText(entry, 'username'),
            password: _requiredText(entry, 'password'),
          ),
          name: name is String && name.trim().isNotEmpty ? name.trim() : null,
        ),
      );
    }
    if (listed.isNotEmpty) return List<PairedPlaylist>.unmodifiable(listed);
    return <PairedPlaylist>[
      PairedPlaylist(
        credentials: UserCredentials(
          server: server,
          username: _requiredText(data, 'username'),
          password: _requiredText(data, 'password'),
        ),
      ),
    ];
  }

  void _fail(int attempt) {
    if (_disposed || attempt != _attempt) return;
    _pollTimer?.cancel();
    _pollTimer = null;
    _status = DevicePairingStatus.error;
    notifyListeners();
  }

  Future<Map<String, Object?>> _post(
    String server,
    String path,
    Map<String, Object> body,
  ) async {
    final transport = _transport;
    final DevicePairingResponse response;
    if (transport != null) {
      response = await transport(
        DevicePairingRequest(server: server, path: path, body: body),
      );
    } else {
      final res = await _api.send(
        'POST',
        Uri.parse('$server$path'),
        json: body,
        headers: const {'accept': 'application/json'},
      );
      final data = await res.json();
      if (data is! Map<String, Object?>) {
        throw const FormatException('Invalid pairing response');
      }
      response = DevicePairingResponse(res.statusCode, data);
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        response.body.isEmpty) {
      throw const FormatException('Invalid pairing response');
    }
    return response.body;
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    _apiInstance?.close();
    super.dispose();
  }
}
