import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/utils/today_copilot.dart';

Guide _guide() => Guide(
      objectId: 'g1',
      title: '大理三日',
      destination: '大理',
      startDate: DateTime(2026, 5, 1),
      endDate: DateTime(2026, 5, 3),
      ownerId: 'me',
    );

CardItem _card(String name, int day, String? time, int order,
        {double? lat, double? lng, TransportType? transport}) =>
    CardItem(
      objectId: 'c$order-$day',
      type: CardType.spot,
      locationName: name,
      travelDate: DateTime(2026, 5, day),
      time: time,
      latitude: lat,
      longitude: lng,
      sortOrder: order,
      guideId: 'g1',
      nextTransport: transport,
    );

void main() {
  final cards = [
    _card('洱海生态廊道', 2, '09:00', 0, lat: 25.70, lng: 100.16),
    _card('喜洲古镇', 2, '13:00', 1, lat: 25.85, lng: 100.13),
    _card('双廊古镇', 2, '17:00', 2, lat: 25.91, lng: 100.19),
    _card('大理古城', 1, '10:00', 0),
  ];

  group('pickCopilotDay', () {
    test('旅行中展示今天', () {
      final day = pickCopilotDay(_guide(), cards, DateTime(2026, 5, 2, 8));
      expect(day.isToday, isTrue);
      expect(day.cards.length, 3);
    });

    test('还没出发展示第一天并说明', () {
      final day = pickCopilotDay(_guide(), cards, DateTime(2026, 4, 28));
      expect(day.isToday, isFalse);
      expect(day.day, DateTime(2026, 5, 1));
      expect(day.note, contains('还没出发'));
      expect(day.cards.single.locationName, '大理古城');
    });

    test('已结束展示最后一天回顾', () {
      final day = pickCopilotDay(_guide(), cards, DateTime(2026, 5, 10));
      expect(day.day, DateTime(2026, 5, 3));
      expect(day.note, contains('已结束'));
    });

    test('今天没排站点仍展示今天空状态', () {
      final day = pickCopilotDay(_guide(), cards, DateTime(2026, 5, 3, 9));
      expect(day.isToday, isTrue);
      expect(day.cards, isEmpty);
      expect(day.note, contains('自由活动'));
    });
  });

  group('nextStop', () {
    final dayCards = cards.where((c) => c.travelDate.day == 2).toList();

    test('按时间取下一站，跳过已打勾', () {
      final next =
          nextStop(dayCards, DateTime(2026, 5, 2, 10), {'c0-2'});
      expect(next?.locationName, '喜洲古镇');
    });

    test('全部打勾返回 null', () {
      final next = nextStop(
          dayCards, DateTime(2026, 5, 2, 10), {'c0-2', 'c1-2', 'c2-2'});
      expect(next, isNull);
    });

    test('时间都过了取第一个未打勾', () {
      final next = nextStop(dayCards, DateTime(2026, 5, 2, 23), {'c0-2'});
      expect(next?.locationName, '喜洲古镇');
    });
  });

  group('countdown 与 leg 估算', () {
    test('倒计时文案', () {
      final card = _card('喜洲古镇', 2, '13:00', 1);
      expect(nextStopCountdown(card, DateTime(2026, 5, 2, 11, 30)),
          contains('1 小时 30 分钟'));
      expect(nextStopCountdown(card, DateTime(2026, 5, 2, 12, 45)),
          contains('15 分钟'));
      expect(nextStopCountdown(card, DateTime(2026, 5, 2, 13, 5)),
          contains('就是现在'));
    });

    test('相邻段估算标注估算且有距离时长', () {
      final leg = estimateLeg(cards[0], cards[1]);
      expect(leg, isNotNull);
      expect(leg!.isEstimate, isTrue);
      expect(leg.distanceKm, greaterThan(10));
      expect(leg.durationMinutes, greaterThan(0));
    });

    test('缺坐标返回 null', () {
      expect(estimateLeg(_card('a', 2, '09:00', 0), cards[1]), isNull);
    });

    test('优先用已存交通距离时长', () {
      final from = cards[0].copyWith(
        nextTransport: TransportType.car,
        transportDistance: 20000,
        transportDuration: 1800,
      );
      final leg = estimateLeg(from, cards[1]);
      expect(leg!.distanceKm, 20);
      expect(leg.durationMinutes, 30);
    });
  });
}
