import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/utils/offline_pack.dart';

void main() {
  final guide = Guide(
    objectId: 'local-1',
    title: '大理洱海慢旅行',
    destination: '大理 · 洱海',
    startDate: DateTime(2026, 5, 1),
    endDate: DateTime(2026, 5, 3),
    ownerId: 'local-guest',
    totalBudget: 5000,
  );
  final cards = [
    CardItem(
      objectId: 'c1',
      type: CardType.spot,
      locationName: '洱海生态廊道',
      travelDate: DateTime(2026, 5, 1),
      time: '09:00',
      latitude: 25.70,
      longitude: 100.16,
      sortOrder: 0,
      guideId: 'local-1',
      estimatedCost: 0,
    ),
    CardItem(
      objectId: 'c2',
      type: CardType.hotel,
      locationName: '双廊海景民宿',
      travelDate: DateTime(2026, 5, 1),
      time: '20:00',
      sortOrder: 1,
      guideId: 'local-1',
      estimatedCost: 680,
    ),
  ];

  test('序列化往返保留攻略/卡片/预算/花费/体检', () {
    final pack = OfflinePack.build(guide, cards, now: DateTime(2026, 4, 20));
    final decoded = OfflinePack.decode(pack.encode());
    expect(decoded.guide.title, guide.title);
    expect(decoded.guide.totalBudget, 5000);
    expect(decoded.cards.length, 2);
    expect(decoded.cards[1].estimatedCost, 680);
    expect(decoded.healthScore, pack.healthScore);
    expect(decoded.shareText, contains('大理洱海慢旅行'));
    expect(decoded.exportedAt, DateTime(2026, 4, 20));
  });

  test('坏 JSON 抛中文 FormatException', () {
    expect(() => OfflinePack.decode('不是json'),
        throwsA(isA<FormatException>()));
    expect(() => OfflinePack.decode('[]'), throwsA(isA<FormatException>()));
    expect(() => OfflinePack.decode('{"kind":"other"}'),
        throwsA(isA<FormatException>()));
  });

  test('版本太新拒绝导入', () {
    final pack = OfflinePack.build(guide, cards);
    final map = jsonDecode(pack.encode()) as Map<String, dynamic>;
    map['version'] = 99;
    expect(() => OfflinePack.decode(jsonEncode(map)),
        throwsA(isA<FormatException>()));
  });

  test('坏卡片逐条跳过，可选字段缺失容错', () {
    final pack = OfflinePack.build(guide, cards);
    final map = jsonDecode(pack.encode()) as Map<String, dynamic>;
    (map['cards'] as List).add({'locationName': ''});
    (map['cards'] as List).add('垃圾数据');
    map.remove('shareText');
    map.remove('healthScore');
    final decoded = OfflinePack.decode(jsonEncode(map));
    expect(decoded.cards.length, 2);
    expect(decoded.shareText, contains('大理'));
    expect(decoded.healthScore, 0);
  });

  test('缺少攻略信息拒绝', () {
    expect(
      () => OfflinePack.decode(
          '{"kind":"travelcraft-offline-pack","version":1}'),
      throwsA(isA<FormatException>()),
    );
  });
}
