import 'package:m3u_tv/shared/app_icon_symbols.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// How a palette draws the app's icons.
enum AppIconStyle {
  /// The Material icons as written in the code (M3U TV's own look).
  material(400),

  /// Material Symbols, thin-line Outlined style.
  outlined(400),

  /// Material Symbols with rounded corners and stroke ends.
  rounded(400),

  /// Material Symbols with square corners and stroke ends, a little heavier.
  sharp(500);

  const AppIconStyle(this.weight);

  /// The Symbols stroke weight (100 to 700).
  final double weight;
}

/// One Material icon's Material Symbols counterparts, one per style, and
/// whether it is the filled form (Material's plain icons are filled, its
/// `_outlined` ones are not).
class AppSymbol {
  const AppSymbol(
    this.outlined,
    this.rounded,
    this.sharp, {
    this.filled = true,
  });

  final IconData outlined;
  final IconData rounded;
  final IconData sharp;
  final bool filled;

  IconData of(AppIconStyle style) => switch (style) {
    AppIconStyle.rounded => rounded,
    AppIconStyle.sharp => sharp,
    AppIconStyle.outlined || AppIconStyle.material => outlined,
  };
}

/// The app's icon. Use it instead of a raw [Icon], passing the Material
/// icon (`Icons.<name>`) as usual: it draws that icon in the active
/// palette's [AppIconStyle], through the table that
/// `scripts/generate_app_icon_symbols.dart` builds. An icon missing from the
/// table, or a palette using [AppIconStyle.material], draws the Material
/// glyph itself.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.shadows,
  });

  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final style = AppPaletteTheme.of(context).iconStyle;
    final symbol =
        icon == null ||
            style == AppIconStyle.material ||
            icon.fontFamily != 'MaterialIcons'
        ? null
        : appIconSymbols[icon.codePoint];
    if (symbol == null) {
      return Icon(
        icon,
        size: size,
        color: color,
        semanticLabel: semanticLabel,
        shadows: shadows,
      );
    }
    // Material Symbols carries Material's mirror-in-RTL flag itself (a back
    // arrow), so Icon flips it as before.
    return Icon(
      symbol.of(style),
      size: size,
      color: color,
      semanticLabel: semanticLabel,
      shadows: shadows,
      fill: symbol.filled ? 1 : 0,
      weight: style.weight,
    );
  }
}
