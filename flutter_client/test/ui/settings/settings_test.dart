import 'dart:async';

import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/app/app_shell.dart' show DeviceType;
import 'package:m3u_tv/features/settings/diagnostics_screen.dart';
import 'package:m3u_tv/features/settings/sections/storage_page.dart';
import 'package:m3u_tv/features/settings/settings_screen.dart';
import 'package:m3u_tv/features/settings/settings_ui.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/app_log_buffer.dart';
import 'package:m3u_tv/services/auth_notifier.dart';
import 'package:m3u_tv/services/cache_service.dart';
import 'package:m3u_tv/services/device_pairing_service.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/mdblist_service.dart';
import 'package:m3u_tv/services/secure_storage.dart';
import 'package:m3u_tv/services/simkl_service.dart';
import 'package:m3u_tv/services/storage_usage.dart';
import 'package:m3u_tv/services/trakt_service.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/services/xtream_service.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // --- SecureStorage ---

  group('SecureStorage', () {
    test('InMemorySecureStorage stores and retrieves credentials', () async {
      final storage = InMemorySecureStorage();
      await storage.write(
        'm3ue_tv_credentials',
        '{"server":"http://x.com","username":"u","password":"p"}',
      );
      expect(await storage.read('m3ue_tv_credentials'), isNotNull);
    });

    test('InMemorySecureStorage returns null for missing key', () async {
      final storage = InMemorySecureStorage();
      expect(await storage.read('nonexistent'), isNull);
    });

    test('InMemorySecureStorage deletes credentials', () async {
      final storage = InMemorySecureStorage();
      await storage.write('m3ue_tv_credentials', 'test');
      await storage.delete('m3ue_tv_credentials');
      expect(await storage.read('m3ue_tv_credentials'), isNull);
    });

    test('InMemorySecureStorage does not log passwords', () async {
      final storage = InMemorySecureStorage();
      await storage.write('m3ue_tv_credentials', '{"password":"secret123"}');
      // Verify the stored value is present but not in any log
      expect(
        await storage.read('m3ue_tv_credentials'),
        '{"password":"secret123"}',
      );
      // InMemorySecureStorage should not expose values through toString
      expect(storage.toString(), isNot(contains('secret123')));
    });
  });

  // --- AuthNotifier ---

  group('AuthNotifier', () {
    test('initial state is unconfigured', () {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );
      expect(notifier.isConfigured, isFalse);
      expect(notifier.authResponse, isNull);
      expect(notifier.error, isNull);
    });

    test('connect with valid credentials sets isConfigured', () async {
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: InMemorySecureStorage(),
      );

      final result = await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'u',
          password: 'p',
        ),
      );

      expect(result, isTrue);
      expect(notifier.isConfigured, isTrue);
      expect(notifier.authResponse, isNotNull);
      expect(notifier.authResponse!.isAuthenticated, isTrue);
    });

    test('connect with invalid credentials sets error', () async {
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 0, status: 'Invalid credentials'),
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: InMemorySecureStorage(),
      );

      final result = await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'u',
          password: 'wrong',
        ),
      );

      expect(result, isFalse);
      expect(notifier.isConfigured, isFalse);
      expect(notifier.error, isNotNull);
    });

    test('connect with expired credentials sets expired error', () async {
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 0, status: 'Expired'),
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: InMemorySecureStorage(),
      );

      final result = await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'u',
          password: 'expired',
        ),
      );

      expect(result, isFalse);
      expect(notifier.error, isNotNull);
    });

    test(
      'connect with non-m3u-editor backend sets notM3UEditor error',
      () async {
        final transport = _FakeTransport({
          'auth': {
            'user_info': {
              'username': 'u',
              'password': 'p',
              'auth': 1,
              'status': 'Active',
            },
            'server_info': {'url': 'x.com', 'port': '443'},
            // No m3u_editor key
          },
        });
        final notifier = AuthNotifier(
          xtreamService: XtreamService(transport: transport.call),
          secureStorage: InMemorySecureStorage(),
        );

        final result = await notifier.connect(
          const UserCredentials(
            server: 'http://x.com',
            username: 'u',
            password: 'p',
          ),
        );

        expect(result, isFalse);
        expect(notifier.error, contains('m3u-editor'));
      },
    );

    test('connect with offline server sets error', () async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(
          transport: (_) async {
            throw Exception('Connection refused');
          },
        ),
        secureStorage: InMemorySecureStorage(),
      );

      final result = await notifier.connect(
        const UserCredentials(
          server: 'http://offline.com',
          username: 'u',
          password: 'p',
        ),
      );

      expect(result, isFalse);
      expect(notifier.error, isNotNull);
    });

    test(
      'connect with unavailable server shows user-facing outage error',
      () async {
        final notifier = AuthNotifier(
          xtreamService: XtreamService(
            transport: (_) async {
              throw XtreamHttpException(
                statusCode: 503,
                method: 'GET',
                uri: Uri.parse('http://x.com/player_api.php'),
                reasonPhrase: 'Service Unavailable',
                serverMessage: 'no available server',
              );
            },
          ),
          secureStorage: InMemorySecureStorage(),
        );

        final result = await notifier.connect(
          const UserCredentials(
            server: 'http://x.com',
            username: 'u',
            password: 'p',
          ),
        );

        expect(result, isFalse);
        expect(notifier.error, 'Server is currently unavailable.');
        expect(notifier.error, isNot(contains('Xtream HTTP 503')));
        expect(notifier.error, isNot(contains('player_api.php')));
      },
    );

    test(
      'connect with plaintext server failure hides parser details',
      () async {
        final notifier = AuthNotifier(
          xtreamService: XtreamService(
            transport: (_) async {
              throw XtreamResponseException(
                method: 'GET',
                uri: Uri.parse('http://x.com/player_api.php'),
                serverMessage: 'no available server',
              );
            },
          ),
          secureStorage: InMemorySecureStorage(),
        );

        final result = await notifier.connect(
          const UserCredentials(
            server: 'http://x.com',
            username: 'u',
            password: 'p',
          ),
        );

        expect(result, isFalse);
        expect(notifier.error, contains('no available server'));
        expect(notifier.error, isNot(contains('FormatException')));
      },
    );

    test('connect persists credentials to secure storage', () async {
      final storage = InMemorySecureStorage();
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: storage,
      );

      await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'u',
          password: 'p',
        ),
      );

      final saved = await storage.read('m3ue_tv_credentials');
      expect(saved, isNotNull);
      expect(saved, contains('http://x.com'));
    });

    test('disconnect clears state and deletes credentials', () async {
      final storage = InMemorySecureStorage();
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: storage,
      );

      await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'u',
          password: 'p',
        ),
      );
      expect(notifier.isConfigured, isTrue);

      await notifier.disconnect();
      expect(notifier.isConfigured, isFalse);
      expect(notifier.authResponse, isNull);
      expect(await storage.read('m3ue_tv_credentials'), isNull);
    });

    test('loadSavedCredentials restores from storage', () async {
      final storage = InMemorySecureStorage();
      await storage.write(
        'm3ue_tv_credentials',
        '{"server":"http://x.com","username":"u","password":"p"}',
      );
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: storage,
      );

      final result = await notifier.loadSavedCredentials();
      expect(result, isTrue);
      expect(notifier.isConfigured, isTrue);
    });

    test(
      'loadSavedCredentials returns false when no saved credentials',
      () async {
        final notifier = AuthNotifier(
          xtreamService: XtreamService(transport: _FakeTransport({}).call),
          secureStorage: InMemorySecureStorage(),
        );

        final result = await notifier.loadSavedCredentials();
        expect(result, isFalse);
      },
    );
  });

  // --- SettingsScreen widget ---

  group('SettingsScreen', () {
    testWidgets(
      'shows credential guidance on disconnected first-launch compact viewport',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;

        final notifier = AuthNotifier(
          xtreamService: XtreamService(transport: _FakeTransport({}).call),
          secureStorage: InMemorySecureStorage(),
        );

        await tester.pumpWidget(_settingsApp(notifier));
        await tester.pumpAndSettle();

        expect(find.text('Server URL'), findsOneWidget);
        expect(
          find.textContaining('playlist Xtream connection details'),
          findsOneWidget,
        );
        expect(find.textContaining('server URL'), findsOneWidget);
        expect(find.textContaining('Xtream username'), findsOneWidget);
        expect(find.textContaining('Xtream password'), findsOneWidget);
      },
    );

    testWidgets(
      'shows credential guidance on disconnected TV-sized viewport',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;

        final notifier = AuthNotifier(
          xtreamService: XtreamService(transport: _FakeTransport({}).call),
          secureStorage: InMemorySecureStorage(),
        );

        await tester.pumpWidget(_settingsApp(notifier));
        await tester.pumpAndSettle();

        expect(find.text('Server URL'), findsOneWidget);
        expect(
          find.textContaining('playlist Xtream connection details'),
          findsOneWidget,
        );
        expect(find.textContaining('server URL'), findsOneWidget);
        expect(find.textContaining('Xtream username'), findsOneWidget);
        expect(find.textContaining('Xtream password'), findsOneWidget);
      },
    );

    testWidgets(
      'shows credential guidance on disconnected Settings sign-in tab',
      (tester) async {
        final notifier = AuthNotifier(
          xtreamService: XtreamService(transport: _FakeTransport({}).call),
          secureStorage: InMemorySecureStorage(),
        );
        final pairingService = DevicePairingService();
        addTearDown(pairingService.dispose);

        await tester.pumpWidget(
          _settingsApp(notifier, devicePairingService: pairingService),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Sign In'));
        await tester.pumpAndSettle();

        expect(find.text('Server URL'), findsOneWidget);
        expect(
          find.textContaining('playlist Xtream connection details'),
          findsOneWidget,
        );
        expect(find.textContaining('server URL'), findsOneWidget);
        expect(find.textContaining('Xtream username'), findsOneWidget);
        expect(find.textContaining('Xtream password'), findsOneWidget);
      },
    );

    testWidgets(
      'does not show setup guidance when connected or in outage mode',
      (tester) async {
        final notifier = AuthNotifier(
          xtreamService: XtreamService(transport: _FakeTransport({}).call),
          secureStorage: InMemorySecureStorage(),
        );

        await tester.pumpWidget(
          _settingsApp(
            notifier,
            isConfiguredOverride: true,
            sourceError: 'Server is currently unavailable.',
          ),
        );
        await tester.pumpAndSettle();

        // "Connection" (with its error/retry copy) now lives inside the
        // General sub-page rather than directly on the root settings list.
        await tester.tap(find.text('General'));
        await tester.pumpAndSettle();

        expect(find.text('Server is currently unavailable.'), findsOneWidget);
        expect(
          find.textContaining('playlist Xtream connection details'),
          findsNothing,
        );
      },
    );

    testWidgets('shows connection form when not configured', (tester) async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );

      await tester.pumpWidget(_settingsApp(notifier));
      await tester.pumpAndSettle();

      expect(find.text('Server URL'), findsOneWidget);
    });

    testWidgets('shows source error on connection form when content load fails', (
      tester,
    ) async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );

      await tester.pumpWidget(
        _settingsApp(
          notifier,
          sourceError:
              'Xtream HTTP 401 Unauthorized for GET http://server.test/player_api.php: Unauthorized',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Server URL'), findsOneWidget);
      expect(find.textContaining('Xtream HTTP 401'), findsOneWidget);
    });

    testWidgets('shows connection status when configured', (tester) async {
      final storage = InMemorySecureStorage();
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: storage,
      );
      await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'demo',
          password: 'secret',
        ),
      );

      await tester.pumpWidget(_settingsApp(notifier));
      await tester.pumpAndSettle();

      // Connection status now lives inside the General sub-page.
      await tester.tap(find.text('General'));
      await tester.pumpAndSettle();

      expect(find.text('Connection'), findsOneWidget);
      expect(find.text('Connected'), findsWidgets);
    });

    testWidgets('shows outage actions instead of setup copy when configured', (
      tester,
    ) async {
      CacheClearScope? retried;
      var edited = false;
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );

      await tester.pumpWidget(
        _settingsApp(
          notifier,
          sourceError: 'Server is currently unavailable.',
          isConfiguredOverride: true,
          onClearCache: (scope) => retried = scope,
          onDisconnect: () => edited = true,
        ),
      );
      await tester.pumpAndSettle();

      // Retry/Edit live inside the General sub-page's Connection card.
      await tester.tap(find.text('General'));
      await tester.pumpAndSettle();

      expect(find.text('Server is currently unavailable.'), findsOneWidget);
      expect(find.text('Retry connection'), findsOneWidget);
      expect(find.text('Edit server settings'), findsOneWidget);
      expect(find.text('Enter your Xtream codes details'), findsNothing);

      await tester.tap(find.text('Retry connection'));
      await tester.pumpAndSettle();
      // Reloads the shown playlist, keeping the others' stored content.
      expect(retried, CacheClearScope.content);

      await tester.tap(find.text('Edit server settings'));
      await tester.pumpAndSettle();
      expect(find.text('Disconnect?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Disconnect'),
        ),
      );
      await tester.pumpAndSettle();
      expect(edited, isTrue);
    });

    testWidgets('shows disconnect button when configured', (tester) async {
      final storage = InMemorySecureStorage();
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: storage,
      );
      await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'demo',
          password: 'secret',
        ),
      );

      await tester.pumpWidget(_settingsApp(notifier));
      await tester.pumpAndSettle();

      expect(find.text('Disconnect'), findsOneWidget);
    });

    testWidgets('shows Storage when configured', (tester) async {
      final storage = InMemorySecureStorage();
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: storage,
      );
      await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'demo',
          password: 'secret',
        ),
      );

      await tester.pumpWidget(
        _settingsApp(
          notifier,
          storage: StorageManagement(
            loadUsage: () async => const StorageUsage(
              playlists: [],
              guideProgrammes: 0,
              guideBytes: 0,
              catalogBytes: 0,
              artworkBytes: null,
            ),
            onClearPlaylist: (_) async {},
            onClear: (_) async {},
            cachedPlaylistLimit: () => 3,
            cachedPlaylistLimitOptions: const [1, 3],
            onCachedPlaylistLimitChanged: (_) async {},
            epgRefreshInterval: () => const Duration(hours: 6),
            epgRefreshOptions: const [Duration(hours: 6)],
            onEpgRefreshIntervalChanged: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The guide and cache settings live on their own Storage page.
      await tester.tap(find.text('Storage'));
      await tester.pumpAndSettle();

      expect(find.text('Guide data'), findsOneWidget);
      expect(find.text('EPG refresh interval'), findsOneWidget);
      expect(find.text('Artwork cache'), findsOneWidget);
    });

    testWidgets('Playback page toggles live pre-buffering', (tester) async {
      final viewSettings = ViewSettingsService();
      await tester.pumpWidget(
        _settingsApp(
          AuthNotifier(
            xtreamService: XtreamService(transport: _FakeTransport({}).call),
            secureStorage: InMemorySecureStorage(),
          ),
          isConfiguredOverride: true,
          viewSettingsService: viewSettings,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Playback'));
      await tester.pumpAndSettle();

      expect(find.text('Live TV'), findsOneWidget);
      final row = find.widgetWithText(
        SettingsSwitchRow,
        'Buffer live streams before playing',
      );
      expect(tester.widget<SettingsSwitchRow>(row).value, isFalse);

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(viewSettings.prebufferLiveSync, isTrue);
      expect(tester.widget<SettingsSwitchRow>(row).value, isTrue);
    });

    testWidgets('shows viewer section when m3u-editor and viewer available', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: storage,
      );
      await notifier.connect(
        const UserCredentials(
          server: 'http://x.com',
          username: 'demo',
          password: 'secret',
        ),
      );

      const viewer = Viewer(id: 1, ulid: 'v1', name: 'Admin', isAdmin: true);
      await tester.pumpWidget(_settingsApp(notifier, activeViewer: viewer));
      await tester.pumpAndSettle();

      // The Active Viewer row shows the viewer's name as its subtitle.
      expect(find.text('Active Viewer'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
    });

    testWidgets(
      'hides "Pair with code" when no devicePairingService is supplied',
      (tester) async {
        final notifier = AuthNotifier(
          xtreamService: XtreamService(transport: _FakeTransport({}).call),
          secureStorage: InMemorySecureStorage(),
        );

        await tester.pumpWidget(_settingsApp(notifier));
        await tester.pumpAndSettle();

        expect(find.text('Pair with code'), findsNothing);
      },
    );

    testWidgets('shows validation error when pairing with an empty server', (
      tester,
    ) async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );
      final pairingService = DevicePairingService();
      addTearDown(pairingService.dispose);

      await tester.pumpWidget(
        _settingsApp(notifier, devicePairingService: pairingService),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pair with code'));
      await tester.pumpAndSettle();

      expect(find.text('Enter your server URL first'), findsOneWidget);
    });

    testWidgets('an empty redirect response shows a pairing error', (
      tester,
    ) async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );
      final pairingService = DevicePairingService(
        transport: (_) async =>
            const DevicePairingResponse(308, <String, Object?>{}),
      );
      addTearDown(pairingService.dispose);
      await tester.pumpWidget(
        _settingsApp(notifier, devicePairingService: pairingService),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'iptv.example');
      await tester.tap(find.text('Pair with code'));
      await tester.pumpAndSettle();

      expect(
        find.text('Pairing failed or the code expired. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Pairing code:'), findsNothing);
      expect(find.text('Waiting for approval…'), findsNothing);
    });

    testWidgets('connecting does not display a blank pairing code', (
      tester,
    ) async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );
      final response = Completer<DevicePairingResponse>();
      final pairingService = DevicePairingService(
        transport: (_) => response.future,
      );
      addTearDown(pairingService.dispose);
      await tester.pumpWidget(
        _settingsApp(notifier, devicePairingService: pairingService),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'iptv.example');
      await tester.tap(find.text('Pair with code'));
      await tester.pump();

      expect(find.text('Pairing code:'), findsNothing);
      expect(find.text('Waiting for approval…'), findsNothing);

      await tester.tap(find.text('Cancel'));
      response.complete(const DevicePairingResponse(200, <String, Object?>{}));
      await tester.pumpAndSettle();

      expect(pairingService.status, DevicePairingStatus.idle);
    });

    testWidgets('shows the pairing code once pairing starts', (tester) async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );
      final transport = _FakeDevicePairingTransport([
        const DevicePairingResponse(200, <String, Object?>{
          'device_code': 'DEVICE-CODE',
          'user_code': 'ABCD-1234',
          'verification_uri': 'http://x.com/device-pairing?code=ABCD-1234',
          'interval': 3600,
          'expires_in': 600,
        }),
      ]);
      final pairingService = DevicePairingService(transport: transport.call);

      await tester.pumpWidget(
        _settingsApp(notifier, devicePairingService: pairingService),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'x.com');
      await tester.tap(find.text('Pair with code'));
      // Use pump instead of pumpAndSettle because the pending pairing view
      // shows a CircularProgressIndicator with infinite animation.
      await tester.pump();
      await tester.pump();

      expect(find.text('ABCD-1234'), findsOneWidget);

      // Dispose synchronously within the test body (not via addTearDown) so
      // the scheduled poll Timer is cancelled before flutter_test's
      // pending-timer invariant check runs.
      pairingService.dispose();
    });

    Future<DevicePairingService> startedPairing(
      WidgetTester tester,
      DeviceType deviceType,
    ) async {
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: _FakeTransport({}).call),
        secureStorage: InMemorySecureStorage(),
      );
      final transport = _FakeDevicePairingTransport([
        const DevicePairingResponse(200, <String, Object?>{
          'device_code': 'DEVICE-CODE',
          'user_code': 'ABCD-1234',
          'verification_uri': 'http://x.com/pdt?code=ABCD-1234',
          'interval': 3600,
          'expires_in': 600,
        }),
      ]);
      final pairingService = DevicePairingService(transport: transport.call);
      await tester.pumpWidget(
        _settingsApp(
          notifier,
          devicePairingService: pairingService,
          deviceType: deviceType,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'x.com');
      await tester.tap(find.text('Pair with code'));
      await tester.pump();
      await tester.pump();
      return pairingService;
    }

    testWidgets('pairing URL is launchable on non-TV devices', (tester) async {
      final pairingService = await startedPairing(tester, DeviceType.desktop);

      expect(find.text('Open in browser'), findsOneWidget);

      pairingService.dispose();
    });

    testWidgets('pairing URL stays plain text on TV', (tester) async {
      final pairingService = await startedPairing(tester, DeviceType.tv);

      expect(find.text('Open in browser'), findsNothing);
      expect(find.text('Copy code'), findsNothing);

      pairingService.dispose();
    });

    testWidgets('copies the pairing code on non-TV devices', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final pairingService = await startedPairing(tester, DeviceType.desktop);

      await tester.ensureVisible(find.text('Copy code'));
      await tester.tap(find.text('Copy code'));
      await tester.pump();

      expect(copied, 'ABCD-1234');
      expect(find.text('Copied'), findsOneWidget);

      // Let the confirmation reset timer fire so no timer is left pending.
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Copy code'), findsOneWidget);

      pairingService.dispose();
    });

    testWidgets('connects automatically once pairing is approved', (
      tester,
    ) async {
      final transport = _FakeTransport({
        'auth': _xtreamAuth(auth: 1),
        'get_live_categories': <Map<String, Object?>>[],
        'get_vod_categories': <Map<String, Object?>>[],
        'get_series_categories': <Map<String, Object?>>[],
      });
      final notifier = AuthNotifier(
        xtreamService: XtreamService(transport: transport.call),
        secureStorage: InMemorySecureStorage(),
      );
      final pairingTransport = _FakeDevicePairingTransport([
        const DevicePairingResponse(200, <String, Object?>{
          'device_code': 'DEVICE-CODE',
          'user_code': 'ABCD-1234',
          'verification_uri': 'http://x.com/device-pairing?code=ABCD-1234',
          'interval': 3600,
          'expires_in': 600,
        }),
        const DevicePairingResponse(200, <String, Object?>{
          'status': 'approved',
          'username': 'u',
          'password': 'p',
        }),
      ]);
      final pairingService = DevicePairingService(
        transport: pairingTransport.call,
      );

      await tester.pumpWidget(
        _settingsApp(notifier, devicePairingService: pairingService),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'x.com');
      await tester.tap(find.text('Pair with code'));
      // Use pump instead of pumpAndSettle: both the pending pairing view and
      // the post-approval connecting screen show an infinitely-animating
      // CircularProgressIndicator.
      await tester.pump();
      await tester.pump();

      await pairingService.pollForTesting('http://x.com');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      pairingService.dispose();

      expect(notifier.isConfigured, isTrue);
    });
  });

  // --- DiagnosticsScreen ---

  group('DiagnosticsScreen', () {
    AppLogBuffer bufferWith(List<String> lines) {
      final buffer = AppLogBuffer();
      for (final (i, line) in lines.indexed) {
        buffer.add(
          AppLogLevel.info,
          line,
          at: DateTime(2026, 10, 1, 12, 0, i),
        );
      }
      return buffer;
    }

    testWidgets('shows the device header and newest log lines first', (
      tester,
    ) async {
      await tester.pumpWidget(
        _testApp(
          DiagnosticsScreen(
            loadHeader: () async => 'M3U TV 1.1.4\nRenderer: Skia []',
            buffer: bufferWith(['first line', 'second line']),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('M3U TV 1.1.4\nRenderer: Skia []'), findsOneWidget);
      expect(find.text('Logs (2)'), findsOneWidget);
      final first = tester.getTopLeft(find.textContaining('second line')).dy;
      final second = tester.getTopLeft(find.textContaining('first line')).dy;
      expect(first, lessThan(second));
    });

    testWidgets('uploads the header and log lines and reports the id', (
      tester,
    ) async {
      String? uploaded;
      await tester.pumpWidget(
        _testApp(
          DiagnosticsScreen(
            loadHeader: () async => 'HEADER',
            buffer: bufferWith(['something happened']),
            onUpload: (report) async {
              uploaded = report;
              return 42;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Upload to server'));
      await tester.pumpAndSettle();

      expect(uploaded, startsWith('HEADER\n---\n'));
      expect(uploaded, contains('[INFO] something happened'));
      expect(find.textContaining('Logs uploaded (#42)'), findsOneWidget);
    });

    testWidgets('disables upload when not connected', (tester) async {
      await tester.pumpWidget(
        _testApp(
          DiagnosticsScreen(
            loadHeader: () async => 'HEADER',
            buffer: bufferWith(['x']),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connect to a server to upload logs.'), findsOneWidget);
      final upload = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Upload to server'),
      );
      expect(upload.onPressed, isNull);
    });

    testWidgets('lines up with the other settings sub-pages on a phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_testApp(const SizedBox()));
      final context = tester.element(find.byType(SizedBox));

      unawaited(
        pushSettingsSubpage<void>(
          context,
          title: (_) => 'Regular',
          builder: (_) => const SettingsCard(child: Text('regular')),
        ),
      );
      await tester.pumpAndSettle();
      final regular = tester.getRect(find.byType(SettingsCard));
      Navigator.of(context, rootNavigator: true).pop();
      await tester.pumpAndSettle();

      unawaited(
        pushSettingsSubpageFullHeight<void>(
          context,
          title: (_) => 'Diagnostics',
          builder: (_) => DiagnosticsScreen(
            loadHeader: () async => 'HEADER',
            buffer: bufferWith(['something happened']),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final device = tester.getRect(
        find.ancestor(
          of: find.text('HEADER'),
          matching: find.byType(SettingsCard),
        ),
      );
      expect(device.left, regular.left);
      expect(device.right, regular.right);
      expect(
        tester
            .getTopLeft(find.widgetWithText(AppButton, 'Upload to server'))
            .dx,
        regular.left,
      );
      // Log lines get the same card inset as the device header text.
      expect(
        tester.getTopLeft(find.textContaining('something happened')).dx,
        tester.getTopLeft(find.text('HEADER')).dx,
      );
    });

    testWidgets('clear empties the log list', (tester) async {
      final buffer = bufferWith(['x', 'y']);
      await tester.pumpWidget(
        _testApp(
          DiagnosticsScreen(loadHeader: () async => 'HEADER', buffer: buffer),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clear logs'));
      await tester.pumpAndSettle();

      expect(buffer.entries, isEmpty);
      expect(find.text('Nothing logged yet this session.'), findsOneWidget);
    });
  });
}

// --- Test helpers ---

Map<String, Object?> _xtreamAuth({
  required int auth,
  String status = 'Active',
}) => {
  'user_info': {
    'username': 'demo',
    'password': 'secret',
    'auth': auth,
    'status': status,
    'message': status,
  },
  'server_info': {'url': 'x.com', 'port': '443', 'server_protocol': 'https'},
  'm3u_editor': {
    'version': '0.10.0',
    'features': <String>['progress'],
  },
};

class _FakeTransport {
  _FakeTransport(this.responses);

  final Map<String, Object?> responses;
  Map<String, String> lastHeaders = const {};

  Future<Object?> call(XtreamRequest request) async {
    lastHeaders = request.headers;
    final action = request.action ?? 'auth';
    final response = responses[action];
    if (response == null) {
      throw StateError('No fixture for ${request.toDebugMap()}');
    }
    return response;
  }
}

Widget _testApp(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

Widget _settingsApp(
  AuthNotifier notifier, {
  Viewer? activeViewer,
  String? sourceError,
  bool? isConfiguredOverride,
  ValueChanged<CacheClearScope>? onClearCache,
  VoidCallback? onDisconnect,
  DevicePairingService? devicePairingService,
  DeviceType? deviceType,
  ViewSettingsService? viewSettingsService,
  StorageManagement? storage,
}) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: SettingsScreen(
        authNotifier: notifier,
        traktService: TraktService(storage: InMemorySecureStorage()),
        simklService: SimklService(storage: InMemorySecureStorage()),
        mdblistService: MdblistService(storage: InMemorySecureStorage()),
        devicePairingService: devicePairingService,
        deviceType: deviceType,
        activeViewer: activeViewer,
        sourceError: sourceError,
        isConfiguredOverride: isConfiguredOverride,
        onClearCache: onClearCache,
        onDisconnect: onDisconnect ?? () => notifier.disconnect(),
        viewSettingsService: viewSettingsService,
        storage: storage,
      ),
    ),
  );
}

class _FakeDevicePairingTransport {
  _FakeDevicePairingTransport(this._responses);

  final List<DevicePairingResponse> _responses;

  Future<DevicePairingResponse> call(DevicePairingRequest request) async {
    if (_responses.isEmpty) {
      return const DevicePairingResponse(500, <String, Object?>{});
    }
    return _responses.removeAt(0);
  }
}
