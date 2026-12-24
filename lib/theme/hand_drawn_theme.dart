// lib/theme/hand_drawn_theme.dart
import 'package:flutter/material.dart';

/// Hand-drawn style configuration
enum DoodleStyle {
  wave('波浪线'),
  jitter('抖动线'),
  dashed('虚线'),
  scallop('花边');

  final String displayName;
  const DoodleStyle(this.displayName);
}

/// Corner decoration position (avoids conflict with Flutter's DecorationPosition)
enum DoodleCornerPosition {
  topLeft('左上'),
  topRight('右上'),
  bottomLeft('左下'),
  bottomRight('右下');

  final String displayName;
  const DoodleCornerPosition(this.displayName);
}

class HandDrawnTheme {
  HandDrawnTheme._();

  // ==================== Animation Curves ====================

  /// FlipCard 翻转曲线
  static const Curve flipCurve = Curves.easeInOutCubic;

  /// 入场动画弹跳曲线
  static const Curve bounceCurve = Curves.bounceOut;

  // ==================== Fonts ====================

  /// 标题装饰字体
  /// Note: Requires google_fonts package. Falls back to system font if unavailable.
  static const String titleFontFamily = 'Caveat';

  /// 日期标签字体
  static const String labelFontFamily = 'Indie Flower';

  // ==================== Hand-Drawn Elements ====================

  /// 涂鸦样式列表
  static const List<DoodleStyle> doodleStyles = [
    DoodleStyle.wave,
    DoodleStyle.jitter,
    DoodleStyle.dashed,
    DoodleStyle.scallop,
  ];

  /// 角落装饰位置
  static const List<DoodleCornerPosition> cornerPositions = [
    DoodleCornerPosition.topLeft,
    DoodleCornerPosition.topRight,
    DoodleCornerPosition.bottomLeft,
    DoodleCornerPosition.bottomRight,
  ];
}
