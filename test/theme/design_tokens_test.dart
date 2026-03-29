// test/theme/design_tokens_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/theme/design_tokens.dart';

void main() {
  group('DesignTokens', () {
    test('primary colors are defined correctly', () {
      expect(DesignTokens.coralPink, const Color(0xFFFF8A80));
      expect(DesignTokens.peachOrange, const Color(0xFFFFAB91));
      expect(DesignTokens.mintGreen, const Color(0xFF66BB6A));
      expect(DesignTokens.skyBlue, const Color(0xFF90CAF9));
    });

    test('spacing values follow specification', () {
      expect(DesignTokens.spacingXs, 4.0);
      expect(DesignTokens.spacingSm, 8.0);
      expect(DesignTokens.spacingMd, 16.0);
      expect(DesignTokens.spacingLg, 24.0);
      expect(DesignTokens.spacingXl, 32.0);
    });

    test('radius values are correct', () {
      expect(DesignTokens.radiusSm, 8.0);
      expect(DesignTokens.radiusMd, 12.0);
      expect(DesignTokens.radiusLg, 16.0);
      expect(DesignTokens.radiusXl, 24.0);
      expect(DesignTokens.radiusFull, 9999.0);
    });

    test('card type colors are defined', () {
      expect(DesignTokens.spotCard, DesignTokens.mintGreen);
      expect(DesignTokens.foodCard, DesignTokens.peachOrange);
      expect(DesignTokens.transportCard, DesignTokens.skyBlue);
      expect(DesignTokens.hotelCard, DesignTokens.coralPink);
    });

    test('gradients are defined', () {
      // Warm gradient
      expect(DesignTokens.warmGradient.colors.length, 2);
      expect(DesignTokens.warmGradient.colors.first, DesignTokens.coralPink);
      expect(DesignTokens.warmGradient.colors.last, DesignTokens.peachOrange);

      // Fresh gradient
      expect(DesignTokens.freshGradient.colors.length, 2);
      expect(DesignTokens.freshGradient.colors.first, DesignTokens.mintGreen);
      expect(DesignTokens.freshGradient.colors.last, DesignTokens.skyBlue);

      // Earth gradient
      expect(DesignTokens.earthGradient.colors.length, 2);
      expect(DesignTokens.earthGradient.colors.first, DesignTokens.deepBrown);
      expect(DesignTokens.earthGradient.colors.last, DesignTokens.lightBrown);
    });

    test('animation durations are defined', () {
      expect(DesignTokens.animationFast, const Duration(milliseconds: 200));
      expect(DesignTokens.animationNormal, const Duration(milliseconds: 300));
      expect(DesignTokens.animationSlow, const Duration(milliseconds: 500));
    });

    test('shadows are defined with correct properties', () {
      expect(DesignTokens.shadowSm.length, 1);
      expect(DesignTokens.shadowSm.first.blurRadius, 8);
      expect(DesignTokens.shadowSm.first.offset, const Offset(0, 2));
      expect(DesignTokens.shadowSm.first.color.opacity, closeTo(0.08, 0.01));

      expect(DesignTokens.shadowMd.length, 1);
      expect(DesignTokens.shadowMd.first.blurRadius, 16);
      expect(DesignTokens.shadowMd.first.offset, const Offset(0, 4));
      expect(DesignTokens.shadowMd.first.color.opacity, closeTo(0.12, 0.01));

      expect(DesignTokens.shadowLg.length, 1);
      expect(DesignTokens.shadowLg.first.blurRadius, 24);
      expect(DesignTokens.shadowLg.first.offset, const Offset(0, 8));
      expect(DesignTokens.shadowLg.first.color.opacity, closeTo(0.16, 0.01));
    });
  });
}