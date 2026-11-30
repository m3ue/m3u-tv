import 'dart:async';

import 'package:m3u_tv/features/settings/settings_ui.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:m3u_tv/shared/app_palette_background.dart';
import 'package:m3u_tv/shared/dpad_ink_well.dart';
import 'package:m3u_tv/shared/gradient_border_effect.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Settings > Display > Color theme: a live preview of the active palette
/// over a grid of preset swatches. Selecting a swatch applies it at once
/// (the whole app, this page included, re-themes) and stays on the page so
/// presets can be compared.
class ColorThemePage extends StatelessWidget {
  const ColorThemePage({super.key, required this.service});

  final ViewSettingsService service;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final selected = AppPaletteTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionHeader(l.settingsColorThemePreview),
        _PalettePreview(palette: selected),
        SizedBox(height: 16 * scale),
        SettingsSectionHeader(l.settingsColorThemePresets),
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = 12 * scale;
            final columns = presetColumns(
              constraints.maxWidth,
              minTileWidth: 135 * scale,
              gap: gap,
            );
            final tileWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final palette in AppPalette.values)
                  _PaletteSwatch(
                    palette: palette,
                    width: tileWidth,
                    selected: palette == selected,
                    onTap: () => unawaited(service.setColorPalette(palette)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Six presets per row when they fit, else three, else two, so every row
/// stays full.
@visibleForTesting
int presetColumns(
  double maxWidth, {
  required double minTileWidth,
  required double gap,
}) {
  for (final columns in const [6, 3]) {
    if (maxWidth >= columns * minTileWidth + (columns - 1) * gap) {
      return columns;
    }
  }
  return 2;
}

String colorPaletteLabel(AppLocalizations l, AppPalette palette) =>
    switch (palette) {
      AppPalette.tv => l.settingsColorThemeTv,
      AppPalette.editor => l.settingsColorThemeEditor,
      AppPalette.proxy => l.settingsColorThemeProxy,
      AppPalette.oled => l.settingsColorThemeOled,
      AppPalette.dracula => l.settingsColorThemeDracula,
      AppPalette.cyberpunk => l.settingsColorThemeCyberpunk,
    };

/// The active palette's roles side by side: a card wearing the focus
/// border, then a labeled chip per color.
class _PalettePreview extends StatelessWidget {
  const _PalettePreview({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(kSettingsGroupRadius);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: radius),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: AppPaletteBackground(
        palette: palette,
        child: Padding(
          padding: EdgeInsets.all(16 * scale),
          child: Wrap(
            spacing: 24 * scale,
            runSpacing: 16 * scale,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              _Labeled(
                label: l.settingsColorFocusBorder,
                child: _MiniCard(palette: palette, width: 160 * scale),
              ),
              _Labeled(
                label: l.settingsColorSelected,
                child: Container(
                  width: 72 * scale,
                  height: 44 * scale,
                  decoration: BoxDecoration(
                    color: palette.primaryContainer,
                    borderRadius: BorderRadius.circular(44 * scale),
                  ),
                  child: Icon(
                    Icons.check,
                    size: 22 * scale,
                    color: palette.onPrimaryContainer,
                  ),
                ),
              ),
              for (final (label, color) in [
                (l.settingsColorPrimary, palette.primary),
                (l.settingsColorSecondary, palette.secondary),
                (l.settingsColorSurface, palette.background),
                (l.settingsColorCard, palette.card),
              ])
                _Labeled(
                  label: label,
                  child: Container(
                    width: 44 * scale,
                    height: 44 * scale,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.2,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        child,
        SizedBox(height: 8 * FontSizeScope.scaleOf(context)),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// A small poster-shaped card in [palette]'s card color, outlined with its
/// focus gradient and holding a primary "button" and secondary "badge".
class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.palette, required this.width});

  final AppPalette palette;
  final double width;

  @override
  Widget build(BuildContext context) {
    final height = width * 9 / 16;
    const radius = BorderRadius.all(Radius.circular(8));
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        foregroundPainter: GradientBorderPainter(
          borderRadius: radius,
          width: 2.5,
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: palette.focusGradient,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(color: palette.card, borderRadius: radius),
          child: Padding(
            padding: EdgeInsets.all(width * 0.08),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    width: width * 0.18,
                    height: width * 0.07,
                    decoration: BoxDecoration(
                      color: palette.secondary,
                      borderRadius: BorderRadius.circular(width),
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  width: width * 0.5,
                  height: width * 0.04,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(width),
                  ),
                ),
                SizedBox(height: width * 0.05),
                Container(
                  width: width * 0.36,
                  height: width * 0.1,
                  decoration: BoxDecoration(
                    color: palette.primary,
                    borderRadius: BorderRadius.circular(width),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaletteSwatch extends StatelessWidget {
  const _PaletteSwatch({
    required this.palette,
    required this.width,
    required this.selected,
    required this.onTap,
  });

  final AppPalette palette;
  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final theme = Theme.of(context);
    const radius = BorderRadius.all(Radius.circular(12));
    final padding = 12 * scale;
    final inner = width - padding * 2;
    final dot = inner * 0.11;
    return DpadInkWell(
      autofocus: selected,
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: selected
                ? palette.primary
                : Colors.white.withValues(alpha: 0.08),
            width: selected ? 2 : 1,
          ),
        ),
        child: AppPaletteBackground(
          palette: palette,
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MiniCard(palette: palette, width: inner),
                SizedBox(height: 12 * scale),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        colorPaletteLabel(l, palette),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(
                        Icons.check,
                        size: 20 * scale,
                        color: palette.primary,
                      ),
                  ],
                ),
                SizedBox(height: 8 * scale),
                Row(
                  children: [
                    for (final color in [
                      palette.primary,
                      palette.secondary,
                      palette.background,
                      palette.card,
                    ]) ...[
                      Container(
                        width: dot,
                        height: dot,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                      SizedBox(width: inner * 0.04),
                    ],
                    const Spacer(),
                    Container(
                      width: inner * 0.22,
                      height: 4 * scale,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2 * scale),
                        gradient: LinearGradient(colors: palette.focusGradient),
                      ),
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
}
