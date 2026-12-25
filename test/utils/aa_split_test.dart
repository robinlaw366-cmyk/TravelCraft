import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/utils/aa_split.dart';

void main() {
  group('AA 分摊', () {
    test('两人一笔：余额与转账', () {
      final expenses = [
        AaExpense(
            id: '1',
            payer: '小明',
            amount: 100,
            participants: ['小明', '小红'],
            note: '午饭'),
      ];
      final balances = computeBalances(['小明', '小红'], expenses);
      expect(balances['小明'], 50);
      expect(balances['小红'], -50);
      final transfers = settleTransfers(balances);
      expect(transfers, hasLength(1));
      expect(transfers.single.from, '小红');
      expect(transfers.single.to, '小明');
      expect(transfers.single.amount, 50);
    });

    test('三人多笔最简转账且总额守恒', () {
      final expenses = [
        AaExpense(
            id: '1', payer: 'A', amount: 90, participants: ['A', 'B', 'C']),
        AaExpense(id: '2', payer: 'B', amount: 60, participants: ['A', 'B']),
        AaExpense(id: '3', payer: 'C', amount: 30, participants: ['C']),
      ];
      final balances = computeBalances(['A', 'B', 'C'], expenses);
      // A: 90-30-30=30; B: 60-30-30=0; C: 30-30-30=-30
      expect(balances['A'], 30);
      expect(balances['B'], 0);
      expect(balances['C'], -30);
      final transfers = settleTransfers(balances);
      expect(transfers, hasLength(1));
      expect(transfers.single.from, 'C');
      expect(transfers.single.to, 'A');
    });

    test('除不尽按分取整，余额总和为零', () {
      final expenses = [
        AaExpense(
            id: '1', payer: 'A', amount: 100, participants: ['A', 'B', 'C']),
      ];
      final balances = computeBalances(['A', 'B', 'C'], expenses);
      final sum = balances.values.fold<double>(0, (a, b) => a + b);
      expect(sum.abs(), lessThan(0.001));
      final transfers = settleTransfers(balances);
      final total = transfers.fold<double>(0, (a, t) => a + t.amount);
      expect(total, closeTo(66.66, 0.01));
    });

    test('空账目与单人', () {
      expect(computeBalances(['A'], []), {'A': 0.0});
      expect(settleTransfers({'A': 0.0}), isEmpty);
    });

    test('序列化往返与坏数据容错', () {
      final e = AaExpense(
          id: 'x',
          payer: 'A',
          amount: 12.5,
          participants: ['A', 'B'],
          note: '打车');
      final back = AaExpense.fromMap(e.toMap());
      expect(back.payer, 'A');
      expect(back.amount, 12.5);
      expect(back.participants, ['A', 'B']);
      final bad = AaExpense.fromMap({'amount': 'abc'});
      expect(bad.amount, 0);
      expect(bad.participants, isEmpty);
    });
  });
}
