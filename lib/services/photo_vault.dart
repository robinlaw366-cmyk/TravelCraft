import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// 照片保险柜：选图后拷进应用文档目录，清相册缓存/换相册路径也不丢图。
/// 拷贝失败回退原路径，绝不因为存图失败挡住编排。
abstract final class PhotoVault {
  static const _uuid = Uuid();

  static Future<String> keep(String sourcePath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return sourcePath;
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/journal_photos');
      await dir.create(recursive: true);
      final dot = sourcePath.lastIndexOf('.');
      final ext = dot > 0 ? sourcePath.substring(dot) : '.jpg';
      final target = '${dir.path}/${_uuid.v4()}$ext';
      await source.copy(target);
      return target;
    } catch (_) {
      return sourcePath;
    }
  }
}
