import 'package:flutter/material.dart';

import 'app_themes.dart';

/// 兼容入口：主题已统一到 [AppThemes]（令牌驱动）。
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => AppThemes.lightTheme;
  static ThemeData get darkTheme => AppThemes.darkTheme;
}
