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
}
