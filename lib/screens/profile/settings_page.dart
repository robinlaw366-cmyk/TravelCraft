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
          // 预览：彩色底图上放一条玻璃栏，直观看到三档差别。
          Container(
            height: 72.h,
            decoration: BoxDecoration(
              gradient: context.tokens.primaryGradient,
              borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
            ),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: GlassSurface(
              borderRadius: BorderRadius.circular(24.r),
              child: SizedBox(
                height: 48.h,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Icon(Icons.map_outlined, color: context.tokens.ink),
                    Icon(Icons.add_circle_outline_rounded,
                        color: context.tokens.primary),
                    Icon(Icons.person_outline, color: context.tokens.ink),
                  ],
                ),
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
