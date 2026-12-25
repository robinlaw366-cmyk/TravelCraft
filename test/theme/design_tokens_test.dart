// test/theme/design_tokens_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/theme/app_tokens.dart';
import 'package:travelcraft/theme/design_tokens.dart';

void main() {
  group('DesignTokens（兼容层 = AppTokens.light）', () {
    test('主色青绿 / 深主色 / 珊瑚强调与令牌一致', () {
      expect(DesignTokens.oceanBlue, AppTokens.light.primary);
      expect(DesignTokens.oceanBlue, const Color(0xFF0C7563));
      expect(DesignTokens.cyanTeal, AppTokens.light.primaryDeep);
      expect(DesignTokens.coralPink, AppTokens.light.accent);
      expect(DesignTokens.coralPink, const Color(0xFFD94F26));
      expect(DesignTokens.skyBlue, AppTokens.light.mapWater);
      expect(DesignTokens.textPrimary, AppTokens.light.ink);
      expect(DesignTokens.textSecondary, AppTokens.light.inkSecondary);
      expect(DesignTokens.warmGray, AppTokens.light.background);
      expect(DesignTokens.creamWhite, AppTokens.light.card);
    });

    test('spacing values follow specification', () {
      expect(DesignTokens.spacingXs, 4.0);
      expect(DesignTokens.spacingSm, 8.0);
      expect(DesignTokens.spacingMd, 16.0);
      expect(DesignTokens.spacingLg, 24.0);
      expect(DesignTokens.spacingXl, 32.0);
    });

    test('radius：卡片 19、胶囊全圆', () {
      expect(DesignTokens.radiusSm, 10.0);
      expect(DesignTokens.radiusMd, 14.0);
      expect(DesignTokens.radiusLg, 19.0);
      expect(DesignTokens.radiusLg, inInclusiveRange(18, 20));
      expect(DesignTokens.radiusXl, 24.0);
      expect(DesignTokens.radiusFull, 999.0);
    });

    test('card type colors 与令牌一致', () {
      expect(DesignTokens.spotCard, AppTokens.light.spot);
      expect(DesignTokens.foodCard, AppTokens.light.food);
      expect(DesignTokens.transportCard, AppTokens.light.transport);
      expect(DesignTokens.hotelCard, AppTokens.light.hotel);
      expect(DesignTokens.noteCard, AppTokens.light.note);
    });

    test('gradients are defined', () {
      expect(DesignTokens.primaryGradient.colors,
          [DesignTokens.oceanBlue, DesignTokens.cyanTeal]);
      expect(DesignTokens.warmGradient, DesignTokens.primaryGradient);
      expect(DesignTokens.freshGradient.colors.first, DesignTokens.skyBlue);
      expect(DesignTokens.freshGradient.colors.last, const Color(0xFFB5DCB8));
    });

    test('animation durations are defined', () {
      expect(DesignTokens.animationFast, const Duration(milliseconds: 200));
      expect(DesignTokens.animationNormal, const Duration(milliseconds: 300));
      expect(DesignTokens.animationSlow, const Duration(milliseconds: 500));
    });

    test('legacy shadows obey the no-button-shadow rule', () {
      expect(DesignTokens.shadowSm, isEmpty);
      expect(DesignTokens.shadowGlass, isEmpty);
      for (final shadows in [DesignTokens.shadowMd, DesignTokens.shadowLg]) {
        expect(shadows.length, lessThanOrEqualTo(1));
        for (final s in shadows) {
          expect(s.color.a, lessThanOrEqualTo(0.035));
          expect(s.offset.dy, inInclusiveRange(0, 6));
          expect(s.blurRadius, greaterThanOrEqualTo(16));
          expect(s.spreadRadius, lessThanOrEqualTo(-8));
        }
      }
    });
  });
}
