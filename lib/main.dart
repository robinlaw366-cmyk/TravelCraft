import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'services/tcb_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // 加载 .env 文件
    await dotenv.load(fileName: 'lib/.env');
    if (kDebugMode) debugPrint('.env 文件加载成功');

    // 初始化 CloudBase 云开发
    await TcbConfig.initialize();
  } catch (e) {
    if (kDebugMode) debugPrint('初始化错误: $e');
  }

  runApp(const TravelCraftApp());
}