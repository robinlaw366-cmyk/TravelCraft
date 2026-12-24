// 兼容层：旧 AppColors 名 → 新令牌浅色值。新代码请用 context.tokens。
import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color primaryGradientStart = Color(0xFF0C7563);
  static const Color primaryGradientEnd = Color(0xFF08594B);

  static const Color primary = Color(0xFF0C7563);
  static const Color primaryLight = Color(0xFF3EC9AB);
  static const Color primaryDark = Color(0xFF08594B);

  /// 强调珊瑚 / 警示琥珀浅底。
  static const Color accent = Color(0xFFD94F26);
  static const Color accentLight = Color(0xFFFBE3D9);

  static const Color background = Color(0xFFE9F0ED);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color card = Color(0xFFFFFFFF);

  static const Color textPrimary = Color(0xFF12211D);
  static const Color textSecondary = Color(0xFF52665F);
  static const Color textHint = Color(0xFF7C8F87);

  static const Color success = Color(0xFF1E7A46);
  static const Color warning = Color(0xFFB97A08);
  static const Color error = Color(0xFFB3261E);

  static const Color spotCard = Color(0xFF0C7563);
  static const Color foodCard = Color(0xFFD94F26);
  static const Color hotelCard = Color(0xFF7C5AA6);
  static const Color transportCard = Color(0xFF2E7FA3);
  static const Color noteCard = Color(0xFF52665F);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryGradientStart, primaryGradientEnd],
  );
}
