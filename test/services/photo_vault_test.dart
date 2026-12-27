import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/models/journal_book.dart';
import 'package:travelcraft/services/journal_book_store.dart';
import 'package:travelcraft/services/photo_vault.dart';

// 2.13.0 照片孤儿清理：引用中（主库/轮换备份/隔离/仅文件名）
// 一张不删，无引用且过宽限才删，引用不可证整轮跳过。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const inMain = '11111111-1111-4111-8111-111111111111.jpg';
  const inBackup = '22222222-2222-4222-8222-222222222222.jpg';
  const inQuarantine = '33333333-3333-4333-8333-333333333333.jpg';
  const orphanOld = '44444444-4444-4444-8444-444444444444.jpg';
  const orphanFresh = '55555555-5555-4555-8555-555555555555.jpg';
  const foreign = 'keep-me.txt';

  late Directory dir;

  Future<File> make(String name, {required bool old}) async {
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(List.filled(100, 7));
    await f.setLastModified(
        DateTime.now().subtract(old ? const Duration(days: 2) : Duration.zero));
    return f;
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('photo_vault_test');
    await make(inMain, old: true);
    await make(inBackup, old: true);
    await make(inQuarantine, old: true);
    await make(orphanOld, old: true);
    await make(orphanFresh, old: false);
    await make(foreign, old: true);
    // 主库只以文件名引用（容器路径已变），备份/隔离各护一张。
    SharedPreferences.setMockInitialValues({
      'journal_books_v1': '[{"cover":"/old/container/journal_photos/$inMain"}]',
      'journal_books_v1_backup': '[{"cover":"${dir.path}/$inBackup"}]',
      'journal_books_v1_quarantine': 'broken::$inQuarantine',
    });
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('手动清理：引用中不删，宽限内不删，异名文件不动', () async {
    final r = await PhotoVault.cleanupOrphans(dirOverride: dir);
    expect(r.skipped, isFalse);
    expect(r.removed, 1);
    expect(r.freedBytes, 100);
    for (final name in [inMain, inBackup, inQuarantine, orphanFresh, foreign]) {
      expect(await File('${dir.path}/$name').exists(), isTrue, reason: name);
    }
    expect(await File('${dir.path}/$orphanOld').exists(), isFalse);
  });

  test('启动清理无宽限：新鲜孤儿也清，引用中仍不删', () async {
    final r =
        await PhotoVault.cleanupOrphans(grace: Duration.zero, dirOverride: dir);
    expect(r.removed, 2);
    expect(await File('${dir.path}/$inMain').exists(), isTrue);
    expect(await File('${dir.path}/$foreign').exists(), isTrue);
  });

  test('fail-closed：journal 三个 key 都不存在时整轮跳过', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
    final r =
        await PhotoVault.cleanupOrphans(grace: Duration.zero, dirOverride: dir);
    expect(r.skipped, isTrue);
    expect(r.removed, 0);
    expect(await File('${dir.path}/$orphanOld').exists(), isTrue);
  });

  test('usage 数全部普通文件；orphanFiles 纯判定', () async {
    final u = await PhotoVault.usage(dirOverride: dir);
    expect(u.count, 6);
    expect(u.bytes, 600);
    final now = DateTime(2026, 12, 27);
    PhotoFileInfo info(String name, DateTime m) =>
        PhotoFileInfo(path: '/x/$name', name: name, size: 1, modified: m);
    final orphans = PhotoVault.orphanFiles(
      [
        info('a.jpg', now.subtract(const Duration(days: 1))),
        info('b.jpg', now),
        info('c.jpg', now.subtract(const Duration(days: 1))),
      ],
      'ref c.jpg only',
      const Duration(minutes: 10),
      now,
    );
    expect(orphans.map((f) => f.name), ['a.jpg']);
  });

  test('源码审计：启动清理与本机空间行接线不回潮', () {
    expect(File('lib/main.dart').readAsStringSync(),
        contains('cleanupOrphans(grace: Duration.zero)'));
    final profile = File('lib/screens/profile/profile_page_content.dart')
        .readAsStringSync();
    expect(profile, contains('本机空间'));
    expect(profile, contains('PhotoVault.cleanupOrphans()'));
    // 版本同步清单：pubspec/设置×2/我的关于
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('version: 2.14.0+2140'));
    expect(
        '2.14.0'
            .allMatches(File('lib/screens/profile/settings_page.dart')
                .readAsStringSync())
            .length,
        2);
    expect(profile, contains("applicationVersion: '2.14.0'"));
  });

  // 2.14.0 路径自愈：只重拼保险柜自己的文件，非保险柜路径
  // 原样返回；落盘修正只写目标真实存在的，修不了留数据。
  test('resolveDisplay：容器前缀失效重拼，非保险柜路径不改道', () {
    const vault = '/new/container/Documents/journal_photos';
    // 旧容器绝对路径 → 当前保险柜目录＋文件名
    expect(
        PhotoVault.resolveDisplay(
            '/old/container/Documents/journal_photos/$inMain',
            dirOverride: vault),
        '$vault/$inMain');
    // 相对路径与裸文件名同样回找
    expect(
        PhotoVault.resolveDisplay('journal_photos/$inMain',
            dirOverride: vault),
        '$vault/$inMain');
    expect(PhotoVault.resolveDisplay(inMain, dirOverride: vault),
        '$vault/$inMain');
    // 已是当前路径：不变
    expect(PhotoVault.resolveDisplay('$vault/$inMain', dirOverride: vault),
        '$vault/$inMain');
    // keep 拷贝失败回退的相册原路径（非 uuid 名）：不改道
    expect(
        PhotoVault.resolveDisplay('/var/mobile/Media/DCIM/IMG_0001.jpg',
            dirOverride: vault),
        '/var/mobile/Media/DCIM/IMG_0001.jpg');
    // uuid 名但不在 journal_photos 段：不是保险柜文件，不猜
    expect(
        PhotoVault.resolveDisplay('/elsewhere/$inMain', dirOverride: vault),
        '/elsewhere/$inMain');
    // 旧攻略 URL、空串：原样
    expect(
        PhotoVault.resolveDisplay('https://example.com/cover.jpg',
            dirOverride: vault),
        'https://example.com/cover.jpg');
    expect(PhotoVault.resolveDisplay('', dirOverride: vault), '');
  });

  test('repairStoredPaths：目标存在才落盘，修不了原样保留不丢引用', () async {
    const missing = '66666666-6666-4666-8666-666666666666.jpg';
    CanvasElement photo(String id, String content) => CanvasElement(
        id: id, type: CanvasElementType.photo, content: content, x: 0.5, y: 0.5);
    final book = JournalBook(
      id: 'b1',
      title: '自愈测试',
      destination: '',
      updatedAt: DateTime(2026, 12, 27),
      pages: [
        JournalPage(id: 'p1', elements: [
          // 旧容器路径，文件在当前保险柜（dir）里 → 修正
          photo('e1', '/old/container/journal_photos/$inMain'),
          // 异机备份路径，目标文件不存在 → 原样保留
          photo('e2', '/other/phone/journal_photos/$missing'),
          // 相册原路径回退 → 不动
          photo('e3', '/var/mobile/Media/DCIM/IMG_0001.jpg'),
          // 用户文字含路径样式文本 → 不是照片元素，绝不改写
          const CanvasElement(
              id: 'e4',
              type: CanvasElementType.text,
              content: '路径 /old/container/journal_photos/$inMain 记一下',
              x: 0.5,
              y: 0.5),
        ]),
      ],
    );
    SharedPreferences.setMockInitialValues({
      'journal_books_v1': jsonEncode([book.toMap()]),
    });
    final repaired = await PhotoVault.repairStoredPaths(dirOverride: dir);
    expect(repaired, 1);
    final loaded = await JournalBookStore().load();
    final els = loaded.single.pages.single.elements;
    expect(els[0].content, '${dir.path}/$inMain');
    expect(els[1].content, '/other/phone/journal_photos/$missing');
    expect(els[2].content, '/var/mobile/Media/DCIM/IMG_0001.jpg');
    expect(els[3].content, contains('/old/container/journal_photos/'));
    // 幂等：再跑一遍无可修
    expect(await PhotoVault.repairStoredPaths(dirOverride: dir), 0);
  });

  test('源码审计：全部照片显示面走 resolveDisplay，无直读 content', () {
    // grep 全量：lib 里 Image.file 只许出现在画布与封面两处，
    // 且都必须经 PhotoVault.resolveDisplay（将来新增显示面
    // 直读 e.content 会被这里拦下）。
    final dartFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    var imageFileCount = 0;
    for (final f in dartFiles) {
      final src = f.readAsStringSync();
      for (final m in RegExp(r'Image\.file\(([^)]*)\)').allMatches(src)) {
        imageFileCount++;
        expect(m.group(1), contains('PhotoVault.resolveDisplay'),
            reason: '${f.path} 照片显示面未走路径自愈: ${m.group(0)}');
      }
      expect(src, isNot(contains('FileImage(')),
          reason: '${f.path} 新增 FileImage 显示面须走 resolveDisplay');
    }
    expect(imageFileCount, 2);
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('PhotoVault.prime()'));
    expect(main, contains('repairStoredPaths()'));
  });
}
