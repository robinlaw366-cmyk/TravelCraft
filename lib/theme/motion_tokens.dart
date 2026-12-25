import 'package:flutter/material.dart';

/// 全项目一套动效语言：同一类状态变化同一种曲线与节奏。
/// 克制：快、轻、不抢戏；UI 动效 <300ms（spring 280 封顶）。
/// 减少动态 = 更温和而非全关：保留透明度/颜色反馈，去掉位移/缩放，
/// 时长压缩到约四成；位移类由调用方查 [reduced] 自行降级。
abstract final class MotionTokens {
  static const curve = Curves.easeOutCubic;
  static const curveEmphasized = Curves.easeOutQuart;

  /// 轻回弹 spring 感：末端微过冲，280ms 内收住，不拖。
  static const curveSpring = Cubic(0.34, 1.25, 0.64, 1);

  static const press = Duration(milliseconds: 120); // 按下反馈 100–150
  static const fast = Duration(milliseconds: 160); // 图标/数值
  static const standard = Duration(milliseconds: 240); // 出现/消失/内容切换
  static const spring = Duration(milliseconds: 280); // 弹性入场/按压回弹 <300
  static const page = Duration(milliseconds: 300); // 页面/大块移动封顶

  /// stagger 只给前几项，40ms 步进，不阻塞输入。
  static const staggerStep = Duration(milliseconds: 40);
  static const staggerMaxItems = 6;

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// 减少动态时压缩时长保留淡入淡出，不全关。
  static Duration duration(BuildContext context, Duration d) {
    if (!reduced(context)) return d;
    final ms = (d.inMilliseconds * 0.4).round();
    return Duration(milliseconds: ms < 60 ? 60 : ms);
  }
}
