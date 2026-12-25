import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart';
import 'package:flutter/material.dart';

import 'app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 预加载液态玻璃 shader，避免首帧玻璃先以纯模糊出现再切换。
  // Android 不开启 shader 玻璃（GPU 内存风险，见
  // docs/design/liquid-glass-package.md）；失败不抛错、自动降级。
  await AdaptiveLiquidGlass.initialize();

  runApp(const TravelCraftApp());
}
