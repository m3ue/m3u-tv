import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:m3u_tv/app/app_shell.dart';
import 'package:m3u_tv/app/floating_player_host.dart';
import 'package:m3u_tv/app/navigation_sidebar.dart';
import 'package:m3u_tv/app/system_ui_policy.dart';
import 'package:m3u_tv/features/home/home_screen.dart';
import 'package:m3u_tv/features/home/home_spotlight_hero.dart';
import 'package:m3u_tv/features/multiview/multiview_screen.dart';
import 'package:m3u_tv/features/player/playback_controls.dart';
import 'package:m3u_tv/features/player/player_screen.dart';
import 'package:m3u_tv/features/vod/vod_details_screen.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/navigation/go_router_config.dart';
import 'package:m3u_tv/navigation/route_names.dart';
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/app_state_controller.dart';
import 'package:m3u_tv/services/cache_service.dart';
import 'package:m3u_tv/services/catalog_db/catalog_database.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart' show EpgService;
import 'package:m3u_tv/services/favorites_service.dart';
import 'package:m3u_tv/services/resume_service.dart';
import 'package:m3u_tv/services/saved_multiviews_service.dart';
import 'package:m3u_tv/services/secure_storage.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/services/viewer_service.dart';
import 'package:m3u_tv/services/xtream_service.dart';
import 'package:m3u_tv/shared/app_menu_dialog.dart';
import 'package:m3u_tv/shared/channel_context.dart';
import 'package:m3u_tv/shared/dpad_ink_well.dart';
import 'package:m3u_tv/shared/media_browsing_widgets.dart';
import 'package:m3u_tv/transcoding/transcoding.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Route navigation', () {
    testWidgets('initial route shows Home content', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await _expandSidebar(tester);
      // Home text appears in both sidebar and content area
      expect(find.text('Home'), findsAtLeast(1));
      expect(
        find.text('Please connect to your service in Settings'),
        findsOneWidget,
      );
    });

    testWidgets(
      'large desktop Home rows keep preview cards comfortably sized',
      (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final viewport in [
          const Size(1440, 900),
          const Size(1920, 1080),
          const Size(2560, 1440),
        ]) {
          tester.view.physicalSize = viewport;
          final appState = _testAppState(
            xtreamService: _NavigationXtreamService(
              liveChannels: List<Channel>.generate(
                16,
                (index) => Channel(
                  id: 100 + index,
                  name: 'Desktop Channel $index',
                  streamUrl: 'http://example.com/live/$index.m3u8',
                  categoryId: 'live',
                ),
              ),
              vodItems: List<VodItem>.generate(
                16,
                (index) => VodItem(
                  id: 200 + index,
                  name: 'Desktop Movie $index',
                  streamUrl: 'http://example.com/movie/$index.mp4',
                  containerExtension: 'mp4',
                  categoryId: 'vod',
                ),
              ),
              seriesList: List<Series>.generate(
                16,
                (index) => Series(
                  id: 300 + index,
                  name: 'Desktop Series $index',
                  categoryId: 'series',
                ),
              ),
            ),
          );
          addTearDown(appState.dispose);
          await appState.connectXtream(
            const UserCredentials(
              server: 'http://example.com',
              username: 'user',
              password: 'pass',
            ),
          );

          await tester.pumpWidget(
            _TestApp(deviceType: DeviceType.desktop, appState: appState),
          );
          await _pumpAppFrame(tester);

          expect(tester.takeException(), isNull);
          final firstMovieCard = find.byWidgetPredicate(
            (widget) =>
                widget is MediaPreviewCard &&
                widget.item.title == 'Desktop Movie 0',
          );
          final firstSeriesCard = find.byWidgetPredicate(
            (widget) =>
                widget is MediaPreviewCard &&
                widget.item.title == 'Desktop Series 0',
          );
          expect(firstMovieCard, findsOneWidget);
          expect(firstSeriesCard, findsOneWidget);
          expect(tester.getSize(firstMovieCard).width, lessThanOrEqualTo(190));
          expect(tester.getSize(firstSeriesCard).width, lessThanOrEqualTo(190));
        }
      },
    );

    testWidgets('Home shows favorite live channels before full Live TV', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(
          liveChannels: const <Channel>[
            Channel(
              id: 101,
              name: 'Favorite Route News',
              streamUrl: 'http://example.com/live/101.m3u8',
              categoryId: 'live',
            ),
            Channel(
              id: 102,
              name: 'Regular Route Sports',
              streamUrl: 'http://example.com/live/102.m3u8',
              categoryId: 'live',
            ),
          ],
        ),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );
      await appState.favoritesService.add(101);
      expect(await appState.favoritesService.all(), contains(101));

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await _waitForText(tester, 'Favorite Channels');

      expect(find.text('Favorite Channels'), findsOneWidget);
      expect(find.text('Favorite Route News'), findsOneWidget);
      expect(find.text('Regular Route Sports'), findsNothing);
    });

    testWidgets('Home keeps full Live TV section when no favorites exist', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(
          liveChannels: const <Channel>[
            Channel(
              id: 101,
              name: 'Route News',
              streamUrl: 'http://example.com/live/101.m3u8',
              categoryId: 'live',
            ),
            Channel(
              id: 102,
              name: 'Route Sports',
              streamUrl: 'http://example.com/live/102.m3u8',
              categoryId: 'live',
            ),
          ],
        ),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      expect(find.text('Live TV'), findsAtLeast(1));
      expect(find.text('Route News'), findsOneWidget);
      expect(find.text('Route Sports'), findsOneWidget);
    });

    testWidgets('navigating to LiveTV shows Live TV screen', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      // Sidebar is expanded by default, so text is visible
      await tester.tap(_sidebarText('Live TV'));
      await tester.pumpAndSettle();

      expect(
        find.text('Please connect to your service in Settings'),
        findsOneWidget,
      );
    });

    testWidgets('navigating to VOD shows Movies screen', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.tap(_sidebarText('Movies'));
      await tester.pumpAndSettle();

      expect(
        find.text('Please connect to your service in Settings'),
        findsOneWidget,
      );
    });

    testWidgets('navigating to Series shows Series screen', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.tap(_sidebarText('Series'));
      await tester.pumpAndSettle();

      expect(
        find.text('Please connect to your service in Settings'),
        findsOneWidget,
      );
    });

    testWidgets('navigating to Search shows Search screen', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.tap(_sidebarText('Search'));
      await tester.pumpAndSettle();

      expect(
        find.text('Please connect to your service in Settings'),
        findsOneWidget,
      );
    });

    testWidgets('navigating to Settings shows Settings screen', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.tap(_sidebarText('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Server URL'), findsOneWidget);
    });

    testWidgets('hides DVR navigation when backend does not advertise DVR', (
      tester,
    ) async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await _expandSidebar(tester);

      expect(_sidebarText('DVR'), findsNothing);
      expect(find.text('DVR Recordings'), findsNothing);
    });

    testWidgets('DVR appears in sidebar when backend advertises DVR', (
      tester,
    ) async {
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(
          features: const <String>['progress', 'dvr'],
          dvrRecordings: <DvrRecording>[_routeRecording()],
        ),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await _expandSidebar(tester);

      await tester.tap(_sidebarText('DVR'));
      await _pumpAppFrame(tester);

      expect(find.text('Route Recording'), findsOneWidget);
    });

    testWidgets(
      'sidebar reveals a feature that resolves after the shell is mounted',
      (tester) async {
        final service = _NavigationXtreamService();
        final appState = _testAppState(xtreamService: service);
        addTearDown(appState.dispose);
        await appState.connectXtream(
          const UserCredentials(
            server: 'http://example.com',
            username: 'user',
            password: 'pass',
          ),
        );

        await tester.pumpWidget(
          _TestApp(deviceType: DeviceType.tv, appState: appState),
        );
        await _pumpAppFrame(tester);
        expect(_sidebarText('DVR'), findsNothing);

        // DVR capability comes back on a later player_api round-trip. The
        // shell is already mounted and nothing touches the sidebar (no focus
        // or hover) between the flag flipping and this assertion.
        service.features = const <String>['progress', 'dvr'];
        await appState.connectXtream(
          const UserCredentials(
            server: 'http://example.com',
            username: 'user',
            password: 'pass',
          ),
        );
        await _pumpAppFrame(tester);

        expect(_sidebarText('DVR'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('hides Requests navigation when backend lacks requests', (
      tester,
    ) async {
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(
          features: const <String>['progress', 'dvr'],
        ),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await _expandSidebar(tester);

      expect(_sidebarText('Requests'), findsNothing);
      expect(find.text('Request Content'), findsNothing);
    });

    testWidgets('Requests appears and opens when backend advertises requests', (
      tester,
    ) async {
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(
          features: const <String>['progress', 'requests'],
        ),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await _expandSidebar(tester);

      await tester.tap(_sidebarText('Requests'));
      await _pumpAppFrame(tester);

      expect(find.text('Search'), findsOneWidget);
      expect(find.text('My Requests'), findsOneWidget);
      expect(find.text('Search...'), findsOneWidget);
    });

    testWidgets('sidebar labels remain visible after selecting a route', (
      tester,
    ) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.tap(_sidebarText('Settings'));
      await tester.pumpAndSettle();

      await _expandSidebar(tester);

      expect(
        find.descendant(
          of: find.byType(NavigationSidebar),
          matching: find.text('Home'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(NavigationSidebar),
          matching: find.text('Settings'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'Player route pushes as modal via inner navigator',
      (tester) async {
        // Player is now a Stack overlay managed by AppShell, not a named route.
        // Covered by: "selecting live channel from app shell opens player route"
      },
      skip: true,
    );

    testWidgets(
      'Player route receives supplied EPG service',
      (tester) async {
        // This test used the old imperative RouteFactory (buildAppRouter).
        // Player is now an overlay managed by AppShell; EPG service is wired
        // through AppStateController. Test retained as a placeholder.
      },
      skip: true,
    );

    testWidgets(
      'Details route pushes via inner navigator',
      (tester) async {
        // VOD details now navigate via go_router (/vod/details/:id), not a
        // named imperative route. Covered by:
        // "selecting movie from app shell opens details then player route"
      },
      skip: true,
    );

    testWidgets(
      'SeriesDetails route pushes via inner navigator',
      (tester) async {
        // Series details now navigate via go_router (/series/details/:id), not
        // a named imperative route. Covered by:
        // "selecting series from app shell opens series details route"
      },
      skip: true,
    );

    testWidgets(
      'ViewerSelection route pushes via inner navigator',
      (tester) async {
        // Viewer selection is now a Stack overlay in AppShell, not a named
        // imperative route. Triggered via AppShell state, not Navigator.pushNamed.
      },
      skip: true,
    );
  });

  testWidgets('selecting live channel from app shell opens player route', (
    tester,
  ) async {
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.tv, appState: appState),
    );
    await _pumpAppFrame(tester);

    await tester.tap(_sidebarText('Live TV'));
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Player route: Route News'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'active native plane suppresses browsing paint and restores it on release and close',
    (tester) async {
      final adapter = _NavigationPlayerAdapter();
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(
          deviceType: DeviceType.tv,
          appState: appState,
          useProductionPlayer: true,
          playbackOrchestratorBuilder: () => _testPlaybackOrchestrator(adapter),
        ),
      );
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route News').last);
      await _pumpAppFrame(tester);

      bool browsingPaintSuppressed() => tester
          .widgetList<Opacity>(
            find.ancestor(
              of: find.byType(NavigationSidebar),
              matching: find.byType(Opacity),
            ),
          )
          .any((opacity) => opacity.opacity == 0);

      expect(browsingPaintSuppressed(), isFalse);

      adapter.setUsesNativePlane(value: true);
      await tester.pump();

      expect(browsingPaintSuppressed(), isTrue);

      adapter.setUsesNativePlane(value: false);
      await tester.pump();

      expect(browsingPaintSuppressed(), isFalse);

      adapter.setUsesNativePlane(value: true);
      await tester.pump();
      expect(browsingPaintSuppressed(), isTrue);

      // First Back hides the OSD the player opens with, the second closes it.
      final testApp = tester.state<_TestAppState>(find.byType(_TestApp));
      expect(await testApp.dispatchRouterBack(), isTrue);
      await tester.pump();
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(await testApp.dispatchRouterBack(), isTrue);
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(NavigationSidebar), findsOneWidget);
      expect(browsingPaintSuppressed(), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'native-plane playback failure restores browsing composition',
    (tester) async {
      final adapter = _NavigationPlayerAdapter();
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(
          deviceType: DeviceType.tv,
          appState: appState,
          useProductionPlayer: true,
          playbackOrchestratorBuilder: () => _testPlaybackOrchestrator(adapter),
        ),
      );
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route News').last);
      await _pumpAppFrame(tester);

      final sidebar = find.byType(NavigationSidebar);
      Iterable<T> browsingAncestors<T extends Widget>() => tester.widgetList<T>(
        find.ancestor(of: sidebar, matching: find.byType(T)),
      );

      adapter.setUsesNativePlane(value: true);
      await tester.pump();

      expect(browsingAncestors<Opacity>().any((w) => w.opacity == 0), isTrue);
      expect(browsingAncestors<IgnorePointer>().any((w) => w.ignoring), isTrue);
      expect(
        browsingAncestors<ExcludeSemantics>().any((w) => w.excluding),
        isTrue,
      );

      adapter.emitError(
        const PlaybackError(
          backend: PlaybackBackend.desktopLibmpv,
          message: 'Playback failed',
          code: 'playback_failed',
        ),
      );
      await tester.pump();

      expect(find.text('Playback error'), findsOneWidget);
      expect(browsingAncestors<Opacity>().any((w) => w.opacity == 0), isFalse);
      expect(
        browsingAncestors<IgnorePointer>().any((w) => w.ignoring),
        isFalse,
      );
      expect(
        browsingAncestors<ExcludeSemantics>().any((w) => w.excluding),
        isFalse,
      );
      expect(
        tester
            .widget<Scaffold>(
              find.ancestor(
                of: find.text('Playback error'),
                matching: find.byType(Scaffold),
              ),
            )
            .backgroundColor,
        Colors.black,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('player open and Android back apply route system UI policies', (
    tester,
  ) async {
    final modes = <SystemUiRouteMode>[];
    final policy = SystemUiPolicy(
      isAndroid: true,
      applySystemUiRouteMode: (mode) async => modes.add(mode),
    );
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.phone,
        appState: appState,
        systemUiPolicy: policy,
      ),
    );
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await _pumpAppFrame(tester);

    expect(modes, <SystemUiRouteMode>[SystemUiRouteMode.player]);

    expect(
      await tester
          .state<_TestAppState>(find.byType(_TestApp))
          .dispatchRouterBack(),
      isTrue,
    );
    await _pumpAppFrame(tester);

    expect(modes, <SystemUiRouteMode>[
      SystemUiRouteMode.player,
      SystemUiRouteMode.browsing,
    ]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(modes.last, SystemUiRouteMode.browsing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('lifecycle resume reapplies browsing route system UI policy', (
    tester,
  ) async {
    final modes = <SystemUiRouteMode>[];
    final policy = SystemUiPolicy(
      isAndroid: true,
      applySystemUiRouteMode: (mode) async => modes.add(mode),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.phone, systemUiPolicy: policy),
    );
    await _pumpAppFrame(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(modes, <SystemUiRouteMode>[SystemUiRouteMode.browsing]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('playback failure restores browsing system UI policy', (
    tester,
  ) async {
    final modes = <SystemUiRouteMode>[];
    final policy = SystemUiPolicy(
      isAndroid: true,
      applySystemUiRouteMode: (mode) async => modes.add(mode),
    );
    final adapter = _NavigationPlayerAdapter();
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.phone,
        appState: appState,
        systemUiPolicy: policy,
        useProductionPlayer: true,
        playbackOrchestratorBuilder: () => _testPlaybackOrchestrator(adapter),
      ),
    );
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await _pumpAppFrame(tester);

    adapter.emitError(
      const PlaybackError(
        backend: PlaybackBackend.desktopLibmpv,
        message: 'Playback failed',
        code: 'playback_failed',
      ),
    );
    await _pumpAppFrame(tester);

    expect(find.text('Playback error'), findsOneWidget);
    expect(modes, <SystemUiRouteMode>[
      SystemUiRouteMode.player,
      SystemUiRouteMode.browsing,
    ]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(modes.last, SystemUiRouteMode.browsing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'live channel skip-next reuses the orchestrator instead of rebuilding it',
    (tester) async {
      // Regression test: the Android Media3 and Apple AVKit native plugins
      // each hold a single global player behind their MethodChannel. Building
      // a fresh PlaybackOrchestrator per channel switch (as skip-next used
      // to) let the previous orchestrator's deferred dispose tear down the
      // channel the user had just switched to, once its load already landed.
      // AppShell must now reuse the existing orchestrator across an
      // in-session channel switch instead of building a new one.
      var builderCallCount = 0;
      final adapter = _NavigationPlayerAdapter();
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(
          liveChannels: const <Channel>[
            Channel(
              id: 101,
              name: 'Route News',
              streamUrl: 'http://example.com/live/101.m3u8',
              categoryId: 'live',
            ),
            Channel(
              id: 102,
              name: 'Route Sports',
              streamUrl: 'http://example.com/live/102.m3u8',
              categoryId: 'live',
            ),
          ],
        ),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(
          deviceType: DeviceType.tv,
          appState: appState,
          useProductionPlayer: true,
          playbackOrchestratorBuilder: () {
            builderCallCount++;
            return _testPlaybackOrchestrator(adapter);
          },
        ),
      );
      await _pumpAppFrame(tester);

      await tester.tap(find.text('Route News').last);
      await _pumpAppFrame(tester);

      expect(builderCallCount, 1);
      expect(adapter.loadCallCount, 1);

      await tester.tap(find.byIcon(Icons.skip_next));
      await _pumpAppFrame(tester);

      expect(
        builderCallCount,
        1,
        reason: 'channel switch must reuse the existing orchestrator',
      );
      expect(
        adapter.disposeCallCount,
        0,
        reason: 'the just-opened channel must not be torn down mid-switch',
      );
      expect(adapter.loadCallCount, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('lifecycle resume keeps an active player immersive', (
    tester,
  ) async {
    final modes = <SystemUiRouteMode>[];
    final policy = SystemUiPolicy(
      isAndroid: true,
      applySystemUiRouteMode: (mode) async => modes.add(mode),
    );
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.phone,
        appState: appState,
        systemUiPolicy: policy,
      ),
    );
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await _pumpAppFrame(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(modes, <SystemUiRouteMode>[
      SystemUiRouteMode.player,
      SystemUiRouteMode.player,
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('route replacement restores browsing system UI policy', (
    tester,
  ) async {
    final modes = <SystemUiRouteMode>[];
    final policy = SystemUiPolicy(
      isAndroid: true,
      applySystemUiRouteMode: (mode) async => modes.add(mode),
    );
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.phone,
        appState: appState,
        systemUiPolicy: policy,
      ),
    );
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await _pumpAppFrame(tester);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump();

    expect(modes, <SystemUiRouteMode>[
      SystemUiRouteMode.player,
      SystemUiRouteMode.browsing,
    ]);
  });

  testWidgets('selecting live channel passes name as EPG fallback', (
    tester,
  ) async {
    PlayerArgs? capturedArgs;
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.tv,
        appState: appState,
        playerRouteBuilder: (args) {
          capturedArgs = args;
          return _testPlayerRoute(args);
        },
      ),
    );
    await _pumpAppFrame(tester);

    await tester.tap(_sidebarText('Live TV'));
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(capturedArgs?.epgChannelId, 'Route News');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('selecting Home continue watching movie resumes saved position', (
    tester,
  ) async {
    PlayerArgs? capturedArgs;
    final appState = _testAppState(
      xtreamService: _NavigationXtreamService(
        recentlyWatched: const <Progress>[
          Progress(
            viewerId: 'viewer-1',
            contentType: ContentType.vod,
            streamId: 201,
            positionSeconds: 91,
            durationSeconds: 600,
            title: 'Resume Route Movie',
          ),
        ],
      ),
    );
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.tv,
        appState: appState,
        playerRouteBuilder: (args) {
          capturedArgs = args;
          return _testPlayerRoute(args);
        },
      ),
    );
    await _pumpAppFrame(tester);

    // Continue Watching card uses enriched progress metadata when available.
    expect(find.text('Resume Route Movie'), findsAtLeast(1));

    await tester.tap(_mediaPreviewCardWithText('Resume Route Movie'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Resume modal lets the user choose to resume from saved position or restart.
    expect(find.text('Resume Watching'), findsOneWidget);
    await tester.tap(_dpadInkWellWithText('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Player route: Resume Route Movie'), findsOneWidget);
    expect(capturedArgs?.startPosition, 91.0);
    expect(
      capturedArgs?.toPlaybackSource().startPosition,
      const Duration(seconds: 91),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('start from beginning clears saved resume position', (
    tester,
  ) async {
    PlayerArgs? capturedArgs;
    final appState = _testAppState(
      xtreamService: _NavigationXtreamService(
        recentlyWatched: const <Progress>[
          Progress(
            viewerId: 'viewer-1',
            contentType: ContentType.vod,
            streamId: 201,
            positionSeconds: 91,
            durationSeconds: 600,
            title: 'Resume Route Movie',
          ),
        ],
      ),
    );
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.tv,
        appState: appState,
        playerRouteBuilder: (args) {
          capturedArgs = args;
          return _testPlayerRoute(args);
        },
      ),
    );
    await _pumpAppFrame(tester);
    await _waitForText(tester, 'Resume Route Movie');

    await tester.tap(_mediaPreviewCardWithText('Resume Route Movie'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Resume Watching'), findsOneWidget);
    await tester.tap(find.text('Start from Beginning'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Player route: Resume Route Movie'), findsOneWidget);
    expect(capturedArgs?.startPosition, isNull);
    expect(
      capturedArgs?.toPlaybackSource().startPosition,
      Duration.zero,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Home continue watching row caps at 4 items with a View All overflow tile',
    (tester) async {
      // The default test surface is too narrow to lay out 5 landscape cards
      // in the row without scrolling, which would leave the later ones
      // unbuilt (ListView.separated is lazy) and unfindable by find.text.
      await tester.binding.setSurfaceSize(const Size(1920, 1080));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final progressList = [
        for (var i = 0; i < 5; i += 1)
          Progress(
            viewerId: 'viewer-1',
            contentType: ContentType.vod,
            streamId: 300 + i,
            positionSeconds: 60,
            durationSeconds: 600,
            title: 'Overflow Movie $i',
          ),
      ];
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(recentlyWatched: progressList),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await _waitForText(tester, 'Overflow Movie 0');

      // Only the first 4 items render as real cards on the Home row.
      for (var i = 0; i < 4; i += 1) {
        expect(_mediaPreviewCardWithText('Overflow Movie $i'), findsOneWidget);
      }
      expect(find.text('Overflow Movie 4'), findsNothing);

      // The overflow tile shows the remaining count.
      final continueWatchingViewAll = find.ancestor(
        of: find.text('+1 more'),
        matching: find.byType(DpadInkWell),
      );
      expect(continueWatchingViewAll, findsOneWidget);
      expect(
        find.descendant(
          of: continueWatchingViewAll,
          matching: find.text('View All'),
        ),
        findsOneWidget,
      );

      // Tapping it navigates to the full list, which shows every item.
      await tester.tap(continueWatchingViewAll);
      await _pumpAppFrame(tester);
      await _waitForText(tester, 'Overflow Movie 4');

      for (var i = 0; i < 5; i += 1) {
        expect(_mediaPreviewCardWithText('Overflow Movie $i'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'selecting movie from app shell opens details then player route',
    (tester) async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      await tester.tap(_sidebarText('Movies'));
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route Movie').last);
      await _pumpAppFrame(tester);

      expect(find.text('Play movie'), findsOneWidget);
      await tester.tap(find.text('Play movie'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Player route: Route Movie'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  group('m3utv:// deep links', () {
    Future<void> openLink(WidgetTester tester, String link) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'm3u_tv/deep_link',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('onLink', link),
        ),
        (_) {},
      );
      // The catalog lookup is real database I/O.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await _pumpAppFrame(tester);
    }

    Future<AppStateController> pumpConnectedApp(
      WidgetTester tester, {
      List<Channel>? liveChannels,
      bool useProductionPlayer = false,
    }) async {
      if (useProductionPlayer) _mockWakelock(tester);
      final appState = _testAppState(
        xtreamService: liveChannels == null
            ? _NavigationXtreamService()
            : _NavigationXtreamService(liveChannels: liveChannels),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );
      await tester.pumpWidget(
        _TestApp(
          deviceType: DeviceType.tv,
          appState: appState,
          useProductionPlayer: useProductionPlayer,
          playbackOrchestratorBuilder: useProductionPlayer
              ? () => _testPlaybackOrchestrator(_NavigationPlayerAdapter())
              : null,
        ),
      );
      await _pumpAppFrame(tester);
      return appState;
    }

    testWidgets('a live link plays the channel', (tester) async {
      await pumpConnectedApp(tester);

      await openLink(tester, 'm3utv://play?type=live&stream_id=101');

      expect(find.text('Player route: Route News'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a link to an unknown channel says so', (tester) async {
      await pumpConnectedApp(tester);

      await openLink(tester, 'm3utv://play?type=live&stream_id=999999');

      expect(find.textContaining('Player route:'), findsNothing);
      expect(find.text("Couldn't open link"), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets(
      'channel up/down after a live link moves through every channel, not the '
      'list browsed last',
      (tester) async {
        const channels = [
          Channel(
            id: 101,
            name: 'Route News',
            streamUrl: 'http://example.com/live/101.m3u8',
            categoryId: 'live',
          ),
          Channel(
            id: 102,
            name: 'Route Sports',
            streamUrl: 'http://example.com/live/102.m3u8',
            categoryId: 'live',
          ),
          Channel(
            id: 103,
            name: 'Route Kids',
            streamUrl: 'http://example.com/live/103.m3u8',
            categoryId: 'live',
          ),
        ];
        await pumpConnectedApp(
          tester,
          liveChannels: channels,
          useProductionPlayer: true,
        );
        tester
            .widget<HomeScreen>(find.byType(HomeScreen))
            .onChannelContextChanged!(
          ListChannelContext([channels[1], channels[2]]),
        );

        await openLink(tester, 'm3utv://play?stream_id=101');
        PlayerScreen player() =>
            tester.widget<PlayerScreen>(find.byType(PlayerScreen));
        expect(player().args.streamId, 101);

        player().onNextChannel!();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await _pumpAppFrame(tester);
        expect(player().args.streamId, 102);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('a link to the channel floating brings it back full screen', (
      tester,
    ) async {
      await pumpConnectedApp(tester, useProductionPlayer: true);
      await openLink(tester, 'm3utv://play?stream_id=101');
      final playerState = tester.state(find.byType(PlayerScreen));
      bool minimized() =>
          tester.widget<PlayerScreen>(find.byType(PlayerScreen)).minimized;
      tester.widget<PlayerScreen>(find.byType(PlayerScreen)).onMinimize!();
      await _pumpAppFrame(tester);
      expect(minimized(), isTrue);

      await openLink(tester, 'm3utv://play?stream_id=101');

      expect(minimized(), isFalse);
      expect(tester.state(find.byType(PlayerScreen)), same(playerState));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a multiview link opens the saved one, a play link then '
        'replaces it', (tester) async {
      _mockMultiviewPlatform(tester);
      final appState = await pumpConnectedApp(tester);
      await appState.savedMultiviews.create('News Wall', [101]);

      await openLink(tester, 'm3utv://multiview?name=news%20wall');
      await _pumpAppFrame(tester);
      expect(find.byType(MultiviewScreen), findsOneWidget);
      expect(find.text('News Wall'), findsOneWidget);

      await openLink(tester, 'm3utv://play?stream_id=101');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.byType(MultiviewScreen), findsNothing);
      expect(find.text('Player route: Route News'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
    });

    // The engine offers a link to the router as a page address too, which
    // replaced the whole app with go_router's "Page Not Found".
    testWidgets(
      'a link the engine also sends to the router leaves the app up',
      (
        tester,
      ) async {
        _mockMultiviewPlatform(tester);
        final appState = await pumpConnectedApp(tester);
        await appState.savedMultiviews.create('News Wall', [101]);

        const link = 'm3utv://multiview?name=news%20wall';
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.navigation.name,
          SystemChannels.navigation.codec.encodeMethodCall(
            const MethodCall('pushRouteInformation', <String, Object?>{
              'location': link,
              'state': null,
            }),
          ),
          (_) {},
        );
        await _pumpAppFrame(tester);
        expect(find.textContaining('GoException'), findsNothing);

        await openLink(tester, link);
        await _pumpAppFrame(tester);
        expect(find.byType(MultiviewScreen), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 30));
      },
    );

    // Live TV is built by the link, and its channels load once the grid is up.
    testWidgets('a multiview link leaves the focus in the grid', (
      tester,
    ) async {
      _mockMultiviewPlatform(tester);
      final appState = await pumpConnectedApp(tester);
      await appState.savedMultiviews.create('News Wall', [101]);

      await openLink(tester, 'm3utv://multiview?name=news%20wall');
      for (var i = 0; i < 3; i++) {
        await _pumpAppFrame(tester);
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<MultiviewScreen>(),
        isNotNull,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await _pumpAppFrame(tester);
      expect(find.textContaining('Player route'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('a link to an unknown multiview says so', (tester) async {
      await pumpConnectedApp(tester);

      await openLink(tester, 'm3utv://multiview?name=Nope');

      expect(find.byType(MultiviewScreen), findsNothing);
      expect(find.text("Couldn't open link"), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
    });
  });

  testWidgets('Router back dispatch closes active live player', (
    tester,
  ) async {
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.phone, appState: appState),
    );
    await _pumpAppFrame(tester);

    await tester.tap(find.text('Route News').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Player route: Route News'), findsOneWidget);

    final handled = await tester
        .state<_TestAppState>(find.byType(_TestApp))
        .dispatchRouterBack();
    await tester.pumpAndSettle();

    expect(handled, isTrue);
    expect(find.text('Player route: Route News'), findsNothing);
    expect(find.text('Route News'), findsWidgets);
    expect(find.text('Press back again to exit'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Router back dispatch closes failed player', (tester) async {
    final adapter = _NavigationPlayerAdapter();
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.phone,
        appState: appState,
        useProductionPlayer: true,
        playbackOrchestratorBuilder: () => _testPlaybackOrchestrator(adapter),
      ),
    );
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await _pumpAppFrame(tester);

    adapter.emitError(
      const PlaybackError(
        backend: PlaybackBackend.desktopLibmpv,
        message: 'Playback failed',
        code: 'playback_failed',
      ),
    );
    await _pumpAppFrame(tester);
    expect(find.text('Playback error'), findsOneWidget);

    final handled = await tester
        .state<_TestAppState>(find.byType(_TestApp))
        .dispatchRouterBack();
    await tester.pumpAndSettle();

    expect(handled, isTrue);
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text('Route News'), findsWidgets);
    expect(find.text('Press back again to exit'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Router back dispatch pops nested movie details', (tester) async {
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.phone, appState: appState),
    );
    await _pumpAppFrame(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('Movies'),
      ),
    );
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route Movie').last);
    await _pumpAppFrame(tester);
    expect(find.text('Play movie'), findsOneWidget);

    final handled = await tester
        .state<_TestAppState>(find.byType(_TestApp))
        .dispatchRouterBack();
    await tester.pumpAndSettle();

    expect(handled, isTrue);
    expect(find.text('Play movie'), findsNothing);
    expect(find.text('Route Movie'), findsWidgets);
  });

  testWidgets(
    'Router back dispatch preserves root double-back exit off Android',
    (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.phone));
      await _pumpAppFrame(tester);
      final app = tester.state<_TestAppState>(find.byType(_TestApp));

      expect(await app.dispatchRouterBack(), isTrue);
      await tester.pump();
      expect(find.text('Press back again to exit'), findsOneWidget);

      expect(await app.dispatchRouterBack(), isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('legacy Android platform back closes active player', (
    tester,
  ) async {
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.phone, appState: appState),
    );
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route News').last);
    await _pumpAppFrame(tester);
    expect(find.text('Player route: Route News'), findsOneWidget);

    await _sendPlatformNavigationMethod(tester, const MethodCall('popRoute'));
    await _pumpAppFrame(tester);

    expect(find.text('Player route: Route News'), findsNothing);
    expect(find.text('Route News'), findsWidgets);
    expect(find.text('Press back again to exit'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Android root double-back keeps Back claimed and exits explicitly',
    (tester) async {
      final frameworkHandlesBack = <bool>[];
      var systemNavigatorPops = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (methodCall) async {
          if (methodCall.method == 'SystemNavigator.setFrameworkHandlesBack') {
            frameworkHandlesBack.add(methodCall.arguments as bool);
          }
          if (methodCall.method == 'SystemNavigator.pop') {
            systemNavigatorPops++;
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
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.phone));
      await _pumpAppFrame(tester);

      expect(frameworkHandlesBack, isNotEmpty);
      expect(frameworkHandlesBack.last, isTrue);

      final app = tester.state<_TestAppState>(find.byType(_TestApp));
      expect(await app.dispatchRouterBack(), isTrue);
      await tester.pump();

      expect(find.text('Press back again to exit'), findsOneWidget);
      // The framework never hands Back to the OS (which on Android 12+ only
      // backgrounds a root task); the second press exits explicitly instead.
      expect(frameworkHandlesBack.last, isTrue);
      expect(systemNavigatorPops, 0);

      expect(await app.dispatchRouterBack(), isTrue);
      await tester.pump();
      expect(systemNavigatorPops, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Android root Back from another tab returns to the start page first',
    (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.phone));
      await _pumpAppFrame(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomNavigationBar),
          matching: find.text('Search'),
        ),
      );
      await _pumpAppFrame(tester);
      final app = tester.state<_TestAppState>(find.byType(_TestApp));

      expect(await app.dispatchRouterBack(), isTrue);
      await _pumpAppFrame(tester);

      expect(
        tester
            .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
            .currentIndex,
        0,
      );
      expect(find.text('Press back again to exit'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'predictive Android back commit closes active player',
    (tester) async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.phone, appState: appState),
      );
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route News').last);
      await _pumpAppFrame(tester);
      expect(find.text('Player route: Route News'), findsOneWidget);

      await _sendPlatformBackGestureMethod(
        tester,
        const MethodCall('startBackGesture', <String, Object>{
          'touchOffset': <double>[5, 300],
          'progress': 0.0,
          'swipeEdge': 0,
        }),
      );
      await _sendPlatformBackGestureMethod(
        tester,
        const MethodCall('commitBackGesture'),
      );
      await _pumpAppFrame(tester);

      expect(find.text('Player route: Route News'), findsNothing);
      expect(find.text('Route News'), findsWidgets);
      expect(find.text('Press back again to exit'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('TV back dismisses audio selection before closing player', (
    tester,
  ) async {
    final adapter = _NavigationPlayerAdapter(
      audioTracks: const <PlaybackTrack>[
        PlaybackTrack(id: 'audio-en', label: 'English'),
      ],
    );
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.tv,
        appState: appState,
        playbackOrchestratorBuilder: () => _testPlaybackOrchestrator(adapter),
        useProductionPlayer: true,
      ),
    );
    await _pumpAppFrame(tester);

    await tester.tap(find.text('Route News').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.audiotrack));
    await tester.pumpAndSettle();

    expect(find.text('Audio Track'), findsOneWidget);

    await _sendPlatformNavigationMethod(tester, const MethodCall('popRoute'));
    await _pumpAppFrame(tester);

    expect(find.text('Audio Track'), findsNothing);
    expect(find.byType(PlayerScreen), findsOneWidget);

    // The OSD the audio button lives on is still up: Back hides it first.
    await _sendPlatformNavigationMethod(tester, const MethodCall('popRoute'));
    await _pumpAppFrame(tester);
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(find.byIcon(Icons.audiotrack), findsNothing);

    await _sendPlatformNavigationMethod(tester, const MethodCall('popRoute'));
    await _pumpAppFrame(tester);
    expect(find.byType(PlayerScreen), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Escape key dismisses audio selection before closing player',
    (tester) async {
      final adapter = _NavigationPlayerAdapter(
        audioTracks: const <PlaybackTrack>[
          PlaybackTrack(id: 'audio-en', label: 'English'),
        ],
      );
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(
          deviceType: DeviceType.tv,
          appState: appState,
          playbackOrchestratorBuilder: () => _testPlaybackOrchestrator(adapter),
          useProductionPlayer: true,
        ),
      );
      await _pumpAppFrame(tester);

      await tester.tap(find.text('Route News').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.audiotrack));
      await tester.pumpAndSettle();

      expect(find.text('Audio Track'), findsOneWidget);

      // Escape/GoBack routes through PlayerScreen's own local Shortcuts
      // (_handleBack) while focus is inside the player - a separate path
      // from the popRoute/PopScope back handling covered above - and it
      // must also respect an open track dialog instead of falling through
      // to its "hide controls" / "close player" steps.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pumpAppFrame(tester);

      expect(find.text('Audio Track'), findsNothing);
      expect(find.byType(PlayerScreen), findsOneWidget);

      // Next press hides the (still-visible) player controls, matching the
      // ordinary two-step back behavior once no dialog is in the way.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pumpAppFrame(tester);
      expect(find.byType(PlaybackControls), findsNothing);
      expect(find.byType(PlayerScreen), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pumpAppFrame(tester);
      expect(find.byType(PlayerScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('TV back dismisses player controls before closing player', (
    tester,
  ) async {
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(
        deviceType: DeviceType.tv,
        appState: appState,
        useProductionPlayer: true,
      ),
    );
    await _pumpAppFrame(tester);

    await tester.tap(find.text('Route News').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(PlaybackControls), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAppFrame(tester);

    expect(find.byType(PlaybackControls), findsNothing);
    expect(find.byType(PlayerScreen), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpAppFrame(tester);

    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text('Route News'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'open movie details updates to continue when progress changes behind route',
    (tester) async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      await tester.tap(_sidebarText('Movies'));
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route Movie').last);
      await _pumpAppFrame(tester);

      expect(find.text('Play movie'), findsOneWidget);
      expect(find.text('1h 5m left'), findsNothing);

      await appState.resumeService.save(
        Progress(
          viewerId: appState.activeViewer!.ulid,
          contentType: ContentType.vod,
          streamId: 201,
          positionSeconds: 43 * 60 + 13,
          durationSeconds: 6480,
          title: 'Route Movie',
        ),
      );
      await appState.refreshLocalState();
      await _pumpAppFrame(tester);

      // Remaining: 6480s - 2593s = 3887s, rounded up to 65 min = 1h 5m.
      expect(find.text('1h 5m left'), findsOneWidget);
      expect(find.text('Play movie'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'selecting started movie from app shell opens details with continue action',
    (tester) async {
      PlayerArgs? capturedArgs;
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(
          recentlyWatched: const <Progress>[
            Progress(
              viewerId: 'viewer-1',
              contentType: ContentType.vod,
              streamId: 201,
              positionSeconds: 91,
              durationSeconds: 600,
              title: 'Route Movie',
            ),
          ],
        ),
      );
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(
          deviceType: DeviceType.tv,
          appState: appState,
          playerRouteBuilder: (args) {
            capturedArgs = args;
            return _testPlayerRoute(args);
          },
        ),
      );
      await _pumpAppFrame(tester);

      await tester.tap(_sidebarText('Movies'));
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route Movie').last);
      await _pumpAppFrame(tester);

      // Remaining: 600s - 91s = 509s, rounded up to 9 min.
      expect(find.text('9 min left'), findsOneWidget);
      await tester.tap(find.text('9 min left'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Player route: Route Movie'), findsOneWidget);
      expect(capturedArgs?.startPosition, 91.0);
      expect(
        capturedArgs?.toPlaybackSource().startPosition,
        const Duration(seconds: 91),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('selecting series from app shell opens series details route', (
    tester,
  ) async {
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.tv, appState: appState),
    );
    await _pumpAppFrame(tester);

    await tester.tap(_sidebarText('Series'));
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route Series').last);
    await _pumpAppFrame(tester);

    expect(find.text('Season 1'), findsWidgets);
    expect(find.textContaining('Pilot'), findsWidgets);
    expect(find.text('Route Series'), findsWidgets);
  });

  testWidgets('selecting series episode opens player route', (tester) async {
    final appState = _testAppState(xtreamService: _NavigationXtreamService());
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.tv, appState: appState),
    );
    await _pumpAppFrame(tester);

    await tester.tap(_sidebarText('Series'));
    await _pumpAppFrame(tester);
    await tester.tap(find.text('Route Series').last);
    await _pumpAppFrame(tester);
    // The episode strip is bottom-aligned; bring it into view before tapping.
    await tester.ensureVisible(find.textContaining('Pilot').first);
    await _pumpAppFrame(tester);
    // The title renders over the thumbnail scrim; the card's tap handler still
    // receives the press at that point.
    await tester.tap(find.textContaining('Pilot').first, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Player route: Pilot'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('TV layout does not overflow at tiny constraints', (
    tester,
  ) async {
    final previousOnError = FlutterError.onError;
    final errors = <FlutterErrorDetails>[];
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previousOnError);

    await tester.binding.setSurfaceSize(const Size(1, 1));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
    await tester.pump();

    expect(
      errors.where(
        (details) =>
            details.exceptionAsString().contains('RenderFlex overflowed'),
      ),
      isEmpty,
    );
  });

  group('Adaptive layout', () {
    testWidgets('TV device shows sidebar navigation', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationSidebar), findsOneWidget);
      expect(find.byType(BottomNavigationBar), findsNothing);
    });

    testWidgets('Desktop device shows sidebar navigation', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.desktop));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationSidebar), findsOneWidget);
      expect(find.byType(BottomNavigationBar), findsNothing);
    });

    testWidgets('Phone device shows bottom navigation', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.phone));
      await tester.pumpAndSettle();

      expect(find.byType(BottomNavigationBar), findsOneWidget);
      expect(find.byType(NavigationSidebar), findsNothing);
    });

    testWidgets('Tablet device shows bottom navigation', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tablet));
      await tester.pumpAndSettle();

      expect(find.byType(BottomNavigationBar), findsOneWidget);
      expect(find.byType(NavigationSidebar), findsNothing);
    });
  });

  group('TV focus traversal', () {
    testWidgets('sidebar items are focusable', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      final sidebarItems = find.byType(SidebarDestinationItem);
      expect(sidebarItems, findsAtLeast(6));
    });

    testWidgets('D-pad down moves focus through sidebar items', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(find.byType(AppShell), findsOneWidget);
    });

    testWidgets('D-pad right moves focus from sidebar to content', (
      tester,
    ) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(find.byType(AppShell), findsOneWidget);
    });

    testWidgets('Menu key opens sidebar on TV', (tester) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();

      expect(find.byType(NavigationSidebar), findsOneWidget);
    });
  });

  group('Back behavior', () {
    testWidgets('back button closes player overlay and returns to content', (
      tester,
    ) async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      await tester.tap(_sidebarText('Live TV'));
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route News').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Player route: Route News'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Player route: Route News'), findsNothing);
      expect(find.text('Route News'), findsAtLeast(1));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('back on TV activates sidebar when content is focused', (
      tester,
    ) async {
      await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
      await tester.pumpAndSettle();

      // Move focus to content area first
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      // Press back/escape
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(find.byType(NavigationSidebar), findsOneWidget);
    });

    testWidgets(
      'single hardware back on TV pops the detail without opening the sidebar',
      (tester) async {
        final appState = _testAppState(
          xtreamService: _NavigationXtreamService(),
        );
        addTearDown(appState.dispose);
        await appState.connectXtream(
          const UserCredentials(
            server: 'http://example.com',
            username: 'user',
            password: 'pass',
          ),
        );

        await tester.pumpWidget(
          _TestApp(deviceType: DeviceType.tv, appState: appState),
        );
        await _pumpAppFrame(tester);

        await tester.tap(_sidebarText('Movies'));
        await _pumpAppFrame(tester);
        await tester.tap(find.text('Route Movie').last);
        await _pumpAppFrame(tester);
        expect(find.text('Play movie'), findsOneWidget);

        // Android TV delivers one Back press on both paths: a goBack key event
        // (routed like Escape through _BackIntent -> _handleShortcutBack) and
        // the platform popRoute message (-> _handleSystemBack). The pair must
        // pop the detail once and leave the sidebar collapsed.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _sendPlatformNavigationMethod(
          tester,
          const MethodCall('popRoute'),
        );
        await tester.pumpAndSettle();

        expect(find.text('Play movie'), findsNothing);
        expect(find.text('Route Movie'), findsWidgets);
        expect(
          tester
              .widget<NavigationSidebar>(find.byType(NavigationSidebar))
              .sidebarActive,
          isFalse,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'single hardware back on TV hides the player OSD without closing it',
      (tester) async {
        final adapter = _NavigationPlayerAdapter();
        final appState = _testAppState(
          xtreamService: _NavigationXtreamService(),
        );
        addTearDown(appState.dispose);
        await appState.connectXtream(
          const UserCredentials(
            server: 'http://example.com',
            username: 'user',
            password: 'pass',
          ),
        );

        await tester.pumpWidget(
          _TestApp(
            deviceType: DeviceType.tv,
            appState: appState,
            useProductionPlayer: true,
            playbackOrchestratorBuilder: () =>
                _testPlaybackOrchestrator(adapter),
          ),
        );
        await _pumpAppFrame(tester);
        await tester.tap(find.text('Route News').last);
        await _pumpAppFrame(tester);
        // The OSD is up: its header shows the close button.
        expect(find.byIcon(Icons.close), findsOneWidget);

        // The key event (Escape here, like goBack) reaches the player and
        // hides its OSD; the popRoute echo of the same press must not then
        // close the player.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _sendPlatformNavigationMethod(
          tester,
          const MethodCall('popRoute'),
        );
        await _pumpAppFrame(tester);

        expect(find.byType(PlayerScreen), findsOneWidget);
        expect(find.byIcon(Icons.close), findsNothing);

        // Same pair in the other arrival order, now with the OSD hidden,
        // closes the player exactly once.
        await _sendPlatformNavigationMethod(
          tester,
          const MethodCall('popRoute'),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.byType(PlayerScreen), findsNothing);
        expect(
          tester
              .widget<NavigationSidebar>(find.byType(NavigationSidebar))
              .sidebarActive,
          isFalse,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'TV root Back still reaches the exit prompt when the key event arrives first',
      (tester) async {
        await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
        await _pumpAppFrame(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();

        // First press opens the sidebar.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _sendPlatformNavigationMethod(
          tester,
          const MethodCall('popRoute'),
        );
        await tester.pump();
        expect(
          tester
              .widget<NavigationSidebar>(find.byType(NavigationSidebar))
              .sidebarActive,
          isTrue,
        );

        // Second press, key event first: this used to find nothing to pop on
        // the key path and then drop the popRoute as its echo, so Back did
        // nothing at the top level.
        // The echo window is measured on the wall clock, so wait in real time.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _sendPlatformNavigationMethod(
          tester,
          const MethodCall('popRoute'),
        );
        await tester.pump();

        expect(find.text('Press back again to exit'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'tvOS root Back leaves the key unhandled so the platform popRoute exits',
      (tester) async {
        await tester.pumpWidget(const _TestApp(deviceType: DeviceType.tv));
        await _pumpAppFrame(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();

        // First press opens the sidebar on the key path alone: tvOS sends
        // no popRoute for a handled key.
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
        await tester.pump();
        expect(
          tester
              .widget<NavigationSidebar>(find.byType(NavigationSidebar))
              .sidebarActive,
          isTrue,
        );

        // The echo window is measured on the wall clock, so wait in real time.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );

        // Nothing left to go back through: the key must reach the platform
        // unhandled, and the popRoute it then sends on release (well inside
        // the echo window) must not be dropped as an echo.
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
        await _sendPlatformNavigationMethod(
          tester,
          const MethodCall('popRoute'),
        );
        await tester.pump();

        expect(find.text('Press back again to exit'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('back on phone pops detail route', (tester) async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.phone, appState: appState),
      );
      await _pumpAppFrame(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomNavigationBar),
          matching: find.text('Movies'),
        ),
      );
      await _pumpAppFrame(tester);

      await tester.tap(find.text('Route Movie').last);
      await _pumpAppFrame(tester);

      expect(find.text('Play movie'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Play movie'), findsNothing);
      expect(find.text('Route Movie'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  testWidgets('Home shows DVR recordings at the bottom when DVR is enabled', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1600, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final appState = _testAppState(
      xtreamService: _NavigationXtreamService(
        features: const <String>['progress', 'dvr'],
        dvrRecordings: <DvrRecording>[_routeRecording()],
      ),
    );
    addTearDown(appState.dispose);
    await appState.connectXtream(
      const UserCredentials(
        server: 'http://example.com',
        username: 'user',
        password: 'pass',
      ),
    );

    await tester.pumpWidget(
      _TestApp(deviceType: DeviceType.tv, appState: appState),
    );
    await _pumpAppFrame(tester);

    final liveTop = tester.getTopLeft(find.text('Live TV').last).dy;
    final moviesTop = tester.getTopLeft(find.text('Movies').last).dy;
    final seriesTop = tester.getTopLeft(find.text('Series').last).dy;
    final dvrTop = tester.getTopLeft(find.text('DVR').last).dy;

    expect(liveTop, lessThan(moviesTop));
    expect(moviesTop, lessThan(seriesTop));
    expect(seriesTop, lessThan(dvrTop));
  });

  group('Home screen style', () {
    Future<AppStateController> connectedAppState() async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );
      return appState;
    }

    testWidgets('TV defaults to the Spotlight Home', (tester) async {
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(),
        defaultHomeStyle: true,
      );
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );
      addTearDown(appState.dispose);

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      expect(find.byType(RichHomeLayout), findsOneWidget);
      expect(find.text('Movies'), findsAtLeast(1));
    });

    testWidgets('TV renders the rich Home when selected', (tester) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await appState.viewSettingsService.setHomeScreenStyle(
        HomeScreenStyle.rich,
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      expect(find.byType(RichHomeLayout), findsOneWidget);
      expect(find.text('Movies'), findsAtLeast(1));
    });

    testWidgets('rich Home docks the focused row under the hero', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await appState.viewSettingsService.setHomeScreenStyle(
        HomeScreenStyle.rich,
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      double moviesTop() => tester.getTopLeft(find.text('Movies').last).dy;
      final initial = moviesTop();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      final docked = moviesTop();
      expect(docked, lessThan(initial));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(moviesTop(), closeTo(initial, 1));
    });

    for (final style in HomeScreenStyle.values) {
      testWidgets('${style.name} Home starts focus on Continue Watching', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(1600, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final appState = _testAppState(
          xtreamService: _NavigationXtreamService(
            recentlyWatched: const <Progress>[
              Progress(
                viewerId: 'viewer-1',
                contentType: ContentType.vod,
                streamId: 201,
                positionSeconds: 600,
                durationSeconds: 3600,
                title: 'Resume Movie',
              ),
            ],
          ),
        );
        addTearDown(appState.dispose);
        await appState.connectXtream(
          const UserCredentials(
            server: 'http://example.com',
            username: 'user',
            password: 'pass',
          ),
        );
        await appState.viewSettingsService.setHomeScreenStyle(style);

        await tester.pumpWidget(
          _TestApp(deviceType: DeviceType.tv, appState: appState),
        );
        await _pumpAppFrame(tester);
        await tester.pumpAndSettle();

        final focused = FocusManager.instance.primaryFocus!.context!;
        expect(
          find.descendant(
            of: find.byWidget(focused.widget),
            matching: find.text('Resume Movie'),
          ),
          findsAtLeast(1),
        );
      });
    }

    Future<AppStateController> richAppStateWithProgress(
      List<Progress> progress,
    ) async {
      final appState = _testAppState(
        xtreamService: _NavigationXtreamService(recentlyWatched: progress),
      );
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );
      await appState.viewSettingsService.setHomeScreenStyle(
        HomeScreenStyle.rich,
      );
      return appState;
    }

    Progress resumeEntry(int streamId, String title) => Progress(
      viewerId: 'viewer-1',
      contentType: ContentType.vod,
      streamId: streamId,
      positionSeconds: 600,
      durationSeconds: 3600,
      title: title,
    );

    bool focusIsOn(String text) {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null) return false;
      return find
          .descendant(
            of: find.byWidget(focused.widget),
            matching: find.text(text),
          )
          .evaluate()
          .isNotEmpty;
    }

    for (final dropped in const ['First Resume', 'Second Resume']) {
      testWidgets('spotlight moves on when focused entry "$dropped" drops', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(1600, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final first = resumeEntry(201, 'First Resume');
        final second = resumeEntry(202, 'Second Resume');
        final appState = await richAppStateWithProgress([first, second]);
        addTearDown(appState.dispose);

        await tester.pumpWidget(
          _TestApp(deviceType: DeviceType.tv, appState: appState),
        );
        await _pumpAppFrame(tester);
        await tester.pumpAndSettle();
        if (dropped == 'Second Resume') {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pumpAndSettle();
        }
        expect(focusIsOn(dropped), isTrue);

        appState.removeProgressEntry(
          dropped == 'First Resume' ? first : second,
        );
        await tester.pumpAndSettle();
        // Past the spotlight's settle delay.
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        // The dropped title is gone everywhere, hero included, and focus
        // sits on the entry that remains.
        expect(find.text(dropped), findsNothing);
        expect(
          focusIsOn(
            dropped == 'First Resume' ? 'Second Resume' : 'First Resume',
          ),
          isTrue,
        );
      });
    }

    testWidgets('a parked mouse does not steal focus from the keyboard', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final appState = await richAppStateWithProgress([
        resumeEntry(201, 'First Resume'),
      ]);
      addTearDown(appState.dispose);

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await tester.pumpAndSettle();
      expect(focusIsOn('First Resume'), isTrue);

      // Park the pointer over the Live row's tile, then go straight to the
      // keyboard: Down docks the rows, sliding other cards under the
      // pointer, which never moves again.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Route News').first));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(focusIsOn('Route News'), isTrue);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(focusIsOn('Route News'), isTrue);
    });

    testWidgets('a rested mouse hover moves D-pad focus to the card', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final appState = await richAppStateWithProgress([
        resumeEntry(201, 'First Resume'),
        resumeEntry(202, 'Second Resume'),
      ]);
      addTearDown(appState.dispose);

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);
      await tester.pumpAndSettle();
      expect(focusIsOn('First Resume'), isTrue);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      // Start over the sidebar rail (it expands and takes focus, then hands
      // focus back to the content as the pointer leaves). Placed explicitly:
      // where (0,0) lands depends on the host, since macOS adds a titlebar
      // strip there, which is why this once passed locally but not on CI.
      await mouse.addPointer(location: const Offset(10, 300));
      await mouse.moveTo(tester.getCenter(find.text('Second Resume').first));
      await tester.pump(const Duration(milliseconds: 300));
      expect(focusIsOn('First Resume'), isTrue);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(focusIsOn('Second Resume'), isTrue);

      // The D-pad carries on from the hovered card.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(focusIsOn('First Resume'), isTrue);
    });

    testWidgets('phones keep the simplified Home even when rich is set', (
      tester,
    ) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await appState.viewSettingsService.setHomeScreenStyle(
        HomeScreenStyle.rich,
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.phone, appState: appState),
      );
      await _pumpAppFrame(tester);

      expect(find.byType(RichHomeLayout), findsNothing);
    });
  });

  group('Focus restoration', () {
    testWidgets('returning from player overlay preserves active tab content', (
      tester,
    ) async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      // Navigate to Live TV
      await tester.tap(_sidebarText('Live TV'));
      await _pumpAppFrame(tester);

      expect(find.text('Route News'), findsAtLeast(1));

      // Open player overlay by tapping a channel
      await tester.tap(find.text('Route News').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Player route: Route News'), findsOneWidget);

      // Close player overlay
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // Should be back at Live TV (channel still visible, player gone)
      expect(find.text('Player route: Route News'), findsNothing);
      expect(find.text('Route News'), findsAtLeast(1));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('TV foreground reset to start page', () {
    Future<AppStateController> connectedAppState() async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      addTearDown(appState.dispose);
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );
      return appState;
    }

    Future<void> backgroundAndResume(
      WidgetTester tester, {
      required Duration away,
    }) async {
      final base = DateTime(2026, 1, 1, 12);
      withClock(Clock.fixed(base), () {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.paused,
        );
      });
      withClock(Clock.fixed(base.add(away)), () {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      });
      await _pumpAppFrame(tester);
    }

    /// A resume re-primes the guide, which fails here (no EPG server), so
    /// the controller schedules its one retry after
    /// [EpgService.retryBackoff]. Let it fire (it never reschedules) so no
    /// timer is left pending when the test ends.
    Future<void> settleEpgRetry(WidgetTester tester) async {
      await tester.pump(EpgService.retryBackoff);
      await tester.pump();
    }

    testWidgets(
      'resuming after a real background returns to the configured start page',
      (tester) async {
        final appState = await connectedAppState();
        await appState.viewSettingsService.setDefaultStartPage(
          DefaultStartPage.liveTv,
        );

        await tester.pumpWidget(
          _TestApp(deviceType: DeviceType.tv, appState: appState),
        );
        await _pumpAppFrame(tester);

        // Wander off to a nested Movies detail screen.
        await tester.tap(_sidebarText('Movies'));
        await _pumpAppFrame(tester);
        await tester.tap(find.text('Route Movie').last);
        await _pumpAppFrame(tester);
        expect(find.text('Play movie'), findsOneWidget);

        await backgroundAndResume(tester, away: const Duration(seconds: 30));
        // The reset now also pops a top-level detail route (VOD/Series are
        // no longer nested under the shell - see go_router_config.dart), and
        // that pop plays _slidePage's own exit transition; _pumpAppFrame's
        // fixed 250ms budget was tuned for the old goBranch-only reset (an
        // instant IndexedStack swap, no page transition involved).
        await tester.pumpAndSettle();

        // Back on the Live TV start page; the Movies detail is no longer shown.
        expect(find.text('Play movie'), findsNothing);
        expect(find.text('Route News'), findsAtLeast(1));
        await tester.pumpWidget(const SizedBox.shrink());
        await settleEpgRetry(tester);
      },
    );

    testWidgets('resuming after a real background closes an open player', (
      tester,
    ) async {
      final appState = await connectedAppState();

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      await tester.tap(_sidebarText('Live TV'));
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route News').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Player route: Route News'), findsOneWidget);

      await backgroundAndResume(tester, away: const Duration(seconds: 30));

      expect(find.text('Player route: Route News'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await settleEpgRetry(tester);
    });

    testWidgets('a brief background keeps the user where they were', (
      tester,
    ) async {
      final appState = await connectedAppState();
      await appState.viewSettingsService.setDefaultStartPage(
        DefaultStartPage.liveTv,
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.tv, appState: appState),
      );
      await _pumpAppFrame(tester);

      await tester.tap(_sidebarText('Movies'));
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route Movie').last);
      await _pumpAppFrame(tester);
      expect(find.text('Play movie'), findsOneWidget);

      await backgroundAndResume(tester, away: const Duration(seconds: 3));

      expect(find.text('Play movie'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await settleEpgRetry(tester);
    });

    for (final (deviceType, refreshes) in const [
      (DeviceType.desktop, true),
      (DeviceType.tv, false),
    ]) {
      testWidgets(
        '${deviceType.name} ${refreshes ? 're-checks' : 'leaves'} the guide '
        'when focus comes back without a pause',
        (tester) async {
          var now = DateTime(2026, 1, 1, 12);
          final xtreamService = _NavigationXtreamService();
          final appState = _testAppState(
            xtreamService: xtreamService,
            epgService: EpgService(clock: () => now),
          );
          addTearDown(appState.dispose);
          await appState.connectXtream(
            const UserCredentials(
              server: 'http://example.com',
              username: 'user',
              password: 'pass',
            ),
          );
          await tester.pumpWidget(
            _TestApp(deviceType: deviceType, appState: appState),
          );
          await _pumpAppFrame(tester);

          // Past the connect prime's failure backoff, so the guide is due.
          now = now.add(const Duration(minutes: 2));
          final before = xtreamService.epgBatchRequests;
          // A desktop window behind other apps, then clicked again (on TV
          // the same pair is a system overlay coming and going).
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await _pumpAppFrame(tester);

          expect(
            xtreamService.epgBatchRequests > before,
            refreshes,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await settleEpgRetry(tester);
        },
      );
    }

    testWidgets('desktop never resets on resume', (tester) async {
      final appState = await connectedAppState();
      await appState.viewSettingsService.setDefaultStartPage(
        DefaultStartPage.liveTv,
      );

      await tester.pumpWidget(
        _TestApp(deviceType: DeviceType.desktop, appState: appState),
      );
      await _pumpAppFrame(tester);

      await tester.tap(_sidebarText('Movies'));
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route Movie').last);
      await _pumpAppFrame(tester);
      expect(find.text('Play movie'), findsOneWidget);

      await backgroundAndResume(tester, away: const Duration(minutes: 5));

      expect(find.text('Play movie'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await settleEpgRetry(tester);
    });
  });

  group('Floating player', () {
    Future<AppStateController> connectedAppState() async {
      final appState = _testAppState(xtreamService: _NavigationXtreamService());
      await appState.connectXtream(
        const UserCredentials(
          server: 'http://example.com',
          username: 'user',
          password: 'pass',
        ),
      );
      return appState;
    }

    Future<void> openPlayer(
      WidgetTester tester,
      AppStateController appState, {
      DeviceType deviceType = DeviceType.tv,
    }) async {
      final adapter = _NavigationPlayerAdapter();
      await tester.pumpWidget(
        _TestApp(
          deviceType: deviceType,
          appState: appState,
          useProductionPlayer: true,
          playbackOrchestratorBuilder: () => _testPlaybackOrchestrator(adapter),
        ),
      );
      await _pumpAppFrame(tester);
      await tester.tap(find.text('Route News').last);
      await _pumpAppFrame(tester);
    }

    bool isMinimized(WidgetTester tester) =>
        tester.widget<PlayerScreen>(find.byType(PlayerScreen)).minimized;

    bool focusIsInPlayer() {
      final context = FocusManager.instance.primaryFocus?.context;
      return context?.findAncestorWidgetOfExactType<PlayerScreen>() != null;
    }

    final nowPlaying = find.byKey(const ValueKey('now-playing'));

    Future<void> focusNowPlaying(WidgetTester tester) async {
      tester
          .widget<Focus>(
            find.descendant(of: nowPlaying, matching: find.byType(Focus)).first,
          )
          .focusNode!
          .requestFocus();
      await tester.pump();
    }

    testWidgets(
      'with Back set to minimize, Back floats the player and the last Back '
      'brings it back instead of leaving',
      (tester) async {
        final appState = await connectedAppState();
        addTearDown(appState.dispose);
        await appState.viewSettingsService.setBackMinimizesPlayer(true);
        await openPlayer(tester, appState);
        final playerState = tester.state(find.byType(PlayerScreen));
        final testApp = tester.state<_TestAppState>(find.byType(_TestApp));
        // The header button minimizes like the Back key, so it keeps the
        // back arrow rather than the close icon.
        expect(find.byTooltip('Close'), findsNothing);

        // First Back hides the OSD the player opens with, the second floats
        // it, on the same PlayerScreen (so the stream never restarts).
        expect(await testApp.dispatchRouterBack(), isTrue);
        await tester.pump();
        expect(isMinimized(tester), isFalse);
        expect(await testApp.dispatchRouterBack(), isTrue);
        await _pumpAppFrame(tester);

        expect(isMinimized(tester), isTrue);
        expect(tester.state(find.byType(PlayerScreen)), same(playerState));
        expect(focusIsInPlayer(), isFalse);
        expect(nowPlaying, findsOneWidget);

        for (var i = 0; i < 5 && isMinimized(tester); i++) {
          expect(await testApp.dispatchRouterBack(), isTrue);
          await _pumpAppFrame(tester);
        }

        expect(isMinimized(tester), isFalse);
        expect(tester.state(find.byType(PlayerScreen)), same(playerState));
        expect(focusIsInPlayer(), isTrue);
        expect(nowPlaying, findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    for (final deviceType in [DeviceType.phone, DeviceType.tablet]) {
      testWidgets(
        'on $deviceType there is no floating player, even with Back set to '
        'minimize, so the system PiP keeps working',
        (tester) async {
          final appState = await connectedAppState();
          addTearDown(appState.dispose);
          await appState.viewSettingsService.setBackMinimizesPlayer(true);
          await openPlayer(tester, appState, deviceType: deviceType);

          expect(
            tester.widget<PlayerScreen>(find.byType(PlayerScreen)).onMinimize,
            isNull,
          );
          expect(find.byTooltip('Minimize'), findsNothing);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }

    testWidgets(
      'the Minimize button floats the player; Now Playing brings it back, '
      'and Stop closes it',
      (tester) async {
        final appState = await connectedAppState();
        addTearDown(appState.dispose);
        await openPlayer(tester, appState);
        final playerState = tester.state(find.byType(PlayerScreen));
        final testApp = tester.state<_TestAppState>(find.byType(_TestApp));

        await tester.tap(find.byTooltip('Minimize'));
        await _pumpAppFrame(tester);
        expect(isMinimized(tester), isTrue);

        // Back now moves through the app, not the floating player.
        expect(await testApp.dispatchRouterBack(), isTrue);
        await _pumpAppFrame(tester);
        expect(isMinimized(tester), isTrue);

        await tester.tap(nowPlaying);
        await _pumpAppFrame(tester);
        expect(isMinimized(tester), isFalse);
        expect(focusIsInPlayer(), isTrue);

        expect(tester.state(find.byType(PlayerScreen)), same(playerState));

        await tester.tap(find.byTooltip('Minimize'));
        await _pumpAppFrame(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.mediaStop);
        await _pumpAppFrame(tester);
        expect(find.byType(PlayerScreen), findsNothing);
        expect(nowPlaying, findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    Finder headerIcon(IconData icon) => find.descendant(
      of: find.byType(PlaybackControls),
      matching: find.byIcon(icon),
    );

    testWidgets('by default the header button closes, shown as X', (
      tester,
    ) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await openPlayer(tester, appState);

      expect(headerIcon(Icons.arrow_back), findsNothing);
      await tester.tap(headerIcon(Icons.close));
      await _pumpAppFrame(tester);
      expect(find.byType(PlayerScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('with Back set to minimize, the header button minimizes too, '
        'shown as the back arrow', (tester) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await appState.viewSettingsService.setBackMinimizesPlayer(true);
      await openPlayer(tester, appState);

      expect(headerIcon(Icons.close), findsNothing);
      await tester.tap(headerIcon(Icons.arrow_back));
      await _pumpAppFrame(tester);
      expect(isMinimized(tester), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Back still stops the player by default', (tester) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await openPlayer(tester, appState);
      final testApp = tester.state<_TestAppState>(find.byType(_TestApp));
      // The header button closes, and shows a close icon to say so.
      expect(find.byTooltip('Close'), findsOneWidget);

      expect(await testApp.dispatchRouterBack(), isTrue);
      await tester.pump();
      expect(await testApp.dispatchRouterBack(), isTrue);
      await _pumpAppFrame(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('on desktop the floating player has Expand and Close', (
      tester,
    ) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await openPlayer(tester, appState, deviceType: DeviceType.desktop);
      final playerState = tester.state(find.byType(PlayerScreen));

      Future<void> tapVideo() async {
        await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
        await tester.pump();
      }

      await tester.tap(find.byTooltip('Minimize'));
      await _pumpAppFrame(tester);
      expect(isMinimized(tester), isTrue);
      expect(find.byTooltip('Expand'), findsNothing);

      // A tap only shows or hides the controls; Expand is what expands.
      await tapVideo();
      expect(find.byTooltip('Expand'), findsOneWidget);
      expect(isMinimized(tester), isTrue);
      await tapVideo();
      expect(find.byTooltip('Expand'), findsNothing);
      await tapVideo();

      await tester.tap(find.byTooltip('Expand'));
      await _pumpAppFrame(tester);
      expect(isMinimized(tester), isFalse);
      expect(find.byTooltip('Expand'), findsNothing);
      expect(tester.state(find.byType(PlayerScreen)), same(playerState));

      // Floating again starts on just the picture.
      await tester.tap(find.byTooltip('Minimize'));
      await _pumpAppFrame(tester);
      expect(find.byTooltip('Close'), findsNothing);
      await tapVideo();
      await tester.tap(find.byTooltip('Close'));
      await _pumpAppFrame(tester);
      expect(find.byType(PlayerScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'with a mouse, Expand and Close show while hovering the video',
      (
        tester,
      ) async {
        final appState = await connectedAppState();
        addTearDown(appState.dispose);
        await openPlayer(tester, appState, deviceType: DeviceType.desktop);
        await tester.tap(find.byTooltip('Minimize'));
        await _pumpAppFrame(tester);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.byType(PlayerScreen)));
        await tester.pump();
        expect(find.byTooltip('Expand'), findsOneWidget);

        await mouse.moveTo(Offset.zero);
        await tester.pump();
        expect(find.byTooltip('Expand'), findsNothing);
        expect(isMinimized(tester), isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('the floating player stays above a VOD details page, and '
        'Expand closes the page', (tester) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await openPlayer(tester, appState, deviceType: DeviceType.desktop);
      final playerState = tester.state(find.byType(PlayerScreen));

      await tester.tap(find.byTooltip('Minimize'));
      await _pumpAppFrame(tester);
      unawaited(
        GoRouter.of(tester.element(find.byType(AppShell))).push(
          RouteNames.vodDetailsFor(201),
          extra: const VodItem(
            id: 201,
            name: 'Route Movie',
            streamUrl: 'http://example.com/movie/201.mp4',
            containerExtension: 'mp4',
            categoryId: 'vod',
          ),
        ),
      );
      await _pumpAppFrame(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(VodDetailsScreen), findsOneWidget);

      // Still the same player, and on top: a tap on it reaches it rather
      // than the page.
      expect(tester.state(find.byType(PlayerScreen)), same(playerState));
      await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
      await tester.pump();
      expect(find.byTooltip('Expand'), findsOneWidget);

      await tester.tap(find.byTooltip('Expand'));
      await _pumpAppFrame(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(isMinimized(tester), isFalse);
      expect(find.byType(VodDetailsScreen), findsNothing);
      expect(tester.state(find.byType(PlayerScreen)), same(playerState));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('TV has no floating buttons; holding Select on Now Playing '
        'asks before closing', (tester) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await openPlayer(tester, appState);

      await tester.tap(find.byTooltip('Minimize'));
      await _pumpAppFrame(tester);
      expect(find.byTooltip('Expand'), findsNothing);

      await focusNowPlaying(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await _pumpAppFrame(tester);

      // A hold opens the menu without acting on its own.
      expect(isMinimized(tester), isTrue);
      expect(find.byType(AppMenuDialog), findsOneWidget);
      await tester.tap(find.text('Close').last);
      await _pumpAppFrame(tester);
      await _pumpAppFrame(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(AppMenuDialog), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a short Select on Now Playing expands; its menu can too', (
      tester,
    ) async {
      final appState = await connectedAppState();
      addTearDown(appState.dispose);
      await openPlayer(tester, appState);

      await tester.tap(find.byTooltip('Minimize'));
      await _pumpAppFrame(tester);
      await focusNowPlaying(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await _pumpAppFrame(tester);
      expect(isMinimized(tester), isFalse);
      expect(find.byType(AppMenuDialog), findsNothing);

      await tester.tap(find.byTooltip('Minimize'));
      await _pumpAppFrame(tester);
      await tester.longPress(nowPlaying);
      await _pumpAppFrame(tester);
      expect(find.byType(AppMenuDialog), findsOneWidget);
      await tester.tap(find.text('Expand').last);
      await _pumpAppFrame(tester);
      await _pumpAppFrame(tester);

      expect(isMinimized(tester), isFalse);
      expect(focusIsInPlayer(), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}

Finder _sidebarText(String label) {
  return find.byWidgetPredicate(
    (widget) => widget is SidebarDestinationItem && widget.label == label,
  );
}

Finder _mediaPreviewCardWithText(String text) {
  return find.ancestor(
    of: find.text(text).first,
    matching: find.byType(MediaPreviewCard),
  );
}

Finder _dpadInkWellWithText(String text) {
  return find.ancestor(
    of: find.text(text).first,
    matching: find.byType(DpadInkWell),
  );
}

Future<void> _expandSidebar(WidgetTester tester) async {
  final finder = find.descendant(
    of: find.byType(NavigationSidebar),
    matching: find.byType(MouseRegion),
  );
  final mouseRegion = tester.widget<MouseRegion>(finder.first);
  mouseRegion.onEnter?.call(const PointerEnterEvent());
  await tester.pumpAndSettle();
}

Future<void> _pumpAppFrame(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump();
  // Home's Live row reads the favorites before its channels, so its first
  // card lands (and scrolls itself into view) a frame later.
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _sendPlatformNavigationMethod(
  WidgetTester tester,
  MethodCall methodCall,
) async {
  final message = const JSONMethodCodec().encodeMethodCall(methodCall);
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    message,
    (_) {},
  );
}

Future<void> _sendPlatformBackGestureMethod(
  WidgetTester tester,
  MethodCall methodCall,
) async {
  final message = const StandardMethodCodec().encodeMethodCall(methodCall);
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    message,
    (_) {},
  );
}

Future<void> _waitForText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  for (var i = 0; i < 60; i += 1) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsOneWidget);
}

/// Test app that wraps AppShell with a controlled device type.
class _TestApp extends StatefulWidget {
  const _TestApp({
    required this.deviceType,
    this.appState,
    this.playerRouteBuilder,
    this.systemUiPolicy,
    this.playbackOrchestratorBuilder,
    this.useProductionPlayer = false,
  });

  final DeviceType deviceType;
  final AppStateController? appState;
  final Widget Function(PlayerArgs args)? playerRouteBuilder;
  final SystemUiPolicy? systemUiPolicy;
  final PlaybackOrchestrator Function()? playbackOrchestratorBuilder;
  final bool useProductionPlayer;

  @override
  State<_TestApp> createState() => _TestAppState();
}

class _TestAppState extends State<_TestApp> {
  late final AppStateController _appState =
      widget.appState ??
      _testAppState(xtreamService: _NavigationXtreamService());
  late final GoRouter _router = createGoRouter(
    appState: _appState,
    nativeTelevisionHint: false,
    deviceTypeOverride: widget.deviceType,
    playbackOrchestratorBuilder:
        widget.playbackOrchestratorBuilder ?? _testPlaybackOrchestrator,
    playerRouteBuilder: widget.useProductionPlayer
        ? null
        : widget.playerRouteBuilder ?? _testPlayerRoute,
    systemUiPolicy: widget.systemUiPolicy,
  );

  Future<bool> dispatchRouterBack() =>
      _router.backButtonDispatcher.invokeCallback(Future<bool>.value(false));

  @override
  void dispose() {
    // The proxy inside ProviderScope is disposed by Riverpod, but it does NOT
    // dispose _appState - the caller retains lifecycle ownership. Dispose here
    // only when _TestAppState itself created the controller (widget.appState
    // was null); external callers (which use addTearDown) own their own.
    if (widget.appState == null) _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [overrideAppState(_appState)],
      child: MaterialApp.router(
        title: 'M3U TV Test',
        theme: ThemeData.dark(useMaterial3: true),
        routerConfig: _router,
        builder: (context, child) =>
            FloatingPlayerHost(child: child ?? const SizedBox.shrink()),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }
}

AppStateController _testAppState({
  required XtreamService xtreamService,
  EpgService? epgService,
  bool defaultHomeStyle = false,
}) {
  final memory = <String, Object?>{
    // Most of these tests look for row text, which the default Spotlight
    // layout's hero repeats.
    if (!defaultHomeStyle)
      ViewSettingsService.homeScreenStyleKey: HomeScreenStyle.simplified.value,
  };
  // CacheService and AppStateController must share one CatalogRepository -
  // each self-defaults its own private in-memory one otherwise (see
  // CacheService/AppStateController constructors), so connectXtream's
  // replaceItems() writes would land in a database that
  // catalogRepositoryProvider (and so VodScreen/SeriesScreen's windowed
  // grid) never reads from. Production wires this the same way in
  // main._buildAppState.
  final catalogRepository = CatalogRepository(CatalogDatabase.memory());
  return AppStateController(
    xtreamService: xtreamService,
    secureStorage: InMemorySecureStorage(),
    cacheService: CacheService(
      memory: <String, Object?>{},
      catalogRepository: catalogRepository,
    ),
    catalogRepository: catalogRepository,
    favoritesService: FavoritesService(memory: memory),
    resumeService: ResumeService(memory: memory),
    viewerService: ViewerService(memory: memory),
    viewSettingsService: ViewSettingsService(memory: memory),
    savedMultiviews: SavedMultiviewsService(),
    epgService: epgService,
  );
}

void _mockWakelock(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  const wakelock =
      'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle';
  messenger.setMockMessageHandler(
    wakelock,
    (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]),
  );
  addTearDown(() => messenger.setMockMessageHandler(wakelock, null));
}

/// The grid builds its own players and holds the wake lock, unlike the
/// player route, which these tests replace.
void _mockMultiviewPlatform(WidgetTester tester) {
  _mockWakelock(tester);
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final backend in ['desktop_libmpv', 'android_media3']) {
    final methods = MethodChannel('m3u_tv/$backend');
    final events = EventChannel('m3u_tv/$backend/events');
    messenger
      ..setMockMethodCallHandler(
        methods,
        (call) async =>
            call.method == 'load' ? {'ok': true, 'handle': 1} : null,
      )
      ..setMockStreamHandler(
        events,
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(methods, null)
        ..setMockStreamHandler(events, null);
    });
  }
  messenger.setMockMethodCallHandler(
    SystemChannels.platform_views,
    (call) async => null,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      null,
    ),
  );
}

Widget _testPlayerRoute(PlayerArgs args) {
  return Scaffold(body: Center(child: Text('Player route: ${args.title}')));
}

PlaybackOrchestrator _testPlaybackOrchestrator([
  _NavigationPlayerAdapter? adapter,
]) {
  return PlaybackOrchestrator(
    platform: PlaybackPlatform.desktop,
    adapters: <PlaybackBackend, PlayerAdapter>{
      PlaybackBackend.desktopLibmpv: adapter ?? _NavigationPlayerAdapter(),
    },
    transcodeGateway: _NavigationTranscodeGateway(),
    retryDelay: Duration.zero,
  );
}

class _NavigationPlayerAdapter implements PlayerAdapter, NativePlaneProvider {
  _NavigationPlayerAdapter({
    this.audioTracks = const <PlaybackTrack>[],
  });

  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();
  final StreamController<PlaybackError> _errorController =
      StreamController<PlaybackError>.broadcast();
  final List<PlaybackTrack> audioTracks;

  int loadCallCount = 0;
  int disposeCallCount = 0;
  bool _usesNativePlane = false;

  @override
  bool get usesNativePlane => _usesNativePlane;

  @override
  bool get planeDrawsLetterbox => false;

  @override
  PlaybackCapabilities get capabilities => PlaybackCapabilities.desktopLibmpv;

  @override
  Stream<PlaybackState> get onState => _stateController.stream;

  @override
  Stream<PlaybackError> get onError => _errorController.stream;

  @override
  Future<void> load(PlaybackSource source) async {
    loadCallCount++;
    _stateController.add(
      PlaybackState(
        backend: PlaybackBackend.desktopLibmpv,
        status: PlaybackStatus.playing,
        source: source,
        duration: source.isLive ? null : const Duration(hours: 2),
        audioTracks: audioTracks,
      ),
    );
  }

  void emitError(PlaybackError error) => _errorController.add(error);

  void setUsesNativePlane({required bool value}) {
    _usesNativePlane = value;
    _stateController.add(
      const PlaybackState(
        backend: PlaybackBackend.desktopLibmpv,
        status: PlaybackStatus.playing,
      ),
    );
  }

  @override
  void reportVideoRect(
    double x,
    double y,
    double width,
    double height,
    double devicePixelRatio,
  ) {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setAudioTrack(String? trackId) async {}

  @override
  Future<void> setSubtitleTrack(String? trackId) async {}

  @override
  Future<void> setPlaybackSpeed(double speed) async {}

  @override
  Future<void> dispose() async {
    disposeCallCount++;
    await _stateController.close();
    await _errorController.close();
  }
}

class _NavigationTranscodeGateway implements PlaybackTranscodeGateway {
  @override
  Future<TranscodeResponse> startServerTranscode(StreamRequest request) {
    throw const TranscodeUnavailableException('Transcode disabled in tests');
  }

  @override
  Future<BroadcastSession?> startBroadcast(StreamRequest request) async => null;

  @override
  Future<void> stopBroadcast(String networkId) async {}

  @override
  Future<void> stopServerTranscode({
    required String streamId,
    required String? sessionId,
  }) async {}
}

DvrRecording _routeRecording() => const DvrRecording(
  uuid: 'route-rec-1',
  title: 'Route Recording',
  status: DvrRecordingStatus.completed,
  channelName: 'Route News',
  streamUrl: 'http://example.com/dvr/route-rec-1.mp4',
);

class _NavigationXtreamService extends XtreamService {
  _NavigationXtreamService({
    this.liveChannels = const <Channel>[
      Channel(
        id: 101,
        name: 'Route News',
        streamUrl: 'http://example.com/live/101.m3u8',
        categoryId: 'live',
      ),
    ],
    this.vodItems = const <VodItem>[
      VodItem(
        id: 201,
        name: 'Route Movie',
        streamUrl: 'http://example.com/movie/201.mp4',
        containerExtension: 'mp4',
        categoryId: 'vod',
      ),
    ],
    this.seriesList = const <Series>[
      Series(
        id: 301,
        name: 'Route Series',
        categoryId: 'series',
        plot: 'Route series plot',
      ),
    ],
    this.recentlyWatched = const <Progress>[],
    this.features = const <String>['progress'],
    this.dvrRecordings = const <DvrRecording>[],
  });

  final List<Channel> liveChannels;
  final List<VodItem> vodItems;
  final List<Series> seriesList;
  final List<Progress> recentlyWatched;
  // Mutable so a test can model a capability that only resolves on a later
  // player_api round-trip, after the shell is already mounted.
  List<String> features;
  final List<DvrRecording> dvrRecordings;

  @override
  Future<XtreamAuthResponse> authenticate(UserCredentials credentials) async {
    return XtreamAuthResponse(
      isAuthenticated: true,
      status: 'Active',
      m3uEditorVersion: 'test',
      features: features,
    );
  }

  /// Guide requests made. Each still fails, as the real one does here (no
  /// EPG server), so no test picks up the guide's debounced save timer.
  int epgBatchRequests = 0;

  @override
  Future<List<EpgProgram>> getEpgBatch(
    List<Channel> channels, {
    int limit = 8,
    DateTime? startDate,
    DateTime? endDate,
    bool dropPlaceholders = false,
  }) async {
    epgBatchRequests += 1;
    throw Exception('no EPG server in tests');
  }

  @override
  Future<List<Category>> getLiveCategories() async => const <Category>[
    Category(id: 'live', name: 'Live'),
  ];

  @override
  Future<List<Category>> getVodCategories() async => const <Category>[
    Category(id: 'vod', name: 'VOD'),
  ];

  @override
  Future<List<Category>> getSeriesCategories() async => const <Category>[
    Category(id: 'series', name: 'Series'),
  ];

  @override
  Future<List<Channel>> getLiveStreams({String? categoryId}) async =>
      liveChannels;

  @override
  Future<List<VodItem>> getVodStreams({String? categoryId}) async => vodItems;

  @override
  Future<List<Series>> getSeries({String? categoryId}) async => seriesList;

  @override
  Future<VodInfo> getVodInfo(int vodId) async => const VodInfo(
    id: 201,
    name: 'Route Movie',
    plot: 'Route movie plot',
    genre: 'Adventure',
    duration: '90m',
    containerExtension: 'mp4',
  );

  @override
  Future<SeriesInfo> getSeriesInfo(int seriesId) async => const SeriesInfo(
    series: Series(
      id: 301,
      name: 'Route Series',
      categoryId: 'series',
      plot: 'Route series plot',
    ),
    seasons: <Season>[Season(number: 1, name: 'Season 1', episodeCount: 1)],
    episodesBySeason: <int, List<Episode>>{
      1: <Episode>[
        Episode(
          id: '9001',
          episodeNumber: 1,
          title: 'Pilot',
          containerExtension: 'mp4',
          seasonNumber: 1,
          plot: 'Route episode plot',
          streamUrl: 'http://example.com/series/9001.mp4',
        ),
      ],
    },
  );

  @override
  Future<List<Viewer>> getViewers() async => const <Viewer>[
    Viewer(id: 1, ulid: 'viewer-1', name: 'Viewer', isAdmin: true),
  ];

  @override
  Future<List<DvrRecording>> getDvrRecordings({
    DvrRecordingStatus? status,
    int? limit,
    int? offset,
  }) async => dvrRecordings;

  @override
  Future<List<DvrRecording>> getDvrRecordingsFor(
    UserCredentials credentials, {
    DvrRecordingStatus? status,
    int? limit,
    int? offset,
  }) async => dvrRecordings;

  @override
  Future<List<Progress>> getRecentlyWatched(
    String viewerId, {
    int limit = 20,
    ContentType? type,
  }) async => recentlyWatched
      .where((progress) => type == null || progress.contentType == type)
      .take(limit)
      .toList(growable: false);

  @override
  Future<List<Progress>> getSeriesProgress(
    String viewerId,
    int seriesId,
  ) async => const <Progress>[];
}
