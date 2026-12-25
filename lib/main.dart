import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'services/tcb_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 预加载液态玻璃 shader，避免首帧玻璃先以纯模糊出现再切换。
  // Android 不开启 shader 玻璃（GPU 内存风险，见
  // docs/design/liquid-glass-package.md）；失败不抛错、自动降级。
  await AdaptiveLiquidGlass.initialize();

  // .env 是可选的本地开发配置（不再打包进 app，见 README 的 --dart-define 说明）。
  // 加载失败不能阻断 CloudBase 初始化，否则攻略/登录等功能会整体不可用。
  try {
    await dotenv.load(fileName: 'lib/.env');
    if (kDebugMode) debugPrint('.env 文件加载成功');
  } catch (e) {
    if (kDebugMode) debugPrint('未加载 .env（可选配置）: $e');
  }

  try {
    // 初始化 CloudBase 云开发
    await TcbConfig.initialize();
  } catch (e) {
    if (kDebugMode) debugPrint('CloudBase 初始化错误: $e');
  }

  runApp(const TravelCraftApp());
}
