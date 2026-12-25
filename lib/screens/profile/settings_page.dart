import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../widgets/ui/glass_surface.dart';
import '../../widgets/ui/ios_grouped_list.dart';
import '../../theme/app_tokens.dart';

/// 设置页：iOS 内嵌分组列表（大标题 + 小图标砖 + 发丝分隔 + 勾选选中）。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final t = context.tokens;

    // muted 图标砖色板。
    const brickGray = Color(0xFF6E7B76);
    const brickAmber = Color(0xFFB07E2E);
    const brickIndigo = Color(0xFF5B6390);
    const brickTeal = Color(0xFF2E7D6B);
    const brickBlue = Color(0xFF4A7FA5);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(CupertinoIcons.chevron_back, color: t.ink, size: 22),
          tooltip: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.only(bottom: 40.h),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 2.h, 20.w, 2.h),
            child: Text(
              '设置',
              style: TextStyle(
                fontSize: 34.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                height: 1.15,
                color: t.ink,
              ),
            ),
          ),
          const IosSectionHeader('外观'),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: CupertinoIcons.circle_lefthalf_fill,
                brickColor: brickGray,
                title: '跟随系统',
                selected: themeProvider.themeMode == ThemeMode.system,
                onTap: () => themeProvider.setThemeMode(ThemeMode.system),
              ),
              const IosRowDivider(),
              IosListRow(
                icon: CupertinoIcons.sun_max_fill,
                brickColor: brickAmber,
                title: '浅色模式',
                selected: themeProvider.themeMode == ThemeMode.light,
                onTap: () => themeProvider.setThemeMode(ThemeMode.light),
              ),
              const IosRowDivider(),
              IosListRow(
                icon: CupertinoIcons.moon_fill,
                brickColor: brickIndigo,
                title: '深色模式',
                selected: themeProvider.themeMode == ThemeMode.dark,
                onTap: () => themeProvider.setThemeMode(ThemeMode.dark),
              ),
            ],
          ),
          const IosSectionHeader('导航栏玻璃质感'),
          // 预览：繁忙背景（地图色块+路线+标记点）上放一条玻璃栏，
          // 衬托透明感，直观看到三档差别。
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: SizedBox(
                height: 96.h,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _BusyPreviewPainter(t),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24.w),
                        child: GlassSurface(
                          borderRadius: BorderRadius.circular(999),
                          backdrop: GlassBackdrop.map,
                          child: SizedBox(
                            height: 52.h,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Icon(CupertinoIcons.map_fill, color: t.primary),
                                Text(
                                  themeProvider.glassMode.displayName,
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                    color: t.ink,
                                  ),
                                ),
                                Icon(CupertinoIcons.person, color: t.ink),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          IosGroupedCard(
            children: [
              for (var i = 0; i < GlassMode.values.length; i++) ...[
                if (i > 0) const IosRowDivider(),
                IosListRow(
                  icon: switch (GlassMode.values[i]) {
                    GlassMode.liquid => CupertinoIcons.drop_fill,
                    GlassMode.frosted => CupertinoIcons.layers_fill,
                    GlassMode.opaque => CupertinoIcons.rectangle_fill,
                  },
                  brickColor: switch (GlassMode.values[i]) {
                    GlassMode.liquid => brickTeal,
                    GlassMode.frosted => brickBlue,
                    GlassMode.opaque => brickGray,
                  },
                  title: GlassMode.values[i].displayName,
                  subtitle: GlassMode.values[i].description,
                  selected: themeProvider.glassMode == GlassMode.values[i],
                  onTap: () => themeProvider.setGlassMode(GlassMode.values[i]),
                ),
              ],
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 0),
            child: Text(
              '玻璃只用于底部导航、地图控件等导航层；内容卡片保持不透明以保证可读性。低端机卡顿时可切到毛玻璃或不透明。',
              style: TextStyle(fontSize: 13.sp, color: t.inkSecondary),
            ),
          ),
          const IosSectionHeader('关于'),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: CupertinoIcons.info_circle_fill,
                brickColor: t.inkHint,
                title: 'TravelCraft / 旅记',
                subtitle: '版本 1.0.0',
                showChevron: true,
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'TravelCraft',
                  applicationVersion: '1.0.0',
                  applicationLegalese: '© 2026 TravelCraft',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 设置预览的繁忙背景：地图层色块 + 珊瑚路线虚线 + 标记点 + 文字行，
/// 让玻璃的透明/模糊/饱和度一眼可见。
class _BusyPreviewPainter extends CustomPainter {
  const _BusyPreviewPainter(this.t);
  final AppTokens t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = t.mapLand);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, w * 0.45, h * 0.62), Paint()..color = t.mapWater);
    canvas.drawRect(Rect.fromLTWH(w * 0.55, h * 0.35, w * 0.45, h * 0.65),
        Paint()..color = t.mapPark);
    canvas.drawCircle(
        Offset(w * 0.82, h * 0.22), 26, Paint()..color = t.mapSand);
    canvas.drawCircle(
        Offset(w * 0.16, h * 0.85), 20, Paint()..color = t.accentContainer);
    // 珊瑚路线虚线
    final route = Paint()
      ..color = t.accent
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    var p = Offset(w * 0.08, h * 0.82);
    final end = Offset(w * 0.92, h * 0.18);
    final total = (end - p).distance;
    final dir = (end - p) / total;
    for (var d = 0.0; d < total; d += 14) {
      canvas.drawLine(p + dir * d, p + dir * (d + 7), route);
    }
    for (final f in [0.08, 0.5, 0.92]) {
      final c = Offset(w * f, h * (0.82 - 0.64 * (f - 0.08) / 0.84));
      canvas.drawCircle(c, 6, Paint()..color = t.card);
      canvas.drawCircle(c, 4, Paint()..color = t.accent);
    }
    // 文字行占位
    final line = Paint()..color = t.ink.withValues(alpha: 0.35);
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(
                w * 0.06, h * 0.12 + i * 12, w * (0.30 - i * 0.06), 5),
            const Radius.circular(3)),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_BusyPreviewPainter old) => old.t != t;
}
