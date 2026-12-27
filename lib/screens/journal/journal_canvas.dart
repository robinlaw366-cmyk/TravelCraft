import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../models/journal_book.dart';
import '../../services/photo_vault.dart';
import '../../theme/app_tokens.dart';
import '../../theme/paper_tokens.dart';
import '../../utils/money_mask.dart';

Color paperColor(BuildContext context, JournalBookStyle style) {
  final p = context.paper;
  if (p.isDark) return p.paperCard;
  return switch (style) {
    JournalBookStyle.collage => p.paperCard,
    JournalBookStyle.magazine => const Color(0xFFFDFBF5),
    JournalBookStyle.sticker => const Color(0xFFFFF6EC),
  };
}

/// 生成风景占位（无真照片时）：山/海/日/树程序化绘制，
/// 封面与最近页拍立得必有图，不留灰块与图标脸。
class GeneratedLandscape extends StatelessWidget {
  final int seed;
  const GeneratedLandscape({super.key, this.seed = 0});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _LandscapePainter(seed), size: Size.infinite);
}

class _LandscapePainter extends CustomPainter {
  final int seed;
  const _LandscapePainter(this.seed);
  @override
  void paint(Canvas canvas, Size size) {
    final skies = [
      [const Color(0xFFBFD9EA), const Color(0xFFF6E3C2)],
      [const Color(0xFFCFE3D2), const Color(0xFFF9E7C8)],
      [const Color(0xFFF3CFC0), const Color(0xFFFBE8C8)],
      [const Color(0xFFD8DDF0), const Color(0xFFF6D8B8)],
    ];
    final sky = skies[seed.abs() % skies.length];
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
                  colors: sky,
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter)
              .createShader(Offset.zero & size));
    // 太阳
    canvas.drawCircle(
        Offset(size.width * (0.68 + (seed % 3) * 0.06), size.height * 0.30),
        size.width * 0.10,
        Paint()..color = const Color(0xFFF2C879));
    // 远山与近山
    void ridge(double base, double amp, Color color, double phase) {
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += size.width / 8) {
        final y = size.height * base -
            amp * (0.5 + 0.5 * math.sin(x / size.width * 6.28 + phase));
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.close();
      canvas.drawPath(path, Paint()..color = color);
    }

    ridge(0.72, size.height * 0.20, const Color(0xFF8FAE94), seed * 1.3);
    ridge(0.86, size.height * 0.16, const Color(0xFF5E8266), seed * 2.1 + 1);
    // 水面/草地高光线
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 1.4;
    for (var i = 0; i < 3; i++) {
      final y = size.height * (0.88 + i * 0.045);
      canvas.drawLine(Offset(size.width * 0.14, y),
          Offset(size.width * (0.44 + i * 0.1), y), line);
    }
  }

  @override
  bool shouldRepaint(_LandscapePainter old) => old.seed != seed;
}

/// 一页画布：元素按归一化坐标渲染，编辑态可自由拖拽/缩放/旋转。
class JournalCanvas extends StatelessWidget {
  final JournalPage page;
  final JournalBookStyle style;
  final bool editing;
  final String? selectedId;
  final bool snapEnabled;
  final bool desensitized;
  final void Function(String id)? onSelect;
  final void Function(CanvasElement element)? onChanged;
  final VoidCallback? onGestureStart;
  final VoidCallback? onGestureEnd;
  // B 中简化统一手势：双击=主编辑、长按=更多、点空白=取消选中。
  final void Function(CanvasElement element)? onDoubleTapElement;
  final void Function(CanvasElement element)? onLongPressElement;
  final VoidCallback? onTapBlank;

  const JournalCanvas({
    super.key,
    required this.page,
    required this.style,
    this.editing = false,
    this.selectedId,
    this.snapEnabled = true,
    this.desensitized = false,
    this.onSelect,
    this.onChanged,
    this.onGestureStart,
    this.onGestureEnd,
    this.onDoubleTapElement,
    this.onLongPressElement,
    this.onTapBlank,
  });

  @override
  Widget build(BuildContext context) {
    final sorted = [...page.elements]..sort((a, b) => a.z.compareTo(b.z));
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: Container(
        decoration: BoxDecoration(
          color: paperColor(context, style),
          borderRadius: BorderRadius.circular(PaperRadius.card),
          border: Border.all(color: context.paper.hairlineWarm, width: 0.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            return Stack(
              children: [
                if (editing)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onTapBlank,
                    ),
                  ),
                // 编辑器纸面：点阵与吸附同格（18px），杂志风只留页边框。
                if (style != JournalBookStyle.magazine)
                  Positioned.fill(
                      child: CustomPaint(
                          painter: _DotPainter(
                              color: context.paper.hairlineWarm
                                  .withValues(alpha: 0.55)))),
                if (editing)
                  Positioned.fill(
                      child: CustomPaint(
                          painter: _GuidePainter(
                              color: context.paper.terracotta
                                  .withValues(alpha: 0.45)))),
                // 无照片页也有图：生成风景垫底，元素在其上编排。
                if (!sorted.any((e) => e.type == CanvasElementType.photo) &&
                    sorted.length <= 3)
                  Positioned(
                    left: w * 0.08,
                    top: h * 0.06,
                    width: w * 0.84,
                    height: h * 0.40,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(PaperRadius.polaroid),
                      child: GeneratedLandscape(seed: page.id.hashCode),
                    ),
                  ),
                for (final e in sorted)
                  if (!(desensitized &&
                      (e.type == CanvasElementType.ticket ||
                          hasMoneyContent(e.content))))
                    _ElementView(
                      element: e,
                      pageWidth: w,
                      pageHeight: h,
                      style: style,
                      editing: editing,
                      selected: e.id == selectedId,
                      snapEnabled: snapEnabled,
                      onSelect: onSelect,
                      onChanged: onChanged,
                      onGestureStart: onGestureStart,
                      onGestureEnd: onGestureEnd,
                      onDoubleTapElement: onDoubleTapElement,
                      onLongPressElement: onLongPressElement,
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  final Color color;
  const _DotPainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = CollageGrammar.dotGrid;
        x < size.width;
        x += CollageGrammar.dotGrid) {
      for (var y = CollageGrammar.dotGrid;
          y < size.height;
          y += CollageGrammar.dotGrid) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.color != color;
}

/// 编辑参考线：中心线 + 安全边距，短虚线不吵。
class _GuidePainter extends CustomPainter {
  final Color color;
  const _GuidePainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    void dashed(Offset a, Offset b) {
      final total = (b - a).distance;
      final dir = (b - a) / total;
      for (var d = 0.0; d < total; d += 10) {
        canvas.drawLine(a + dir * d, a + dir * math.min(d + 5, total), paint);
      }
    }

    dashed(Offset(size.width / 2, 8), Offset(size.width / 2, size.height - 8));
    dashed(Offset(8, size.height / 2), Offset(size.width - 8, size.height / 2));
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(14, 14, size.width - 28, size.height - 28),
            const Radius.circular(6)),
        paint..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_GuidePainter old) => old.color != color;
}

class _ElementView extends StatefulWidget {
  final CanvasElement element;
  final double pageWidth, pageHeight;
  final JournalBookStyle style;
  final bool editing, selected, snapEnabled;
  final void Function(String id)? onSelect;
  final void Function(CanvasElement element)? onChanged;
  final VoidCallback? onGestureStart;
  final VoidCallback? onGestureEnd;
  final void Function(CanvasElement element)? onDoubleTapElement;
  final void Function(CanvasElement element)? onLongPressElement;

  const _ElementView({
    required this.element,
    required this.pageWidth,
    required this.pageHeight,
    required this.style,
    required this.editing,
    required this.selected,
    required this.snapEnabled,
    this.onSelect,
    this.onChanged,
    this.onGestureStart,
    this.onGestureEnd,
    this.onDoubleTapElement,
    this.onLongPressElement,
  });

  @override
  State<_ElementView> createState() => _ElementViewState();
}

class _ElementViewState extends State<_ElementView> {
  CanvasElement? _start;
  Offset _focalStart = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final e = widget.element;
    final width = e.width * widget.pageWidth * e.scale;
    final child = Transform.rotate(
      angle: e.rotation,
      child: Container(
        width: width,
        decoration: widget.selected && widget.editing
            ? BoxDecoration(
                border: Border.all(color: context.paper.terracotta, width: 1.2),
                borderRadius: BorderRadius.circular(PaperRadius.tag),
              )
            : null,
        padding: const EdgeInsets.all(2),
        child: Stack(clipBehavior: Clip.none, children: [
          _content(context, e, width),
          if (widget.selected && widget.editing)
            for (final pos in const [
              Alignment.topLeft,
              Alignment.topRight,
              Alignment.bottomLeft,
              Alignment.bottomRight,
            ])
              Positioned.fill(
                child: Align(
                  alignment: pos,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: context.paper.paperCard,
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: context.paper.terracotta, width: 1.4),
                    ),
                  ),
                ),
              ),
        ]),
      ),
    );
    // 坐标真话：x/y 都是元素中心。纵向用 FractionalTranslation
    // 按真实高度居中，不按类型猜系数——同 y 的元素视觉中心对齐。
    return Positioned(
      left: e.x * widget.pageWidth - width / 2,
      top: e.y * widget.pageHeight,
      child: FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: widget.editing
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onSelect?.call(e.id),
                onDoubleTap: () {
                  widget.onSelect?.call(e.id);
                  widget.onDoubleTapElement?.call(e);
                },
                onLongPress: () {
                  widget.onSelect?.call(e.id);
                  widget.onLongPressElement?.call(e);
                },
                onScaleStart: (d) {
                  _start = e;
                  _focalStart = d.focalPoint;
                  widget.onSelect?.call(e.id);
                  widget.onGestureStart?.call();
                },
                onScaleUpdate: (d) {
                  final s = _start;
                  if (s == null) return;
                  var nx = s.x +
                      (d.focalPoint.dx - _focalStart.dx) / widget.pageWidth;
                  var ny = s.y +
                      (d.focalPoint.dy - _focalStart.dy) / widget.pageHeight;
                  if (widget.snapEnabled) {
                    // 吸附与纸面点阵同格（18px）：中心吸到点上，
                    // 纵横按各自边长换算，阈值约 4px 轻吸不抢手。
                    nx = snapValue(nx,
                        grid: CollageGrammar.dotGrid / widget.pageWidth,
                        threshold: 4 / widget.pageWidth);
                    ny = snapValue(ny,
                        grid: CollageGrammar.dotGrid / widget.pageHeight,
                        threshold: 4 / widget.pageHeight);
                  }
                  widget.onChanged?.call(s.copyWith(
                    x: nx.clamp(0.05, 0.95),
                    y: ny.clamp(0.05, 0.95),
                    scale: (s.scale * d.scale).clamp(0.4, 2.6),
                    rotation: s.rotation + d.rotation,
                  ));
                },
                onScaleEnd: (_) {
                  _start = null;
                  widget.onGestureEnd?.call();
                },
                child: child,
              )
            : child,
      ),
    );
  }

  Widget _content(BuildContext context, CanvasElement e, double width) {
    final t = context.tokens;
    switch (e.type) {
      case CanvasElementType.photo:
        // 不在 build 里同步查文件：解码限宽，失败走生成风景兜底。
        // 拍立得：白边+宽注脚；真照片优先，无图生成风景必有图。
        return Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 20),
          decoration: BoxDecoration(
            color: context.paper.polaroid,
            borderRadius: BorderRadius.circular(PaperRadius.polaroid),
            border: Border.all(color: context.paper.hairlineWarm, width: 0.8),
          ),
          child: SizedBox(
            height: width * 0.66,
            child: e.content.isEmpty
                ? GeneratedLandscape(seed: e.colorSeed + e.id.hashCode)
                : Image.file(File(PhotoVault.resolveDisplay(e.content)),
                    fit: BoxFit.cover,
                    cacheWidth: 720,
                    errorBuilder: (_, __, ___) =>
                        GeneratedLandscape(seed: e.colorSeed + e.id.hashCode)),
          ),
        );
      case CanvasElementType.text:
        return Text(
          e.content,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: math.max(11, widget.pageWidth * 0.055),
            fontWeight: FontWeight.w600,
            color: context.paper.inkWarm,
            height: 1.25,
          ),
        );
      case CanvasElementType.tag:
        final p = context.paper;
        return Container(
          padding: const EdgeInsets.fromLTRB(6, 5, 9, 5),
          decoration: BoxDecoration(
            color: p.paperCard,
            borderRadius: BorderRadius.circular(PaperRadius.tag),
            border: Border.all(color: p.hairlineWarm, width: 0.8),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 7, height: 7, color: p.tagBlock(e.colorSeed)),
              const SizedBox(width: 5),
              Text(e.content,
                  maxLines: 1,
                  style: TextStyle(
                      color: p.inkWarm,
                      fontWeight: FontWeight.w600,
                      fontSize: 14)),
            ]),
          ),
        );
      case CanvasElementType.sticker:
        final icon = switch (e.content) {
          'heart' || '♥' => CupertinoIcons.heart_fill,
          'flower' || '✿' => CupertinoIcons.sparkles,
          'sun' => CupertinoIcons.sun_max_fill,
          'moon' => CupertinoIcons.moon_fill,
          _ => CupertinoIcons.star_fill,
        };
        return Icon(icon, size: width * 0.52, color: context.paper.terracotta);
      case CanvasElementType.ticket:
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.paper.paperCard,
            borderRadius: BorderRadius.circular(PaperRadius.tag),
            border: Border.all(color: context.paper.hairlineWarm, width: 0.8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.ticket,
                size: 18, color: context.paper.terracotta),
            const SizedBox(width: 6),
            Flexible(
                child: Text(e.content,
                    style: TextStyle(color: context.paper.inkWarm))),
            const SizedBox(width: 6),
            // 副券打孔虚线感：竖虚线分隔
            SizedBox(
              height: 26,
              child: CustomPaint(
                  painter: _GuidePainter(color: context.paper.hairlineWarm),
                  size: const Size(1, 26)),
            ),
          ]),
        );
      case CanvasElementType.mapCard:
        return Container(
          height: width * 0.55,
          decoration: BoxDecoration(
            color: t.mapLand,
            borderRadius: BorderRadius.circular(PaperRadius.tag),
            border: Border.all(color: context.paper.hairlineWarm, width: 1.2),
          ),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.placemark_fill,
                color: context.paper.vermilion, size: 26),
            Text(e.content,
                style: TextStyle(color: t.ink, fontWeight: FontWeight.w600)),
          ]),
        );
      case CanvasElementType.weather:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: context.paper.paperCard.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(PaperRadius.tag),
            border: Border.all(color: context.paper.terracotta, width: 1),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(CupertinoIcons.sun_max,
                  size: 16, color: context.paper.terracotta),
              const SizedBox(width: 5),
              Text(e.content,
                  maxLines: 1,
                  style: TextStyle(
                      color: context.paper.inkWarm,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        );
    }
  }
}
