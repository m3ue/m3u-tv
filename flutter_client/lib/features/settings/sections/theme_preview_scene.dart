import 'dart:math' as math;

import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_logo.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:m3u_tv/shared/app_palette_background.dart';
import 'package:m3u_tv/shared/gradient_border_effect.dart';
import 'package:material_ui/material_ui.dart';

/// A miniature of the app in [palette], angled in perspective (the left edge
/// near, the right receding) so a theme can be judged as a whole screen: the
/// sidebar and its tinted logo, the hero glow, an active pill, a focused card
/// in the focus gradient and a View all card, over the palette's background.
///
/// It's a mock built from the palette, not a capture of a real screen, so it
/// needs no data. Text is drawn as placeholder bars, so it has no strings.
/// Changing [palette] cross-fades to the new one.
class TiltedThemePreview extends StatelessWidget {
  const TiltedThemePreview({super.key, required this.palette});

  final AppPalette palette;

  /// The mock is laid out at this size, then scaled to fit.
  static const designSize = Size(640, 360);

  /// The widest the preview grows to.
  static const maxWidth = 760.0;

  /// The angled screen's share of the preview's width.
  static const sceneFraction = 0.76;

  /// Height around the screen for its near edge, which the perspective
  /// enlarges.
  static const headroom = 1.32;

  /// The preview's height per unit of width.
  static double get heightFactor =>
      sceneFraction * designSize.height / designSize.width * headroom;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Wide windows would make it tower over the page, and a bounded
        // height (a side panel, a phone's pinned header) caps it too.
        var width = math.min(constraints.maxWidth, maxWidth);
        if (constraints.hasBoundedHeight) {
          width = math.min(width, constraints.maxHeight / heightFactor);
        }
        // A phone-width page gets a gentler angle, so the far side stays
        // legible.
        final angle = width < 520 ? 0.22 : 0.38;
        final sceneWidth = width * sceneFraction;
        final sceneHeight = sceneWidth * designSize.height / designSize.width;
        return SizedBox(
          width: constraints.maxWidth,
          height: sceneHeight * headroom,
          child: Center(
            child: Transform(
              alignment: Alignment.center,
              // Perspective relative to the scene's size, so the angle reads
              // the same on a phone, a desktop window and a TV.
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.85 / sceneWidth)
                ..rotateY(-angle)
                ..rotateX(0.04),
              child: SizedBox(
                width: sceneWidth,
                height: sceneHeight,
                child: FittedBox(
                  child: RepaintBoundary(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      child: _PreviewScreen(
                        key: ValueKey(palette),
                        palette: palette,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PreviewScreen extends StatelessWidget {
  const _PreviewScreen({super.key, required this.palette});

  final AppPalette palette;

  static const _radius = BorderRadius.all(Radius.circular(18));
  static const _railWidth = 58.0;
  static const _textBar = Color(0xFFEDEDED);

  @override
  Widget build(BuildContext context) {
    // The scene's own pieces (the logo) read the palette from the theme.
    return Theme(
      data: Theme.of(context).copyWith(
        extensions: [AppPaletteTheme(palette)],
      ),
      child: Container(
        width: TiltedThemePreview.designSize.width,
        height: TiltedThemePreview.designSize.height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: _radius,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
            width: 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 30,
              offset: Offset(0, 14),
            ),
          ],
        ),
        child: AppPaletteBackground(
          palette: palette,
          child: Stack(
            children: [
              Positioned.fill(child: _heroGlow()),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _railWidth,
                child: _rail(),
              ),
              Positioned(
                top: 14,
                right: 16,
                child: _pill(
                  width: 54,
                  height: 20,
                  color: Colors.black.withValues(alpha: 0.35),
                  child: _bar(30, 6, alpha: 0.8),
                ),
              ),
              Positioned(
                left: _railWidth + 22,
                right: 0,
                top: 40,
                bottom: 0,
                child: _content(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The Home hero's wash, strongest top right.
  Widget _heroGlow() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: const Alignment(0.6, -1.1),
        radius: 1.2,
        colors: [
          palette.wash.withValues(alpha: 0.32),
          palette.wash.withValues(alpha: 0.1),
          palette.wash.withValues(alpha: 0),
        ],
        stops: const [0, 0.45, 1],
      ),
    ),
  );

  Widget _rail() {
    const icons = [
      Icons.home,
      Icons.search,
      Icons.live_tv,
      Icons.movie,
      Icons.tv,
      Icons.settings,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22)),
      child: Column(
        children: [
          const SizedBox(height: 14),
          const AppLogo(size: 28),
          const SizedBox(height: 18),
          for (final (index, icon) in icons.indexed) ...[
            if (index == icons.length - 1) const Spacer(),
            SizedBox(
              height: 36,
              child: Row(
                children: [
                  // The current destination's gradient bar.
                  Container(
                    width: 3,
                    height: 22,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(2),
                      ),
                      gradient: index == 0
                          ? LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: palette.focusGradient.reversed.toList(),
                            )
                          : null,
                    ),
                  ),
                  Expanded(
                    child: AppIcon(
                      icon,
                      size: 18,
                      color: index == 0
                          ? palette.primary
                          : Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                  const SizedBox(width: 3),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _content() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _bar(190, 22),
      const SizedBox(height: 10),
      _bar(240, 8, alpha: 0.6),
      const SizedBox(height: 6),
      _bar(170, 8, alpha: 0.6),
      const SizedBox(height: 16),
      Row(
        children: [
          _pill(
            width: 52,
            height: 22,
            color: palette.primaryContainer,
            child: _bar(26, 6, color: palette.onPrimaryContainer),
          ),
          const SizedBox(width: 8),
          for (final width in const [64.0, 58.0]) ...[
            _pill(
              width: width,
              height: 22,
              color: palette.card,
              child: _bar(width - 26, 6, alpha: 0.55),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      const SizedBox(height: 18),
      _bar(70, 9, alpha: 0.85),
      const SizedBox(height: 10),
      SizedBox(
        height: 132,
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          maxWidth: double.infinity,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < 4; index++) ...[
                _poster(index, focused: index == 1),
                const SizedBox(width: 12),
              ],
              _viewAll(),
            ],
          ),
        ),
      ),
    ],
  );

  /// Artwork stand-ins: a gradient of two palette tones per card, so they
  /// read as images without any.
  Widget _poster(int index, {required bool focused}) {
    // Never the primary: a bright one (Cyberpunk's yellow) goes olive when
    // faded over the dark card.
    final tones = [
      [palette.secondary, palette.background],
      [palette.wash, palette.card],
      [palette.secondary, palette.card],
      [palette.wash, palette.background],
    ][index];
    const radius = BorderRadius.all(Radius.circular(8));
    final card = Container(
      width: 88,
      height: 132,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: palette.card,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(tones[0].withValues(alpha: 0.45), palette.card),
            tones[1],
          ],
        ),
      ),
      padding: const EdgeInsets.all(8),
      alignment: Alignment.bottomLeft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _bar(52, 6, alpha: 0.85),
          const SizedBox(height: 4),
          _bar(34, 5, alpha: 0.5),
        ],
      ),
    );
    if (!focused) return card;
    return CustomPaint(
      foregroundPainter: GradientBorderPainter(
        borderRadius: radius,
        width: 2.5,
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: palette.focusGradient,
        ),
      ),
      child: card,
    );
  }

  /// The View all card: the selected color's circle over a secondary glow.
  Widget _viewAll() {
    const radius = BorderRadius.all(Radius.circular(8));
    return CustomPaint(
      foregroundPainter: GradientBorderPainter(
        borderRadius: radius,
        width: 1.2,
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            for (final color in palette.focusGradient)
              color.withValues(alpha: 0.35),
          ],
        ),
      ),
      child: Container(
        width: 88,
        height: 132,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: RadialGradient(
            center: const Alignment(0, -0.2),
            radius: 0.9,
            colors: [
              Color.alphaBlend(
                palette.secondary.withValues(alpha: 0.14),
                palette.card,
              ),
              palette.card,
            ],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (palette.scene == AppBackgroundScene.neonHaze)
              const Positioned.fill(
                child: ClipRRect(
                  borderRadius: radius,
                  child: CustomPaint(painter: GlitchBarsPainter()),
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: palette.primaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: palette.primaryContainer.withValues(
                          alpha: 0.45,
                        ),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: AppIcon(
                    Icons.arrow_forward,
                    size: 16,
                    color: palette.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                _bar(40, 6, alpha: 0.85),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Widget _pill({
    required double width,
    required double height,
    required Color color,
    required Widget child,
  }) => Container(
    width: width,
    height: height,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(height),
    ),
    child: child,
  );

  /// A placeholder line of text.
  static Widget _bar(
    double width,
    double height, {
    double alpha = 1,
    Color color = _textBar,
  }) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color.withValues(alpha: color.a * alpha),
      borderRadius: BorderRadius.circular(math.min(height, 4)),
    ),
  );
}
