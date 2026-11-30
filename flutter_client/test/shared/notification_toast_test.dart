import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/services/tv_notification_service.dart';
import 'package:m3u_tv/shared/notification_toast.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const item = TvNotificationItem(
    id: 'toast-1',
    channel: 'general',
    title: 'Hello',
    status: 'info',
  );

  Future<void> pump(WidgetTester tester, {required bool swipeToDismiss}) {
    return tester.pumpWidget(
      MaterialApp(
        home: NotificationToastOverlay(
          swipeToDismiss: swipeToDismiss,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  testWidgets(
    'swiping the toast down dismisses it when swipeToDismiss is true',
    (
      tester,
    ) async {
      await pump(tester, swipeToDismiss: true);
      final key =
          find.byType(NotificationToastOverlay).evaluate().single.widget
              as NotificationToastOverlay;
      tester
          .state<NotificationToastOverlayState>(
            find.byWidget(key),
          )
          .enqueue(item);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Hello'), findsOneWidget);

      await tester.drag(find.text('Hello'), const Offset(0, 300));
      await tester.pumpAndSettle();

      expect(find.text('Hello'), findsNothing);
    },
  );

  testWidgets('swipe down does not dismiss when swipeToDismiss is false', (
    tester,
  ) async {
    await pump(tester, swipeToDismiss: false);
    final key =
        find.byType(NotificationToastOverlay).evaluate().single.widget
            as NotificationToastOverlay;
    tester
        .state<NotificationToastOverlayState>(
          find.byWidget(key),
        )
        .enqueue(item);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.drag(find.text('Hello'), const Offset(0, 300));
    await tester.pump();

    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('toast stack steps above a showing snackbar', (tester) async {
    final scaffoldKey = GlobalKey();
    final overlayKey = GlobalKey<NotificationToastOverlayState>();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SnackBarTrackingMessenger(child: child!),
        home: NotificationToastOverlay(
          key: overlayKey,
          child: Scaffold(key: scaffoldKey, body: const SizedBox.expand()),
        ),
      ),
    );
    overlayKey.currentState!.enqueue(item);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final restingBottom = tester.getBottomLeft(find.text('Hello')).dy;

    final controller = ScaffoldMessenger.of(
      scaffoldKey.currentContext!,
    ).showSnackBar(const SnackBar(content: Text('Saved')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Saved'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Hello')).dy,
      lessThan(restingBottom),
    );
    expect(
      tester.getBottomLeft(find.text('Hello')).dy,
      lessThan(tester.getTopLeft(find.text('Saved')).dy),
    );

    controller.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // `closed` completes after the hide animation; the stack then slides back
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getBottomLeft(find.text('Hello')).dy, restingBottom);
  });

  testWidgets('swiping a toast away reports it to onUserDismiss', (
    tester,
  ) async {
    final overlayKey = GlobalKey<NotificationToastOverlayState>();
    final dismissed = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationToastOverlay(
          key: overlayKey,
          swipeToDismiss: true,
          onUserDismiss: (item) => dismissed.add(item.id),
          child: const SizedBox.expand(),
        ),
      ),
    );
    overlayKey.currentState!.updateItem(
      const TvNotificationItem(
        id: 'sweep',
        channel: 'epg_sweep',
        title: 'Loading',
        status: 'info',
        sticky: true,
        progressValue: 0.5,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.drag(find.text('Loading'), const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(find.text('Loading'), findsNothing);
    expect(dismissed, ['sweep']);
  });

  testWidgets('dismissById does not report to onUserDismiss', (tester) async {
    final overlayKey = GlobalKey<NotificationToastOverlayState>();
    final dismissed = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationToastOverlay(
          key: overlayKey,
          onUserDismiss: (item) => dismissed.add(item.id),
          child: const SizedBox.expand(),
        ),
      ),
    );
    overlayKey.currentState!.enqueue(item);
    await tester.pump();
    overlayKey.currentState!.dismissById(item.id);
    await tester.pump();

    expect(find.text('Hello'), findsNothing);
    expect(dismissed, isEmpty);
  });
}
