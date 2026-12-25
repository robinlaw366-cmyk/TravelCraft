import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// 页面底：iOS 中性分组底 + 顶部景深层。
///
/// 再设计要点（docs/design/ios-fidelity-audit.md）：旧版全屏浅薄荷染色 +
/// 全屏虚线路线，玻璃下只有同色底，透明感无从显现。新版：
/// - 主体是中性分组底（浅 #EEF2F0 / 深纯黑），不染色；
/// - 氛围色（地图水蓝/公园绿/沙黄，低饱和）只进顶部约 40% 的景深层，
///   让顶栏/大标题区玻璃按钮下有真实色块透出，向下羽化到分组底；
/// - 底部留一抹极淡色块，悬浮底栏胶囊下有内容色透出；
/// - 不再画全屏路线母题（装饰感强于系统感），路线只留空状态。
///
/// 在 app builder 层铺在 Navigator 之下（Scaffold 透明），全 app 一致；
/// 静态绘制 + RepaintBoundary，不随滚动重绘。滚动内容（白分组卡）从
/// 悬浮底栏/玻璃顶栏下滚过，是玻璃景深的主要来源。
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
    final w = size.width;
    final h = size.height;
    final dark = t.isDark;

    // 中性分组底（纯色，不渐变染色）。
    canvas.drawRect(Offset.zero & size, Paint()..color = t.background);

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

    // 顶部景深层：水蓝（右上）、公园绿（左上）、沙黄（中上小块），
    // 羽化半径控制在顶部约 42% 内，中段回归中性分组底。
    blob(Offset(w * 1.08, h * -0.06), w * 0.62, t.mapWater, dark ? 0.7 : 0.34);
    blob(Offset(w * -0.18, h * 0.02), w * 0.55, t.mapPark, dark ? 0.65 : 0.30);
    blob(Offset(w * 0.55, h * -0.14), w * 0.4, t.mapSand, dark ? 0.45 : 0.24);

    // 底部一抹：悬浮底栏胶囊下透出极淡公园绿/水蓝，不抢内容。
    blob(Offset(w * 0.12, h * 1.08), w * 0.65, t.mapPark, dark ? 0.4 : 0.18);
    blob(Offset(w * 0.95, h * 1.10), w * 0.55, t.mapWater, dark ? 0.4 : 0.18);
  }

  @override
  bool shouldRepaint(_AmbiencePainter old) =>
      old.t.brightness != t.brightness || old.t.background != t.background;
}

/// 路线母题小组件：珊瑚虚线 + 起终标记点，只用于空状态点缀。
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
