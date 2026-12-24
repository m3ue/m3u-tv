import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';

void main() {
  const custom = SubtitleStyle(
    size: 1.5,
    textColor: SubtitleStyle.yellow,
    textOpacity: 0.75,
    bold: true,
    edge: SubtitleEdge.dropShadow,
    backgroundColor: SubtitleStyle.gray,
    backgroundOpacity: 0.5,
    position: 10,
  );

  group('SubtitleStyle JSON', () {
    test('round-trips', () {
      expect(SubtitleStyle.fromJson(custom.toJson()), custom);
    });

    test('is null for nothing saved', () {
      expect(SubtitleStyle.fromJson(null), isNull);
      expect(SubtitleStyle.fromJson('large'), isNull);
    });

    test('a value outside the presets falls back to its default', () {
      final style = SubtitleStyle.fromJson({
        'size': 9,
        'textColor': 0x123456,
        'edge': 'glow',
        'position': 10,
      });

      expect(style, const SubtitleStyle(position: 10));
    });

    test('opacities snap to 5% steps within their range', () {
      SubtitleStyle? withOpacities(Object text, Object background) =>
          SubtitleStyle.fromJson({
            'textOpacity': text,
            'backgroundOpacity': background,
          });

      final snapped = withOpacities(0.62, 0.051);
      expect(snapped?.textOpacity, 0.6);
      expect(snapped?.backgroundOpacity, 0.05);
      final outOfRange = withOpacities(0.1, 1.5);
      expect(outOfRange?.textOpacity, 1);
      expect(outOfRange?.backgroundOpacity, 0);
    });

    test('takes any whole position up to the maximum', () {
      SubtitleStyle? withPosition(Object position) =>
          SubtitleStyle.fromJson({'position': position});

      expect(withPosition(7)?.position, 7);
      expect(withPosition(25.0)?.position, 25);
      expect(withPosition(26)?.position, 0);
      expect(withPosition(-1)?.position, 0);
      expect(withPosition(7.5)?.position, 0);
    });
  });

  group('mpvOptions', () {
    test('no style puts every option back to mpv default', () {
      final options = SubtitleStyle.mpvOptions(null);

      expect(options.keys, SubtitleStyle.mpvOptionNames);
      expect(options.values, everyElement(isNull));
    });

    test('the default style is mpv own look', () {
      expect(SubtitleStyle.mpvOptions(const SubtitleStyle()), {
        'sub-scale': '1.0',
        'sub-color': '#FFFFFFFF',
        'sub-bold': 'no',
        'sub-outline-color': null,
        'sub-outline-size': null,
        'sub-shadow-offset': '0',
        'sub-shadow-color': null,
        'sub-border-style': null,
        'sub-back-color': null,
        'sub-margin-y': null,
      });
    });

    test('a picked style sets colors with alpha, a box and the lift', () {
      final options = SubtitleStyle.mpvOptions(custom);

      expect(options.keys, SubtitleStyle.mpvOptionNames);
      expect(options['sub-scale'], '1.5');
      expect(options['sub-color'], '#BFFFFF00');
      expect(options['sub-bold'], 'yes');
      expect(options['sub-shadow-offset'], '2');
      expect(options['sub-border-style'], 'background-box');
      expect(options['sub-back-color'], '#80808080');
      // The outline is the box's padding, so it keeps mpv's default.
      expect(options['sub-outline-size'], isNull);
      expect(options['sub-margin-y'], '94');
    });

    test('no edge and no box turns the outline off', () {
      final options = SubtitleStyle.mpvOptions(
        const SubtitleStyle(edge: SubtitleEdge.none),
      );

      expect(options['sub-outline-size'], '0');
      expect(options['sub-shadow-offset'], '0');
    });
  });

  test('media3Arguments', () {
    expect(SubtitleStyle.media3Arguments(null), isNull);
    expect(SubtitleStyle.media3Arguments(custom), {
      'foregroundColor': 0xBFFFFF00,
      'backgroundColor': 0x80808080,
      'edgeType': 'drop_shadow',
      'bold': true,
      'textScale': 1.5,
      'position': 10,
    });
    expect(
      SubtitleStyle.media3Arguments(const SubtitleStyle())?['backgroundColor'],
      0,
    );
  });

  test('cueCss', () {
    expect(
      SubtitleStyle.cueCss(custom),
      'video::cue {'
      ' color: rgba(255, 255, 0, 0.75);'
      ' background-color: rgba(128, 128, 128, 0.5);'
      ' font-size: 150%;'
      ' font-weight: bold;'
      ' text-shadow: 2px 2px 3px rgba(0, 0, 0, 0.75);'
      ' }',
    );
  });
}
