import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/services/aa_store.dart';
import 'package:travelcraft/services/fragment_store.dart';
import 'package:travelcraft/utils/aa_split.dart';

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

  test('AA 成员与账目按攻略持久化', () async {
    final store = AaStore();
    await store.saveMembers('g1', ['小明', '小红']);
    await store.addExpense(
        'g1',
        AaExpense(
            id: 'e1',
            payer: '小明',
            amount: 88,
            participants: ['小明', '小红'],
            note: '火锅'));
    expect(await store.loadMembers('g1'), ['小明', '小红']);
    final expenses = await store.loadExpenses('g1');
    expect(expenses.single.note, '火锅');
    expect(await store.loadExpenses('other'), isEmpty);
    await store.removeExpense('g1', 'e1');
    expect(await store.loadExpenses('g1'), isEmpty);
  });
}
