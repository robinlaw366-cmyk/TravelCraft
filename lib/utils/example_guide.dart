import '../models/card_item.dart';
import '../models/guide.dart';

/// 新手示例行程（规格 1.11）：大理三日，带坐标/时间/花费，
/// 标题标记「示例」可删。与小程序示例同目的地同结构。
Guide buildExampleGuide({required String ownerId, DateTime? now}) {
  final today = now ?? DateTime.now();
  final start = DateTime(today.year, today.month, today.day)
      .add(const Duration(days: 7));
  return Guide(
    title: '示例 · 大理三日',
    destination: '大理',
    startDate: start,
    endDate: start.add(const Duration(days: 2)),
    ownerId: ownerId,
    totalBudget: 3000,
  );
}

List<CardItem> buildExampleCards(String guideId, DateTime startDate) {
  CardItem card(int day, int order, CardType type, String name, String time,
          double lat, double lng, double cost) =>
      CardItem(
        type: type,
        locationName: name,
        travelDate: startDate.add(Duration(days: day)),
        time: time,
        latitude: lat,
        longitude: lng,
        sortOrder: order,
        guideId: guideId,
        estimatedCost: cost,
      );
  return [
    card(0, 0, CardType.spot, '大理古城', '09:00', 25.6945, 100.1655, 0),
    card(0, 1, CardType.food, '古城小吃街', '12:00', 25.6920, 100.1630, 80),
    card(0, 2, CardType.spot, '崇圣寺三塔', '14:30', 25.7085, 100.1470, 75),
    card(0, 3, CardType.hotel, '古城客栈', '20:00', 25.6930, 100.1640, 320),
    card(1, 0, CardType.spot, '洱海生态廊道', '09:00', 25.7600, 100.1800, 0),
    card(1, 1, CardType.spot, '喜洲古镇', '13:00', 25.8520, 100.1290, 0),
    card(1, 2, CardType.food, '喜洲粑粑', '15:30', 25.8510, 100.1300, 30),
    card(2, 0, CardType.spot, '双廊古镇', '10:00', 25.9080, 100.1920, 0),
    card(2, 1, CardType.food, '双廊临海餐厅', '12:30', 25.9070, 100.1930, 120),
  ];
}
