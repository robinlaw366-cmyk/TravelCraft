// lib/widgets/ui_v2/feature/hand_drawn/doodle_border.dart
import 'package:flutter/material.dart';
import '../../../../theme/design_tokens.dart';

/// Hand-drawn border styles
enum DoodleStyle {
  wave, // 波浪线
  jitter, // 抖动线
  dashed, // 虚线
  scallop, // 花边
}

/// DoodleBorder - 手绘边框
///
/// Wraps a child with a hand-drawn style border.
/// Adds organic, sketchy feel to cards and containers.
class DoodleBorder extends StatelessWidget {
  final Widget child;
  final DoodleStyle style;
  final Color color;
  final double strokeWidth;
  final double cornerRadius;
  final EdgeInsetsGeometry? padding;

  const DoodleBorder({
    super.key,
    required this.child,
    this.style = DoodleStyle.wave,
    this.color = DesignTokens.forestGreen,
    this.strokeWidth = 2.0,
    this.cornerRadius = 16.0,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DoodleBorderPainter(
        style: style,
        color: color,
        strokeWidth: strokeWidth,
        cornerRadius: cornerRadius,
      ),
      child: Padding(
        padding: padding ?? EdgeInsets.all(DesignTokens.spacingMd),
        child: child,
      ),
    );
  }
}

class _DoodleBorderPainter extends CustomPainter {
  final DoodleStyle style;
  final Color color;
  final double strokeWidth;
  final double cornerRadius;

  _DoodleBorderPainter({
    required this.style,
    required this.color,
    required this.strokeWidth,
    required this.cornerRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = _createPath(size);
    canvas.drawPath(path, paint);
  }

  Path _createPath(Size size) {
    switch (style) {
      case DoodleStyle.wave:
        return _waveBorder(size);
      case DoodleStyle.jitter:
        return _jitterBorder(size);
      case DoodleStyle.dashed:
        return _dashedBorder(size);
      case DoodleStyle.scallop:
        return _scallopBorder(size);
    }
  }

  Path _waveBorder(Size size) {
    final path = Path();
    final r = cornerRadius;
    final w = size.width;
    final h = size.height;

    // Top edge with wave
    path.moveTo(r, 0);
    for (double x = r; x < w - r; x += 10) {
      final y = (x % 20 < 10 ? -2 : 2) * 1.0;
      path.lineTo(x, y);
    }
    path.lineTo(w - r, 0);

    // Top-right corner
    path.arcToPoint(
      Offset(w, r),
      radius: Radius.circular(r),
    );

    // Right edge
    for (double y = r; y < h - r; y += 10) {
      final x = w + (y % 20 < 10 ? -2 : 2) * 1.0;
      path.lineTo(x, y);
    }
    path.lineTo(w, h - r);

    // Bottom-right corner
    path.arcToPoint(
      Offset(w - r, h),
      radius: Radius.circular(r),
    );

    // Bottom edge
    for (double x = w - r; x > r; x -= 10) {
      final y = h + (x % 20 < 10 ? -2 : 2) * 1.0;
      path.lineTo(x, y);
    }
    path.lineTo(r, h);

    // Bottom-left corner
    path.arcToPoint(
      Offset(0, h - r),
      radius: Radius.circular(r),
    );

    // Left edge
    for (double y = h - r; y > r; y -= 10) {
      final x = (y % 20 < 10 ? -2 : 2) * 1.0;
      path.lineTo(x, y);
    }
    path.lineTo(0, r);

    // Top-left corner
    path.arcToPoint(
      Offset(r, 0),
      radius: Radius.circular(r),
    );

    return path;
  }

  Path _jitterBorder(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;

    // Create slightly irregular rectangle
    final jitter = 1.5;

    path.moveTo(4 + (DateTime.now().microsecond % 3) * jitter, 4);
    path.lineTo(w - 4, 4 + jitter);
    path.lineTo(w - 4 + jitter, h - 4);
    path.lineTo(4 + jitter, h - 4);
    path.close();

    return path;
  }

  Path _dashedBorder(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;
    final dashLength = 6.0;
    final gapLength = 4.0;

    // Top edge
    for (double x = 0; x < w; x += dashLength + gapLength) {
      path.moveTo(x, 0);
      path.lineTo((x + dashLength).clamp(0.0, w), 0);
    }

    // Right edge
    for (double y = 0; y < h; y += dashLength + gapLength) {
      path.moveTo(w, y);
      path.lineTo(w, (y + dashLength).clamp(0.0, h));
    }

    // Bottom edge
    for (double x = 0; x < w; x += dashLength + gapLength) {
      path.moveTo(x, h);
      path.lineTo((x + dashLength).clamp(0.0, w), h);
    }

    // Left edge
    for (double y = 0; y < h; y += dashLength + gapLength) {
      path.moveTo(0, y);
      path.lineTo(0, (y + dashLength).clamp(0.0, h));
    }

    return path;
  }

  Path _scallopBorder(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;
    final scallopRadius = 8.0;

    // Top edge with scallops
    path.moveTo(0, scallopRadius);
    for (double x = scallopRadius;
        x < w - scallopRadius;
        x += scallopRadius * 2) {
      path.arcToPoint(
        Offset(x + scallopRadius * 2, scallopRadius),
        radius: Radius.circular(scallopRadius),
        clockwise: false,
      );
    }
    path.lineTo(w, scallopRadius);

    // Right edge
    for (double y = scallopRadius;
        y < h - scallopRadius;
        y += scallopRadius * 2) {
      path.arcToPoint(
        Offset(w - scallopRadius, y + scallopRadius * 2),
        radius: Radius.circular(scallopRadius),
        clockwise: false,
      );
    }

    // Bottom edge
    for (double x = w - scallopRadius;
        x > scallopRadius;
        x -= scallopRadius * 2) {
      path.arcToPoint(
        Offset(x - scallopRadius * 2, h - scallopRadius),
        radius: Radius.circular(scallopRadius),
        clockwise: false,
      );
    }

    // Left edge
    for (double y = h - scallopRadius;
        y > scallopRadius;
        y -= scallopRadius * 2) {
      path.arcToPoint(
        Offset(scallopRadius, y - scallopRadius * 2),
        radius: Radius.circular(scallopRadius),
        clockwise: false,
      );
    }

    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _DoodleBorderPainter oldDelegate) {
    return style != oldDelegate.style ||
        color != oldDelegate.color ||
        strokeWidth != oldDelegate.strokeWidth;
  }
}
