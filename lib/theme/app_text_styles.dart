// 兼容层：静态文字样式（浅色墨字）。新代码请用 Theme textTheme / context.tokens。
import 'package:flutter/material.dart';

import 'design_tokens.dart';

class AppTextStyles {
  AppTextStyles._();

  static const TextStyle headline1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle headline2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle headline3 = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle body1 = TextStyle(
    fontSize: 17,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle body2 = TextStyle(
    fontSize: 15,
    color: DesignTokens.textSecondary,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 13,
    color: DesignTokens.textSecondary,
  );

  static const TextStyle button = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );
}
