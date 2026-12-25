import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../theme/app_tokens.dart';

/// 液态玻璃导航/浮层组件（自研轻量版，参考 iOS Liquid Glass 的用法约束）。
///
/// 使用原则（与 Apple HIG 一致）：
/// - 只用于导航层与浮层层：悬浮底栏、顶栏、地图浮动控件、FAB 环、
///   底部弹窗、对话框、搜索框；单屏 BackdropFilter ≤3 处。
/// - 内容卡片保持不透明，不要玻璃叠玻璃；筛选 chips 选中态只做
///   玻璃观感（半透明+高光描边，见 chipTheme），不逐个开模糊。
///
/// 三档由 [ThemeProvider.glassMode] 控制，用户可在设置页切换：
/// - liquid：强模糊 + 饱和度/亮度提升 + 边缘折射亮线 + 镜面高光带；
/// - frosted：中模糊、更高不透明度；
/// - opaque：无模糊纯色，低端机/省电/可读性降级。
///
/// 材质决策在纯逻辑层 [GlassSpec]（可单测对比度/单调性），本文件
/// widget 只按 spec 绘制。真折射 shader 的取舍见
/// docs/superpowers/2026-12-25-liquid-glass-design.md（Flutter 3.50
/// 无公开 backdrop shader API，本轮用边缘亮线+内阴影模拟折射感）。
///
/// 性能：squircle ClipPath 限定模糊区域，外层 RepaintBoundary 隔离
/// 重绘；统一用 BackdropFilter.grouped，祖先有 [BackdropGroup] 时
/// 同组玻璃共享一次 backdrop 采样，无 group 时自动退化为普通
/// backdrop（Flutter 3.50 已确认）。不要在滚动列表每一项里用它。

/// 玻璃所压的底图类型：底图越繁忙，tint 越浓保对比度。
enum GlassBackdrop {
  /// 应用纯色底（页面背景、内容卡之上）。
  plain,

  /// 地图瓦片之上（选点页顶栏/搜索框/浮动控件）。
  map,

  /// 照片/封面之上（明暗不可控，最浓）。
  photo,
}

/// 材质参数（纯逻辑）：由档位+令牌+底图预设+density 推导。
@immutable
class GlassSpec {
  const GlassSpec({
    required this.blur,
    required this.topColor,
    required this.bottomColor,
    required this.saturation,
    required this.brightness,
    required this.edgeHighlightAlpha,
    required this.edgeReflectionColor,
    required this.specularAlpha,
    required this.innerShadowAlpha,
  });

  /// BackdropFilter 模糊 sigma；0 = 不透明档。
  final double blur;

  /// tint 渐变顶/底色（底更透）。
  final Color topColor;
  final Color bottomColor;

  /// 背景色彩饱和度倍率与亮度提升（颜色矩阵）。
  final double saturation;
  final double brightness;

  /// 边缘折射亮线顶/左高光 alpha；底/右过渡到环境反射色。
  final double edgeHighlightAlpha;
  final Color edgeReflectionColor;

  /// 顶部镜面高光带峰值 alpha。
  final double specularAlpha;

  /// 内阴影（玻璃厚度）峰值 alpha。
  final double innerShadowAlpha;

  bool get isOpaque => blur == 0;

  /// [density] 0–1 滚动浓度（顶栏滚动后加浓）；
  /// [backdropLuminance] 0–1 底图亮度（可选，连续微调）；
  /// [emphasis] 0–1 按压强调（镜面带/边缘高光增强）；
  /// [tint] 自定义底色（为空用令牌玻璃色）。
  factory GlassSpec.resolve({
    required GlassMode mode,
    required AppTokens tokens,
    GlassBackdrop backdrop = GlassBackdrop.plain,
    double density = 0,
    double? backdropLuminance,
    double emphasis = 0,
    Color? tint,
  }) {
    final isDark = tokens.isDark;
    final d = density.clamp(0.0, 1.0);
    final e = emphasis.clamp(0.0, 1.0);

    if (mode == GlassMode.opaque) {
      final solid = tint?.withValues(alpha: 1) ?? tokens.card;
      return GlassSpec(
        blur: 0,
        topColor: solid,
        bottomColor: solid,
        saturation: 1,
        brightness: 0,
        edgeHighlightAlpha: 0,
        edgeReflectionColor: tokens.outline,
        specularAlpha: 0,
        innerShadowAlpha: 0,
      );
    }

    // 动态 tint：底图越繁忙 alpha 越高。数值由对比度测算定版
    // （ink 对合成底 ≥4.5:1，见 test/widgets/glass_surface_test.dart）。
    var topAlpha = switch ((isDark, backdrop)) {
      (false, GlassBackdrop.plain) => 0.52,
      (false, GlassBackdrop.map) => 0.60,
      (false, GlassBackdrop.photo) => 0.66,
      (true, GlassBackdrop.plain) => 0.56,
      (true, GlassBackdrop.map) => 0.64,
      (true, GlassBackdrop.photo) => 0.74,
    };
    // 底图亮度微调：浅色模式暗底加浓护 ink，深色模式亮底加浓。
    if (backdropLuminance != null) {
      final lum = backdropLuminance.clamp(0.0, 1.0);
      topAlpha += isDark ? (lum - 0.5) * 0.16 : (0.5 - lum) * 0.14;
    }
    if (mode == GlassMode.frosted) topAlpha *= 1.28;
    topAlpha = (topAlpha + d * 0.28).clamp(0.0, 0.94);
    final bottomAlpha = (topAlpha * 0.90 + d * 0.06).clamp(0.0, 0.94);

    final base = tint ?? tokens.glass;
    final liquid = mode == GlassMode.liquid;
    return GlassSpec(
      blur: liquid ? 18 : 14,
      topColor: base.withValues(alpha: topAlpha),
      bottomColor: base.withValues(alpha: bottomAlpha),
      saturation: liquid ? 1.8 : 1.25,
      brightness: liquid ? (isDark ? 0.02 : 0.045) : 0.015,
      edgeHighlightAlpha:
          ((isDark ? 0.55 : 0.95) * (liquid ? 1 : 0.7) + e * 0.25)
              .clamp(0.0, 1.0),
      // 底边环境反射：主色青绿的浅色版（深色下压暗）。
      edgeReflectionColor: (isDark ? tokens.primary : tokens.primaryContainer)
          .withValues(alpha: isDark ? 0.35 : 0.55),
      specularAlpha: ((liquid ? 0.34 : 0.20) * (isDark ? 0.55 : 1) + e * 0.22)
          .clamp(0.0, 1.0),
      innerShadowAlpha: (isDark ? 0.28 : 0.10) * (liquid ? 1 : 0.6),
    );
  }
}

/// 饱和度+亮度颜色矩阵（标准 luminance 系数）。
/// [brightness] 为 -1..1 的加性提升（平移项 = brightness*255）。
List<double> glassColorMatrix(double saturation, double brightness) {
  final s = saturation;
  final t = brightness * 255;
  return [
    0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, 0, t, //
    0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, 0, t, //
    0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s, 0, t, //
    0, 0, 0, 1, 0,
  ];
}

/// 滚动量 → 玻璃浓度：0px 全透，140px 起封顶。
double glassDensityForOffset(double offset) => (offset / 140).clamp(0.0, 1.0);

/// 玻璃色合成到底图色（对比度测算/测试用）。
Color glassCompositeOver(Color glass, Color backdrop) =>
    Color.alphaBlend(glass, backdrop);

/// squircle（连续曲率）路径：iOS 式圆角，半径内部钳制不溢出。
Path glassSquirclePath(Rect rect, BorderRadius borderRadius) {
  return ContinuousRectangleBorder(borderRadius: borderRadius)
      .getOuterPath(rect);
}

class _SquircleClipper extends CustomClipper<Path> {
  const _SquircleClipper(this.borderRadius);
  final BorderRadius borderRadius;

  @override
  Path getClip(Size size) =>
      glassSquirclePath(Offset.zero & size, borderRadius);

  @override
  bool shouldReclip(_SquircleClipper old) => old.borderRadius != borderRadius;
}

/// 边缘折射感：渐变描边（顶/左高光 → 底/右环境反射）+ 内阴影厚度。
class _GlassEdgePainter extends CustomPainter {
  const _GlassEdgePainter({
    required this.borderRadius,
    required this.spec,
    required this.isDark,
    required this.outlineColor,
  });

  final BorderRadius borderRadius;
  final GlassSpec spec;
  final bool isDark;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = glassSquirclePath(rect.deflate(0.6), borderRadius);

    if (spec.isOpaque) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = outlineColor,
      );
      return;
    }

    // 内阴影：向内偏移的模糊描边，底部最重，营造玻璃厚度。
    if (spec.innerShadowAlpha > 0) {
      final innerPath = glassSquirclePath(rect.deflate(2.2), borderRadius);
      canvas.save();
      canvas.clipPath(glassSquirclePath(rect, borderRadius));
      canvas.drawPath(
        innerPath.shift(const Offset(0, 1.5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..color = Colors.black.withValues(alpha: spec.innerShadowAlpha),
      );
      canvas.restore();
    }

    // 边缘亮线渐变：左上高光白 → 右下环境反射 tint。
    final highlight = Colors.white.withValues(alpha: spec.edgeHighlightAlpha);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            highlight,
            highlight.withValues(alpha: spec.edgeHighlightAlpha * 0.35),
            spec.edgeReflectionColor
          ],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassEdgePainter old) =>
      old.borderRadius != borderRadius ||
      old.spec != spec ||
      old.isDark != isDark ||
      old.outlineColor != outlineColor;
}

/// 液态玻璃表面。API 向后兼容：新增参数全部可选。
class GlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;

  /// 强制指定档位（预览/测试用）；为空时跟随设置。
  final GlassMode? mode;

  /// 底色色调；为空时按明暗主题取令牌玻璃色。
  final Color? tint;

  final List<BoxShadow>? boxShadow;

  /// 所压底图类型（动态 tint 预设）。
  final GlassBackdrop backdrop;

  /// 滚动浓度 0–1：顶栏滚动后加浓。
  final double density;

  /// 底图亮度 0–1（可选连续微调）。
  final double? backdropLuminance;

  /// 按压强调 0–1：镜面带与边缘高光增强。
  final double emphasis;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.padding,
    this.mode,
    this.tint,
    this.boxShadow,
    this.backdrop = GlassBackdrop.plain,
    this.density = 0,
    this.backdropLuminance,
    this.emphasis = 0,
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
    final spec = GlassSpec.resolve(
      mode: glassMode,
      tokens: t,
      backdrop: backdrop,
      density: density,
      backdropLuminance: backdropLuminance,
      emphasis: emphasis,
      tint: tint,
    );

    final surface = CustomPaint(
      foregroundPainter: _GlassEdgePainter(
        borderRadius: borderRadius,
        spec: spec,
        isDark: t.isDark,
        outlineColor: t.outlineSoft,
      ),
      child: Container(
        padding: padding,
        // ShapeDecoration + squircle：渐变与阴影形状与裁剪一致，
        // 避免圆弧阴影在连续曲率圆角外露出毛边。
        decoration: ShapeDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [spec.topColor, spec.bottomColor],
          ),
          shape: ContinuousRectangleBorder(borderRadius: borderRadius),
          shadows: boxShadow ??
              [
                BoxShadow(
                  color: t.shadow.withValues(alpha: t.isDark ? 0.35 : 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
        ),
        child: Stack(
          children: [
            // 顶部镜面高光带：柔和渐变带（非 1px 线），左上斜向衰减。
            if (!spec.isOpaque)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 30,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      // 垂直衰减到底部 alpha=0，避免带底硬边；
                      // 方向性由边缘亮线渐变承担。
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: spec.specularAlpha),
                          Colors.white
                              .withValues(alpha: spec.specularAlpha * 0.4),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.55, 1],
                      ),
                    ),
                  ),
                ),
              ),
            child,
          ],
        ),
      ),
    );

    if (spec.isOpaque) {
      return RepaintBoundary(
        child: ClipPath(
          clipper: _SquircleClipper(borderRadius),
          child: surface,
        ),
      );
    }

    // 模糊之上叠饱和度/亮度矩阵，模拟玻璃对背景色彩的折射提亮；
    // 先模糊后调色。grouped：同组共享 backdrop 采样。
    final filter = ImageFilter.compose(
      outer: ColorFilter.matrix(
          glassColorMatrix(spec.saturation, spec.brightness)),
      inner: ImageFilter.blur(sigmaX: spec.blur, sigmaY: spec.blur),
    );

    return RepaintBoundary(
      child: ClipPath(
        clipper: _SquircleClipper(borderRadius),
        child: BackdropFilter.grouped(filter: filter, child: surface),
      ),
    );
  }
}

/// 玻璃圆形图标按钮（地图浮动控件等导航层小控件），带按压形变+高光。
class GlassIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? iconColor;
  final String? tooltip;
  final GlassBackdrop backdrop;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.iconColor,
    this.tooltip,
    this.backdrop = GlassBackdrop.map,
  });

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        // 禁用动画时无形变，仅高光瞬时切换（emphasis 不做过渡）。
        scale: _pressed && !disableAnimations ? 0.92 : 1,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: GlassSurface(
          borderRadius: BorderRadius.circular(widget.size / 2),
          backdrop: widget.backdrop,
          emphasis: _pressed ? 1 : 0,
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

/// 液态玻璃悬浮底栏：选中胶囊弹性滑动（elasticOut 轻微过冲）。
/// [centerGapWidth] 为中间凸起按钮预留的空位（在第 1、2 个 Tab 之间）。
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
    this.height = 80,
    this.centerGapWidth = 80,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return GlassSurface(
      borderRadius: BorderRadius.circular(28),
      backdrop: GlassBackdrop.map,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotWidth =
                (constraints.maxWidth - centerGapWidth) / tabs.length;
            double slotLeft(int i) =>
                i * slotWidth + (i >= 1 ? centerGapWidth : 0);
            final capsuleWidth = math.min(88.0, slotWidth - 8);
            const capsuleHeight = 56.0;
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
                      color: t.primaryContainer
                          .withValues(alpha: t.isDark ? 0.85 : 0.75),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white
                            .withValues(alpha: t.isDark ? 0.18 : 0.65),
                      ),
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
                size: 24,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              style: DefaultTextStyle.of(context).style.merge(TextStyle(
                    fontSize: isSelected ? 12 : 11,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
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

/// 玻璃对话框（浮层层）：density .5 保证正文可读。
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
        borderRadius: BorderRadius.circular(28),
        density: 0.5,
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

/// 玻璃底部弹窗（浮层层）：悬浮玻璃面 + 拖拽柄，density .45。
Future<T?> showGlassModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  double density = 0.45,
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
        borderRadius: BorderRadius.circular(28),
        density: density,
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
