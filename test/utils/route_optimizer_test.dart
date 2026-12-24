import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/utils/route_optimizer.dart';

CardItem _card(
  String name,
  double? lat,
  double? lng, {
  int order = 0,
  String? time,
  CardType type = CardType.spot,
  int dayOffset = 0,
  int? transportDistance,
}) =>
    CardItem(
      objectId: 'id-$name',
      type: type,
      locationName: name,
      travelDate: DateTime(2026, 5, 1).add(Duration(days: dayOffset)),
      time: time,
      latitude: lat,
      longitude: lng,
      sortOrder: order,
      guideId: 'g1',
      nextTransport: transportDistance != null ? TransportType.car : null,
      transportDistance: transportDistance,
      transportDuration: transportDistance != null ? 1800 : null,
    );

void main() {
  group('optimizeDay', () {
    test('明显回头路被优化，距离显著减少', () {
      // 沿经线排开的四站，原顺序 A→D→B→C 来回折返
      final cards = [
        _card('A', 25.60, 100.10, order: 0),
        _card('D', 25.90, 100.10, order: 1),
        _card('B', 25.70, 100.10, order: 2),
        _card('C', 25.80, 100.10, order: 3),
      ];
      final result = optimizeDay(DateTime(2026, 5, 1), cards);
      expect(result.changed, isTrue);
      expect(result.after.map((c) => c.locationName), ['A', 'B', 'C', 'D']);
      expect(result.afterKm, lessThan(result.beforeKm * 0.5));
    });

    test('住宿固定在最后', () {
      final cards = [
        _card('酒店', 25.65, 100.10, order: 0, type: CardType.hotel),
        _card('远站', 25.90, 100.10, order: 1),
        _card('近站', 25.70, 100.10, order: 2),
        _card('中站', 25.80, 100.10, order: 3),
      ];
      final result = optimizeDay(DateTime(2026, 5, 1), cards);
      expect(result.after.last.locationName, '酒店');
      expect(result.afterKm, lessThanOrEqualTo(result.beforeKm));
    });

    test('单站/空/无坐标不崩且不改顺序', () {
      final single = [_card('A', 25.6, 100.1)];
      expect(optimizeDay(DateTime(2026, 5, 1), single).changed, isFalse);
      expect(optimizeDay(DateTime(2026, 5, 1), []).after, isEmpty);

      final noCoords = [
        _card('A', null, null, order: 0),
        _card('B', null, null, order: 1),
        _card('C', null, null, order: 2),
      ];
      final r = optimizeDay(DateTime(2026, 5, 1), noCoords);
      expect(r.changed, isFalse);
      expect(r.noLocationCount, 3);
      expect(r.beforeKm, 0);
    });

    test('无坐标站点锚定原位，有坐标站点填空位', () {
      final cards = [
        _card('A', 25.60, 100.10, order: 0),
        _card('无坐标备忘', null, null, order: 1),
        _card('D', 25.90, 100.10, order: 2),
        _card('B', 25.70, 100.10, order: 3),
        _card('C', 25.80, 100.10, order: 4),
      ];
      final result = optimizeDay(DateTime(2026, 5, 1), cards);
      expect(result.after[1].locationName, '无坐标备忘');
      expect(result.afterKm, lessThan(result.beforeKm));
    });

    test('已是顺路时距离不增、不乱改', () {
      final cards = [
        _card('A', 25.60, 100.10, order: 0),
        _card('B', 25.70, 100.10, order: 1),
        _card('C', 25.80, 100.10, order: 2),
        _card('D', 25.90, 100.10, order: 3),
      ];
      final result = optimizeDay(DateTime(2026, 5, 1), cards);
      expect(result.afterKm, lessThanOrEqualTo(result.beforeKm + 1e-9));
      expect(result.changed, isFalse);
    });

    test('位置变化的定时间站点被列出提示', () {
      final cards = [
        _card('A', 25.60, 100.10, order: 0, time: '09:00'),
        _card('D', 25.90, 100.10, order: 1, time: '10:00'),
        _card('B', 25.70, 100.10, order: 2, time: '11:00'),
        _card('C', 25.80, 100.10, order: 3),
      ];
      final result = optimizeDay(DateTime(2026, 5, 1), cards);
      expect(result.movedTimedNames, contains('10:00 D'));
      expect(result.movedTimedNames, contains('11:00 B'));
      // 起点 A 没动，不应出现在提示里
      expect(result.movedTimedNames.any((n) => n.contains(' A')), isFalse);
    });
  });

  group('optimizeGuide', () {
    test('按天优化不跨天，cardsToPersist 重新编号并清旧交通指标', () {
      final cards = [
        _card('A', 25.60, 100.10, order: 0, transportDistance: 30000),
        _card('D', 25.90, 100.10, order: 1),
        _card('B', 25.70, 100.10, order: 2),
        _card('C', 25.80, 100.10, order: 3),
        _card('次日站', 25.65, 100.12, order: 4, dayOffset: 1),
      ];
      final result = optimizeGuide(cards);
      expect(result.days.length, 2);
      expect(result.anyChanged, isTrue);
      expect(result.afterKm, lessThan(result.beforeKm));

      final persist = result.cardsToPersist();
      // 次日站 sortOrder 仍为 4 且当天未变，不需要持久化
      expect(persist.any((c) => c.locationName == '次日站'), isFalse);
      final a = persist.firstWhere((c) => c.locationName == 'A');
      expect(a.sortOrder, 0);
      // 旧路段距离/时长清空，交通方式保留
      expect(a.transportDistance, isNull);
      expect(a.transportDuration, isNull);
      expect(a.nextTransport, TransportType.car);
      // 新编号与新顺序一致
      final byOrder = [...persist]
        ..sort((x, y) => x.sortOrder.compareTo(y.sortOrder));
      expect(byOrder.map((c) => c.locationName),
          containsAllInOrder(['B', 'C', 'D']));
    });

    test('距离不增（随机-ish 固定样本）', () {
      final cards = [
        _card('P1', 25.61, 100.11, order: 0),
        _card('P2', 25.95, 100.30, order: 1),
        _card('P3', 25.63, 100.25, order: 2),
        _card('P4', 25.88, 100.12, order: 3),
        _card('P5', 25.70, 100.28, order: 4),
        _card('P6', 25.99, 100.15, order: 5),
      ];
      final result = optimizeGuide(cards);
      expect(result.afterKm, lessThanOrEqualTo(result.beforeKm + 1e-9));
      expect(result.days.single.after.first.locationName, 'P1');
    });
  });
}
