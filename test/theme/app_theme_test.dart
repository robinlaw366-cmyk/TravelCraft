import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/theme/app_theme.dart';
import 'package:travelcraft/theme/app_tokens.dart';

void main() {
  group('AppTheme（令牌驱动）', () {
    test('浅色：青绿主色 / 珊瑚次色 / 透明 Scaffold（氛围层铺底）', () {
      final theme = AppTheme.lightTheme;
      expect(theme.colorScheme.primary, const Color(0xFF0C7563));
      expect(theme.colorScheme.secondary, const Color(0xFFD94F26));
      expect(theme.colorScheme.surface, const Color(0xFFFBF6EC));
      expect(theme.colorScheme.onSurface, const Color(0xFF2D2620));
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(theme.extension<AppTokens>(), AppTokens.light);
    });

    test('深色：深纸底 / 亮青绿 / 亮珊瑚', () {
      final theme = AppTheme.darkTheme;
      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.primary, const Color(0xFF3EC9AB));
      expect(theme.colorScheme.secondary, const Color(0xFFFF8A63));
      expect(theme.extension<AppTokens>()!.background, const Color(0xFF211B15));
      expect(theme.extension<AppTokens>(), AppTokens.dark);
    });

    test('text theme uses ink colors', () {
      final theme = AppTheme.lightTheme;
      expect(theme.textTheme.bodyLarge?.color, AppTokens.light.ink);
      expect(theme.textTheme.bodySmall?.color, AppTokens.light.inkSecondary);
    });

    test('card theme：纸卡 + 16 圆角 + 无描边（底色差分层）', () {
      final theme = AppTheme.lightTheme;
      expect(theme.cardTheme.color, const Color(0xFFFBF6EC));
      final shape = theme.cardTheme.shape as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(16));
      expect(shape.side, BorderSide.none);
    });

    test('按钮胶囊全圆、选中态青绿', () {
      final theme = AppTheme.lightTheme;
      final shape = theme.elevatedButtonTheme.style?.shape
          ?.resolve(<WidgetState>{}) as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(999));
      expect(theme.bottomNavigationBarTheme.selectedItemColor,
          AppTokens.light.primary);
      // iOS 分段/chip：灰轨道 + 白色选中滑块，不用青绿填充。
      expect(theme.chipTheme.backgroundColor, AppTokens.light.backgroundAlt);
      expect(theme.chipTheme.selectedColor, AppTokens.light.card);
    });
  });
}
