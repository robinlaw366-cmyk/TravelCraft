// TODO: Deprecated - Use theme's TextTheme or create new typography system.
// This file will be removed in Phase 5 after all widgets migrated.
//
// Migration guide:
// - Use Theme.of(context).textTheme instead of AppTextStyles
// - Or use DesignTokens colors directly in TextStyle

import 'package:flutter/material.dart';
import 'design_tokens.dart';

class AppTextStyles {
  // Headlines
  static const TextStyle headline1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.bold,
    color: DesignTokens.deepBrown,
  );

  static const TextStyle headline2 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: DesignTokens.deepBrown,
  );

  static const TextStyle headline3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: DesignTokens.deepBrown,
  );

  // Body text
  static const TextStyle body1 = TextStyle(
    fontSize: 16,
    color: DesignTokens.deepBrown,
  );

  static const TextStyle body2 = TextStyle(
    fontSize: 14,
    color: DesignTokens.lightBrown,
  );

  // Caption
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    color: DesignTokens.lightBrown,
  );

  // Button
  static const TextStyle button = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );
}