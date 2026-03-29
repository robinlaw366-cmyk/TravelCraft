import 'package:flutter/material.dart';
import 'design_tokens.dart';

class AppTheme {
  AppTheme._();

  /// Light theme using warm earth-tone design tokens
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,

      // Color scheme
      primaryColor: DesignTokens.coralPink,
      colorScheme: ColorScheme.light(
        primary: DesignTokens.coralPink,
        secondary: DesignTokens.peachOrange,
        surface: DesignTokens.creamWhite,
        error: DesignTokens.coralPink,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: DesignTokens.deepBrown,
        onError: Colors.white,
      ),

      // Scaffold
      scaffoldBackgroundColor: DesignTokens.warmGray,

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: DesignTokens.coralPink,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),

      // FloatingActionButton
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: DesignTokens.coralPink,
        foregroundColor: Colors.white,
      ),

      // Card
      cardTheme: CardTheme(
        color: DesignTokens.creamWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        ),
      ),

      // Text
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: DesignTokens.deepBrown),
        bodyMedium: TextStyle(color: DesignTokens.lightBrown),
        titleLarge: TextStyle(color: DesignTokens.deepBrown),
      ),

      // Button
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: DesignTokens.coralPink,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingLg,
            vertical: DesignTokens.spacingMd,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          ),
        ),
      ),

      // Input
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DesignTokens.creamWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: DesignTokens.lightBrown),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: DesignTokens.coralPink, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: DesignTokens.coralPink),
        ),
      ),
    );
  }
}