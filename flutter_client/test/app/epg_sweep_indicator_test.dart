import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/app/epg_sweep_indicator.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/view_settings_service.dart';

void main() {
  late GuideSyncIndicator mode;
  late List<EpgSweepProgress> shown;
  late int hides;
  late EpgSweepIndicatorController controller;

  setUp(() {
    mode = GuideSyncIndicator.compact;
    shown = [];
    hides = 0;
    controller = EpgSweepIndicatorController(
      mode: () => mode,
      showToast: shown.add,
      hideToast: () => hides++,
    );
  });

  tearDown(() => controller.dispose());

  const start = EpgSweepProgress(loaded: 0, total: 100);
  const tick = EpgSweepProgress(loaded: 50, total: 100);

  test('compact mode shows only the compact indicator, never the toast', () {
    controller.onProgress(start);
    expect(shown, isEmpty);
    expect(controller.compactProgress.value, start);

    controller.onProgress(tick);
    expect(shown, isEmpty);
    expect(controller.compactProgress.value, tick);
  });

  test('full mode keeps the toast until the sync ends', () {
    mode = GuideSyncIndicator.full;
    controller
      ..onProgress(start)
      ..onProgress(tick);

    expect(shown, [start, tick]);
    expect(controller.compactProgress.value, isNull);

    controller.onProgress(null);
    expect(hides, 1);
  });

  test('a user dismissal in full mode shrinks the toast for good', () {
    mode = GuideSyncIndicator.full;
    controller
      ..onProgress(start)
      ..compact()
      ..onProgress(tick);

    expect(shown, [start]);
    expect(controller.compactProgress.value, tick);
  });

  test('off mode shows nothing', () {
    mode = GuideSyncIndicator.off;
    controller
      ..onProgress(start)
      ..onProgress(tick);

    expect(shown, isEmpty);
    expect(hides, 0);
    expect(controller.compactProgress.value, isNull);
  });

  test('the sync ending clears the compact indicator', () {
    controller
      ..onProgress(start)
      ..onProgress(null);

    expect(controller.compactProgress.value, isNull);
  });

  test('full mode starts the next sync with the toast again', () {
    mode = GuideSyncIndicator.full;
    controller
      ..onProgress(start)
      ..compact()
      ..onProgress(null)
      ..onProgress(start);

    expect(shown, [start, start]);
    expect(controller.compactProgress.value, isNull);
  });
}
