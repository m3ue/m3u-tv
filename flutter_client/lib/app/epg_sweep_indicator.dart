import 'package:flutter/foundation.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Decides how the background guide sync's progress is shown, per
/// [GuideSyncIndicator]: the full progress toast, or a small indicator that
/// stays out of the way of buttons and the bottom nav. Compact mode uses the
/// small one from the start; in full mode, swiping/tapping the toast away
/// swaps it for the small one.
class EpgSweepIndicatorController {
  EpgSweepIndicatorController({
    required this.mode,
    required this.showToast,
    required this.hideToast,
  });

  /// Read on every tick, so a change in Settings applies mid-sync.
  final GuideSyncIndicator Function() mode;
  final void Function(EpgSweepProgress progress) showToast;
  final VoidCallback hideToast;

  /// The latest progress while the compact indicator is showing, else null.
  final ValueNotifier<EpgSweepProgress?> compactProgress = ValueNotifier(null);

  EpgSweepProgress? _latest;

  void onProgress(EpgSweepProgress? progress) {
    if (progress == null || mode() == GuideSyncIndicator.off) {
      _end();
      return;
    }
    _latest = progress;
    if (compactProgress.value != null) {
      compactProgress.value = progress;
      return;
    }
    if (mode() == GuideSyncIndicator.compact) {
      compact();
      return;
    }
    showToast(progress);
  }

  /// Swaps the toast (if showing) for the compact indicator. Also the
  /// response to the user dismissing the toast: re-showing it on the next
  /// tick is what made swiping it away not stick.
  void compact() {
    final latest = _latest;
    if (latest == null) return;
    hideToast();
    compactProgress.value = latest;
  }

  void _end() {
    if (_latest == null) return;
    _latest = null;
    hideToast();
    compactProgress.value = null;
  }

  void dispose() => compactProgress.dispose();
}

/// The compact guide sync indicator, to place directly in a [Stack]: a thin
/// bar along the top edge on touch devices (clear of the top bar's buttons
/// and the bottom nav), a small pill in the bottom-right corner on TV and
/// desktop. Never takes focus or pointer input.
class EpgSweepCompactIndicator extends StatelessWidget {
  const EpgSweepCompactIndicator({
    super.key,
    required this.progress,
    required this.touch,
    this.hidden = false,
  });

  final ValueListenable<EpgSweepProgress?> progress;
  final bool touch;

  /// Hides it without leaving the [Stack], e.g. under the full-screen player.
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<EpgSweepProgress?>(
      valueListenable: progress,
      builder: (context, value, _) {
        if (value == null || hidden) return const SizedBox.shrink();
        final l = AppLocalizations.of(context);
        final percent = (value.fraction * 100).round();
        final padding = MediaQuery.paddingOf(context);
        final color = Theme.of(context).colorScheme.primary;
        if (touch) {
          return Positioned(
            top: padding.top,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Semantics(
                label: l.epgSweepLoadingTitle,
                value: l.epgSweepCompactLabel(percent),
                child: LinearProgressIndicator(
                  value: value.fraction,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ),
          );
        }
        final scale = FontSizeScope.scaleOf(context);
        return Positioned(
          right: padding.right + 16 * scale,
          bottom: padding.bottom + 16 * scale,
          child: IgnorePointer(
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              elevation: 4,
              shadowColor: Colors.black,
              borderRadius: BorderRadius.circular(50),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 12 * scale,
                  vertical: 6 * scale,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 14 * scale,
                      child: CircularProgressIndicator(
                        value: value.fraction,
                        strokeWidth: 2,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.2),
                      ),
                    ),
                    SizedBox(width: 8 * scale),
                    Text(
                      l.epgSweepCompactLabel(percent),
                      style: const TextStyle(
                        color: Color(0xFFEDEDED),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
