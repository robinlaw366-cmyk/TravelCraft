import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/utils/today_copilot.dart';

CardItem _card(String id, String? time, int order) => CardItem(
      objectId: id,
      type: CardType.spot,
      locationName: id,
      travelDate: DateTime(2026, 5, 1),
      time: time,
      sortOrder: order,
      guideId: 'g1',
    );

void main() {
  group('shiftStopTimes 延误顺延', () {
    test('从指定站起后续有时间站点顺延，无时间不动', () {
      final cards = [
        _card('a', '09:00', 0),
        _card('b', '10:30', 1),
        _card('c', null, 2),
        _card('d', '12:00', 3)
      ];
      final shifted = shiftStopTimes(cards, fromCardId: 'b', delayMinutes: 30);
      expect(shifted.map((s) => s.card.objectId), ['b', 'd']);
      expect(shifted[0].newTime, '11:00');
      expect(shifted[1].newTime, '12:30');
      expect(shifted[0].capped, isFalse);
    });

    test('跨午夜封顶 23:59 并标注', () {
      final cards = [_card('a', '23:30', 0)];
      final shifted = shiftStopTimes(cards, fromCardId: 'a', delayMinutes: 60);
      expect(shifted.single.newTime, '23:59');
      expect(shifted.single.capped, isTrue);
    });

    test('找不到起始站返回空', () {
      expect(
          shiftStopTimes([_card('a', '09:00', 0)],
              fromCardId: 'x', delayMinutes: 15),
          isEmpty);
    });
  });

  group('nextStop 跳过', () {
    test('跳过的站点不作为下一站', () {
      final cards = [_card('a', '09:00', 0), _card('b', '10:00', 1)];
      final next =
          nextStop(cards, DateTime(2026, 5, 1, 8), {}, skippedIds: {'a'});
      expect(next?.objectId, 'b');
    });

    test('全部跳过返回 null', () {
      final cards = [_card('a', '09:00', 0)];
      expect(nextStop(cards, DateTime(2026, 5, 1, 8), {}, skippedIds: {'a'}),
          isNull);
    });
  });
}
