// lib/theme/design_tokens.dart
import 'package:flutter/material.dart';

/// Design tokens for TravelCraft UI/UX redesign
/// 海洋蓝绿色系 + 毛玻璃现代风格 + 新拟态效果
class DesignTokens {
  DesignTokens._();

  // ==================== Colors ====================

  /// 主色系 (海洋蓝绿)
  static const Color oceanBlue = Color(0xFF0EA5E9);
  static const Color cyanTeal = Color(0xFF06B6D4);
  static const Color skyBlue = Color(0xFF7DD3FC);
  static const Color deepOcean = Color(0xFF0369A1);

  /// 兼容旧代码的别名
  static const Color forestGreen = oceanBlue;
  static const Color leafGreen = cyanTeal;
  static const Color mintGreen = skyBlue;
  static const Color lightGreen = skyBlue;

  /// 辅助色系
  static const Color warmGray = Color(0xFFF0F9FF);
  static const Color warmGrayDark = Color(0xFF64748B);
  static const Color creamWhite = Color(0xFFFFFEF8);
  static const Color deepGreen = Color(0xFF0C4A6E);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);

  /// 卡片类型色
  static const Color spotCard = Color(0xFF0EA5E9);
  static const Color foodCard = Color(0xFFF97316);
  static const Color transportCard = Color(0xFF8B5CF6);
  static const Color hotelCard = Color(0xFFEC4899);
  static const Color noteCard = Color(0xFF6B7280);

  /// 毛玻璃效果专用色
  static const Color glassWhite = Color(0x33FFFFFF);
  static const Color glassBorder = Color(0x4DFFFFFF);
  static const Color glassHighlight = Color(0x1AFFFFFF);

  /// 新拟态 (Neumorphism) 颜色
  static const Color neuBackground = Color(0xFFE0F2FE);
  static const Color neuLight = Color(0xFFFFFFFF);
  static const Color neuDark = Color(0xFFBAE6FD);

  // ==================== Gradients ====================

  /// 海洋渐变: 海洋蓝 → 青绿
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [oceanBlue, cyanTeal],
  );

  /// 温暖渐变 (兼容旧代码)
  static const LinearGradient warmGradient = primaryGradient;

  /// 清新渐变: 天蓝 → 浅青
  static const LinearGradient freshGradient = LinearGradient(
    colors: [skyBlue, Color(0xFF67E8F9)],
  );

  /// 深海渐变
  static const LinearGradient earthGradient = LinearGradient(
    colors: [deepOcean, textSecondary],
  );

  /// 毛玻璃渐变
  static const LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [glassWhite, glassHighlight],
  );

  // 兼容旧代码的别名
  static const Color coralPink = oceanBlue;
  static const Color peachOrange = cyanTeal;
  static const Color deepBrown = deepOcean;
  static const Color lightBrown = textSecondary;

  // ==================== Spacing ====================

  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;

  // ==================== Radius ====================

  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 24.0;
  static const double radiusFull = 9999.0;

  // ==================== Animation ====================

  static const Duration animationFast = Duration(milliseconds: 200);
  static const Duration animationNormal = Duration(milliseconds: 300);
  static const Duration animationSlow = Duration(milliseconds: 500);

  // ==================== Shadows ====================

  /// 轻微提升，用于静态卡片
  static List<BoxShadow> get shadowSm => [
        BoxShadow(
          color: Colors.black.withOpacity(0.08),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];

  /// 中等阴影，用于悬停状态
  static List<BoxShadow> get shadowMd => [
        BoxShadow(
          color: Colors.black.withOpacity(0.12),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];

  /// 明显阴影，用于模态框、FAB
  static List<BoxShadow> get shadowLg => [
        BoxShadow(
          color: oceanBlue.withOpacity(0.25),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];

  /// 毛玻璃阴影
  static List<BoxShadow> get shadowGlass => [
        BoxShadow(
          color: Colors.black.withOpacity(0.1),
          blurRadius: 20,
          offset: const Offset(0, 10),
        ),
      ];

  /// 新拟态凸起阴影
  static List<BoxShadow> get neuRaised => [
        BoxShadow(
          color: neuDark,
          blurRadius: 8,
          offset: const Offset(4, 4),
        ),
        BoxShadow(
          color: neuLight,
          blurRadius: 8,
          offset: const Offset(-4, -4),
        ),
      ];

  /// 新拟态凹陷阴影
  static List<BoxShadow> get neuPressed => [
        BoxShadow(
          color: neuDark,
          blurRadius: 6,
          offset: const Offset(2, 2),
        ),
        BoxShadow(
          color: neuLight,
          blurRadius: 6,
          offset: const Offset(-2, -2),
        ),
      ];

  /// 新拟态内凹阴影
  static List<BoxShadow> get neuInward => [
        BoxShadow(
          color: neuDark,
          blurRadius: 4,
          offset: const Offset(2, 2),
          spreadRadius: -2,
        ),
        BoxShadow(
          color: neuLight,
          blurRadius: 4,
          offset: const Offset(-2, -2),
          spreadRadius: -2,
        ),
      ];

  /// 深色模式新拟态凸起阴影
  static List<BoxShadow> get neuRaisedDark => [
        BoxShadow(
          color: Colors.black.withOpacity(0.5),
          blurRadius: 8,
          offset: const Offset(4, 4),
        ),
        BoxShadow(
          color: Colors.white.withOpacity(0.1),
          blurRadius: 8,
          offset: const Offset(-4, -4),
        ),
      ];

  /// 深色模式新拟态内凹阴影
  static List<BoxShadow> get neuInwardDark => [
        BoxShadow(
          color: Colors.black.withOpacity(0.5),
          blurRadius: 4,
          offset: const Offset(2, 2),
          spreadRadius: -2,
        ),
        BoxShadow(
          color: Colors.white.withOpacity(0.08),
          blurRadius: 4,
          offset: const Offset(-2, -2),
          spreadRadius: -2,
        ),
      ];
}