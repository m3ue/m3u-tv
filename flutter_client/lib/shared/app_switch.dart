import 'package:material_ui/material_ui.dart';

/// The app's on/off toggle. Use it instead of a raw [Switch] so the control
/// is defined in one place.
///
/// Draws no hover/focus/press halo or thumb color change: its track already
/// shows the state in the palette's colors, and the row around it (usually
/// what gets clicked or focused) has its own highlight.
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    return Switch(
      value: value,
      onChanged: onChanged,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      // Material 3 recolors an "on" thumb to primaryContainer on hover/focus/
      // press; the palettes make that their solid selected color, so keep the
      // thumb its resting color instead. Null falls back to the defaults.
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) &&
                !states.contains(WidgetState.disabled)
            ? onPrimary
            : null,
      ),
    );
  }
}
