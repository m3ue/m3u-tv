import 'package:flutter/foundation.dart';

enum SubtitleEdge {
  outline('outline'),
  dropShadow('drop_shadow'),
  none('none');

  const SubtitleEdge(this.value);

  final String value;

  static SubtitleEdge? fromValue(Object? value) {
    for (final edge in values) {
      if (edge.value == value) return edge;
    }
    return null;
  }
}

/// How text subtitles look: the player's subtitle style panel. Each field
/// takes one of a few preset values (easier to pick with a remote than a
/// slider). The defaults are white outlined text with no background, mpv's
/// own look.
///
/// No style at all (null where one is passed around) leaves every backend
/// as it draws subtitles by itself, so nothing changes until someone picks
/// a style.
@immutable
class SubtitleStyle {
  const SubtitleStyle({
    this.size = 1,
    this.textColor = white,
    this.textOpacity = 1,
    this.bold = false,
    this.edge = SubtitleEdge.outline,
    this.backgroundColor = black,
    this.backgroundOpacity = 0,
    this.position = 0,
  });

  static const int white = 0xFFFFFF;
  static const int lightGray = 0xC0C0C0;
  static const int gray = 0x808080;
  static const int darkGray = 0x404040;
  static const int black = 0x000000;
  static const int yellow = 0xFFFF00;
  static const int orange = 0xFFA500;
  static const int red = 0xFF3B30;
  static const int magenta = 0xFF00FF;
  static const int blue = 0x3D8BFF;
  static const int cyan = 0x00FFFF;
  static const int green = 0x00FF00;

  static const List<double> sizes = [0.75, 1, 1.25, 1.5, 2];

  /// Both the text and the background pick from these.
  static const List<int> colors = [
    white,
    lightGray,
    gray,
    darkGray,
    black,
    yellow,
    orange,
    red,
    magenta,
    blue,
    cyan,
    green,
  ];

  /// Opacities move in steps of this many percent. Text stops at
  /// [minTextOpacityPercent] so it can't vanish; a background of 0 is none.
  static const int opacityStepPercent = 5;
  static const int minTextOpacityPercent = 25;

  /// The highest [position], in whole percent from 0.
  static const int maxPosition = 25;

  /// A multiple of the backend's usual text size.
  final double size;

  /// RGB, without alpha: [textOpacity] is the alpha.
  final int textColor;
  final double textOpacity;
  final bool bold;
  final SubtitleEdge edge;

  /// RGB, without alpha: [backgroundOpacity] is the alpha.
  final int backgroundColor;
  final double backgroundOpacity;

  /// How far above the usual bottom margin the text sits, in whole
  /// percent of the picture's height, from 0 to [maxPosition].
  final int position;

  bool get hasBackground => backgroundOpacity > 0;

  /// ARGB, for Flutter's `Color` and Android's color ints.
  int get textArgb => _argb(textColor, textOpacity);
  int get backgroundArgb =>
      hasBackground ? _argb(backgroundColor, backgroundOpacity) : 0x00000000;

  SubtitleStyle copyWith({
    double? size,
    int? textColor,
    double? textOpacity,
    bool? bold,
    SubtitleEdge? edge,
    int? backgroundColor,
    double? backgroundOpacity,
    int? position,
  }) => SubtitleStyle(
    size: size ?? this.size,
    textColor: textColor ?? this.textColor,
    textOpacity: textOpacity ?? this.textOpacity,
    bold: bold ?? this.bold,
    edge: edge ?? this.edge,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
    position: position ?? this.position,
  );

  Map<String, Object?> toJson() => {
    'size': size,
    'textColor': textColor,
    'textOpacity': textOpacity,
    'bold': bold,
    'edge': edge.value,
    'backgroundColor': backgroundColor,
    'backgroundOpacity': backgroundOpacity,
    'position': position,
  };

  /// Null when [raw] isn't a saved style. A value that isn't one of the
  /// presets (saved by a later version) falls back to its default.
  static SubtitleStyle? fromJson(Object? raw) {
    if (raw is! Map) return null;
    const defaults = SubtitleStyle();
    return SubtitleStyle(
      size: _preset(sizes, raw['size'], defaults.size),
      textColor: _preset(colors, raw['textColor'], defaults.textColor),
      textOpacity:
          _opacity(raw['textOpacity'], min: minTextOpacityPercent) ??
          defaults.textOpacity,
      bold: raw['bold'] == true,
      edge: SubtitleEdge.fromValue(raw['edge']) ?? defaults.edge,
      backgroundColor: _preset(
        colors,
        raw['backgroundColor'],
        defaults.backgroundColor,
      ),
      backgroundOpacity:
          _opacity(raw['backgroundOpacity'], min: 0) ??
          defaults.backgroundOpacity,
      position: _position(raw['position']) ?? defaults.position,
    );
  }

  static T _preset<T extends num>(List<T> presets, Object? raw, T fallback) {
    if (raw is! num) return fallback;
    for (final preset in presets) {
      if (preset == raw) return preset;
    }
    return fallback;
  }

  /// An opacity from [min] percent to 100, snapped to the nearest step. Built
  /// from whole percent, so a value equals the one the panel makes.
  static double? _opacity(Object? raw, {required int min}) {
    if (raw is! num || !raw.isFinite) return null;
    final percent =
        ((raw * 100) / opacityStepPercent).round() * opacityStepPercent;
    if (percent < min || percent > 100) return null;
    return opacityFromPercent(percent);
  }

  static double opacityFromPercent(int percent) => percent / 100;

  static int opacityPercent(double opacity) => (opacity * 100).round();

  static int? _position(Object? raw) {
    if (raw is! num || raw != raw.roundToDouble()) return null;
    final position = raw.toInt();
    return position >= 0 && position <= maxPosition ? position : null;
  }

  static int _argb(int rgb, double opacity) =>
      ((opacity * 255).round() << 24) | (rgb & 0xFFFFFF);

  /// The mpv options that draw [style], by name. A null value asks the
  /// native side for mpv's own default, so a null [style] puts every one
  /// back. Only text subtitles take the colors and edges: a styled ASS
  /// track keeps its own look and takes only the size (mpv's default
  /// `sub-ass-override=scale`).
  static Map<String, String?> mpvOptions(SubtitleStyle? style) {
    if (style == null) return {for (final name in mpvOptionNames) name: null};
    final hasBox = style.hasBackground;
    return {
      'sub-scale': style.size.toString(),
      'sub-color': _mpvColor(style.textColor, style.textOpacity),
      'sub-bold': style.bold ? 'yes' : 'no',
      'sub-outline-color': null,
      // In background-box mode the outline size is the box's padding.
      'sub-outline-size': style.edge == SubtitleEdge.outline || hasBox
          ? null
          : '0',
      'sub-shadow-offset': style.edge == SubtitleEdge.dropShadow ? '2' : '0',
      'sub-shadow-color': style.edge == SubtitleEdge.dropShadow
          ? '#C0000000'
          : null,
      'sub-border-style': hasBox ? 'background-box' : null,
      'sub-back-color': hasBox
          ? _mpvColor(style.backgroundColor, style.backgroundOpacity)
          : null,
      // mpv's 22 at its 720-line reference height, plus the lift.
      'sub-margin-y': style.position == 0
          ? null
          : (22 + style.position * 7.2).round().toString(),
    };
  }

  /// Every option [mpvOptions] sets. The native sides accept only these.
  static const List<String> mpvOptionNames = [
    'sub-scale',
    'sub-color',
    'sub-bold',
    'sub-outline-color',
    'sub-outline-size',
    'sub-shadow-offset',
    'sub-shadow-color',
    'sub-border-style',
    'sub-back-color',
    'sub-margin-y',
  ];

  static String _mpvColor(int rgb, double opacity) =>
      '#${_argb(rgb, opacity).toRadixString(16).padLeft(8, '0').toUpperCase()}';

  /// The `setSubtitleStyle` arguments for Android's Media3 `SubtitleView`,
  /// or null to go back to its own style.
  static Map<String, Object?>? media3Arguments(SubtitleStyle? style) {
    if (style == null) return null;
    return {
      'foregroundColor': style.textArgb,
      'backgroundColor': style.backgroundArgb,
      'edgeType': style.edge.value,
      'bold': style.bold,
      'textScale': style.size,
      'position': style.position,
    };
  }

  /// A `::cue` rule for the browser's own subtitles. The browser places
  /// cues itself, so [position] has no effect there.
  static String cueCss(SubtitleStyle style) {
    final shadow = switch (style.edge) {
      SubtitleEdge.outline =>
        '-1px -1px 0 #000, 1px -1px 0 #000, -1px 1px 0 #000, 1px 1px 0 #000',
      SubtitleEdge.dropShadow => '2px 2px 3px rgba(0, 0, 0, 0.75)',
      SubtitleEdge.none => 'none',
    };
    return 'video::cue {'
        ' color: ${_cssColor(style.textColor, style.textOpacity)};'
        ' background-color: ${_cssColor(style.backgroundColor, style.backgroundOpacity)};'
        ' font-size: ${(style.size * 100).round()}%;'
        ' font-weight: ${style.bold ? 'bold' : 'normal'};'
        ' text-shadow: $shadow;'
        ' }';
  }

  static String _cssColor(int rgb, double opacity) =>
      'rgba(${(rgb >> 16) & 0xFF}, ${(rgb >> 8) & 0xFF}, ${rgb & 0xFF}, $opacity)';

  @override
  bool operator ==(Object other) =>
      other is SubtitleStyle &&
      other.size == size &&
      other.textColor == textColor &&
      other.textOpacity == textOpacity &&
      other.bold == bold &&
      other.edge == edge &&
      other.backgroundColor == backgroundColor &&
      other.backgroundOpacity == backgroundOpacity &&
      other.position == position;

  @override
  int get hashCode => Object.hash(
    size,
    textColor,
    textOpacity,
    bold,
    edge,
    backgroundColor,
    backgroundOpacity,
    position,
  );
}
