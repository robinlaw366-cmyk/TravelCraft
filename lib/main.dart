import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'services/tcb_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
