import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../models/journal_book.dart';
import '../../theme/app_tokens.dart';

const _seedColors = [
  Color(0xFFBFE3D0),
  Color(0xFFF6D8B8),
  Color(0xFFBFD9EA),
  Color(0xFFF3C6C6),
  Color(0xFFE4D7F5),
  Color(0xFFF9E7A8),
];

Color paperColor(BuildContext context, JournalBookStyle style) {
  final t = context.tokens;
  if (t.isDark) return t.card;
  return switch (style) {
    JournalBookStyle.collage => const Color(0xFFFBF6EC),
    JournalBookStyle.magazine => const Color(0xFFFFFFFF),
    JournalBookStyle.sticker => const Color(0xFFFFF3F6),
  };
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
  });

  @override
  Widget build(BuildContext context) {
    final sorted = [...page.elements]..sort((a, b) => a.z.compareTo(b.z));
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: Container(
        decoration: BoxDecoration(
          color: paperColor(context, style),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.tokens.outlineSoft),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            return Stack(
              children: [
                if (style == JournalBookStyle.collage)
                  Positioned.fill(child: CustomPaint(painter: _DotPainter())),
                for (final e in sorted)
                  if (!(desensitized && e.type == CanvasElementType.ticket))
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
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFE7DCC8);
    for (var x = 14.0; x < size.width; x += 22) {
      for (var y = 14.0; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ElementView extends StatefulWidget {
  final CanvasElement element;
  final double pageWidth, pageHeight;
  final JournalBookStyle style;
  final bool editing, selected, snapEnabled;
  final void Function(String id)? onSelect;
  final void Function(CanvasElement element)? onChanged;
  final VoidCallback? onGestureStart;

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
                border: Border.all(color: context.tokens.primary, width: 1.6),
                borderRadius: BorderRadius.circular(10),
              )
            : null,
        padding: const EdgeInsets.all(2),
        child: _content(context, e, width),
      ),
    );
    return Positioned(
      left: e.x * widget.pageWidth - width / 2,
      top: e.y * widget.pageHeight -
          width *
              switch (e.type) {
                CanvasElementType.photo => 0.36,
                CanvasElementType.mapCard => 0.28,
                CanvasElementType.sticker => 0.25,
                _ => 0.09,
              },
      child: widget.editing
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onSelect?.call(e.id),
              onScaleStart: (d) {
                _start = e;
                _focalStart = d.focalPoint;
                widget.onSelect?.call(e.id);
                widget.onGestureStart?.call();
              },
              onScaleUpdate: (d) {
                final s = _start;
                if (s == null) return;
                var nx =
                    s.x + (d.focalPoint.dx - _focalStart.dx) / widget.pageWidth;
                var ny = s.y +
                    (d.focalPoint.dy - _focalStart.dy) / widget.pageHeight;
                if (widget.snapEnabled) {
                  nx = snapValue(nx);
                  ny = snapValue(ny);
                }
                widget.onChanged?.call(s.copyWith(
                  x: nx.clamp(0.05, 0.95),
                  y: ny.clamp(0.05, 0.95),
                  scale: (s.scale * d.scale).clamp(0.4, 2.6),
                  rotation: s.rotation + d.rotation,
                ));
              },
              child: child,
            )
          : child,
    );
  }

  Widget _content(BuildContext context, CanvasElement e, double width) {
    final t = context.tokens;
    switch (e.type) {
      case CanvasElementType.photo:
        final hasFile = e.content.isNotEmpty && File(e.content).existsSync();
        return Container(
          height: width * 0.72,
          decoration: BoxDecoration(
            color: _seedColors[e.colorSeed % _seedColors.length],
            borderRadius: BorderRadius.circular(
                widget.style == JournalBookStyle.magazine ? 4 : 12),
            border: Border.all(color: Colors.white, width: 5),
            image: hasFile
                ? DecorationImage(
                    image: FileImage(File(e.content)), fit: BoxFit.cover)
                : null,
          ),
          alignment: Alignment.center,
          child: hasFile
              ? null
              : Icon(CupertinoIcons.photo,
                  size: width * 0.22, color: t.inkSecondary),
        );
      case CanvasElementType.text:
        return Text(
          e.content,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: math.max(11, widget.pageWidth * 0.055),
            fontWeight: FontWeight.w600,
            color: t.ink,
            height: 1.25,
          ),
        );
      case CanvasElementType.tag:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: t.buttonTintStrong,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: t.buttonBorder),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('#${e.content}',
                maxLines: 1,
                style: TextStyle(
                    color: t.buttonForeground,
                    fontWeight: FontWeight.w700,
                    fontSize: 14)),
          ),
        );
      case CanvasElementType.sticker:
        return Text(e.content,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: width * 0.5, color: t.accent));
      case CanvasElementType.ticket:
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: t.cardAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: t.outlineSoft),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.ticket, size: 18, color: t.accent),
            const SizedBox(width: 6),
            Flexible(child: Text(e.content, style: TextStyle(color: t.ink))),
          ]),
        );
      case CanvasElementType.mapCard:
        return Container(
          height: width * 0.55,
          decoration: BoxDecoration(
            color: t.mapLand,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.placemark_fill, color: t.accent, size: 26),
            Text(e.content,
                style: TextStyle(color: t.ink, fontWeight: FontWeight.w600)),
          ]),
        );
      case CanvasElementType.weather:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: t.warningContainer,
            borderRadius: BorderRadius.circular(999),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(CupertinoIcons.sun_max, size: 16, color: t.warningInk),
              const SizedBox(width: 5),
              Text(e.content,
                  maxLines: 1,
                  style: TextStyle(
                      color: t.warningInk, fontWeight: FontWeight.w600)),
            ]),
          ),
        );
    }
  }
}
