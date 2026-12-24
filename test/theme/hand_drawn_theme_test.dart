// test/theme/hand_drawn_theme_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/theme/hand_drawn_theme.dart';

void main() {
  group('HandDrawnTheme', () {
    test('animation curves are defined', () {
      expect(HandDrawnTheme.flipCurve, Curves.easeInOutCubic);
      expect(HandDrawnTheme.bounceCurve, Curves.bounceOut);
    });

    test('font families are specified', () {
      expect(HandDrawnTheme.titleFontFamily, isNotEmpty);
      expect(HandDrawnTheme.labelFontFamily, isNotEmpty);
    });

    test('doodle styles are defined', () {
      expect(HandDrawnTheme.doodleStyles.length, 4);
      expect(HandDrawnTheme.doodleStyles, contains(DoodleStyle.wave));
      expect(HandDrawnTheme.doodleStyles, contains(DoodleStyle.jitter));
      expect(HandDrawnTheme.doodleStyles, contains(DoodleStyle.dashed));
      expect(HandDrawnTheme.doodleStyles, contains(DoodleStyle.scallop));
    });

    test('corner positions are defined', () {
      expect(HandDrawnTheme.cornerPositions.length, 4);
      expect(HandDrawnTheme.cornerPositions,
          contains(DoodleCornerPosition.topLeft));
      expect(HandDrawnTheme.cornerPositions,
          contains(DoodleCornerPosition.bottomRight));
    });
  });
}
