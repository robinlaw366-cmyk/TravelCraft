import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/ui/glass_surface.dart';
import '../../theme/app_tokens.dart';

/// 设置页：主题模式、关于信息。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: EdgeInsets.all(DesignTokens.spacingMd),
        children: [
          Text(
            '外观',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 8.h),
          Card(
            child: Column(
              children: [
                _ThemeModeTile(
                  icon: Icons.brightness_auto_outlined,
                  title: '跟随系统',
                  value: ThemeMode.system,
                  groupValue: themeProvider.themeMode,
                  onChanged: themeProvider.setThemeMode,
                ),
                const Divider(height: 1, indent: 56),
                _ThemeModeTile(
                  icon: Icons.light_mode_outlined,
                  title: '浅色模式',
                  value: ThemeMode.light,
                  groupValue: themeProvider.themeMode,
                  onChanged: themeProvider.setThemeMode,
                ),
                const Divider(height: 1, indent: 56),
                _ThemeModeTile(
                  icon: Icons.dark_mode_outlined,
                  title: '深色模式',
                  value: ThemeMode.dark,
                  groupValue: themeProvider.themeMode,
                  onChanged: themeProvider.setThemeMode,
                ),
              ],
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            '导航栏玻璃质感',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 8.h),
          // 预览：繁忙背景（地图色块+路线+标记点）上放一条玻璃栏，
          // 衬托透明感，直观看到三档差别。
          ClipRRect(
            borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
            child: SizedBox(
              height: 96.h,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _BusyPreviewPainter(context.tokens),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.w),
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(24.r),
                        backdrop: GlassBackdrop.map,
                        child: SizedBox(
                          height: 52.h,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Icon(Icons.map, color: context.tokens.primary),
                              Text(
                                themeProvider.glassMode.displayName,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w600,
                                  color: context.tokens.ink,
                                ),
                              ),
                              Icon(Icons.person_outline,
                                  color: context.tokens.ink),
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
          SizedBox(height: 8.h),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < GlassMode.values.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 56),
                  _GlassModeTile(
                    mode: GlassMode.values[i],
                    groupValue: themeProvider.glassMode,
                    onChanged: themeProvider.setGlassMode,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '玻璃只用于底部导航、地图控件等导航层；内容卡片保持不透明以保证可读性。低端机卡顿时可切到毛玻璃或不透明。',
            style: TextStyle(
              fontSize: 12.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            '关于',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 8.h),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('TravelCraft / 旅记'),
              subtitle: const Text('版本 1.0.0'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'TravelCraft',
                applicationVersion: '1.0.0',
                applicationLegalese: '© 2026 TravelCraft',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final ThemeMode value;
  final ThemeMode groupValue;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemeModeTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    return ListTile(
      selected: selected,
      leading: Icon(icon, color: selected ? context.tokens.primary : null),
      title: Text(title),
      trailing: selected
          ? Icon(Icons.check_circle, color: context.tokens.primary)
          : Icon(Icons.circle_outlined, color: context.tokens.inkHint),
      onTap: () => onChanged(value),
    );
  }
}

class _GlassModeTile extends StatelessWidget {
  final GlassMode mode;
  final GlassMode groupValue;
  final ValueChanged<GlassMode> onChanged;

  const _GlassModeTile({
    required this.mode,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = mode == groupValue;
    final icon = switch (mode) {
      GlassMode.liquid => Icons.water_drop_outlined,
      GlassMode.frosted => Icons.blur_on_rounded,
      GlassMode.opaque => Icons.rectangle_outlined,
    };
    return ListTile(
      selected: selected,
      leading: Icon(icon, color: selected ? context.tokens.primary : null),
      title: Text(mode.displayName),
      subtitle: Text(mode.description),
      trailing: selected
          ? Icon(Icons.check_circle, color: context.tokens.primary)
          : Icon(Icons.circle_outlined, color: context.tokens.inkHint),
      onTap: () => onChanged(mode),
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
