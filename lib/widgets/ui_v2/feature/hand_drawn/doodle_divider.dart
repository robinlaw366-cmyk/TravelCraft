// lib/widgets/ui_v2/feature/hand_drawn/doodle_divider.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../theme/design_tokens.dart';

/// Decorative icon for divider
enum DividerDecoration {
  none, // 无装饰
  star, // 星星
  flower, // 小花
  heart, // 爱心
  leaf, // 叶子
}

/// DoodleDivider - 手绘分隔线
///
/// A horizontal divider with optional decorative icon.
/// Adds visual break between content sections.
class DoodleDivider extends StatelessWidget {
  final Color color;
  final double thickness;
  final double indent;
  final double endIndent;
  final DividerDecoration decoration;
  final double decorationSize;

  const DoodleDivider({
    super.key,
    this.color = DesignTokens.textSecondary,
    this.thickness = 1.5,
    this.indent = 0,
    this.endIndent = 0,
    this.decoration = DividerDecoration.none,
    this.decorationSize = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    if (decoration == DividerDecoration.none) {
      return _buildSimpleDivider();
    }

    return Row(
      children: [
        Expanded(
          child: _buildLine(indent),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          child: _buildDecoration(),
        ),
        Expanded(
          child: _buildLine(endIndent),
        ),
      ],
    );
  }

  Widget _buildSimpleDivider() {
    return Container(
      height: thickness,
      margin: EdgeInsetsDirectional.only(
        start: indent,
        end: endIndent,
      ),
      child: CustomPaint(
        painter: _WavyLinePainter(
          color: color,
          thickness: thickness,
        ),
      ),
    );
  }

  Widget _buildLine(double leftIndent) {
    return Container(
      height: thickness,
      margin: EdgeInsetsDirectional.only(start: leftIndent),
      child: CustomPaint(
        painter: _WavyLinePainter(
          color: color,
          thickness: thickness,
        ),
      ),
    );
  }

  Widget _buildDecoration() {
    return SizedBox(
      width: decorationSize,
      height: decorationSize,
      child: CustomPaint(
        painter: _DecorationPainter(
          color: color,
          decoration: decoration,
        ),
      ),
    );
  }
}

class _WavyLinePainter extends CustomPainter {
  final Color color;
  final double thickness;

  _WavyLinePainter({
    required this.color,
    required this.thickness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final waveHeight = 1.5;

    path.moveTo(0, size.height / 2);

    for (double x = 0; x < size.width; x += 8) {
      final y = size.height / 2 + (x % 16 < 8 ? waveHeight : -waveHeight);
      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WavyLinePainter oldDelegate) {
    return color != oldDelegate.color || thickness != oldDelegate.thickness;
  }
}

class _DecorationPainter extends CustomPainter {
  final Color color;
  final DividerDecoration decoration;

  _DecorationPainter({
    required this.color,
    required this.decoration,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);

    switch (decoration) {
      case DividerDecoration.star:
        _drawStar(canvas, paint, center, size.width / 2 - 2);
        break;
      case DividerDecoration.flower:
        _drawFlower(canvas, paint, center, size.width / 3);
        break;
      case DividerDecoration.heart:
        _drawHeart(canvas, paint, center, size.width / 3);
        break;
      case DividerDecoration.leaf:
        _drawLeaf(canvas, paint, center, size.width / 2 - 2);
        break;
      case DividerDecoration.none:
        break;
    }
  }

  void _drawStar(Canvas canvas, Paint paint, Offset center, double radius) {
    final path = Path();
    final points = 5;
    final innerRadius = radius * 0.5;

    for (int i = 0; i < points * 2; i++) {
      final r = i.isEven ? radius : innerRadius;
      final angle = (i * 3.14159 / points) - 3.14159 / 2;
      final x = center.dx + r * _cos(angle);
      final y = center.dy + r * _sin(angle);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawPath(path, paint..style = PaintingStyle.fill);
  }

  void _drawFlower(
      Canvas canvas, Paint paint, Offset center, double petalRadius) {
    final petals = 5;

    for (int i = 0; i < petals; i++) {
      final angle = (i * 2 * 3.14159 / petals);
      final petalCenter = Offset(
        center.dx + petalRadius * 0.5 * _cos(angle),
        center.dy + petalRadius * 0.5 * _sin(angle),
      );
      canvas.drawCircle(
          petalCenter, petalRadius * 0.5, paint..style = PaintingStyle.fill);
    }

    // Center
    paint.color = paint.color.withValues(alpha: paint.color.a * 0.5);
    canvas.drawCircle(center, petalRadius * 0.25, paint);
  }

  void _drawHeart(Canvas canvas, Paint paint, Offset center, double size) {
    final path = Path();

    path.moveTo(center.dx, center.dy + size * 0.3);
    path.cubicTo(
      center.dx - size,
      center.dy - size * 0.5,
      center.dx - size * 0.5,
      center.dy - size,
      center.dx,
      center.dy - size * 0.3,
    );
    path.cubicTo(
      center.dx + size * 0.5,
      center.dy - size,
      center.dx + size,
      center.dy - size * 0.5,
      center.dx,
      center.dy + size * 0.3,
    );

    canvas.drawPath(path, paint..style = PaintingStyle.fill);
  }

  void _drawLeaf(Canvas canvas, Paint paint, Offset center, double size) {
    final path = Path();

    // Leaf shape
    path.moveTo(center.dx, center.dy - size);
    path.quadraticBezierTo(
      center.dx + size,
      center.dy - size * 0.3,
      center.dx,
      center.dy + size,
    );
    path.quadraticBezierTo(
      center.dx - size,
      center.dy - size * 0.3,
      center.dx,
      center.dy - size,
    );

    canvas.drawPath(path, paint..style = PaintingStyle.fill);

    // Stem
    canvas.drawLine(
      Offset(center.dx, center.dy - size),
      Offset(center.dx, center.dy + size),
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  double _cos(double angle) => math.cos(angle);
  double _sin(double angle) => math.sin(angle);

  @override
  bool shouldRepaint(covariant _DecorationPainter oldDelegate) {
    return color != oldDelegate.color || decoration != oldDelegate.decoration;
  }
}
