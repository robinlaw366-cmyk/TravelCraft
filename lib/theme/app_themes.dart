// lib/theme/app_themes.dart
import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// 应用主题：由 [AppTokens] 令牌映射到 ColorScheme 与各组件主题。
///
/// - 浅色：中性分组底 #EEF2F0 + 白色分组卡；深色：纯黑底 + #1C1C1E 分组卡。
/// - 青绿只作文字/图标/选中点缀；氛围色只进顶部景深层（见
///   MapAmbienceBackground），让导航玻璃下有真实内容与色块透出。
/// - Scaffold 透明：页面底由 app builder 统一铺；内容卡不透明靠底色差
///   分层（无描边无阴影），玻璃只出现在导航层组件里。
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

    // iOS 内嵌分组卡：圆角 16、无描边，靠与分组底的底色差分层。
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
    );
    final pillShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    );
    // iOS 字段：浅灰填充、圆角 10、无描边（聚焦才显主色发丝线）。
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide.none,
    );

    // iOS 字阶 34/28/22/17/15/13；系统字体栈模拟 SF（不打包苹果字体），
    // 大标题紧字距，字重收敛：正文 regular、标题 semibold、仅大标题 bold。
    const fontFallback = [
      'SF Pro Text',
      '-apple-system',
      'PingFang SC',
      'Noto Sans SC',
      'sans-serif'
    ];
    TextStyle ink(double size, FontWeight w, [double ls = 0]) => TextStyle(
        fontSize: size,
        fontWeight: w,
        color: t.ink,
        height: size >= 22 ? 1.2 : 1.35,
        letterSpacing: ls,
        fontFamilyFallback: fontFallback);
    TextStyle sub(double size, [FontWeight w = FontWeight.normal]) => TextStyle(
        fontSize: size,
        fontWeight: w,
        color: t.inkSecondary,
        height: 1.4,
        fontFamilyFallback: fontFallback);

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
        displaySmall: ink(34, FontWeight.w700, -0.6), // Large Title
        headlineMedium: ink(28, FontWeight.w700, -0.4),
        headlineSmall: ink(22, FontWeight.w600, -0.3),
        titleLarge: ink(20, FontWeight.w600, -0.2),
        titleMedium: ink(17, FontWeight.w600),
        titleSmall: ink(15, FontWeight.w600),
        bodyLarge: ink(17, FontWeight.normal),
        bodyMedium: ink(15, FontWeight.normal),
        bodySmall: sub(13),
        labelLarge: ink(15, FontWeight.w600),
        labelMedium: sub(13, FontWeight.w500),
        labelSmall: sub(12, FontWeight.w500),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: t.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: t.ink),
        actionsIconTheme: IconThemeData(color: t.ink),
        titleTextStyle: ink(17, FontWeight.w600),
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
        fillColor: t.cardAlt,
        hintStyle: TextStyle(color: t.inkHint, fontSize: 14),
        labelStyle: TextStyle(color: t.inkSecondary, fontSize: 14),
        prefixIconColor: t.inkSecondary,
        suffixIconColor: t.inkSecondary,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: t.primary, width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: t.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: t.error, width: 1.2),
        ),
      ),
      chipTheme: ChipThemeData(
        // 选中态玻璃观感：半透明主色容器 + 高光描边。不逐 chip 开
        // BackdropFilter（一排 chip 逐个模糊违反单屏受控）；
        // chip 位于玻璃工具栏内时天然共享其 backdrop。
        backgroundColor: t.backgroundAlt,
        selectedColor: t.isDark ? t.cardAlt : t.card,
        disabledColor: t.backgroundAlt,
        checkmarkColor: t.primary,
        labelStyle: TextStyle(color: t.ink, fontSize: 13),
        secondaryLabelStyle:
            TextStyle(color: t.ink, fontSize: 13, fontWeight: FontWeight.w600),
        side: BorderSide.none,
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
          (s) => s.contains(WidgetState.selected) ? t.primary : t.outline,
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
        indicatorColor: Colors.transparent,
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
          borderRadius: BorderRadius.circular(16),
        ),
        titleTextStyle: ink(17, FontWeight.w600),
        contentTextStyle: sub(15),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
        thickness: 0.5,
        space: 0.5,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: t.inkSecondary,
        textColor: t.ink,
        tileColor: Colors.transparent,
        // 选中态不用整行填充：靠勾选/着色（iOS 分组列表语言）。
        selectedTileColor: Colors.transparent,
        selectedColor: t.ink,
        minTileHeight: 48,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        titleTextStyle: ink(17, FontWeight.normal),
        subtitleTextStyle: sub(13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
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
      // iOS 分段控件：灰轨道 + 白色滑块（深色为深灰轨道 + 浅灰滑块）。
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? (t.isDark ? t.cardAlt : t.card)
                : t.backgroundAlt,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? t.ink : t.inkSecondary,
          ),
          textStyle: WidgetStateProperty.resolveWith(
            (s) => TextStyle(
              fontSize: 13,
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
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
  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF1C1C1E);
  static const Color card = Color(0xFF2C2C2E);
  static const Color textPrimary = Color(0xFFF2F5F3);
  static const Color textSecondary = Color(0xFFA9B5AF);
  static const Color neuLight = Color(0xFF2C4239);
  static const Color neuDark = Color(0xFF050A08);

  /// 旧新拟态阴影：已废弃，恒为空（见 docs/design/shadows.md）。
  static List<BoxShadow> get neuRaised => const [];
  static List<BoxShadow> get neuInward => const [];
}
