// test/theme/app_tokens_test.dart
// iOS 贴切度再设计：中性分组令牌值、对比度、主题模式持久化。
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/providers/theme_provider.dart';
import 'package:travelcraft/theme/app_tokens.dart';

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('AppTokens 浅色令牌（iOS 中性分组）', () {
    const t = AppTokens.light;
    test('核心色值', () {
      expect(t.primary, const Color(0xFF0C7563));
      expect(t.primaryDeep, const Color(0xFF08594B));
      expect(t.accent, const Color(0xFFD94F26));
      expect(t.warning, const Color(0xFFB97A08));
      expect(t.background, const Color(0xFFEEF2F0));
      expect(t.backgroundAlt, const Color(0xFFE3E9E6));
      expect(t.card, const Color(0xFFFFFFFF));
      expect(t.cardAlt, const Color(0xFFEDF1EF));
      expect(t.ink, const Color(0xFF161C1A));
      expect(t.inkSecondary, const Color(0xFF57665F));
      expect(t.outline, const Color(0xFFCBD5D0));
    });

    test('地图层色与玻璃', () {
      expect(t.mapLand, const Color(0xFFD9E6DC));
      expect(t.mapPark, const Color(0xFFBEDCC4));
      expect(t.mapWater, const Color(0xFFB4D6E4));
      expect(t.mapSand, const Color(0xFFEBD9AC));
      // rgba(255,255,255,.52)
      expect(t.glass.a, closeTo(0.52, 0.01));
      expect(t.glass.r, 1.0);
      expect(t.route, t.accent);
    });
  });

  group('AppTokens 深色令牌', () {
    const t = AppTokens.dark;
    test('核心色值', () {
      expect(t.background, const Color(0xFF000000));
      expect(t.primary, const Color(0xFF3EC9AB));
      expect(t.accent, const Color(0xFFFF8A63));
      expect(t.warning, const Color(0xFFE8B64C));
      expect(t.isDark, isTrue);
    });
  });

  group('对比度 ≥ 4.5:1（正文级配对）', () {
    for (final t in [AppTokens.light, AppTokens.dark]) {
      final name = t.isDark ? '深色' : '浅色';
      test('$name ink/inkSecondary 对 background/card', () {
        for (final fg in [t.ink, t.inkSecondary]) {
          for (final bg in [t.background, t.card, t.cardAlt]) {
            expect(contrast(fg, bg), greaterThanOrEqualTo(4.5),
                reason: '$fg on $bg');
          }
        }
      });
      test('$name primary/accent/warningInk/error/success 对 card', () {
        for (final fg in [
          t.primary,
          t.accentInk,
          t.warningInk,
          t.error,
          t.success
        ]) {
          expect(contrast(fg, t.card), greaterThanOrEqualTo(4.5),
              reason: '$fg on card');
        }
        // accent 本身只作标记/路线/大字：大字标准 ≥3:1
        expect(contrast(t.accent, t.card), greaterThanOrEqualTo(3.0));
      });
      test('$name onPrimary/onPrimaryContainer 配对', () {
        expect(contrast(t.onPrimary, t.primary), greaterThanOrEqualTo(4.5));
        expect(contrast(t.onPrimaryContainer, t.primaryContainer),
            greaterThanOrEqualTo(4.5));
      });
    }
  });

  group('ThemeProvider 主题模式持久化', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('默认跟随系统，设置后持久化并可恢复', () async {
      final provider = ThemeProvider();
      await provider.loadThemeMode();
      expect(provider.themeMode, ThemeMode.system);

      await provider.setThemeMode(ThemeMode.dark);
      expect(provider.themeMode, ThemeMode.dark);

      final restored = ThemeProvider();
      await restored.loadThemeMode();
      expect(restored.themeMode, ThemeMode.dark);

      await restored.setThemeMode(ThemeMode.light);
      final again = ThemeProvider();
      await again.loadThemeMode();
      expect(again.themeMode, ThemeMode.light);
    });

    test('玻璃档位持久化', () async {
      final provider = ThemeProvider();
      await provider.loadThemeMode();
      await provider.setGlassMode(GlassMode.opaque);
      final restored = ThemeProvider();
      await restored.loadThemeMode();
      expect(restored.glassMode, GlassMode.opaque);
    });
  });

  group('透明按钮令牌', () {
    test('按钮底为半透明 tint，非实心青绿', () {
      for (final t in [AppTokens.light, AppTokens.dark]) {
        expect(t.buttonTint.a, inInclusiveRange(0.08, 0.18));
        expect(t.buttonTintStrong.a, inInclusiveRange(0.16, 0.30));
        expect(t.buttonTintStrong.a, greaterThan(t.buttonTint.a));
      }
    });
    test('按钮文字对 tint 合成底对比度 ≥4.5', () {
      for (final t in [AppTokens.light, AppTokens.dark]) {
        for (final base in [t.background, t.card]) {
          for (final tint in [t.buttonTint, t.buttonTintStrong]) {
            final composited = Color.alphaBlend(tint, base);
            expect(contrast(t.buttonForeground, composited),
                greaterThanOrEqualTo(4.5),
                reason: '${t.buttonForeground} on $composited');
          }
        }
      }
    });
  });

  group('阴影令牌（iOS 式分层）', () {
    test('按钮与玻璃控件零外阴影', () {
      for (final t in [AppTokens.light, AppTokens.dark]) {
        expect(t.buttonShadow, isEmpty);
        expect(t.glassShadow, isEmpty);
      }
    });
    test('卡片与浮层只保留极轻中性环境影', () {
      for (final t in [AppTokens.light, AppTokens.dark]) {
        for (final shadows in [t.cardShadow, t.raisedShadow]) {
          expect(shadows.length, lessThanOrEqualTo(1));
          for (final s in shadows) {
            expect(s.color.a, lessThanOrEqualTo(t.isDark ? 0.18 : 0.035));
            expect(s.offset.dy, inInclusiveRange(0, 6));
            expect(s.offset.dx, 0);
            expect(s.blurRadius, greaterThanOrEqualTo(16));
            expect(s.spreadRadius, lessThanOrEqualTo(-8));
            // 中性影：RGB 三通道接近，禁止青绿/彩色投影。
            final channels = [s.color.r, s.color.g, s.color.b]..sort();
            expect(channels.last - channels.first, lessThanOrEqualTo(0.08));
          }
        }
      }
    });
  });
}
