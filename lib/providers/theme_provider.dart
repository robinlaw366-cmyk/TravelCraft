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
class ThemeProvider extends ChangeNotifier {
  static const String _key = 'theme_mode';

  ThemeMode _themeMode = ThemeMode.system;
  bool _isLoaded = false;

  ThemeMode get themeMode => _themeMode;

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