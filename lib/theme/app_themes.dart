// lib/theme/app_themes.dart
import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// 应用主题：由 [AppTokens] 令牌映射到 ColorScheme 与各组件主题。
///
/// - 浅色：青绿 #0C7563 / 珊瑚 #D94F26 / 浅薄荷底 #E9F0ED / 不透明白卡。
/// - 深色：底 #0B1412 / 主色 #3EC9AB / 强调 #FF8A63 / 警示 #E8B64C。
/// - Scaffold 透明：页面底由 app builder 的地图氛围层统一铺（见
///   MapAmbienceBackground），保证浅薄荷分层在所有页面一致；
///   内容卡不透明，玻璃只出现在导航层组件里。
class AppThemes {
  AppThemes._();

  static ThemeData get lightTheme => _build(AppTokens.light);
  static ThemeData get darkTheme => _build(AppTokens.dark);

  static ThemeData _build(AppTokens t) {
    final scheme = ColorScheme(
      brightness: t.brightness,
      primary: t.primary,
      onPrimary: t.onPrimary,
      primaryContainer: t.primaryContainer,
      onPrimaryContainer: t.onPrimaryContainer,
      secondary: t.accent,
      onSecondary: t.onAccent,
      secondaryContainer: t.accentContainer,
      onSecondaryContainer: t.isDark ? t.accent : t.primaryDeep,
      tertiary: t.transport,
      onTertiary: t.onPrimary,
      tertiaryContainer: t.mapWater,
      onTertiaryContainer: t.ink,
      error: t.error,
      onError: t.isDark ? const Color(0xFF2B0A06) : Colors.white,
      errorContainer: t.errorContainer,
      onErrorContainer: t.error,
      surface: t.card,
      onSurface: t.ink,
      onSurfaceVariant: t.inkSecondary,
      surfaceContainerLowest: t.card,
      surfaceContainerLow: t.cardAlt,
      surfaceContainer: t.backgroundAlt,
      surfaceContainerHigh: t.backgroundAlt,
      surfaceContainerHighest: t.backgroundAlt,
      outline: t.outline,
      outlineVariant: t.outlineSoft,
      shadow: t.shadow,
      scrim: t.scrim,
      inverseSurface: t.ink,
      onInverseSurface: t.background,
      inversePrimary: t.isDark ? t.primaryDeep : t.primaryContainer,
    );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
      side: BorderSide(color: t.outlineSoft),
    );
    final pillShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(color: t.outline),
    );

    TextStyle ink(double size, FontWeight w) =>
        TextStyle(fontSize: size, fontWeight: w, color: t.ink, height: 1.35);
    TextStyle sub(double size, [FontWeight w = FontWeight.normal]) => TextStyle(
        fontSize: size, fontWeight: w, color: t.inkSecondary, height: 1.4);

    return ThemeData(
      useMaterial3: true,
      brightness: t.brightness,
      colorScheme: scheme,
      extensions: [t],
      // 透明：底色与地图氛围由 MapAmbienceBackground 在 builder 层铺设。
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: t.card,
      dividerColor: t.outlineSoft,
      splashColor: t.primary.withValues(alpha: 0.08),
      highlightColor: t.primary.withValues(alpha: 0.05),
      textTheme: TextTheme(
        displaySmall: ink(32, FontWeight.w700),
        headlineMedium: ink(26, FontWeight.w700),
        headlineSmall: ink(22, FontWeight.w700),
        titleLarge: ink(20, FontWeight.w600),
        titleMedium: ink(16, FontWeight.w600),
        titleSmall: ink(14, FontWeight.w600),
        bodyLarge: ink(16, FontWeight.normal),
        bodyMedium: ink(14, FontWeight.normal),
        bodySmall: sub(12),
        labelLarge: ink(14, FontWeight.w600),
        labelMedium: sub(12, FontWeight.w600),
        labelSmall: sub(11, FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: t.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: t.ink),
        actionsIconTheme: IconThemeData(color: t.ink),
        titleTextStyle: ink(18, FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.buttonTintStrong,
          foregroundColor: t.buttonForeground,
          side: BorderSide(color: t.buttonBorder),
          disabledBackgroundColor: t.backgroundAlt,
          disabledForegroundColor: t.inkHint,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: pillShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.buttonTintStrong,
          foregroundColor: t.buttonForeground,
          side: BorderSide(color: t.buttonBorder),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: pillShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: t.buttonTint,
          foregroundColor: t.buttonForeground,
          side: BorderSide(color: t.primary.withValues(alpha: 0.35)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: pillShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.buttonForeground,
          shape: pillShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.card,
        hintStyle: TextStyle(color: t.inkHint, fontSize: 14),
        labelStyle: TextStyle(color: t.inkSecondary, fontSize: 14),
        prefixIconColor: t.inkSecondary,
        suffixIconColor: t.inkSecondary,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: t.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: t.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: t.error, width: 1.8),
        ),
      ),
      chipTheme: ChipThemeData(
        // 选中态玻璃观感：半透明主色容器 + 高光描边。不逐 chip 开
        // BackdropFilter（一排 chip 逐个模糊违反单屏受控）；
        // chip 位于玻璃工具栏内时天然共享其 backdrop。
        backgroundColor: t.card.withValues(alpha: 0.72),
        selectedColor: t.primaryContainer.withValues(alpha: 0.78),
        disabledColor: t.backgroundAlt,
        checkmarkColor: t.primaryDeep,
        labelStyle: TextStyle(color: t.ink, fontSize: 13),
        secondaryLabelStyle:
            TextStyle(color: t.onPrimaryContainer, fontSize: 13),
        side: BorderSide(
            color: t.isDark
                ? Colors.white.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.75)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.onPrimary : t.card,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? t.primary.withValues(alpha: 0.55)
              : t.outline,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? t.primary.withValues(alpha: 0.85)
              : null,
        ),
        checkColor: WidgetStatePropertyAll(t.onPrimary),
        side: BorderSide(color: t.outline, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.primary : t.inkHint,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: t.primary,
        unselectedLabelColor: t.inkSecondary,
        indicatorColor: t.primary,
        dividerColor: t.outlineSoft,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 14),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: t.primary,
        unselectedItemColor: t.inkSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle:
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 11),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: t.primaryContainer,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 11,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.normal,
            color:
                s.contains(WidgetState.selected) ? t.primary : t.inkSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color:
                s.contains(WidgetState.selected) ? t.primary : t.inkSecondary,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.buttonTintStrong,
        foregroundColor: t.buttonForeground,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        titleTextStyle: ink(17, FontWeight.w600),
        contentTextStyle: sub(14),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: t.ink,
        contentTextStyle: TextStyle(color: t.background, fontSize: 14),
        actionTextColor: t.isDark ? t.primary : t.primaryContainer,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: t.outlineSoft,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: t.inkSecondary,
        textColor: t.ink,
        tileColor: Colors.transparent,
        selectedTileColor: t.primaryContainer,
        selectedColor: t.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: t.primary,
        linearTrackColor: t.backgroundAlt,
        circularTrackColor: t.backgroundAlt,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: t.primary,
        inactiveTrackColor: t.backgroundAlt,
        thumbColor: t.primary,
        overlayColor: t.primary.withValues(alpha: 0.12),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) =>
                s.contains(WidgetState.selected) ? t.buttonTintStrong : t.card,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? t.onPrimaryContainer
                : t.inkSecondary,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: t.outline)),
          shape: WidgetStatePropertyAll(pillShape),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shadowColor: t.shadow.withValues(alpha: t.isDark ? 0.4 : 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: TextStyle(color: t.ink, fontSize: 14),
      ),
      iconTheme: IconThemeData(color: t.inkSecondary),
      primaryIconTheme: IconThemeData(color: t.onPrimary),
    );
  }
}

/// 兼容旧入口：深色令牌已并入 [AppTokens.dark]，新代码请用 context.tokens。
class DarkModeTokens {
  DarkModeTokens._();
  static const Color background = Color(0xFF0B1412);
  static const Color surface = Color(0xFF16241F);
  static const Color card = Color(0xFF1C2E28);
  static const Color textPrimary = Color(0xFFE6F0EB);
  static const Color textSecondary = Color(0xFFA8BDB3);
  static const Color neuLight = Color(0xFF2C4239);
  static const Color neuDark = Color(0xFF050A08);

  static List<BoxShadow> get neuRaised => [
        const BoxShadow(color: neuDark, blurRadius: 8, offset: Offset(4, 4)),
        const BoxShadow(color: neuLight, blurRadius: 8, offset: Offset(-4, -4)),
      ];

  static List<BoxShadow> get neuInward => [
        const BoxShadow(
            color: neuDark,
            blurRadius: 4,
            offset: Offset(2, 2),
            spreadRadius: -2),
        const BoxShadow(
            color: neuLight,
            blurRadius: 4,
            offset: Offset(-2, -2),
            spreadRadius: -2),
      ];
}
