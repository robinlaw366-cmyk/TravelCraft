// lib/widgets/ui_v2/feature/hand_drawn/doodle_corner.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../theme/design_tokens.dart';

/// Corner position for decoration
enum DoodleCornerPosition {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
}

/// Decoration style
enum DoodleCornerStyle {
  flower, // 小花
  star, // 星星
  cloud, // 云朵
  leaf, // 叶子
  spiral, // 螺旋
}

/// DoodleCorner - 角落装饰
///
/// Adds hand-drawn decorative elements to card corners.
/// Use with Stack and Positioned to place decorations.
class DoodleCorner extends StatelessWidget {
  final DoodleCornerPosition position;
  final DoodleCornerStyle style;
  final Color color;
  final double size;

  const DoodleCorner({
    super.key,
    required this.position,
    this.style = DoodleCornerStyle.flower,
    this.color = DesignTokens.forestGreen,
    this.size = 32.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DoodleCornerPainter(
          position: position,
          style: style,
          color: color,
        ),
      ),
    );
  }
}

class _DoodleCornerPainter extends CustomPainter {
  final DoodleCornerPosition position;
  final DoodleCornerStyle style;
  final Color color;

  _DoodleCornerPainter({
    required this.position,
    required this.style,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Calculate center based on position
    final center = _getCenter(size);

    switch (style) {
      case DoodleCornerStyle.flower:
        _drawFlower(canvas, fillPaint, center, size.width / 3);
        break;
      case DoodleCornerStyle.star:
        _drawStar(canvas, fillPaint, center, size.width / 3);
        break;
      case DoodleCornerStyle.cloud:
        _drawCloud(canvas, paint, center, size.width / 4);
        break;
      case DoodleCornerStyle.leaf:
        _drawLeaf(canvas, fillPaint, center, size.width / 2.5);
        break;
      case DoodleCornerStyle.spiral:
        _drawSpiral(canvas, paint, center, size.width / 3);
        break;
    }
  }

  Offset _getCenter(Size size) {
    switch (position) {
      case DoodleCornerPosition.topLeft:
        return Offset(size.width * 0.6, size.height * 0.6);
      case DoodleCornerPosition.topRight:
        return Offset(size.width * 0.4, size.height * 0.6);
      case DoodleCornerPosition.bottomLeft:
        return Offset(size.width * 0.6, size.height * 0.4);
      case DoodleCornerPosition.bottomRight:
        return Offset(size.width * 0.4, size.height * 0.4);
    }
  }

  void _drawFlower(
      Canvas canvas, Paint paint, Offset center, double petalRadius) {
    final petals = 5;

    for (int i = 0; i < petals; i++) {
      final angle = (i * 2 * 3.14159 / petals);
      final petalCenter = Offset(
        center.dx + petalRadius * 0.6 * _cos(angle),
        center.dy + petalRadius * 0.6 * _sin(angle),
      );
      canvas.drawCircle(petalCenter, petalRadius * 0.45, paint);
    }

    // Center
    canvas.drawCircle(
        center, petalRadius * 0.2, paint..color = color.withValues(alpha: 0.7));
  }

  void _drawStar(Canvas canvas, Paint paint, Offset center, double radius) {
    final path = Path();
    final points = 5;
    final innerRadius = radius * 0.4;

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

    canvas.drawPath(path, paint);
  }

  void _drawCloud(Canvas canvas, Paint paint, Offset center, double radius) {
    // Draw overlapping circles for cloud effect
    final positions = [
      Offset(center.dx - radius, center.dy),
      Offset(center.dx, center.dy - radius * 0.3),
      Offset(center.dx + radius, center.dy),
      Offset(center.dx - radius * 0.5, center.dy + radius * 0.3),
      Offset(center.dx + radius * 0.5, center.dy + radius * 0.3),
    ];

    for (final pos in positions) {
      canvas.drawCircle(pos, radius * 0.7, paint..style = PaintingStyle.fill);
    }
  }

  void _drawLeaf(Canvas canvas, Paint paint, Offset center, double size) {
    final path = Path();

    // Leaf shape
    path.moveTo(center.dx, center.dy - size);
    path.quadraticBezierTo(
      center.dx + size * 1.2,
      center.dy,
      center.dx,
      center.dy + size * 0.6,
    );
    path.quadraticBezierTo(
      center.dx - size * 1.2,
      center.dy,
      center.dx,
      center.dy - size,
    );

    canvas.drawPath(path, paint);

    // Vein
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 1.0;
    canvas.drawLine(
      Offset(center.dx, center.dy - size * 0.8),
      Offset(center.dx, center.dy + size * 0.4),
      paint,
    );
  }

  void _drawSpiral(Canvas canvas, Paint paint, Offset center, double radius) {
    final path = Path();
    final turns = 2.5;
    final points = 50;

    path.moveTo(center.dx, center.dy);

    for (int i = 0; i <= points; i++) {
      final t = i / points;
      final angle = turns * 2 * 3.14159 * t;
      final r = radius * t;
      final x = center.dx + r * _cos(angle);
      final y = center.dy + r * _sin(angle);
      path.lineTo(x, y);
    }

    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 2.0;
    canvas.drawPath(path, paint);
  }

  double _cos(double angle) => math.cos(angle);
  double _sin(double angle) => math.sin(angle);

  @override
  bool shouldRepaint(covariant _DoodleCornerPainter oldDelegate) {
    return position != oldDelegate.position ||
        style != oldDelegate.style ||
        color != oldDelegate.color;
  }
}

/// Helper widget to add corner decorations to any child
class DoodleCornerDecorator extends StatelessWidget {
  final Widget child;
  final bool showTopLeft;
  final bool showTopRight;
  final bool showBottomLeft;
  final bool showBottomRight;
  final DoodleCornerStyle style;
  final Color color;
  final double cornerSize;

  const DoodleCornerDecorator({
    super.key,
    required this.child,
    this.showTopLeft = false,
    this.showTopRight = false,
    this.showBottomLeft = false,
    this.showBottomRight = false,
    this.style = DoodleCornerStyle.flower,
    this.color = DesignTokens.forestGreen,
    this.cornerSize = 24.0,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (showTopLeft)
          Positioned(
            top: -cornerSize * 0.3,
            left: -cornerSize * 0.3,
            child: DoodleCorner(
              position: DoodleCornerPosition.topLeft,
              style: style,
              color: color,
              size: cornerSize,
            ),
          ),
        if (showTopRight)
          Positioned(
            top: -cornerSize * 0.3,
            right: -cornerSize * 0.3,
            child: DoodleCorner(
              position: DoodleCornerPosition.topRight,
              style: style,
              color: color,
              size: cornerSize,
            ),
          ),
        if (showBottomLeft)
          Positioned(
            bottom: -cornerSize * 0.3,
            left: -cornerSize * 0.3,
            child: DoodleCorner(
              position: DoodleCornerPosition.bottomLeft,
              style: style,
              color: color,
              size: cornerSize,
            ),
          ),
        if (showBottomRight)
          Positioned(
            bottom: -cornerSize * 0.3,
            right: -cornerSize * 0.3,
            child: DoodleCorner(
              position: DoodleCornerPosition.bottomRight,
              style: style,
              color: color,
              size: cornerSize,
            ),
          ),
      ],
    );
  }
}
