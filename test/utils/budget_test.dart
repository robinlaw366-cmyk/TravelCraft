import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/utils/budget.dart';
import 'package:travelcraft/utils/trip_health.dart';

Guide _guide({double? budget}) => Guide(
      objectId: 'g1',
      title: '测试攻略',
      destination: '大理',
      startDate: DateTime(2026, 5, 1),
      endDate: DateTime(2026, 5, 2),
      ownerId: 'me',
      totalBudget: budget,
    );

CardItem _card(String name, int order, {double? cost}) => CardItem(
      objectId: 'c$order',
      type: CardType.spot,
      locationName: name,
      travelDate: DateTime(2026, 5, 1),
      time: '${9 + order}:00',
      latitude: 25.70 + order * 0.01,
      longitude: 100.16,
      sortOrder: order,
      guideId: 'g1',
      estimatedCost: cost,
    );

void main() {
  group('模型向后兼容', () {
    test('旧数据无预算字段不崩', () {
      final guide = Guide.fromMap({
        'title': '旧攻略',
        'destination': '成都',
        'startDate': '2026-05-01',
        'endDate': '2026-05-03',
      });
      expect(guide.totalBudget, isNull);
      final card = CardItem.fromMap({
        'locationName': '宽窄巷子',
        'travelDate': '2026-05-01',
        'guideId': 'g1',
      });
      expect(card.estimatedCost, isNull);
    });

    test('预算字段字符串数字容错 + toMap 往返', () {
      final guide = Guide.fromMap({
        'title': 't',
        'destination': 'd',
        'startDate': '2026-05-01',
        'endDate': '2026-05-02',
        'totalBudget': '5000',
      });
      expect(guide.totalBudget, 5000);
      expect(Guide.fromMap(guide.toMap()).totalBudget, 5000);
      final card = _card('a', 0, cost: 60);
      expect(CardItem.fromMap(card.toMap()).estimatedCost, 60);
    });
  });

  group('budget 纯逻辑', () {
    test('合计/比例/格式化/解析', () {
      final cards = [_card('a', 0, cost: 1000), _card('b', 1), _card('c', 2, cost: 500)];
      expect(estimatedCostTotal(cards), 1500);
      expect(costedCardCount(cards), 2);
      expect(budgetRatio(_guide(budget: 3000), cards), 0.5);
      expect(budgetRatio(_guide(), cards), isNull);
      expect(formatMoney(12345), '¥12,345');
      expect(parseMoneyInput('¥5,000元'), 5000);
      expect(parseMoneyInput(''), isNull);
      expect(parseMoneyInput('abc'), isNull);
      expect(parseMoneyInput('-100'), isNull);
    });
  });

  group('体检预算检查', () {
    test('没填总预算不提示', () {
      final report = analyzeTrip(_guide(), [_card('a', 0, cost: 99999)]);
      expect(report.issues.where((i) => i.code.startsWith('budget')), isEmpty);
    });

    test('超预算 20% 以上严重', () {
      final report = analyzeTrip(
          _guide(budget: 1000), [_card('a', 0, cost: 800), _card('b', 1, cost: 500)]);
      final issue = report.issues.firstWhere((i) => i.code.startsWith('budget'));
      expect(issue.severity, HealthSeverity.serious);
    });

    test('刚超预算提醒', () {
      final report = analyzeTrip(_guide(budget: 1000), [_card('a', 0, cost: 1100)]);
      final issue = report.issues.firstWhere((i) => i.code.startsWith('budget'));
      expect(issue.severity, HealthSeverity.warning);
    });

    test('接近用满且有站点没估价给建议', () {
      final report = analyzeTrip(
          _guide(budget: 1000), [_card('a', 0, cost: 950), _card('b', 1)]);
      final issue = report.issues.firstWhere((i) => i.code.startsWith('budget'));
      expect(issue.severity, HealthSeverity.suggestion);
    });

    test('预算内无提示', () {
      final report = analyzeTrip(_guide(budget: 5000), [_card('a', 0, cost: 1000)]);
      expect(report.issues.where((i) => i.code.startsWith('budget')), isEmpty);
    });
  });
}
