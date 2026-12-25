// lib/theme/app_tokens.dart
import 'package:flutter/material.dart';

/// TravelCraft 设计令牌（第五轮 A：按调研报告页预想图重构）。
///
/// 视觉语言：青绿主色 + 珊瑚强调 + 浅薄荷底 + 地图层色（陆地/公园/水/沙），
/// 玻璃只用于导航层，内容卡不透明，卡片圆角 18–20、胶囊全圆。
///
/// 用法：页面与组件一律通过 `context.tokens`（或 Theme 的 ColorScheme）
/// 取色，不要再写死 Color(0x…) / Colors.xxx。深色值在此统一推导，
/// 正文级配对（ink/inkSecondary/primary/accent/warningInk 对
/// background/card）对比度 ≥ 4.5:1，由 test/theme/app_tokens_test.dart 守住。
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.brightness,
    required this.primary,
    required this.primaryDeep,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.accent,
    required this.accentInk,
    required this.onAccent,
    required this.accentContainer,
    required this.warning,
    required this.warningInk,
    required this.warningContainer,
    required this.error,
    required this.errorContainer,
    required this.success,
    required this.successContainer,
    required this.background,
    required this.backgroundAlt,
    required this.card,
    required this.cardAlt,
    required this.ink,
    required this.inkSecondary,
    required this.inkHint,
    required this.outline,
    required this.outlineSoft,
    required this.mapLand,
    required this.mapPark,
    required this.mapWater,
    required this.mapSand,
    required this.glass,
    required this.glassBorder,
    required this.glassHighlight,
    required this.shadow,
    required this.scrim,
    required this.spot,
    required this.food,
    required this.transport,
    required this.hotel,
    required this.note,
  });

  final Brightness brightness;

  /// 主色青绿 / 深主色 / 主色上文字 / 主色浅底（选中态、标签底）。
  final Color primary;
  final Color primaryDeep;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;

  /// 强调珊瑚：路线虚线、标记点、关键 CTA 点缀。珊瑚底白字仅用于大字/图标，
  /// 正文级珊瑚文字请用 [accent] 本身（对 card 对比度已达标，见测试）。
  final Color accent;

  /// 珊瑚文字版（对 card ≥4.5:1）；[accent] 本身对白约 4.1:1，
  /// 只用于标记点/路线/大字图标，正文珊瑚字用这个。
  final Color accentInk;
  final Color onAccent;
  final Color accentContainer;

  /// 警示琥珀：[warning] 作图标/色块，[warningInk] 作文字（对比度达标版）。
  final Color warning;
  final Color warningInk;
  final Color warningContainer;

  final Color error;
  final Color errorContainer;
  final Color success;
  final Color successContainer;

  /// 页面底 / 次底 / 卡面 / 次卡面（输入框填充、次级区块）。
  final Color background;
  final Color backgroundAlt;
  final Color card;
  final Color cardAlt;

  /// 墨字 / 次字 / 提示字。
  final Color ink;
  final Color inkSecondary;
  final Color inkHint;

  /// 描边 / 弱描边（分隔线）。
  final Color outline;
  final Color outlineSoft;

  /// 地图层色：背景氛围、地图占位、足迹/手账点缀。只进氛围层，不进正文卡。
  final Color mapLand;
  final Color mapPark;
  final Color mapWater;
  final Color mapSand;

  /// 玻璃导航层：底色（含 alpha）/ 高光边 / 内高光。
  final Color glass;
  final Color glassBorder;
  final Color glassHighlight;

  final Color shadow;
  final Color scrim;

  /// 卡片类型色（标记点/时间线节点/类型标签）。
  final Color spot;
  final Color food;
  final Color transport;
  final Color hotel;
  final Color note;

  bool get isDark => brightness == Brightness.dark;

  /// 路线母题色 = 珊瑚强调。
  Color get route => accent;

  /// 透明按钮 tint：半透明青绿底，替代实心填充（用户反馈实心太突兀）。
  Color get buttonTint => primary.withValues(alpha: isDark ? 0.16 : 0.12);

  /// 主行动按钮 tint：稍强一档，仍不实心满色。
  Color get buttonTintStrong => primary.withValues(alpha: isDark ? 0.22 : 0.20);

  /// 透明按钮文字/图标色（对 tint 合成底 ≥4.5:1，单测守住）。
  Color get buttonForeground => isDark ? primary : primaryDeep;

  /// 透明按钮玻璃高光边。
  Color get buttonBorder => isDark
      ? Colors.white.withValues(alpha: 0.22)
      : Colors.white.withValues(alpha: 0.80);

  /// 主渐变（青绿 → 深青绿），用于品牌区块/封面兜底，不用于正文卡。
  LinearGradient get primaryGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        // 深色下压暗，保证渐变上白字对比度（#3EC9AB 上白字不达标）。
        colors: isDark
            ? const [Color(0xFF0E5A4A), Color(0xFF083F34)]
            : [primary, primaryDeep],
      );

  /// 阴影分档（iOS 式：极轻、柔和、大模糊、负扩散收边，
  /// 避免小模糊高透明彩色阴影在按钮下方形成硬色块）。
  /// 卡片：几乎只靠描边分层，阴影仅作环境光遮蔽。
  List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: shadow.withValues(alpha: isDark ? 0.28 : 0.04),
          blurRadius: 20,
          offset: const Offset(0, 5),
          spreadRadius: -8,
        ),
      ];

  /// 主按钮/FAB：主色环境光，低透明大模糊，不垫硬色块。
  List<BoxShadow> get buttonShadow => [
        BoxShadow(
          color: primary.withValues(alpha: isDark ? 0.22 : 0.13),
          blurRadius: 20,
          offset: const Offset(0, 6),
          spreadRadius: -6,
        ),
      ];

  /// 玻璃浮层（底栏/顶栏/弹窗）：贴近 iOS 的悬浮柔影。
  List<BoxShadow> get glassShadow => [
        BoxShadow(
          color: shadow.withValues(alpha: isDark ? 0.36 : 0.07),
          blurRadius: 36,
          offset: const Offset(0, 14),
          spreadRadius: -12,
        ),
      ];

  /// 浮起元素阴影（地图控件/弹窗）。
  List<BoxShadow> get raisedShadow => [
        BoxShadow(
          color: shadow.withValues(alpha: isDark ? 0.38 : 0.08),
          blurRadius: 32,
          offset: const Offset(0, 12),
          spreadRadius: -10,
        ),
      ];

  /// 柔和氛围渐变（浅薄荷→地图陆地），替代大面积实心青绿渐变。
  LinearGradient get softGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark ? [background, backgroundAlt] : [background, mapLand],
      );

  /// 地图氛围渐变（水蓝 → 公园绿 → 沙黄，低饱和），用于空状态/分享卡底。
  LinearGradient get mapGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [mapWater, mapPark, mapSand],
      );

  static const AppTokens light = AppTokens(
    brightness: Brightness.light,
    primary: Color(0xFF0C7563),
    primaryDeep: Color(0xFF08594B),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD3EAE2),
    onPrimaryContainer: Color(0xFF07453A),
    accent: Color(0xFFD94F26),
    accentInk: Color(0xFFAE3C18),
    onAccent: Color(0xFFFFFFFF),
    accentContainer: Color(0xFFFBE3D9),
    warning: Color(0xFFB97A08),
    warningInk: Color(0xFF7A5205),
    warningContainer: Color(0xFFF7E8C8),
    error: Color(0xFFB3261E),
    errorContainer: Color(0xFFF9DEDC),
    success: Color(0xFF1E7A46),
    successContainer: Color(0xFFD9EEDF),
    background: Color(0xFFE9F0ED),
    backgroundAlt: Color(0xFFDDE8E2),
    card: Color(0xFFFFFFFF),
    cardAlt: Color(0xFFF4F8F6),
    ink: Color(0xFF12211D),
    inkSecondary: Color(0xFF52665F),
    inkHint: Color(0xFF7C8F87),
    outline: Color(0xFFC9D8D1),
    outlineSoft: Color(0xFFDCE7E1),
    mapLand: Color(0xFFCFE6D8),
    mapPark: Color(0xFFB5DCB8),
    mapWater: Color(0xFFA8D8EA),
    mapSand: Color(0xFFF2D492),
    // rgba(255,255,255,.52) + blur 16 + saturate 170%（见 GlassSurface）。
    glass: Color(0x85FFFFFF),
    glassBorder: Color(0xB3FFFFFF),
    glassHighlight: Color(0xE6FFFFFF),
    shadow: Color(0xFF12211D),
    scrim: Color(0xFF0B1412),
    spot: Color(0xFF0C7563),
    food: Color(0xFFD94F26),
    transport: Color(0xFF2E7FA3),
    hotel: Color(0xFF7C5AA6),
    note: Color(0xFF52665F),
  );

  static const AppTokens dark = AppTokens(
    brightness: Brightness.dark,
    primary: Color(0xFF3EC9AB),
    primaryDeep: Color(0xFF2AA88C),
    onPrimary: Color(0xFF04231C),
    primaryContainer: Color(0xFF11463B),
    onPrimaryContainer: Color(0xFFB9EBDD),
    accent: Color(0xFFFF8A63),
    accentInk: Color(0xFFFF8A63),
    onAccent: Color(0xFF2B1005),
    accentContainer: Color(0xFF4A2415),
    warning: Color(0xFFE8B64C),
    warningInk: Color(0xFFE8B64C),
    warningContainer: Color(0xFF40330F),
    error: Color(0xFFFF8A7A),
    errorContainer: Color(0xFF4A1D18),
    success: Color(0xFF5FD68B),
    successContainer: Color(0xFF14382A),
    background: Color(0xFF0B1412),
    backgroundAlt: Color(0xFF101E1A),
    card: Color(0xFF16241F),
    cardAlt: Color(0xFF1C2E28),
    ink: Color(0xFFE6F0EB),
    inkSecondary: Color(0xFFA8BDB3),
    inkHint: Color(0xFF7E948A),
    outline: Color(0xFF2C4239),
    outlineSoft: Color(0xFF21352D),
    mapLand: Color(0xFF17302A),
    mapPark: Color(0xFF1E4030),
    mapWater: Color(0xFF17414F),
    mapSand: Color(0xFF4A3A1C),
    glass: Color(0x8C12201C),
    glassBorder: Color(0x59FFFFFF),
    glassHighlight: Color(0x99FFFFFF),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    spot: Color(0xFF3EC9AB),
    food: Color(0xFFFF8A63),
    transport: Color(0xFF6FC3E0),
    hotel: Color(0xFFC3A6E8),
    note: Color(0xFFA8BDB3),
  );

  @override
  AppTokens copyWith({
    Brightness? brightness,
    Color? primary,
    Color? primaryDeep,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? accent,
    Color? accentInk,
    Color? onAccent,
    Color? accentContainer,
    Color? warning,
    Color? warningInk,
    Color? warningContainer,
    Color? error,
    Color? errorContainer,
    Color? success,
    Color? successContainer,
    Color? background,
    Color? backgroundAlt,
    Color? card,
    Color? cardAlt,
    Color? ink,
    Color? inkSecondary,
    Color? inkHint,
    Color? outline,
    Color? outlineSoft,
    Color? mapLand,
    Color? mapPark,
    Color? mapWater,
    Color? mapSand,
    Color? glass,
    Color? glassBorder,
    Color? glassHighlight,
    Color? shadow,
    Color? scrim,
    Color? spot,
    Color? food,
    Color? transport,
    Color? hotel,
    Color? note,
  }) {
    return AppTokens(
      brightness: brightness ?? this.brightness,
      primary: primary ?? this.primary,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      onAccent: onAccent ?? this.onAccent,
      accentContainer: accentContainer ?? this.accentContainer,
      warning: warning ?? this.warning,
      warningInk: warningInk ?? this.warningInk,
      warningContainer: warningContainer ?? this.warningContainer,
      error: error ?? this.error,
      errorContainer: errorContainer ?? this.errorContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      background: background ?? this.background,
      backgroundAlt: backgroundAlt ?? this.backgroundAlt,
      card: card ?? this.card,
      cardAlt: cardAlt ?? this.cardAlt,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkHint: inkHint ?? this.inkHint,
      outline: outline ?? this.outline,
      outlineSoft: outlineSoft ?? this.outlineSoft,
      mapLand: mapLand ?? this.mapLand,
      mapPark: mapPark ?? this.mapPark,
      mapWater: mapWater ?? this.mapWater,
      mapSand: mapSand ?? this.mapSand,
      glass: glass ?? this.glass,
      glassBorder: glassBorder ?? this.glassBorder,
      glassHighlight: glassHighlight ?? this.glassHighlight,
      shadow: shadow ?? this.shadow,
      scrim: scrim ?? this.scrim,
      spot: spot ?? this.spot,
      food: food ?? this.food,
      transport: transport ?? this.transport,
      hotel: hotel ?? this.hotel,
      note: note ?? this.note,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      primary: c(primary, other.primary),
      primaryDeep: c(primaryDeep, other.primaryDeep),
      onPrimary: c(onPrimary, other.onPrimary),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimaryContainer: c(onPrimaryContainer, other.onPrimaryContainer),
      accent: c(accent, other.accent),
      accentInk: c(accentInk, other.accentInk),
      onAccent: c(onAccent, other.onAccent),
      accentContainer: c(accentContainer, other.accentContainer),
      warning: c(warning, other.warning),
      warningInk: c(warningInk, other.warningInk),
      warningContainer: c(warningContainer, other.warningContainer),
      error: c(error, other.error),
      errorContainer: c(errorContainer, other.errorContainer),
      success: c(success, other.success),
      successContainer: c(successContainer, other.successContainer),
      background: c(background, other.background),
      backgroundAlt: c(backgroundAlt, other.backgroundAlt),
      card: c(card, other.card),
      cardAlt: c(cardAlt, other.cardAlt),
      ink: c(ink, other.ink),
      inkSecondary: c(inkSecondary, other.inkSecondary),
      inkHint: c(inkHint, other.inkHint),
      outline: c(outline, other.outline),
      outlineSoft: c(outlineSoft, other.outlineSoft),
      mapLand: c(mapLand, other.mapLand),
      mapPark: c(mapPark, other.mapPark),
      mapWater: c(mapWater, other.mapWater),
      mapSand: c(mapSand, other.mapSand),
      glass: c(glass, other.glass),
      glassBorder: c(glassBorder, other.glassBorder),
      glassHighlight: c(glassHighlight, other.glassHighlight),
      shadow: c(shadow, other.shadow),
      scrim: c(scrim, other.scrim),
      spot: c(spot, other.spot),
      food: c(food, other.food),
      transport: c(transport, other.transport),
      hotel: c(hotel, other.hotel),
      note: c(note, other.note),
    );
  }
}

/// 圆角令牌：卡片 18–20、胶囊全圆。
class AppRadius {
  AppRadius._();
  static const double sm = 10;
  static const double md = 14;
  static const double card = 19;
  static const double xl = 24;
  static const double pill = 999;
}

extension AppTokensContext on BuildContext {
  /// 当前主题令牌。裸 MaterialApp（未注入扩展的测试）按亮度回退到静态令牌。
  AppTokens get tokens {
    final theme = Theme.of(this);
    return theme.extension<AppTokens>() ??
        (theme.brightness == Brightness.dark
            ? AppTokens.dark
            : AppTokens.light);
  }
}
