import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/utils/memory_stats.dart';

void main() {
  final now = DateTime.now();
  DateTime day(int offset) =>
      DateTime(now.year, now.month, now.day).add(Duration(days: offset));

  Guide guide(String id, String destination, int start, int end) => Guide(
        objectId: id,
        title: '攻略$id',
        destination: destination,
        startDate: day(start),
        endDate: day(end),
        ownerId: 'demo',
      );

  test('足迹统计：只算已完成，城市去重', () {
    final guides = [
      guide('1', '大理 · 洱海', -10, -7),
      guide('2', '大理 · 古城', -30, -28),
      guide('3', '成都 · 宽窄巷子', -5, -3),
      guide('4', '京都 · 岚山', 10, 14), // 未开始，不计
    ];
    final cards = [
      CardItem(
        type: CardType.spot,
        locationName: '洱海生态廊道',
        travelDate: day(-10),
        sortOrder: 0,
        guideId: '1',
      ),
      CardItem(
        type: CardType.spot,
        locationName: '洱海生态廊道',
        travelDate: day(-9),
        sortOrder: 1,
        guideId: '1',
      ),
      CardItem(
        type: CardType.food,
        locationName: '宽窄巷子',
        travelDate: day(-5),
        sortOrder: 0,
        guideId: '3',
      ),
    ];
    final stats = computeFootprint(guides, cards);
    expect(stats.completedGuides, 3);
    expect(stats.cities, 2); // 大理、成都
    expect(stats.places, 2); // 去重后
    expect(stats.travelDays, 4 + 3 + 3);
  });

  test('分享卡文本含行程与三句话', () {
    final g = guide('1', '大理 · 洱海', -2, -1);
    final text = buildGuideShareText(
      g,
      [
        CardItem(
          type: CardType.spot,
          locationName: '喜洲古镇',
          travelDate: day(-2),
          time: '10:00',
          sortOrder: 0,
          guideId: '1',
        ),
      ],
      nightlyNote: ['洱海的日落绝了', '乳扇好吃', ''],
    );
    expect(text, contains('喜洲古镇'));
    expect(text, contains('10:00'));
    expect(text, contains('每晚三句话'));
    expect(text, contains('洱海的日落绝了'));
  });
}
