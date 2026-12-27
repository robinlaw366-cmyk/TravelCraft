import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
        contains('version: 2.13.0+2130'));
    expect(
        '2.13.0'
            .allMatches(File('lib/screens/profile/settings_page.dart')
                .readAsStringSync())
            .length,
        2);
    expect(profile, contains("applicationVersion: '2.13.0'"));
  });
}
