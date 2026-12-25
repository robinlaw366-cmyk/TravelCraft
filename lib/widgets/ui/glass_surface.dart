import 'dart:math' as math;

import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart' as alg;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../theme/app_tokens.dart';

/// 导航/浮层玻璃组件：材质全部委托 adaptive_liquid_glass（用户
/// 2026-12-25 要求「只保留原生的」，自研玻璃已删除）。本文件只保留
/// 接口隔离层（调用点不直接依赖包 API，包 0.x 升级只改这里）与
/// 布局型组件（底栏/图标按钮/对话框/底部弹窗的排版与交互）。
///
/// 使用原则（与 Apple HIG 一致）：只用于导航层与浮层层——悬浮底栏、
/// 顶栏、地图浮动控件、底部弹窗、对话框、搜索框；内容卡片保持
/// 不透明，不要玻璃叠玻璃。
///
/// 三档由 [ThemeProvider.glassMode] 控制，映射见
/// [GlassSurface.adaptiveSpecFor]，核实依据与取舍见
/// docs/design/liquid-glass-package.md：
/// - liquid：包 Glass.regular + auto，iOS 26+ 为 SwiftUI 原生
///   GlassEffect，iOS 15–25 为拟合 shader，Android 为包的
///   Material 3 表面；
/// - frosted：包 Glass.frosted（regular 别名）加表面色 tint 增
///   奶白磨砂感，同 auto；
/// - opaque：包 Glass.clear.materialSurface(实色) + material 模式，
///   实色表面且 elevation 0（包内唯一零投影实色路径）。

/// 液态玻璃表面。材质全委托 adaptive_liquid_glass，无自绘分支。
class GlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;

  /// 强制指定档位（预览/测试用）；为空时跟随设置。
  final GlassMode? mode;

  /// 自定义 tint 色；为空时液态档用包默认玻璃，毛玻璃档用表面色
  /// tint，不透明档用表面实色。alpha 表示 tint 强度（包 shader 以
  /// tintStrength × alpha 计，SwiftUI tint 同理）。
  final Color? tint;

  /// 按压时玻璃是否原生响应（stretch/glow）。注意：包的 interactive
  /// 自带 pressable 会与外层 GestureDetector 抢手势竞技场，可点控件
  /// 要么用包的 onPressed 路径、要么不开此项（GlassIconButton 即后者）。
  final bool interactive;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.padding,
    this.mode,
    this.tint,
    this.interactive = false,
  });

  /// 三档 → 包的材质/mode 映射（纯逻辑，可单测）。三档全部进包，
  /// 无自研回退：
  ///
  /// - liquid：iOS `Glass.regular` + auto（26+ 原生 / 15–25 shader）；
  ///   非 iOS auto 落到包的 Material 3 路径，该路径 regular 变体
  ///   硬编码 elevation 1 且无配置项（material_glass.dart），为守
  ///   零外影规范，非 iOS 改用包的 `Glass.clear`（同一 Material
  ///   路径 elevation 0、surfaceContainerLow 85%）。
  /// - frosted：包 `Glass.frosted`（regular 的别名，包内无独立
  ///   毛玻璃变体）+ 表面色 tint（alpha .55）增奶白磨砂感，与液态
  ///   档可区分；非 iOS 同样 clear 变体 + 同 tint。mode auto，
  ///   不强制 shader——否则 Android 会走 shader 玻璃（每层约
  ///   110–200MB GPU 内存），且毛玻璃比液态档更「玻璃」不合档位
  ///   语义。
  /// - opaque：包 `Glass.clear.materialSurface(实色)` + material
  ///   模式。包内无名为 opaque 的材质；identity 是无表面（子件
  ///   直出），regular+material 带 elevation 1 投影，clear+
  ///   materialSurface 是包内唯一的实色零投影路径。另一条包内
  ///   不透明路径是全局 reduceTransparency 强制（原生玻璃也变
  ///   不透明），但它是全局开关、无法逐件预览三档，故不用。
  static ({alg.Glass glass, alg.GlassRenderMode mode}) adaptiveSpecFor(
    GlassMode mode, {
    Color? tint,
    Color? surface,
    TargetPlatform? platform,
    bool interactive = false,
  }) {
    final isIOS =
        !kIsWeb && (platform ?? defaultTargetPlatform) == TargetPlatform.iOS;
    final spec = switch (mode) {
      GlassMode.liquid => (
          glass: (isIOS ? alg.Glass.regular : alg.Glass.clear).tint(tint),
          mode: alg.GlassRenderMode.auto,
        ),
      GlassMode.frosted => (
          glass: (isIOS ? alg.Glass.frosted : alg.Glass.clear)
              .tint(tint ?? surface?.withValues(alpha: 0.55)),
          mode: alg.GlassRenderMode.auto,
        ),
      GlassMode.opaque => (
          glass: alg.Glass.clear.materialSurface(
            (tint ?? surface ?? Colors.white).withValues(alpha: 1),
          ),
          mode: alg.GlassRenderMode.material,
        ),
    };
    return interactive
        ? (glass: spec.glass.interactive(), mode: spec.mode)
        : spec;
  }

  /// BorderRadius → 包的 GlassShape（连续曲率由包负责）。
  static alg.GlassShape adaptiveShapeFor(BorderRadius borderRadius) {
    final r = borderRadius.topLeft.x;
    // 胶囊（999 等哨兵半径）用 capsule；其余用 rect(r)。
    return r >= 200 ? const alg.GlassShape.capsule() : alg.GlassShape.rect(r);
  }

  GlassMode _resolveMode(BuildContext context) {
    if (mode != null) return mode!;
    try {
      return context.watch<ThemeProvider>().glassMode;
    } catch (_) {
      // 无 ThemeProvider 的上下文（独立预览等）回退液态档。
      return GlassMode.liquid;
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = adaptiveSpecFor(
      _resolveMode(context),
      tint: tint,
      surface: context.tokens.card,
      interactive: interactive,
    );
    return RepaintBoundary(
      child: alg.LiquidGlass(
        glass: spec.glass,
        mode: spec.mode,
        shape: adaptiveShapeFor(borderRadius),
        padding: padding,
        // 前景色由我们自己的令牌控制，不让包改标签色。
        adaptiveForeground: false,
        child: child,
      ),
    );
  }
}

/// 玻璃圆形图标按钮（地图浮动控件等导航层小控件），带按压形变。
class GlassIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? iconColor;
  final String? tooltip;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.iconColor,
    this.tooltip,
  });

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    // 视觉尺寸可小于 44，热区恒 ≥44pt（规格第八节）。
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        // 禁用动画时无形变。
        scale: _pressed && !disableAnimations ? 0.92 : 1,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: SizedBox(
          width: widget.size < 44 ? 44 : widget.size,
          height: widget.size < 44 ? 44 : widget.size,
          child: Center(
            child: GlassSurface(
              borderRadius: BorderRadius.circular(widget.size / 2),
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: Icon(
                  widget.icon,
                  size: widget.size * 0.48,
                  color: widget.iconColor ?? context.tokens.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return widget.tooltip == null
        ? button
        : Tooltip(message: widget.tooltip!, child: button);
  }
}

/// 底栏 Tab 定义。
@immutable
class GlassNavTab {
  const GlassNavTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// 液态玻璃悬浮底栏：全圆胶囊悬浮于内容之上，内容从其下滚动透出；
/// 选中态只靠图标/文字着色 + 极淡滑动胶囊，不用大块色块。
/// [centerGapWidth] 为中间创建钮预留的空位（在第 1、2 个 Tab 之间，
/// 创建钮融入胶囊高度内，不再大凸起）。
class GlassNavBar extends StatelessWidget {
  final List<GlassNavTab> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final double height;
  final double centerGapWidth;

  const GlassNavBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onTap,
    this.height = 64,
    this.centerGapWidth = 64,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return GlassSurface(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotWidth =
                (constraints.maxWidth - centerGapWidth) / tabs.length;
            double slotLeft(int i) =>
                i * slotWidth + (i >= 1 ? centerGapWidth : 0);
            final capsuleWidth = math.min(68.0, slotWidth - 20);
            const capsuleHeight = 44.0;
            return Stack(
              children: [
                AnimatedPositioned(
                  key: const ValueKey('glass-nav-capsule'),
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 560),
                  curve: Curves.elasticOut,
                  left: slotLeft(currentIndex) + (slotWidth - capsuleWidth) / 2,
                  top: (height - capsuleHeight) / 2,
                  width: capsuleWidth,
                  height: capsuleHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      // 极淡选中胶囊：只提示位置，着色靠图标/文字。
                      color:
                          t.primary.withValues(alpha: t.isDark ? 0.18 : 0.06),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < tabs.length; i++) ...[
                      if (i == 1) SizedBox(width: centerGapWidth),
                      SizedBox(
                        width: slotWidth,
                        child: _buildTab(context, tabs[i], i),
                      ),
                    ],
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTab(BuildContext context, GlassNavTab tab, int index) {
    final t = context.tokens;
    final isSelected = currentIndex == index;
    final color = isSelected ? t.primary : t.inkSecondary;
    return Semantics(
      button: true,
      selected: isSelected,
      label: tab.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              child: Icon(
                isSelected ? tab.activeIcon : tab.icon,
                key: ValueKey(isSelected),
                color: color,
                size: 25,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              style: DefaultTextStyle.of(context).style.merge(TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  )),
              child: Text(tab.label),
            ),
          ],
        ),
      ),
    );
  }
}

/// 玻璃对话框（浮层层）。
class GlassDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget> actions;

  const GlassDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(20),
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              DefaultTextStyle(
                style: theme.dialogTheme.titleTextStyle ??
                    TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: t.ink),
                child: title!,
              ),
            if (content != null) ...[
              const SizedBox(height: 12),
              DefaultTextStyle(
                style: theme.dialogTheme.contentTextStyle ??
                    TextStyle(fontSize: 14, color: t.inkSecondary),
                child: content!,
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 玻璃底部弹窗（浮层层）：悬浮玻璃面 + 拖拽柄。
Future<T?> showGlassModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
}) {
  final t = context.tokens;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    barrierColor: t.scrim.withValues(alpha: 0.35),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        12 + MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4.5,
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              decoration: BoxDecoration(
                color: t.inkHint.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Flexible(child: Builder(builder: builder)),
          ],
        ),
      ),
    ),
  );
}
