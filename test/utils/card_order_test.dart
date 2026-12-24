import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/utils/card_order.dart';

CardItem _card(
  String name, {
  String? id,
  int order = 0,
  String? time,
  double? lat,
  double? lng,
  int dayOffset = 0,
}) =>
    CardItem(
      objectId: id ?? 'id-$name',
      type: CardType.spot,
      locationName: name,
      travelDate: DateTime(2026, 5, 1).add(Duration(days: dayOffset)),
      time: time,
      latitude: lat,
      longitude: lng,
      sortOrder: order,
      guideId: 'g1',
    );

void main() {
  group('sortedForDisplay', () {
    test('日期 → sortOrder → 时间 → 名称', () {
      final cards = [
        _card('第二天', order: 0, dayOffset: 1),
        _card('B', order: 1, time: '09:00'),
        _card('A', order: 1, time: '08:00'),
        _card('第一', order: 0, time: '20:00'),
      ];
      expect(
        sortedForDisplay(cards).map((c) => c.locationName),
        ['第一', 'A', 'B', '第二天'],
      );
    });

    test('不改原列表', () {
      final cards = [_card('B', order: 1), _card('A', order: 0)];
      sortedForDisplay(cards);
      expect(cards.first.locationName, 'B');
    });
  });

  group('isSameCard', () {
    test('objectId 相同为同一张', () {
      expect(isSameCard(_card('A', id: 'x'), _card('A改名', id: 'x')), isTrue);
    });

    test('两张无 id 卡片不误判为同一张', () {
      final a = _card('A')..toMap();
      final noId1 = CardItem(
        type: CardType.spot,
        locationName: 'A',
        travelDate: DateTime(2026, 5, 1),
        sortOrder: 0,
        guideId: 'g1',
      );
      final noId2 = CardItem(
        type: CardType.spot,
        locationName: 'B',
        travelDate: DateTime(2026, 5, 1),
        sortOrder: 1,
        guideId: 'g1',
      );
      expect(isSameCard(noId1, noId2), isFalse);
      expect(isSameCard(noId1, noId1), isTrue);
      expect(isSameCard(a, null), isFalse);
    });
  });

  group('地图联动序号', () {
    final cards = [
      _card('无坐标', order: 0),
      _card('洱海', order: 1, lat: 25.7, lng: 100.2),
      _card('古城', order: 2, lat: 25.69, lng: 100.16),
      _card('次日站', order: 3, lat: 25.9, lng: 100.19, dayOffset: 1),
    ];

    test('locatedInDisplayOrder 只含有坐标且保持顺序', () {
      expect(
        locatedInDisplayOrder(cards).map((c) => c.locationName),
        ['洱海', '古城', '次日站'],
      );
    });

    test('markerSequenceOf 与标记序号一致，无坐标为 null', () {
      expect(markerSequenceOf(cards, cards[1]), 1);
      expect(markerSequenceOf(cards, cards[2]), 2);
      expect(markerSequenceOf(cards, cards[3]), 3);
      expect(markerSequenceOf(cards, cards[0]), isNull);
    });

    test('displayIndexOfCard 给出滚动目标下标', () {
      expect(displayIndexOfCard(cards, cards[2]), 2);
      expect(displayIndexOfCard(cards, _card('不存在')), isNull);
    });
  });
}
