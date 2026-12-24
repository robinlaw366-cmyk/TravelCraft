import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../theme/app_tokens.dart';

/// 液态玻璃导航层组件（自研轻量版，参考 iOS Liquid Glass 的用法约束）。
///
/// 使用原则（与 Apple HIG 一致）：
/// - 只用于导航层：悬浮底栏、顶栏、地图浮动控件；单屏 ≤3 处。
/// - 内容卡片保持不透明，不要玻璃叠玻璃。
///
/// 三档由 [ThemeProvider.glassMode] 控制，用户可在设置页切换：
/// - liquid：BackdropFilter 强模糊 + 饱和度提升 + 高光描边/内高光；
/// - frosted：中模糊、更高不透明度；
/// - opaque：无模糊纯色，低端机/省电/可读性降级。
///
/// 性能：ClipRRect 限定模糊区域，外层 RepaintBoundary 隔离重绘；
/// 不要在滚动列表的每一项里用它。
class GlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;

  /// 强制指定档位（预览/测试用）；为空时跟随设置。
  final GlassMode? mode;

  /// 底色色调；为空时按明暗主题取表面色。
  final Color? tint;

  final List<BoxShadow>? boxShadow;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.padding,
    this.mode,
    this.tint,
    this.boxShadow,
  });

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
    final glassMode = _resolveMode(context);
    final t = context.tokens;
    final isDark = t.isDark;
    // 令牌玻璃底：浅色 rgba(255,255,255,.52)，深色 rgba(18,32,28,.55)。
    final base = tint ?? t.glass;

    // (blur, 顶 alpha 倍率, 底 alpha 倍率)
    final (blur, topMul, bottomMul) = switch (glassMode) {
      GlassMode.liquid => (16.0, 1.0, 0.82),
      GlassMode.frosted => (12.0, 1.45, 1.25),
      GlassMode.opaque => (0.0, 1.0, 1.0),
    };
    Color glassColor(double mul) => glassMode == GlassMode.opaque
        ? t.card
        : base.withValues(alpha: (base.a * mul).clamp(0.0, 1.0));

    final decorated = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [glassColor(topMul), glassColor(bottomMul)],
        ),
        borderRadius: borderRadius,
        border: Border.all(color: t.glassBorder, width: 1),
        boxShadow: boxShadow ??
            [
              BoxShadow(
                color: t.shadow.withValues(alpha: isDark ? 0.35 : 0.10),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
      ),
      child: Stack(
        children: [
          // 顶部内高光：液态玻璃的标志性亮边，只在非不透明档出现。
          if (glassMode != GlassMode.opaque)
            Positioned(
              top: 0,
              left: 16,
              right: 16,
              height: 1.2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      t.glassHighlight.withValues(alpha: 0),
                      t.glassHighlight.withValues(
                          alpha: glassMode == GlassMode.liquid ? 0.9 : 0.55),
                      t.glassHighlight.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );

    if (glassMode == GlassMode.opaque) {
      return RepaintBoundary(child: decorated);
    }

    // 液态档在模糊之上叠一层饱和度提升，模拟玻璃对背景色彩的折射感；
    // 毛玻璃档只做模糊。ImageFilter.compose 先模糊后调色。
    final filter = glassMode == GlassMode.liquid
        ? ImageFilter.compose(
            outer: const ColorFilter.matrix(_saturationMatrix),
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          )
        : ImageFilter.blur(sigmaX: blur, sigmaY: blur);

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(filter: filter, child: decorated),
      ),
    );
  }

  // 饱和度 170% 的颜色矩阵（标准 luminance 系数，s=1.7）。
  static const List<double> _saturationMatrix = [
    1.448, -0.376, -0.072, 0, 0, //
    -0.148, 1.220, -0.072, 0, 0, //
    -0.148, -0.376, 1.524, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

/// 玻璃圆形图标按钮（地图浮动控件等导航层小控件）。
class GlassIconButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(size / 2),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: size * 0.48,
            color: iconColor ?? context.tokens.ink,
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
