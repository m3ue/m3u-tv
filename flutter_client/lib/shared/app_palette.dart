import 'package:m3u_tv/shared/app_icon.dart';
import 'package:material_ui/material_ui.dart';

/// A selectable color theme for the app (Settings > Display > Color theme).
///
/// [tv] is the original M3U TV look and the default; [editor] and [proxy]
/// mirror the M3U Editor and M3U Proxy brand colors.
enum AppPalette {
  tv(
    'tv',
    primary: Color(0xFF4f39f6),
    secondary: Color(0xFFec003f),
    background: Color(0xFF09090b),
    card: Color(0xFF18181b),
    elevated: Color(0xFF18181b),
    glow: Color(0xFF1a1528),
    primaryContainer: Color(0xFFec003f),
    onPrimaryContainer: Colors.white,
    tintsLogo: false,
  ),
  editor(
    'editor',
    primary: Color(0xFF6366f1),
    secondary: Color(0xFFf43f5e),
    background: Color(0xFF09090b),
    card: Color(0xFF18181b),
    elevated: Color(0xFF18181b),
    glow: Color(0xFF1b1424),
    iconStyle: AppIconStyle.outlined,
    primaryContainer: Color(0xFF6366f1),
    onPrimaryContainer: Colors.white,
    gradient: [Color(0xFF6366f1), Color(0xFFb3509f), Color(0xFFf43f5e)],
  ),
  proxy(
    'proxy',
    primary: Color(0xFF10b981),
    secondary: Color(0xFF4f39f6),
    background: Color(0xFF09090b),
    card: Color(0xFF18181b),
    elevated: Color(0xFF18181b),
    glow: Color(0xFF0c1a17),
    iconStyle: AppIconStyle.rounded,
    primaryContainer: Color(0xFF10b981),
    onPrimaryContainer: Color(0xFF062a1f),
    gradient: [Color(0xFF4f39f6), Color(0xFF10b981), Color(0xFF22c55e)],
  ),
  oled(
    'oled',
    primary: Color(0xFF4f39f6),
    secondary: Color(0xFFec003f),
    background: Color(0xFF000000),
    card: Color(0xFF121214),
    elevated: Color(0xFF121214),
    glow: Color(0xFF000000),
    primaryContainer: Color(0xFFec003f),
    onPrimaryContainer: Colors.white,
    tintsLogo: false,
  ),
  dracula(
    'dracula',
    primary: Color(0xFFbd93f9),
    secondary: Color(0xFFff79c6),
    background: Color(0xFF21222c),
    card: Color(0xFF282a36),
    elevated: Color(0xFF343746),
    glow: Color(0xFF2e2940),
    iconStyle: AppIconStyle.rounded,
    primaryContainer: Color(0xFFbd93f9),
    onPrimaryContainer: Color(0xFF21222c),
    onPrimary: Color(0xFF21222c),
    gradient: [Color(0xFF8be9fd), Color(0xFFbd93f9), Color(0xFFff79c6)],
  ),
  cyberpunk(
    'cyberpunk',
    primary: Color(0xFFfcee0a),
    secondary: Color(0xFF00f0ff),
    background: Color(0xFF08070d),
    card: Color(0xFF16141d),
    elevated: Color(0xFF16141d),
    glow: Color(0xFF1a0b2b),
    iconStyle: AppIconStyle.sharp,
    onPrimary: Color(0xFF0a0a0c),
    primaryContainer: Color(0xFFfcee0a),
    onPrimaryContainer: Color(0xFF0a0a0c),
    washColor: Color(0xFFff2a6d),
    scene: AppBackgroundScene.neonHaze,
    gradient: [Color(0xFFfcee0a), Color(0xFF00f0ff)],
  );

  const AppPalette(
    this.value, {
    required this.primary,
    required this.secondary,
    required this.background,
    required this.card,
    required this.elevated,
    required this.glow,
    this.onPrimary = Colors.white,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    this.tintsLogo = true,
    this.washColor,
    this.scene = AppBackgroundScene.none,
    this.iconStyle = AppIconStyle.material,
    this.gradient,
  });

  final String value;
  final Color primary;
  final Color secondary;

  /// Page/scaffold surface (`ColorScheme.surface`).
  final Color background;

  /// Cards, rows, dialogs and snackbars (`surfaceContainer*`).
  final Color card;
  final Color elevated;

  /// The top-left tint of the app's background gradient.
  final Color glow;

  /// Text/icons on [primary]; dark for a light primary like Dracula's.
  final Color onPrimary;

  /// Selected chips, pills and badges (`ColorScheme.primaryContainer`). Set
  /// per palette as a solid color: the one Material derives from [primary]
  /// comes out washed out (a muddy olive for Cyberpunk's yellow).
  final Color primaryContainer;

  /// Text and icons on [primaryContainer].
  final Color onPrimaryContainer;

  /// Whether the logo is repainted in [focusGradient]. Off for palettes that
  /// keep the original brand colors, so they show the logo asset as is.
  final bool tintsLogo;

  /// Overrides [wash]; null uses [primary].
  final Color? washColor;

  /// Soft glows tinted "in the theme color" (the Home hero's wash and emblem
  /// for cards without art). [primary] unless [washColor] is set: a bright
  /// primary like Cyberpunk's yellow turns a muddy olive at low opacity.
  Color get wash => washColor ?? primary;

  /// How the app's icons are drawn (see `AppIcon`).
  final AppIconStyle iconStyle;

  /// Artwork painted over the background gradient (see
  /// `AppPaletteBackground`).
  final AppBackgroundScene scene;

  /// Focus border stops when they differ from [primary] to [secondary].
  final List<Color>? gradient;

  /// The focus border's colors, from its top-right corner to its bottom-left.
  List<Color> get focusGradient => gradient ?? [primary, secondary];

  /// The app background: [glow] in the top-left fading into [background].
  BoxDecoration get backgroundDecoration => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [glow, background, background],
      stops: const [0.0, 0.45, 1.0],
    ),
  );

  static AppPalette fromValue(String? value) => AppPalette.values.firstWhere(
    (palette) => palette.value == value,
    orElse: () => AppPalette.tv,
  );
}

/// A palette's painted background, over its glow gradient.
enum AppBackgroundScene {
  none,

  /// Cyberpunk's neon haze, rain and scanlines (`NeonHazePainter`).
  neonHaze,
}

/// Carries the active [AppPalette] on the [ThemeData], for the colors
/// [ColorScheme] has no slot for (the multi-stop focus gradient and the
/// background glow).
class AppPaletteTheme extends ThemeExtension<AppPaletteTheme> {
  const AppPaletteTheme(this.palette);

  final AppPalette palette;

  /// The active palette, or [AppPalette.tv] when the theme carries none
  /// (e.g. a bare test `MaterialApp`).
  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPaletteTheme>()?.palette ?? AppPalette.tv;

  @override
  AppPaletteTheme copyWith({AppPalette? palette}) =>
      AppPaletteTheme(palette ?? this.palette);

  @override
  AppPaletteTheme lerp(AppPaletteTheme? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// The focus border's gradient colors (top-right to bottom-left) for the
/// active palette. Falls back to the scheme's primary/secondary when the
/// theme carries no [AppPaletteTheme], so a custom scheme still applies.
List<Color> focusGradientColors(BuildContext context) {
  final theme = Theme.of(context);
  return theme.extension<AppPaletteTheme>()?.palette.focusGradient ??
      [theme.colorScheme.primary, theme.colorScheme.secondary];
}
