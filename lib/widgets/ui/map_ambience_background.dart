import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// 极浅地图感背景分层：浅薄荷底 + 低透明水蓝/公园绿/沙黄氛围色块
/// + 一条极淡的珊瑚虚线路线。只做氛围，不进正文卡片。
///
/// 在 app builder 层铺在 Navigator 之下（Scaffold 透明），全 app 一致；
/// 深色下自动换成深地图层色。静态绘制 + RepaintBoundary，不随滚动重绘。
class MapAmbienceBackground extends StatelessWidget {
  final Widget child;
  const MapAmbienceBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _AmbiencePainter(t)),
          ),
        ),
        child,
      ],
    );
  }
}

class _AmbiencePainter extends CustomPainter {
  final AppTokens t;
  _AmbiencePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    // 底：浅薄荷（深色为深底），顶部略亮做分层。
    final base = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [t.background, t.backgroundAlt],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, base);

    // 氛围色块：水蓝（右上）、公园绿（左下）、沙黄（右下小块）、陆地（左上）。
    // 径向渐变羽化，alpha 压低，保证正文对比度不受影响（卡片不透明）。
    void blob(Offset center, double radius, Color color, double alpha) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final w = size.width;
    final h = size.height;
    final dark = t.isDark;
    blob(Offset(w * 1.02, h * 0.04), w * 0.85, t.mapWater, dark ? 0.55 : 0.42);
    blob(Offset(w * -0.12, h * 0.88), w * 0.95, t.mapPark, dark ? 0.5 : 0.38);
    blob(Offset(w * 1.05, h * 0.96), w * 0.6, t.mapSand, dark ? 0.4 : 0.32);
    blob(Offset(w * -0.05, h * 0.22), w * 0.55, t.mapLand, dark ? 0.45 : 0.4);

    // 极淡珊瑚虚线路线：从左下蜿蜒到右上，带两个标记点。
    final route = Path()
      ..moveTo(w * 0.06, h * 0.97)
      ..cubicTo(w * 0.3, h * 0.82, w * 0.18, h * 0.62, w * 0.44, h * 0.5)
      ..cubicTo(w * 0.68, h * 0.39, w * 0.6, h * 0.2, w * 0.92, h * 0.08);
    final dashPaint = Paint()
      ..color = t.accent.withValues(alpha: dark ? 0.16 : 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final metric in route.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = (dist + 7).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), dashPaint);
        dist += 14;
      }
    }
    final dotPaint = Paint()
      ..color = t.accent.withValues(alpha: dark ? 0.35 : 0.3);
    canvas.drawCircle(Offset(w * 0.06, h * 0.97), 4, dotPaint);
    canvas.drawCircle(Offset(w * 0.92, h * 0.08), 4, dotPaint);
  }

  @override
  bool shouldRepaint(_AmbiencePainter old) =>
      old.t.brightness != t.brightness || old.t.background != t.background;
}

/// 路线母题小组件：珊瑚虚线 + 起终标记点，用于空状态/详情时间线点缀。
class RouteMotif extends StatelessWidget {
  final double width;
  final double height;
  const RouteMotif({super.key, this.width = 160, this.height = 44});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _RouteMotifPainter(t)),
    );
  }
}

class _RouteMotifPainter extends CustomPainter {
  final AppTokens t;
  _RouteMotifPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(8, h - 8)
      ..cubicTo(w * 0.35, h * 0.1, w * 0.6, h * 0.95, w - 8, 10);
    final paint = Paint()
      ..color = t.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = (dist + 6).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += 11;
      }
    }
    // 起点：青绿实心点；终点：珊瑚标记（外圈白边）。
    canvas.drawCircle(Offset(8, h - 8), 5, Paint()..color = t.primary);
    canvas.drawCircle(Offset(w - 8, 10), 7, Paint()..color = t.card);
    canvas.drawCircle(Offset(w - 8, 10), 5.5, Paint()..color = t.accent);
  }

  @override
  bool shouldRepaint(_RouteMotifPainter old) =>
      old.t.brightness != t.brightness;
}
