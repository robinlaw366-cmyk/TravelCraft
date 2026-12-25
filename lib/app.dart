import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/guide_provider.dart';
import 'providers/theme_provider.dart';
import 'router.dart';
import 'theme/app_themes.dart';
import 'theme/app_tokens.dart';
import 'widgets/ui/map_ambience_background.dart';

/// Web端最大宽度限制
const double kMaxWebWidth = 450.0;
const double kDesignWidth = 375.0;
const double kDesignHeight = 812.0;

/// 全局路由器实例，避免重建
final _router = AppRouter.createRouter();

class TravelCraftApp extends StatelessWidget {
  const TravelCraftApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()..loadThemeMode()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => GuideProvider()),
      ],
      child: kIsWeb ? const _WebApp() : const _MobileApp(),
    );
  }
}

/// 移动端应用
class _MobileApp extends StatelessWidget {
  const _MobileApp();

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(kDesignWidth, kDesignHeight),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        // 使用 Selector 只监听 themeMode 值变化，避免重建整个 MaterialApp
        final themeMode = context.select<ThemeProvider, ThemeMode>(
          (provider) => provider.themeMode,
        );
        return MaterialApp.router(
          title: 'TravelCraft',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.lightTheme,
          darkTheme: AppThemes.darkTheme,
          themeMode: themeMode,
          builder: _glassBuilder,
          routerConfig: _router,
        );
      },
    );
  }
}

/// Web端应用
class _WebApp extends StatelessWidget {
  const _WebApp();

  @override
  Widget build(BuildContext context) {
    // 使用WidgetsApp提供基础的MediaQuery，然后覆盖尺寸
    return WidgetsApp(
      color: context.tokens.backgroundAlt,
      builder: (context, child) {
        return _WebConstrainedContainer(
          child: ScreenUtilInit(
            designSize: const Size(kDesignWidth, kDesignHeight),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, child) {
              // 使用 Selector 只监听 themeMode 值变化
              final themeMode = context.select<ThemeProvider, ThemeMode>(
                (provider) => provider.themeMode,
              );
              return MaterialApp.router(
                title: 'TravelCraft',
                debugShowCheckedModeBanner: false,
                theme: AppThemes.lightTheme,
                darkTheme: AppThemes.darkTheme,
                themeMode: themeMode,
                builder: _glassBuilder,
                routerConfig: _router,
              );
            },
          ),
        );
      },
    );
  }
}

/// Web端约束容器
class _WebConstrainedContainer extends StatelessWidget {
  final Widget child;

  const _WebConstrainedContainer({required this.child});

  @override
  Widget build(BuildContext context) {
    // 获取当前MediaQuery
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    // 计算约束后的宽度
    final constrainedWidth =
        screenWidth > kMaxWebWidth ? kMaxWebWidth : screenWidth;

    // 创建新的MediaQueryData，使用约束后的尺寸
    // 这样ScreenUtilInit会使用约束后的尺寸计算缩放
    final newMediaQueryData = MediaQueryData(
      size: Size(constrainedWidth, screenHeight),
      devicePixelRatio: mediaQuery.devicePixelRatio,
      textScaler: mediaQuery.textScaler,
      platformBrightness: mediaQuery.platformBrightness,
      padding: mediaQuery.padding,
      viewPadding: mediaQuery.viewPadding,
      viewInsets: mediaQuery.viewInsets,
      systemGestureInsets: mediaQuery.systemGestureInsets,
      alwaysUse24HourFormat: mediaQuery.alwaysUse24HourFormat,
      accessibleNavigation: mediaQuery.accessibleNavigation,
      invertColors: mediaQuery.invertColors,
      disableAnimations: mediaQuery.disableAnimations,
      boldText: mediaQuery.boldText,
      navigationMode: mediaQuery.navigationMode,
      gestureSettings: mediaQuery.gestureSettings,
      displayFeatures: mediaQuery.displayFeatures,
    );

    return MediaQuery(
      data: newMediaQueryData,
      child: ColoredBox(
        color: context.tokens.outlineSoft,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kMaxWebWidth),
            child: Container(
              decoration: BoxDecoration(),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 玻璃包桥接：app 仍在 flutter/material.dart 上，用
/// GlassMaterialBridge 把主题/本地化桥给包的 Material 降级路径
/// （不做 material_ui 全量迁移）。三档玻璃材质全部走包内实现，
/// Android 按包默认 Material 3 表面，不开启 shader 玻璃
/// （supportLiquidGlassOnAndroid 保持 false，理由见
/// docs/design/liquid-glass-package.md）；batchImplicitGroups 让
/// iOS 26 原生玻璃共享 platform view，避免多组创建卡顿。
Widget _glassBuilder(BuildContext context, Widget? child) {
  return LiquidGlassTheme(
    data: const LiquidGlassThemeData(batchImplicitGroups: true),
    child: GlassMaterialBridge(
      child: MapAmbienceBackground(child: child ?? const SizedBox()),
    ),
  );
}
