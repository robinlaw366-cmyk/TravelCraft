import 'package:flutter/material.dart';

/// 暖纸拼贴令牌层（手账本优化方向 A 主 + B 留白刊头 + C 胶带图钉点缀）。
///
/// 调研依据：~/workspace/goals/travelcraft/hidden_files/journal-ux-research.md
/// - A 暖纸拼贴：暖米纸底、陶土/橄榄/青绿克制点缀、胶带、拍立得白边。
/// - B 留白刊头：masthead 粗细双线、kicker 小字距、folio 编号、mostly empty。
/// - C 点缀：胶带条/图钉只作功能性装饰，不做满版涂鸦。
///
/// 纪律：零外阴影、禁彩色投影（docs/design/shadows.md）；深度靠底色差、
/// 发丝描边、层叠错位。外静内闹：书架/素材克制留白，画布内热闹拼贴。
/// 本层为后续推广预留结构：拼贴语法（[CollageGrammar]）、可编辑模板、
/// 编号 Folio（[Folio]）、编辑器纸面、素材盘、长卷杂志排版共用同一套值，
/// 页面只取令牌不写死颜色/角度/时长。
@immutable
class PaperTokens {
  const PaperTokens({
    required this.brightness,
    required this.paper,
    required this.paperCard,
    required this.paperDeep,
    required this.paperEdge,
    required this.inkWarm,
    required this.inkWarmSecondary,
    required this.hairlineWarm,
    required this.terracotta,
    required this.olive,
    required this.vermilion,
    required this.brass,
    required this.polaroid,
    required this.tapeColors,
    required this.tagBlockColors,
  });

  final Brightness brightness;

  /// 纸底 / 卡纸 / 深一档纸（内芯错位、次级面）/ 页边。
  final Color paper;
  final Color paperCard;
  final Color paperDeep;
  final Color paperEdge;

  /// 暖墨字 / 次字 / 暖发丝线（禁冷灰）。
  final Color inkWarm;
  final Color inkWarmSecondary;
  final Color hairlineWarm;

  /// 克制点缀三色 + 黄铜（弹力绳圆点）+ 朱红只留一处（印章/刊头点）。
  final Color terracotta;
  final Color olive;
  final Color vermilion;
  final Color brass;

  /// 拍立得白边（深色为深纸白边，不发冷白）。
  final Color polaroid;
  // 拍立得注脚墨：相纸恒奶油色，深色模式下也不能用夜灯墨。
  static const polaroidInk = Color(0xFF3A2E24);
  static const polaroidMuted = Color(0xFF8A7A68);

  /// 和纸胶带色板：6 低饱和色，半透明叠贴；单一胶带色更安静，轮换克制。
  final List<Color> tapeColors;

  /// MUJI 纸签左上小色块色板（替代圆角胶囊 tag 的色源）。
  final List<Color> tagBlockColors;

  bool get isDark => brightness == Brightness.dark;

  /// 胶带条填充：半透明，叠贴混色靠 alpha。
  Color tape(int seed) =>
      tapeColors[seed.abs() % tapeColors.length].withValues(alpha: 0.55);

  Color tagBlock(int seed) =>
      tagBlockColors[seed.abs() % tagBlockColors.length];

  static const light = PaperTokens(
    brightness: Brightness.light,
    paper: Color(0xFFF7F2E9),
    paperCard: Color(0xFFFBF6EC),
    paperDeep: Color(0xFFEFE6D6),
    paperEdge: Color(0xFFE3D7C0),
    inkWarm: Color(0xFF2D2620),
    inkWarmSecondary: Color(0xFF7A6E5E),
    hairlineWarm: Color(0xFFDDD0B8),
    terracotta: Color(0xFFC86A4A),
    olive: Color(0xFF7A8B5E),
    vermilion: Color(0xFFC73E2C),
    brass: Color(0xFFB08D4C),
    polaroid: Color(0xFFFFFEF9),
    tapeColors: [
      Color(0xFFD9C7A5),
      Color(0xFFB9C4A8),
      Color(0xFFE3B7A0),
      Color(0xFFA8C3C9),
      Color(0xFFE5D29A),
      Color(0xFFC9B4C4),
    ],
    tagBlockColors: [
      Color(0xFF0C7563),
      Color(0xFFC86A4A),
      Color(0xFF7A8B5E),
      Color(0xFFB97A08),
      Color(0xFF5B7A8C),
    ],
  );

  /// 深色 = 深纸/夜灯感，不做暗色工具脸。
  static const dark = PaperTokens(
    brightness: Brightness.dark,
    paper: Color(0xFF211B15),
    paperCard: Color(0xFF2A231B),
    paperDeep: Color(0xFF191410),
    paperEdge: Color(0xFF3A3126),
    inkWarm: Color(0xFFF0E7D8),
    inkWarmSecondary: Color(0xFFB3A48E),
    hairlineWarm: Color(0xFF453A2C),
    terracotta: Color(0xFFE08A63),
    olive: Color(0xFFA9BC8A),
    vermilion: Color(0xFFE86A52),
    brass: Color(0xFFC9A86A),
    polaroid: Color(0xFFEFE6D6),
    tapeColors: [
      Color(0xFF8A7757),
      Color(0xFF6E7D5E),
      Color(0xFF9A6A52),
      Color(0xFF5E7A82),
      Color(0xFF9A8A5A),
      Color(0xFF7D6A7A),
    ],
    tagBlockColors: [
      Color(0xFF3EC9AB),
      Color(0xFFE08A63),
      Color(0xFFA9BC8A),
      Color(0xFFE8B64C),
      Color(0xFF8FB4C4),
    ],
  );
}

extension PaperTokensContext on BuildContext {
  PaperTokens get paper => Theme.of(this).brightness == Brightness.dark
      ? PaperTokens.dark
      : PaperTokens.light;
}

/// 纸面圆角：纸签直角微圆角、卡纸小圆角，胶囊只留导航层。
abstract final class PaperRadius {
  static const double tag = 3;
  static const double card = 10;
  static const double cover = 6;
  static const double polaroid = 4;
}

/// 拼贴语法量化（编辑器默认排布 / 模板 / AI 编排共用，后续推广）。
abstract final class CollageGrammar {
  /// 倾斜 1–5°，相邻不重复；照片默认零旋转，旋转给贴纸/胶带/拍立得。
  static const List<double> tiltsDeg = [-2.5, 1.8, -1.2, 3.0, -3.4, 2.2];
  static double tiltRad(int seed) =>
      tiltsDeg[seed.abs() % tiltsDeg.length] * 3.141592653589793 / 180;

  /// 拍立得白边比例（54:86 实体）：侧边窄、底部宽注脚区。
  static const double polaroidSide = 8;
  static const double polaroidBottom = 30;

  /// 点阵画布格距（Hobonichi），与吸附同格，后续编辑器纸面用。
  static const double dotGrid = 18;
}

/// 编号 / Folio / Tombstone 小字系统（全屏统一，后续推广）。
abstract final class Folio {
  static String bookNo(int index) =>
      'No.${(index + 1).toString().padLeft(2, '0')}';
  static String pageNo(int index, int total) => 'P.${index + 1} / $total';
  static const kickerStyle = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 2.2,
  );
}
