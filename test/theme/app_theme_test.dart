import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/theme/app_theme.dart';
import 'package:travelcraft/theme/design_tokens.dart';

void main() {
  group('AppTheme', () {
    test('light theme uses new design tokens', () {
      final theme = AppTheme.lightTheme;

      // Check primary color
      expect(theme.primaryColor, DesignTokens.coralPink);

      // Check color scheme
      expect(theme.colorScheme.primary, DesignTokens.coralPink);
      expect(theme.colorScheme.secondary, DesignTokens.peachOrange);

      // Check scaffold background
      expect(theme.scaffoldBackgroundColor, DesignTokens.warmGray);
    });

    test('text theme uses correct font colors', () {
      final theme = AppTheme.lightTheme;

      expect(theme.textTheme.bodyLarge?.color, DesignTokens.deepBrown);
      expect(theme.textTheme.bodyMedium?.color, DesignTokens.lightBrown);
    });

    test('card theme uses cream white background', () {
      final theme = AppTheme.lightTheme;

      expect(theme.cardTheme.color, DesignTokens.creamWhite);
      expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
    });
  });
}