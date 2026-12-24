// 兼容层：静态文字样式（浅色墨字）。新代码请用 Theme textTheme / context.tokens。
import 'package:flutter/material.dart';

import 'design_tokens.dart';

class AppTextStyles {
  AppTextStyles._();

  static const TextStyle headline1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.bold,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle headline2 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle headline3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle body1 = TextStyle(
    fontSize: 16,
    color: DesignTokens.textPrimary,
  );

  static const TextStyle body2 = TextStyle(
    fontSize: 14,
    color: DesignTokens.textSecondary,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    color: DesignTokens.textSecondary,
  );

  static const TextStyle button = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );
}
