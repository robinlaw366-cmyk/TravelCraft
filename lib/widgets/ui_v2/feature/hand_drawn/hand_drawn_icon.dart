// lib/widgets/ui_v2/feature/hand_drawn/hand_drawn_icon.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Hand-drawn style icon base
///
/// All hand-drawn icons use CustomPainter for a sketchy, organic look.
/// Each icon has slight imperfections to give a hand-crafted feel.
///
/// Performance: Uses RepaintBoundary to isolate repaints.
abstract class HandDrawnIcon extends StatelessWidget {
  final Color color;
  final double size;
  final double strokeWidth;

  const HandDrawnIcon({
    super.key,
    required this.color,
    this.size = 24.0,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: createPainter(),
        ),
      ),
    );
  }

  CustomPainter createPainter();
}

/// Utility class for hand-drawn effect helpers
class HandDrawnUtils {
  /// Adds slight random variation to make lines look hand-drawn
  static double jitter(double value, double amount) {
    return value + (value * amount * 0.1);
  }

  /// Creates a hand-drawn style path with slight wobble
  static Path wobblyLine(Offset start, Offset end, double wobble) {
    final path = Path();
    path.moveTo(start.dx, start.dy);

    // Add subtle curve for hand-drawn effect
    final midX = (start.dx + end.dx) / 2;
    final midY = (start.dy + end.dy) / 2;

    path.quadraticBezierTo(
      midX + wobble,
      midY + wobble,
      end.dx,
      end.dy,
    );

    return path;
  }

  /// Creates a hand-drawn circle with slight imperfections
  static Path wobblyCircle(Offset center, double radius, double wobble) {
    final path = Path();
    final segments = 8;

    for (int i = 0; i < segments; i++) {
      final angle1 = (i / segments) * 2 * 3.14159;
      final angle2 = ((i + 1) / segments) * 2 * 3.14159;

      final r = radius + (i % 2 == 0 ? wobble : -wobble);
      final r2 = radius + ((i + 1) % 2 == 0 ? wobble : -wobble);

      final x1 = center.dx + r * cos(angle1);
      final y1 = center.dy + r * sin(angle1);
      final x2 = center.dx + r2 * cos(angle2);
      final y2 = center.dy + r2 * sin(angle2);

      if (i == 0) {
        path.moveTo(x1, y1);
      }

      path.lineTo(x2, y2);
    }

    path.close();
    return path;
  }

  static double cos(double x) => math.cos(x);
  static double sin(double x) => math.sin(x);
}

/// Spot icon - 手绘景点图标 (山峰 + 旗帜)
class SpotIcon extends HandDrawnIcon {
  const SpotIcon({
    super.key,
    required super.color,
    super.size,
    super.strokeWidth,
  });

  @override
  CustomPainter createPainter() => _SpotIconPainter(
        color: color,
        strokeWidth: strokeWidth,
      );
}

class _SpotIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _SpotIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Mountain shape
    final path = Path();
    path.moveTo(w * 0.1, h * 0.85);
    path.lineTo(w * 0.35, h * 0.35);
    path.lineTo(w * 0.5, h * 0.55);
    path.lineTo(w * 0.75, h * 0.2);
    path.lineTo(w * 0.9, h * 0.85);
    path.close();

    canvas.drawPath(path, paint);

    // Flag on top
    final flagPath = Path();
    flagPath.moveTo(w * 0.75, h * 0.2);
    flagPath.lineTo(w * 0.75, h * 0.05);
    flagPath.lineTo(w * 0.95, h * 0.1);
    flagPath.lineTo(w * 0.75, h * 0.15);

    canvas.drawPath(flagPath, paint..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(covariant _SpotIconPainter oldDelegate) {
    return color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
  }
}

/// Food icon - 手绘美食图标 (碗 + 筷子)
class FoodIcon extends HandDrawnIcon {
  const FoodIcon({
    super.key,
    required super.color,
    super.size,
    super.strokeWidth,
  });

  @override
  CustomPainter createPainter() => _FoodIconPainter(
        color: color,
        strokeWidth: strokeWidth,
      );
}

class _FoodIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _FoodIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;

    // Bowl
    final bowlPath = Path();
    bowlPath.moveTo(w * 0.15, h * 0.5);
    bowlPath.quadraticBezierTo(w * 0.5, h * 0.3, w * 0.85, h * 0.5);
    bowlPath.quadraticBezierTo(w * 0.5, h * 1.0, w * 0.15, h * 0.5);

    canvas.drawPath(bowlPath, paint);

    // Steam lines
    canvas.drawLine(
      Offset(w * 0.35, h * 0.35),
      Offset(w * 0.35, h * 0.15),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.5, h * 0.3),
      Offset(w * 0.5, h * 0.08),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.65, h * 0.35),
      Offset(w * 0.65, h * 0.15),
      paint,
    );

    // Chopsticks
    canvas.drawLine(
      Offset(w * 0.6, h * 0.45),
      Offset(w * 0.85, h * 0.0),
      paint..strokeWidth = strokeWidth * 0.8,
    );
    canvas.drawLine(
      Offset(w * 0.65, h * 0.5),
      Offset(w * 0.95, h * 0.1),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _FoodIconPainter oldDelegate) {
    return color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
  }
}

/// Transport icon - 手绘交通图标 (汽车)
class TransportIcon extends HandDrawnIcon {
  const TransportIcon({
    super.key,
    required super.color,
    super.size,
    super.strokeWidth,
  });

  @override
  CustomPainter createPainter() => _TransportIconPainter(
        color: color,
        strokeWidth: strokeWidth,
      );
}

class _TransportIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _TransportIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Car body
    final bodyPath = Path();
    bodyPath.moveTo(w * 0.1, h * 0.55);
    bodyPath.lineTo(w * 0.2, h * 0.55);
    bodyPath.lineTo(w * 0.3, h * 0.35);
    bodyPath.lineTo(w * 0.7, h * 0.35);
    bodyPath.lineTo(w * 0.8, h * 0.55);
    bodyPath.lineTo(w * 0.9, h * 0.55);
    bodyPath.lineTo(w * 0.9, h * 0.75);
    bodyPath.lineTo(w * 0.1, h * 0.75);
    bodyPath.close();

    canvas.drawPath(bodyPath, paint);

    // Windows
    canvas.drawLine(
      Offset(w * 0.32, h * 0.38),
      Offset(w * 0.32, h * 0.52),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.68, h * 0.38),
      Offset(w * 0.68, h * 0.52),
      paint,
    );

    // Wheels
    canvas.drawCircle(
      Offset(w * 0.28, h * 0.75),
      w * 0.1,
      paint,
    );
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.75),
      w * 0.1,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _TransportIconPainter oldDelegate) {
    return color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
  }
}

/// Hotel icon - 手绘住宿图标 (房子)
class HotelIcon extends HandDrawnIcon {
  const HotelIcon({
    super.key,
    required super.color,
    super.size,
    super.strokeWidth,
  });

  @override
  CustomPainter createPainter() => _HotelIconPainter(
        color: color,
        strokeWidth: strokeWidth,
      );
}

class _HotelIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _HotelIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Roof
    final roofPath = Path();
    roofPath.moveTo(w * 0.05, h * 0.45);
    roofPath.lineTo(w * 0.5, h * 0.1);
    roofPath.lineTo(w * 0.95, h * 0.45);

    canvas.drawPath(roofPath, paint);

    // House body
    canvas.drawRect(
      Rect.fromLTWH(w * 0.15, h * 0.45, w * 0.7, h * 0.5),
      paint,
    );

    // Door
    canvas.drawRect(
      Rect.fromLTWH(w * 0.4, h * 0.6, w * 0.2, h * 0.35),
      paint,
    );

    // Windows
    canvas.drawRect(
      Rect.fromLTWH(w * 0.22, h * 0.55, w * 0.12, h * 0.15),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.66, h * 0.55, w * 0.12, h * 0.15),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _HotelIconPainter oldDelegate) {
    return color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
  }
}

/// Note icon - 手绘笔记图标 (笔记本)
class NoteIcon extends HandDrawnIcon {
  const NoteIcon({
    super.key,
    required super.color,
    super.size,
    super.strokeWidth,
  });

  @override
  CustomPainter createPainter() => _NoteIconPainter(
        color: color,
        strokeWidth: strokeWidth,
      );
}

class _NoteIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _NoteIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;

    // Notebook body
    canvas.drawRect(
      Rect.fromLTWH(w * 0.15, h * 0.1, w * 0.7, h * 0.8),
      paint,
    );

    // Lines
    canvas.drawLine(
      Offset(w * 0.25, h * 0.3),
      Offset(w * 0.75, h * 0.3),
      paint..strokeWidth = strokeWidth * 0.7,
    );
    canvas.drawLine(
      Offset(w * 0.25, h * 0.45),
      Offset(w * 0.75, h * 0.45),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.25, h * 0.6),
      Offset(w * 0.75, h * 0.6),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.25, h * 0.75),
      Offset(w * 0.55, h * 0.75),
      paint,
    );

    // Pen
    final penPaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth * 1.2
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(w * 0.7, h * 0.85),
      Offset(w * 0.95, h * 0.15),
      penPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _NoteIconPainter oldDelegate) {
    return color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
  }
}

/// Add icon - 手绘添加图标 (圆形 + 加号)
class AddIcon extends HandDrawnIcon {
  const AddIcon({
    super.key,
    required super.color,
    super.size,
    super.strokeWidth,
  });

  @override
  CustomPainter createPainter() => _AddIconPainter(
        color: color,
        strokeWidth: strokeWidth,
      );
}

class _AddIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _AddIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.5);
    final radius = w * 0.4;

    // Wobbly circle
    final circlePath = Path();
    final segments = 12;

    for (int i = 0; i <= segments; i++) {
      final angle = (i / segments) * 2 * 3.14159;
      final wobble = (i % 2 == 0 ? 1 : -1) * (radius * 0.03);
      final r = radius + wobble;
      final x = center.dx + r * HandDrawnUtils.cos(angle);
      final y = center.dy + r * HandDrawnUtils.sin(angle);

      if (i == 0) {
        circlePath.moveTo(x, y);
      } else {
        circlePath.lineTo(x, y);
      }
    }

    canvas.drawPath(circlePath, paint);

    // Plus sign
    canvas.drawLine(
      Offset(w * 0.3, h * 0.5),
      Offset(w * 0.7, h * 0.5),
      paint..strokeWidth = strokeWidth * 1.5,
    );
    canvas.drawLine(
      Offset(w * 0.5, h * 0.3),
      Offset(w * 0.5, h * 0.7),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _AddIconPainter oldDelegate) {
    return color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
  }
}
