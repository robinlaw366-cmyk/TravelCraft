// lib/providers/theme_provider.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 主题状态管理
///
/// 支持:
/// - 跟随系统
/// - 强制浅色
/// - 强制深色
/// 导航层玻璃质感三档（材质全部 adaptive_liquid_glass 包内实现，
/// 映射见 GlassSurface.adaptiveSpecFor）：
/// - [liquid] 液态玻璃：包 Glass.regular，iOS 26+ 原生 GlassEffect
/// - [frosted] 毛玻璃：包 Glass.frosted + 表面色 tint，奶白磨砂
/// - [opaque] 不透明：包 material 实色表面，省电/可读性优先
enum GlassMode {
  liquid,
  frosted,
  opaque;

  String get displayName => switch (this) {
        GlassMode.liquid => '液态玻璃',
        GlassMode.frosted => '毛玻璃',
        GlassMode.opaque => '不透明',
      };

  String get description => switch (this) {
        GlassMode.liquid => 'iOS 原生液态玻璃，透明通透带折射',
        GlassMode.frosted => '奶白磨砂玻璃，更易读',
        GlassMode.opaque => '纯色导航栏，最省电、可读性最好',
      };
}

class ThemeProvider extends ChangeNotifier {
  static const String _key = 'theme_mode';
  static const String _glassKey = 'glass_mode';

  ThemeMode _themeMode = ThemeMode.system;
  GlassMode _glassMode = GlassMode.liquid;
  bool _isLoaded = false;

  ThemeMode get themeMode => _themeMode;
  GlassMode get glassMode => _glassMode;

  /// 是否为深色模式
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  /// 从本地存储加载主题设置
  Future<void> loadThemeMode() async {
    if (_isLoaded) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final modeString = prefs.getString(_key);

      if (modeString != null) {
        _themeMode = ThemeMode.values.firstWhere(
          (mode) => mode.toString() == modeString,
          orElse: () => ThemeMode.system,
        );
      }
      final glassString = prefs.getString(_glassKey);
      if (glassString != null) {
        _glassMode = GlassMode.values.firstWhere(
          (mode) => mode.name == glassString,
          orElse: () => GlassMode.liquid,
        );
      }
      _isLoaded = true;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) debugPrint('加载主题设置失败: $e');
    }
  }

  /// 设置主题模式
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;

    _themeMode = mode;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.toString());
    } catch (e) {
      if (kDebugMode) debugPrint('保存主题设置失败: $e');
    }
  }

  /// 设置玻璃质感档位并持久化。
  Future<void> setGlassMode(GlassMode mode) async {
    if (_glassMode == mode) return;
    _glassMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_glassKey, mode.name);
    } catch (e) {
      if (kDebugMode) debugPrint('保存玻璃模式失败: $e');
    }
  }

  /// 切换深色/浅色模式
  Future<void> toggleTheme() async {
    if (_themeMode == ThemeMode.dark) {
      await setThemeMode(ThemeMode.light);
    } else {
      await setThemeMode(ThemeMode.dark);
    }
  }

  /// 根据当前系统亮度判断是否显示深色主题
  bool isDark(BuildContext context) {
    if (_themeMode == ThemeMode.system) {
      return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    }
    return _themeMode == ThemeMode.dark;
  }
}
