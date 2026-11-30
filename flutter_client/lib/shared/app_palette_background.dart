import 'dart:math' as math;

import 'package:m3u_tv/shared/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The app background for [palette] (the active one when null): its glow
/// gradient, plus the palette's [AppBackgroundScene] painted over it.
///
/// Inside an [AppPaletteBackgroundScope] (AppShell's TV/desktop layout,
/// which paints one background across the whole window) this paints nothing
/// but [child], so pages don't restart the background inside the content
/// area beside the sidebar.
///
/// Scenes are static, so they sit in a [RepaintBoundary] and paint once per
/// size.
class AppPaletteBackground extends StatelessWidget {
  const AppPaletteBackground({super.key, this.palette, this.child});

  final AppPalette? palette;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (this.palette == null && AppPaletteBackgroundScope.isPainted(context)) {
      return child ?? const SizedBox.shrink();
    }
    final palette = this.palette ?? AppPaletteTheme.of(context);
    final scene = switch (palette.scene) {
      AppBackgroundScene.none => null,
      AppBackgroundScene.neonHaze => const RepaintBoundary(
        child: CustomPaint(painter: NeonHazePainter()),
      ),
    };
    return DecoratedBox(
      decoration: palette.backgroundDecoration,
      child: scene == null
          ? child
          : Stack(
              alignment: Alignment.topLeft,
              fit: StackFit.passthrough,
              children: [
                Positioned.fill(child: scene),
                ?child,
              ],
            ),
    );
  }
}

/// Marks a subtree whose window background is already painted by an
/// ancestor [AppPaletteBackground], so the [AppPaletteBackground]s of pages
/// inside it stay transparent.
class AppPaletteBackgroundScope extends InheritedWidget {
  const AppPaletteBackgroundScope({super.key, required super.child});

  static bool isPainted(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppPaletteBackgroundScope>() !=
      null;

  @override
  bool updateShouldNotify(AppPaletteBackgroundScope oldWidget) => false;
}

/// The Cyberpunk palette's background: violet, magenta and cyan haze with
/// glitch bars over it.
///
/// Laid out in fractions of the canvas from a fixed seed, so it draws the
/// same at any size, from the full window down to a settings swatch, and is
/// kept dim so content on top stays readable.
class NeonHazePainter extends CustomPainter {
  const NeonHazePainter();

  static const _cyan = Color(0xFF00f0ff);
  static const _magenta = Color(0xFFff2a6d);
  static const _violet = Color(0xFFb026ff);
  static const _seed = 2077;
  static const _dim = 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final unit = math.max(1.5, size.shortestSide / 160);
    _paintHaze(canvas, size);
    paintGlitchBars(canvas, size, unit: unit, seed: _seed + 4, count: 12);
    // Mutes the whole scene, base gradient included, so text reads easily.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Colors.black.withValues(alpha: _dim),
    );
  }

  void _paintHaze(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    void radial(Alignment center, double radius, Color color) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: center,
            radius: radius,
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }

    radial(const Alignment(0.85, -0.9), 0.95, _violet.withValues(alpha: 0.15));
    radial(const Alignment(0.2, 0.9), 0.7, _magenta.withValues(alpha: 0.07));
    radial(const Alignment(-0.9, 0.5), 0.8, _cyan.withValues(alpha: 0.07));
    // A low violet glow rising from the bottom edge.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            _violet.withValues(alpha: 0.09),
            _magenta.withValues(alpha: 0.03),
            _magenta.withValues(alpha: 0),
          ],
          stops: const [0, 0.35, 0.6],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(NeonHazePainter oldDelegate) => false;
}

/// Torn horizontal slices across [size], each a cyan bar with a magenta
/// ghost offset beside it, like a corrupted video signal. Some come in small
/// stacked clusters, and a few carry a thin yellow sliver. [count] clusters
/// from [seed], at [alphaScale] times the background's faint strength.
void paintGlitchBars(
  Canvas canvas,
  Size size, {
  required double unit,
  required int seed,
  required int count,
  double alphaScale = 1,
}) {
  const yellow = Color(0xFFfcee0a);
  const cyan = Color(0xFF00f0ff);
  const magenta = Color(0xFFff2a6d);
  final random = math.Random(seed);
  final paint = Paint();
  for (var i = 0; i < count; i++) {
    // Some start or end past the edges, like a torn line of signal.
    final x = size.width * (random.nextDouble() * 0.9 - 0.08);
    var y = size.height * (0.04 + random.nextDouble() * 0.9);
    final slices = random.nextDouble() < 0.35 ? 2 + random.nextInt(2) : 1;
    for (var slice = 0; slice < slices; slice++) {
      final width = size.width * (0.08 + random.nextDouble() * 0.27);
      final height = unit * (0.4 + random.nextDouble() * 1.4);
      final shift = unit * (random.nextDouble() * 12 - 6);
      final alpha = (0.05 + random.nextDouble() * 0.05) * alphaScale;
      canvas
        ..drawRect(
          Rect.fromLTWH(x + shift, y, width, height),
          paint..color = cyan.withValues(alpha: alpha),
        )
        ..drawRect(
          Rect.fromLTWH(
            x + shift + unit * 2.5,
            y + height,
            width * 0.7,
            height * 0.6,
          ),
          paint..color = magenta.withValues(alpha: alpha),
        );
      if (random.nextDouble() < 0.15) {
        canvas.drawRect(
          Rect.fromLTWH(
            x + shift + width * 0.6,
            y - unit * 0.6,
            width * 0.25,
            math.max(1, unit * 0.3),
          ),
          paint..color = yellow.withValues(alpha: alpha * 0.8),
        );
      }
      y += height + unit * (1 + random.nextDouble() * 2);
    }
  }
}

/// A few brighter [paintGlitchBars] for a card on the Cyberpunk palette.
class GlitchBarsPainter extends CustomPainter {
  const GlitchBarsPainter({this.seed = 404});

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    paintGlitchBars(
      canvas,
      size,
      unit: math.max(1.5, size.shortestSide / 80),
      seed: seed,
      count: 4,
      alphaScale: 4,
    );
  }

  @override
  bool shouldRepaint(GlitchBarsPainter oldDelegate) => oldDelegate.seed != seed;
}
