import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/utils/paste_import.dart';

void main() {
  group('extractPlaceDetails', () {
    test('识别时间、金额与美食类型', () {
      final result = extractPlaceDetails('12:30 去吃老字号面馆 人均¥45');
      expect(result, hasLength(1));
      expect(result.single.name, contains('老字号面馆'));
      expect(result.single.time, '12:30');
      expect(result.single.cost, 45);
      expect(result.single.type, CardType.food);
    });

    test('下午3点半与住宿类型、金额元', () {
      final result = extractPlaceDetails('下午3点半 入住洱海边民宿 380元');
      expect(result.single.time, '15:30');
      expect(result.single.cost, 380);
      expect(result.single.type, CardType.hotel);
      expect(result.single.name, contains('民宿'));
    });

    test('晚上8点、景点默认类型、无金额', () {
      final result = extractPlaceDetails('晚上8点 夜游锦里古街');
      expect(result.single.time, '20:00');
      expect(result.single.cost, isNull);
      expect(result.single.type, CardType.spot);
    });

    test('多行混合，旧接口保持兼容', () {
      const text = '9:30 故宫博物院 门票60元\n中午吃烤鸭店 ¥180\n住王府井酒店';
      final details = extractPlaceDetails(text);
      // 增强版能救回带价格的地点且名字更干净；旧接口仍可用。
      expect(details.map((d) => d.name), ['故宫博物院', '烤鸭店', '王府井酒店']);
      expect(extractPlaceCandidates(text), isNotEmpty);
      expect(details[0].time, '09:30');
      expect(details[0].cost, 60);
      expect(details[1].type, CardType.food);
      expect(details[2].type, CardType.hotel);
    });

    test('parseChineseTime 边界', () {
      expect(parseChineseTime('凌晨1点'), '01:00');
      expect(parseChineseTime('中午12点'), '12:00');
      expect(parseChineseTime('下午12点'), '12:00');
      expect(parseChineseTime('没有时间'), isNull);
      expect(parseChineseTime('25:00 出发'), isNull);
    });
  });
}
