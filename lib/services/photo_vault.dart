import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'journal_book_store.dart';

/// 照片保险柜：选图后拷进应用文档目录，清相册缓存/换相册路径也不丢图。
/// 拷贝失败回退原路径，绝不因为存图失败挡住编排。
///
/// 孤儿清理（2.13.0，与小程序 2.8.0 同口径）：删本/删页/换图/导入
/// 覆盖后无任何引用的拷贝只增不减。判定＝全 prefs 序列化扫描
/// （主库/轮换备份/隔离原文/素材/旧攻略/未来新 key 全纳入，不逐
/// 字段枚举防漏），全路径或文件名（uuid）命中都算引用——iOS 容器
/// 路径变化时前缀会变，只认全路径会误删还在用的照片。只删
/// journal_photos/ 一层内文件名形如 uuid 加扩展名的普通文件；
/// journal 三个 key 一个都不存在或 prefs 读取失败时整轮跳过
/// （fail-closed：删错一张比不清理严重得多）。
abstract final class PhotoVault {
  static const _uuid = Uuid();
  static final _ownName = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.[A-Za-z0-9]{1,8}$');

  static Future<Directory> _photoDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/journal_photos');
  }

  static Future<String> keep(String sourcePath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return sourcePath;
      final dir = await _photoDir();
      await dir.create(recursive: true);
      // 扩展名只认最后一个斜杠之后的点：源路径无扩展名而目录名
      // 带点时旧写法 ext 带斜杠、拷贝必失败，照片进不了保险柜。
      final slash = sourcePath.lastIndexOf('/');
      final dot = sourcePath.lastIndexOf('.');
      final rawExt = dot > slash ? sourcePath.substring(dot + 1) : '';
      final ext =
          RegExp(r'^[A-Za-z0-9]{1,8}$').hasMatch(rawExt) ? '.$rawExt' : '.jpg';
      final target = '${dir.path}/${_uuid.v4()}$ext';
      await source.copy(target);
      return target;
    } catch (_) {
      return sourcePath;
    }
  }

  /// 孤儿判定纯函数：引用文本里出现全路径或文件名即算引用；
  /// 未过宽限期（护内存撤销栈与已拷入未落盘窗口）不删。
  static List<PhotoFileInfo> orphanFiles(
    List<PhotoFileInfo> files,
    String referencedText,
    Duration grace,
    DateTime now,
  ) {
    return [
      for (final f in files)
        if (!referencedText.contains(f.path) &&
            !referencedText.contains(f.name) &&
            now.difference(f.modified) >= grace)
          f,
    ];
  }

  /// 全部 prefs 值的序列化引用文本；journal 主库/备份/隔离一个
  /// 都不存在时返回 null（调用方整轮跳过，不拿空引用删照片）。
  static Future<String?> _referencedText() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    if (!keys.any(JournalBookStore.knownKeys.contains)) return null;
    final buf = StringBuffer();
    for (final k in keys) {
      buf.write(prefs.get(k));
      buf.write('\n');
    }
    return buf.toString();
  }

  static Future<List<PhotoFileInfo>> _scan(Directory dir) async {
    if (!await dir.exists()) return [];
    final infos = <PhotoFileInfo>[];
    await for (final entity in dir.list(followLinks: false)) {
      // 只认自己造的文件：普通文件 + uuid 文件名；链接/异名不动。
      if (entity is! File) continue;
      final name = entity.path.split('/').last;
      if (!_ownName.hasMatch(name)) continue;
      final stat = await entity.stat();
      infos.add(PhotoFileInfo(
          path: entity.path,
          name: name,
          size: stat.size,
          modified: stat.modified));
    }
    return infos;
  }

  /// 清理无引用照片。启动调用 grace=0（撤销栈为空、无在途选图，
  /// 与小程序同口径）；会话内手动清理带宽限护撤销。任何失败都
  /// 跳过不删，绝不因为清理挡住启动或编排。
  static Future<({int removed, int freedBytes, bool skipped})> cleanupOrphans({
    Duration grace = const Duration(minutes: 10),
    Directory? dirOverride,
    DateTime? nowOverride,
  }) async {
    try {
      final referenced = await _referencedText();
      if (referenced == null) {
        return (removed: 0, freedBytes: 0, skipped: true);
      }
      final dir = dirOverride ?? await _photoDir();
      final orphans = orphanFiles(
          await _scan(dir), referenced, grace, nowOverride ?? DateTime.now());
      var removed = 0;
      var freed = 0;
      for (final f in orphans) {
        try {
          await File(f.path).delete();
          removed++;
          freed += f.size;
        } catch (_) {
          // 单张删不掉不连累其余，下次启动再清。
        }
      }
      return (removed: removed, freedBytes: freed, skipped: false);
    } catch (_) {
      return (removed: 0, freedBytes: 0, skipped: true);
    }
  }

  /// 本机空间可见：保险柜里全部普通文件的张数与字节（不打扰，
  /// 只在「我的」一行展示，与小程序 profile 同口径）。
  static Future<({int count, int bytes})> usage(
      {Directory? dirOverride}) async {
    try {
      final dir = dirOverride ?? await _photoDir();
      if (!await dir.exists()) return (count: 0, bytes: 0);
      var count = 0;
      var bytes = 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        count++;
        bytes += await entity.length();
      }
      return (count: count, bytes: bytes);
    } catch (_) {
      return (count: 0, bytes: 0);
    }
  }
}

class PhotoFileInfo {
  const PhotoFileInfo({
    required this.path,
    required this.name,
    required this.size,
    required this.modified,
  });
  final String path;
  final String name;
  final int size;
  final DateTime modified;
}
