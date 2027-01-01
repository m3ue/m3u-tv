import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/multiview/multiview_screen.dart';
import 'package:m3u_tv/features/player/wakelock_controller.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/playback/editor_stream_session_gateway.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/shared/app_icons.dart';
import 'package:m3u_tv/shared/app_page_route.dart';
import 'package:material_ui/material_ui.dart';

class _NoopWakelock implements WakelockController {
  @override
  Future<void> enable() async {}

  @override
  Future<void> disable() async {}
}

const _server = 'https://editor.example.com';

const _channels = <Channel>[
  Channel(id: 1, name: 'One', streamUrl: '$_server/live/u/p/1.ts'),
  Channel(id: 2, name: 'Two', streamUrl: '$_server/live/u/p/2.ts'),
];

void main() {
  const methods = MethodChannel('m3u_tv/android_media3');
  const events = EventChannel('m3u_tv/android_media3/events');
  final androidOnly = TargetPlatformVariant.only(TargetPlatform.android);

  late List<MethodCall> calls;
  late MockStreamHandlerEventSink sink;

  List<String> callsNamed(String method) => [
    for (final call in calls)
      if (call.method == method)
        (call.arguments as Map<Object?, Object?>)['playerId']! as String,
  ];

  Future<void> openGrid(
    WidgetTester tester, {
    Future<void> Function()? onServerStop,
  }) async {
    calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(methods, (call) async {
        calls.add(call);
        return null;
      })
      ..setMockStreamHandler(
        events,
        MockStreamHandler.inline(
          onListen: (_, s) {
            sink = s;
          },
        ),
      );
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(methods, null)
        ..setMockStreamHandler(events, null);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          streamSessionGatewayProvider.overrideWith(
            (_) => EditorStreamSessionGateway(
              serverBase: () => _server,
              stopPlayerStream:
                  ({
                    required type,
                    required streamId,
                    required clientId,
                  }) async => onServerStop?.call(),
            ),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                appPageRoute<void>(
                  builder: (_) => MultiviewScreen(
                    channels: _channels,
                    wakelockController: _NoopWakelock(),
                  ),
                ),
              ),
              child: const Text('Guide'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Guide'));
    await tester.pump();
  }

  Future<void> settleGrid(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets('players start once the grid has slid in', (tester) async {
    await openGrid(tester);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MultiviewScreen), findsOneWidget);
    expect(callsNamed('load'), isEmpty);

    await settleGrid(tester);
    expect(callsNamed('load'), hasLength(2));
    await finish(tester);
  }, variant: androidOnly);

  testWidgets('a tile draws into a texture, not a platform view', (
    tester,
  ) async {
    await openGrid(tester);
    await settleGrid(tester);
    expect(find.byType(PlatformViewLink), findsNothing);

    sink.success(<String, Object?>{
      'type': 'buffering',
      'playerId': callsNamed('load').last,
      'textureId': 7,
    });
    await tester.pump();
    await tester.pump();
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 7);
    await finish(tester);
  }, variant: androidOnly);

  testWidgets(
    'moving to a tile silences the old one before the new one plays',
    (
      tester,
    ) async {
      await openGrid(tester);
      await settleGrid(tester);
      final [first, second] = callsNamed('load');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      calls.clear();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      expect(
        [
          for (final call in calls)
            if (call.method == 'setVolume') call.arguments,
        ],
        [
          {'playerId': second, 'volume': 0.0},
          {'playerId': first, 'volume': 1.0},
        ],
      );
      await finish(tester);
    },
    variant: androidOnly,
  );

  testWidgets('closing stops every player without waiting for the server', (
    tester,
  ) async {
    await openGrid(tester, onServerStop: () => Completer<void>().future);
    await settleGrid(tester);
    final players = callsNamed('load');

    await tester.tap(
      find.byIcon(AppIcons.back(tester.element(find.text('One')))),
    );
    await tester.pump();
    expect(callsNamed('stop'), players);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(MultiviewScreen), findsNothing);

    // The grid can be opened again while the old one is still stopping.
    expect(callsNamed('dispose'), isEmpty);
    await tester.tap(find.text('Guide'));
    await tester.pump();
    await settleGrid(tester);
    final reopened = callsNamed('load').skip(players.length);
    expect(reopened, hasLength(2));
    expect(reopened, everyElement(isNot(isIn(players))));

    // Each player is still released once the server call has timed out.
    // Cancelling a stream finishes in the real zone, hence runAsync.
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(callsNamed('dispose'), players);
    await finish(tester);
  }, variant: androidOnly);
}
