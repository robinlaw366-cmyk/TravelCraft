import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/services/fragment_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('碎片收件箱增删与持久化', () async {
    final store = FragmentStore();
    final a = await store.add('洱海边那家咖啡馆');
    await store.add('  双廊日落  ');
    var list = await store.load();
    expect(list, hasLength(2));
    expect(list.first.text, '双廊日落'); // 新的在前、已 trim
    await store.remove(a!.id);
    list = await store.load();
    expect(list.single.text, '双廊日落');
    expect(await store.add('   '), isNull);
  });

  test('整表损坏回退备份且坏原文隔离，不被下一次保存覆盖没', () async {
    final store = FragmentStore();
    await store.add('第一条');
    await store.add('第二条'); // 备份轮换到只含第一条的版本
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('fragments_v1', '{坏掉的JSON');
    final restored = await store.load();
    expect(restored.map((f) => f.text), ['第一条']);
    expect(prefs.getString('fragments_v1_quarantine'), '{坏掉的JSON');
  });
}
