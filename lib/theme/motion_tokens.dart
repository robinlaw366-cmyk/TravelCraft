import 'package:flutter/material.dart';

/// 全项目一套动效语言：同一类状态变化同一种曲线与节奏。
/// 克制：快、轻、不抢戏；尊重系统「减少动态效果」。
abstract final class MotionTokens {
  static const curve = Curves.easeOutCubic;
  static const curveEmphasized = Curves.easeOutQuart;
  static const fast = Duration(milliseconds: 160); // 按下/图标/数值
  static const standard = Duration(milliseconds: 240); // 出现/消失/内容切换
  static const page = Duration(milliseconds: 320); // 页面/大块移动

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration duration(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}
