import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart';
import 'package:flutter/material.dart';

import 'dart:async';

import 'app.dart';
import 'services/photo_vault.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 预加载液态玻璃 shader，避免首帧玻璃先以纯模糊出现再切换。
  // Android 不开启 shader 玻璃（GPU 内存风险，见
  // docs/design/liquid-glass-package.md）；失败不抛错、自动降级。
  await AdaptiveLiquidGlass.initialize();

  // 缓存保险柜目录（2.14.0 路径自愈）：首帧前拿到，显示面
  // 同步重拼容器变化后的照片路径；失败回退存储路径不挡启动。
  await PhotoVault.prime();

  runApp(const TravelCraftApp());

  // 启动先落盘修正失效的照片路径（目标文件存在才写回），再
  // 清理无引用照片（2.13.0）：此时撤销栈为空、无在途选图，
  // 无宽限；引用不可证时 PhotoVault 自行跳过。不挡首帧。
  unawaited(PhotoVault.repairStoredPaths()
      .then((_) => PhotoVault.cleanupOrphans(grace: Duration.zero)));
}
