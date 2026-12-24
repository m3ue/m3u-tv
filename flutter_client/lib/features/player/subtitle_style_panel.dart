import 'dart:math' as math;

import 'package:dpad/dpad.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/gradient_border_effect.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:m3u_tv/shared/selectable_chip.dart';
import 'package:m3u_tv/shared/selectable_swatch.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the subtitle style panel down the right of the screen. In the
/// player it sits over the video, so each change shows on the real
/// subtitles as it's made; with [showPreview] (Settings) the rest of the
/// screen shows a sample frame instead. [onChanged] gets every change, and
/// null for Reset (each player's own look). Closes with Back or Done.
Future<void> showSubtitleStylePanel(
  BuildContext context, {
  required SubtitleStyle? initial,
  required ValueChanged<SubtitleStyle?> onChanged,
  bool showPreview = false,
}) => showAppDialog<void>(
  context: context,
  barrierColor: Colors.transparent,
  builder: (_) => SubtitleStylePanel(
    initial: initial,
    onChanged: onChanged,
    showPreview: showPreview,
  ),
);

class SubtitleStylePanel extends StatefulWidget {
  const SubtitleStylePanel({
    super.key,
    required this.initial,
    required this.onChanged,
    this.showPreview = false,
  });

  final SubtitleStyle? initial;
  final ValueChanged<SubtitleStyle?> onChanged;
  final bool showPreview;

  @override
  State<SubtitleStylePanel> createState() => _SubtitleStylePanelState();
}

class _SubtitleStylePanelState extends State<SubtitleStylePanel> {
  late SubtitleStyle? _custom = widget.initial;

  SubtitleStyle get _style => _custom ?? const SubtitleStyle();

  void _set(SubtitleStyle? style) {
    if (style == _custom) return;
    setState(() => _custom = style);
    widget.onChanged(style);
  }

  @override
  Widget build(BuildContext context) {
    final scale = FontSizeScope.scaleOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final panelWidth = math.min(width, 460 * scale);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: widget.showPreview
              ? SubtitleStylePreview(style: _style)
              : const SizedBox.shrink(),
        ),
        SizedBox(width: panelWidth, child: _buildPanel(context, scale)),
      ],
    );
  }

  Widget _buildPanel(BuildContext context, double scale) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = _style;
    String percent(double value) =>
        l.subtitleStylePercent((value * 100).round());
    return Material(
      // A touch see-through over the video only: in Settings the page
      // behind it would show through.
      color: theme.colorScheme.surfaceContainerHigh.withValues(
        alpha: widget.showPreview ? 1 : 0.94,
      ),
      elevation: 6,
      child: SafeArea(
        left: false,
        child: DpadRegion(
          child: Padding(
            padding: EdgeInsets.all(16 * scale),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppIcon(Icons.format_color_text, size: 22 * scale),
                    SizedBox(width: 10 * scale),
                    Expanded(
                      child: Text(
                        l.subtitleStyleTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8 * scale),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _group(
                          context,
                          title: l.subtitleStyleSize,
                          values: SubtitleStyle.sizes,
                          selected: style.size,
                          label: percent,
                          onSelected: (value) =>
                              _set(style.copyWith(size: value)),
                          autofocus: true,
                        ),
                        _swatchRow(
                          context,
                          title: l.subtitleStyleTextColor,
                          selected: style.textColor,
                          onSelected: (value) =>
                              _set(_style.copyWith(textColor: value)),
                        ),
                        _sliderRow(
                          context,
                          title: l.subtitleStyleTextOpacity,
                          min: SubtitleStyle.minTextOpacityPercent,
                          max: 100,
                          step: SubtitleStyle.opacityStepPercent,
                          read: (style) =>
                              SubtitleStyle.opacityPercent(style.textOpacity),
                          write: (style, percent) => style.copyWith(
                            textOpacity: SubtitleStyle.opacityFromPercent(
                              percent,
                            ),
                          ),
                          label: l.subtitleStylePercent,
                        ),
                        _group(
                          context,
                          title: l.subtitleStyleWeight,
                          values: const [false, true],
                          selected: style.bold,
                          label: (bold) => bold
                              ? l.subtitleStyleWeightBold
                              : l.subtitleStyleWeightRegular,
                          onSelected: (value) =>
                              _set(style.copyWith(bold: value)),
                        ),
                        _group(
                          context,
                          title: l.subtitleStyleEdge,
                          values: SubtitleEdge.values,
                          selected: style.edge,
                          label: (edge) => switch (edge) {
                            SubtitleEdge.outline => l.subtitleStyleEdgeOutline,
                            SubtitleEdge.dropShadow =>
                              l.subtitleStyleEdgeShadow,
                            SubtitleEdge.none => l.subtitleStyleEdgeNone,
                          },
                          onSelected: (value) =>
                              _set(style.copyWith(edge: value)),
                        ),
                        _sliderRow(
                          context,
                          title: l.subtitleStyleBackground,
                          min: 0,
                          max: 100,
                          step: SubtitleStyle.opacityStepPercent,
                          read: (style) => SubtitleStyle.opacityPercent(
                            style.backgroundOpacity,
                          ),
                          write: (style, percent) => style.copyWith(
                            backgroundOpacity: SubtitleStyle.opacityFromPercent(
                              percent,
                            ),
                          ),
                          label: (percent) => percent == 0
                              ? l.subtitleStyleBackgroundOff
                              : l.subtitleStylePercent(percent),
                        ),
                        if (style.hasBackground)
                          _swatchRow(
                            context,
                            title: l.subtitleStyleBackgroundColor,
                            selected: style.backgroundColor,
                            onSelected: (value) =>
                                _set(_style.copyWith(backgroundColor: value)),
                          ),
                        _sliderRow(
                          context,
                          title: l.subtitleStylePosition,
                          min: 0,
                          max: SubtitleStyle.maxPosition,
                          step: 1,
                          read: (style) => style.position,
                          write: (style, position) =>
                              style.copyWith(position: position),
                          label: (position) => position == 0
                              ? l.subtitleStylePositionDefault
                              : l.subtitleStylePositionRaised(position),
                        ),
                        SizedBox(height: 4 * scale),
                        Text(
                          l.subtitleStyleHint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 12 * scale),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8 * scale,
                  runSpacing: 8 * scale,
                  children: [
                    AppButton(
                      icon: Icons.restart_alt,
                      label: l.subtitleStyleReset,
                      onPressed: () => _set(null),
                    ),
                    AppButton(
                      icon: Icons.check,
                      label: l.subtitleStyleDone,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A slider for touch and mouse, in a row that takes the remote's
  /// Left/Right ([step] a press) and lets Up/Down move on: a focused slider
  /// would take all four arrows for itself, so it never takes focus.
  /// [read] runs on the current style at each press, so presses faster than
  /// a frame all count.
  Widget _sliderRow(
    BuildContext context, {
    required String title,
    required int min,
    required int max,
    required int step,
    required int Function(SubtitleStyle style) read,
    required SubtitleStyle Function(SubtitleStyle style, int value) write,
    required String Function(int value) label,
  }) {
    final scale = FontSizeScope.scaleOf(context);
    final value = read(_style);
    void setValue(int next) => _set(write(_style, next.clamp(min, max)));
    return Padding(
      padding: EdgeInsets.only(bottom: 12 * scale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rowHeader(context, title, label(value)),
          DpadFocusable(
            onDirection: (direction) {
              final delta = switch (direction) {
                TraversalDirection.left => -step,
                TraversalDirection.right => step,
                _ => null,
              };
              if (delta == null) return false;
              setValue(read(_style) + delta);
              return true;
            },
            effects: const [
              GradientBorderEffect(
                borderRadius: BorderRadius.all(Radius.circular(50)),
              ),
            ],
            child: ExcludeFocus(
              child: Slider(
                value: value.toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: (max - min) ~/ step,
                onChanged: (next) => setValue(next.round()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A row's title, with its current value on the right.
  Widget _rowHeader(BuildContext context, String title, String value) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _swatchRow(
    BuildContext context, {
    required String title,
    required int selected,
    required ValueChanged<int> onSelected,
  }) {
    final l = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    return Padding(
      padding: EdgeInsets.only(bottom: 12 * scale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rowHeader(context, title, _colorName(l, selected)),
          SizedBox(height: 8 * scale),
          Wrap(
            spacing: 8 * scale,
            runSpacing: 8 * scale,
            children: [
              for (final color in SubtitleStyle.colors)
                SelectableSwatch(
                  color: Color(0xFF000000 | color),
                  label: _colorName(l, color),
                  selected: color == selected,
                  onTap: () => onSelected(color),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _group<T>(
    BuildContext context, {
    required String title,
    required List<T> values,
    required T selected,
    required String Function(T value) label,
    required ValueChanged<T> onSelected,
    bool autofocus = false,
  }) {
    final scale = FontSizeScope.scaleOf(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: 12 * scale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: 6 * scale),
          Wrap(
            spacing: 6 * scale,
            runSpacing: 6 * scale,
            children: [
              for (final value in values)
                SelectableChip(
                  label: label(value),
                  selected: value == selected,
                  autofocus: autofocus && value == selected,
                  onTap: () => onSelected(value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _colorName(AppLocalizations l, int color) => switch (color) {
    SubtitleStyle.lightGray => l.subtitleStyleColorLightGray,
    SubtitleStyle.gray => l.subtitleStyleColorGray,
    SubtitleStyle.darkGray => l.subtitleStyleColorDarkGray,
    SubtitleStyle.black => l.subtitleStyleColorBlack,
    SubtitleStyle.yellow => l.subtitleStyleColorYellow,
    SubtitleStyle.orange => l.subtitleStyleColorOrange,
    SubtitleStyle.red => l.subtitleStyleColorRed,
    SubtitleStyle.magenta => l.subtitleStyleColorMagenta,
    SubtitleStyle.blue => l.subtitleStyleColorBlue,
    SubtitleStyle.cyan => l.subtitleStyleColorCyan,
    SubtitleStyle.green => l.subtitleStyleColorGreen,
    _ => l.subtitleStyleColorWhite,
  };
}

/// A sample frame, bright on one side and dark on the other, with a line of
/// subtitle text drawn in [style] across both. Sized the way the players
/// size theirs (about 5% of the picture's height), so it's close to what a
/// stream shows, though each player draws its own text.
class SubtitleStylePreview extends StatelessWidget {
  const SubtitleStylePreview({super.key, required this.style});

  final SubtitleStyle style;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final fontSize = height * 0.053 * style.size;
        final edge = math.max(1, fontSize * 0.05).toDouble();
        final shadows = switch (style.edge) {
          SubtitleEdge.outline => [
            for (final dx in [-edge, 0.0, edge])
              for (final dy in [-edge, 0.0, edge])
                if (dx != 0 || dy != 0) Shadow(offset: Offset(dx, dy)),
          ],
          SubtitleEdge.dropShadow => [
            Shadow(
              offset: Offset(edge * 1.5, edge * 1.5),
              blurRadius: edge * 2,
              color: Colors.black.withValues(alpha: 0.75),
            ),
          ],
          SubtitleEdge.none => const <Shadow>[],
        };
        return Stack(
          fit: StackFit.expand,
          children: [
            const Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF9CC9EC), Color(0xFFF4F1E6)],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF0B1220), Color(0xFF26303F)],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: height * (0.08 + style.position / 100),
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(style.backgroundArgb),
                    borderRadius: BorderRadius.circular(fontSize * 0.1),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: fontSize * 0.3,
                      vertical: fontSize * 0.08,
                    ),
                    child: Text(
                      l.subtitleStylePreviewSample,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(style.textArgb),
                        fontSize: fontSize,
                        height: 1.25,
                        fontWeight: style.bold
                            ? FontWeight.w700
                            : FontWeight.w400,
                        shadows: shadows,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
