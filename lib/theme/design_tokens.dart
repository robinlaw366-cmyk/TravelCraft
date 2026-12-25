// lib/theme/design_tokens.dart
import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// 兼容层：旧静态令牌名 → 新令牌体系（[AppTokens]）的浅色值。
///
/// 新代码请用 `context.tokens`（随深浅色切换）；此处仅保留旧名避免
/// 大面积编译错误，值已全部换成第五轮青绿/珊瑚/浅薄荷色板。
/// 间距/圆角/动画/阴影等非颜色令牌仍以这里为准。
class DesignTokens {
  DesignTokens._();

  // ==================== Colors（= AppTokens.light） ====================

  /// 主色青绿 / 深主色 / 水蓝（地图层）。
  static const Color oceanBlue = Color(0xFF0C7563);
  static const Color cyanTeal = Color(0xFF08594B);
  static const Color skyBlue = Color(0xFFA8D8EA);
  static const Color deepOcean = Color(0xFF08594B);

  /// 兼容旧代码的别名
  static const Color forestGreen = oceanBlue;
  static const Color leafGreen = cyanTeal;
  static const Color mintGreen = skyBlue;
  static const Color lightGreen = Color(0xFFB5DCB8);

  /// 辅助色系
  static const Color warmGray = Color(0xFFE9F0ED);
  static const Color warmGrayDark = Color(0xFF52665F);
  static const Color creamWhite = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF08594B);
  static const Color textPrimary = Color(0xFF12211D);
  static const Color textSecondary = Color(0xFF52665F);

  /// 卡片类型色
  static const Color spotCard = Color(0xFF0C7563);
  static const Color foodCard = Color(0xFFD94F26);
  static const Color transportCard = Color(0xFF2E7FA3);
  static const Color hotelCard = Color(0xFF7C5AA6);
  static const Color noteCard = Color(0xFF52665F);

  /// 玻璃导航层专用色：rgba(255,255,255,.52) + 高光边。
  static const Color glassWhite = Color(0x85FFFFFF);
  static const Color glassBorder = Color(0xB3FFFFFF);
  static const Color glassHighlight = Color(0xE6FFFFFF);

  /// 旧新拟态名 → 浅薄荷分层（不再做新拟态，保留名字兼容）。
  static const Color neuBackground = Color(0xFFE9F0ED);
  static const Color neuLight = Color(0xFFFFFFFF);
  static const Color neuDark = Color(0xFFDDE8E2);

  // ==================== Gradients ====================

  /// 主渐变：青绿 → 深青绿。
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [oceanBlue, cyanTeal],
  );

  static const LinearGradient warmGradient = primaryGradient;

  /// 地图氛围渐变：水蓝 → 公园绿。
  static const LinearGradient freshGradient = LinearGradient(
    colors: [skyBlue, Color(0xFFB5DCB8)],
  );

  /// 深青绿渐变。
  static const LinearGradient earthGradient = LinearGradient(
    colors: [deepOcean, textSecondary],
  );

  /// 玻璃渐变。
  static const LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [glassWhite, glassHighlight],
  );

  // 兼容旧代码的别名（coralPink 现为真珊瑚强调色）
  static const Color coralPink = Color(0xFFD94F26);
  static const Color peachOrange = Color(0xFFB97A08);
  static const Color deepBrown = textPrimary;
  static const Color lightBrown = textSecondary;

  // ==================== Spacing ====================

  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;

  // ==================== Radius ====================
  // 卡片 18–20（radiusLg=19）、胶囊全圆；radiusMd 用于输入框/小卡。

  static const double radiusSm = 10.0;
  static const double radiusMd = 14.0;
  static const double radiusLg = AppRadius.card;
  static const double radiusXl = 24.0;
  static const double radiusFull = AppRadius.pill;

  // ==================== Animation ====================

  static const Duration animationFast = Duration(milliseconds: 200);
  static const Duration animationNormal = Duration(milliseconds: 300);
  static const Duration animationSlow = Duration(milliseconds: 500);

  // ==================== Shadows ====================
  // 阴影带墨绿调（#12211D），与新色板同源。

  static List<BoxShadow> get shadowSm => [
        BoxShadow(
          color: textPrimary.withValues(alpha: 0.04),
          blurRadius: 16,
          offset: const Offset(0, 4),
          spreadRadius: -6,
        ),
      ];

  static List<BoxShadow> get shadowMd => [
        BoxShadow(
          color: textPrimary.withValues(alpha: 0.06),
          blurRadius: 24,
          offset: const Offset(0, 8),
          spreadRadius: -8,
        ),
      ];

  static List<BoxShadow> get shadowLg => [
        BoxShadow(
          color: textPrimary.withValues(alpha: 0.08),
          blurRadius: 36,
          offset: const Offset(0, 14),
          spreadRadius: -12,
        ),
      ];

  static List<BoxShadow> get shadowGlass => [
        BoxShadow(
          color: textPrimary.withValues(alpha: 0.07),
          blurRadius: 36,
          offset: const Offset(0, 14),
          spreadRadius: -12,
        ),
      ];

  /// 旧新拟态阴影名 → 普通柔和阴影（兼容保留）。
  static List<BoxShadow> get neuRaised => shadowSm;
  static List<BoxShadow> get neuPressed => shadowSm;
  static List<BoxShadow> get neuInward => shadowSm;

  static List<BoxShadow> get neuRaisedDark => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.5),
          blurRadius: 8,
          offset: const Offset(4, 4),
        ),
        BoxShadow(
          color: Colors.white.withValues(alpha: 0.1),
          blurRadius: 8,
          offset: const Offset(-4, -4),
        ),
      ];

  static List<BoxShadow> get neuInwardDark => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.5),
          blurRadius: 4,
          offset: const Offset(2, 2),
          spreadRadius: -2,
        ),
        BoxShadow(
          color: Colors.white.withValues(alpha: 0.08),
          blurRadius: 4,
          offset: const Offset(-2, -2),
          spreadRadius: -2,
        ),
      ];
}
