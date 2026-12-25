import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/utils/aa_split.dart';
import 'package:travelcraft/utils/alignment_rules.dart';
import 'package:travelcraft/utils/example_guide.dart';

CardItem _card(String id, CardType type, {String? time, double? lat, double? lng}) =>
    CardItem(
      objectId: id,
      type: type,
      locationName: id,
      travelDate: DateTime(2026, 12, 30),
      time: time,
      latitude: lat,
      longitude: lng,
      sortOrder: 0,
      guideId: 'g1',
    );

Guide _guide(String title, String dest, DateTime start, {DateTime? created}) =>
    Guide(
      objectId: title,
      title: title,
      destination: dest,
      startDate: start,
      endDate: start.add(const Duration(days: 2)),
      ownerId: 'me',
      createdAt: created,
    );

void main() {
  group('预算默认估算（规格附录）', () {
    test('默认表 景点60/美食80/住宿320', () {
      expect(defaultEstimatedCost(CardType.spot), 60);
      expect(defaultEstimatedCost(CardType.food), 80);
      expect(defaultEstimatedCost(CardType.hotel), 320);
    });
    test('空值预填标 auto，用户值含 0 不覆盖', () {
      expect(fillEstimatedCost(CardType.food, null), (cost: 80.0, auto: true));
      expect(fillEstimatedCost(CardType.food, 0), (cost: 0.0, auto: false));
      expect(fillEstimatedCost(CardType.spot, 25), (cost: 25.0, auto: false));
    });
  });

  group('自动排时段', () {
    test('首站 09:00 顺排，停留+无坐标路程30', () {
      final plan = planSchedule([
        _card('a', CardType.spot),
        _card('b', CardType.food),
        _card('c', CardType.hotel),
      ]);
      expect(plan.updates['a'], '09:00');
      expect(plan.updates['b'], '11:30'); // 09:00+120+30
      expect(plan.updates['c'], '18:00'); // 住宿最早 18:00
      expect(plan.conflicts, isEmpty);
    });
    test('锚点不改，赶不上列冲突', () {
      final plan = planSchedule([
        _card('a', CardType.spot),
        _card('b', CardType.spot, time: '10:00'),
      ]);
      expect(plan.updates.containsKey('b'), isFalse);
      expect(plan.conflicts.single, contains('赶不到'));
    });
    test('超过 22:30 列冲突', () {
      final plan = planSchedule([
        _card('a', CardType.spot, time: '21:00'),
        _card('b', CardType.spot),
      ]);
      expect(plan.conflicts.single, contains('22:30'));
    });
    test('住宿首站 20:00', () {
      final plan = planSchedule([_card('h', CardType.hotel)]);
      expect(plan.updates['h'], '20:00');
    });
  });

  group('碎片自动归类', () {
    final now = DateTime(2026, 12, 25);
    test('目的地命中优先', () {
      final guides = [
        _guide('成都行', '成都', DateTime(2026, 12, 28)),
        _guide('大理行', '大理', DateTime(2027, 1, 10)),
      ];
      final rec = recommendGuide('大理洱海想去', guides, now: now);
      expect(rec!.guide.title, '大理行');
      expect(rec.reason, contains('命中'));
    });
    test('无命中取即将开始最近', () {
      final guides = [
        _guide('远', '西安', DateTime(2027, 2, 1)),
        _guide('近', '成都', DateTime(2026, 12, 28)),
      ];
      expect(recommendGuide('随便记', guides, now: now)!.guide.title, '近');
    });
    test('日期映射 第X天/明天/周六/默认首日', () {
      final g = _guide('大理行', '大理', DateTime(2026, 12, 30)); // 周三..周五
      expect(fragmentDate('第2天去喜洲', g, now: now), DateTime(2026, 12, 31));
      expect(fragmentDate('Day9 超界', g, now: now), DateTime(2027, 1, 1));
      expect(fragmentDate('没日期', g, now: now), DateTime(2026, 12, 30));
      final g2 = _guide('周末', '成都', DateTime(2026, 12, 25));
      expect(fragmentDate('周六去', g2, now: now), DateTime(2026, 12, 26));
    });
  });

  group('记账一句话解析', () {
    final members = ['我', '小明', '小红'];
    test('晚餐火锅 320 我付的', () {
      final p = parseExpenseLine('晚餐火锅 320 我付的', members)!;
      expect(p.title, '晚餐火锅');
      expect(p.amount, 320);
      expect(p.payer, '我');
      expect(p.participants, members);
    });
    test('¥ 与成员付款 + 和X平摊', () {
      final p = parseExpenseLine('打车 ¥86 小明付了 和小红平摊', members)!;
      expect(p.amount, 86);
      expect(p.payer, '小明');
      expect(p.participants, ['小明', '小红']);
      expect(p.title, '打车');
    });
    test('无金额失败', () {
      expect(parseExpenseLine('晚餐我付的', members), isNull);
    });
  });

  group('天气打包清单', () {
    test('高温+大雨+温差', () {
      final items = packingChecklist(const WeatherSummary(
          maxTemp: 33, minTemp: 20, precipProbability: 70, hasRain: true));
      expect(items, containsAll(['防晒霜', '折叠伞', '防水袋', '证件']));
    });
    test('严寒有雪', () {
      final items = packingChecklist(const WeatherSummary(
          maxTemp: 2, minTemp: -5, hasSnow: true));
      expect(items, containsAll(['羽绒服', '防滑鞋', '厚外套']));
      expect(
          departureReminder(const WeatherSummary(
              maxTemp: 2, minTemp: -5, hasSnow: true)),
          contains('防滑鞋'));
    });
  });

  test('复制结算单文本含余额与转账', () {
    final text = buildSettlementText(
      guideTitle: '大理行',
      members: ['我', '小明'],
      expenses: const [
        AaExpense(
            id: '1', payer: '我', amount: 100, participants: ['我', '小明'], note: '晚餐'),
      ],
    );
    expect(text, contains('AA 结算单'));
    expect(text, contains('小明 → 我 ¥50.00'));
  });

  test('示例行程大理三日带坐标时间花费', () {
    final g = buildExampleGuide(ownerId: 'me', now: DateTime(2026, 12, 25));
    expect(g.title, contains('示例'));
    final cards = buildExampleCards('gid', g.startDate);
    expect(cards.length, 9);
    expect(cards.every((c) => c.hasLocation && c.time != null), isTrue);
  });

  test('estimatedCostAuto 序列化往返', () {
    final c = _card('a', CardType.spot)
        .copyWith(estimatedCost: 60, estimatedCostAuto: true);
    final back = CardItem.fromMap(c.toMap());
    expect(back.estimatedCost, 60);
    expect(back.estimatedCostAuto, isTrue);
  });
}
