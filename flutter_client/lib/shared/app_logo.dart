import 'package:flutter_svg/flutter_svg.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The M3U TV mark. Palettes with [AppPalette.tintsLogo] repaint it in their
/// focus gradient, running bottom-left to top-right like the asset's own;
/// the others show the asset's original colors.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});

  static const asset = 'assets/icons/logo.svg';

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteTheme.of(context);
    final logo = SvgPicture.asset(asset, width: size, height: size);
    if (!palette.tintsLogo) return logo;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: palette.focusGradient,
      ).createShader(bounds),
      child: logo,
    );
  }
}
