import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/dpad_ink_well.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

/// A round color swatch for a single-select color row, the color
/// counterpart of `SelectableChip`: a check marks the selected one. [label]
/// names the color for screen readers. A thin ring keeps a swatch close to
/// the panel's own color (black on a dark theme) visible.
class SelectableSwatch extends StatelessWidget {
  const SelectableSwatch({
    super.key,
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.autofocus = false,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final scale = FontSizeScope.scaleOf(context);
    final scheme = Theme.of(context).colorScheme;
    final size = 36 * scale;
    final checkColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: DpadInkWell(
        onTap: onTap,
        autofocus: autofocus,
        borderRadius: BorderRadius.circular(50),
        color: color,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? scheme.primary
                  : scheme.onSurface.withValues(alpha: 0.3),
              width: selected ? 3 * scale : 1.5,
            ),
          ),
          child: selected
              ? Center(
                  child: AppIcon(
                    Icons.check,
                    size: 18 * scale,
                    color: checkColor,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
