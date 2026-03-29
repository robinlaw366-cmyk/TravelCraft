// TODO: Deprecated - Use DesignTokens from design_tokens.dart instead.
// This file will be removed in Phase 5 after all widgets migrated.
//
// Migration guide:
// Primary colors:
// - AppColors.primary → DesignTokens.coralPink
// - AppColors.primaryLight → DesignTokens.peachOrange
// - AppColors.primaryDark → DesignTokens.coralPink
// - AppColors.accent → DesignTokens.peachOrange
// - AppColors.accentLight → DesignTokens.peachOrange
//
// Background colors:
// - AppColors.background → DesignTokens.warmGray
// - AppColors.surface → DesignTokens.creamWhite
// - AppColors.card → DesignTokens.creamWhite
//
// Text colors:
// - AppColors.textPrimary → DesignTokens.deepBrown
// - AppColors.textSecondary → DesignTokens.lightBrown
// - AppColors.textHint → DesignTokens.lightBrown
//
// Status colors:
// - AppColors.success → DesignTokens.mintGreen
// - AppColors.warning → DesignTokens.peachOrange
// - AppColors.error → DesignTokens.coralPink
//
// Card type colors:
// - AppColors.spotCard → DesignTokens.spotCard
// - AppColors.foodCard → DesignTokens.foodCard
// - AppColors.hotelCard → DesignTokens.hotelCard
// - AppColors.transportCard → DesignTokens.transportCard
// - AppColors.noteCard → DesignTokens.noteCard
//
// Gradients:
// - AppColors.primaryGradient → DesignTokens.warmGradient
// - AppColors.primaryGradientStart → DesignTokens.coralPink
// - AppColors.primaryGradientEnd → DesignTokens.peachOrange

import 'package:flutter/material.dart';

class AppColors {
  // Primary gradient colors (统一的渐变主题)
  static const Color primaryGradientStart = Color(0xFF667eea);
  static const Color primaryGradientEnd = Color(0xFF764ba2);

  // Primary color (单一主色，用于兼容)
  static const Color primary = Color(0xFF667eea);
  static const Color primaryLight = Color(0xFF8B9FE8);
  static const Color primaryDark = Color(0xFF764ba2);

  // Accent colors
  static const Color accent = Color(0xFFFF9800);
  static const Color accentLight = Color(0xFFFFE0B2);

  // Background colors
  static const Color background = Color(0xFFF5F5F5);
  static const Color surface = Colors.white;
  static const Color card = Colors.white;

  // Text colors
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textHint = Color(0xFFBDBDBD);

  // Status colors
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFC107);
  static const Color error = Color(0xFFF44336);

  // Card type colors
  static const Color spotCard = Color(0xFF4CAF50);
  static const Color foodCard = Color(0xFFFF9800);
  static const Color hotelCard = Color(0xFF9C27B0);
  static const Color transportCard = Color(0xFF2196F3);
  static const Color noteCard = Color(0xFF607D8B);

  // 渐变色
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryGradientStart, primaryGradientEnd],
  );
}