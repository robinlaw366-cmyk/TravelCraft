import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/utils/trip_health.dart';

Guide _guide() => Guide(
      objectId: 'g1',
      title: '测试行程',
      destination: '北京',
      startDate: DateTime(2026, 5, 1),
      endDate: DateTime(2026, 5, 3),
      ownerId: 'demo',
    );

CardItem _card(
  String name, {
  int day = 1,
  String? time,
  double? lat,
  double? lng,
  int order = 0,
  CardType type = CardType.spot,
}) =>
    CardItem(
      objectId: 'c-$name-$order',
      type: type,
      locationName: name,
      travelDate: DateTime(2026, 5, day),
      time: time,
      latitude: lat,
      longitude: lng,
      sortOrder: order,
      guideId: 'g1',
    );

void main() {
  group('analyzeTrip', () {
    test('空行程给建议', () {
      final report = analyzeTrip(_guide(), []);
      expect(report.issues.single.code, 'empty');
    });

    test('合理行程无问题、满分', () {
      final report = analyzeTrip(_guide(), [
        _card('故宫', time: '09:00', lat: 39.9163, lng: 116.3972, order: 0),
        _card('景山公园', time: '13:00', lat: 39.9255, lng: 116.3964, order: 1),
        _card('王府井', time: '16:00', lat: 39.9146, lng: 116.4108, order: 2),
        _card('酒店', time: '20:00', lat: 39.91, lng: 116.41, order: 3, type: CardType.hotel),
      ]);
      expect(report.isHealthy, isTrue);
      expect(report.score, 100);
    });

    test('同日站点过多分级', () {
      final many = List.generate(
        9,
        (i) => _card('地点$i', time: '${8 + i}:00', lat: 39.9, lng: 116.4, order: i),
      );
      final report = analyzeTrip(_guide(), many);
      final issue = report.issues.firstWhere((i) => i.code == 'too_many_spots');
      expect(issue.severity, HealthSeverity.serious);

      final report7 = analyzeTrip(_guide(), many.take(7).toList());
      expect(
        report7.issues.firstWhere((i) => i.code == 'too_many_spots').severity,
        HealthSeverity.warning,
      );
    });

    test('相邻距离过远', () {
      final report = analyzeTrip(_guide(), [
        _card('北京站', time: '09:00', lat: 39.9023, lng: 116.4270, order: 0),
        _card('天津之眼', time: '14:00', lat: 39.1532, lng: 117.1808, order: 1),
      ]);
      expect(
        report.issues.any((i) => i.code == 'distance_too_far'),
        isTrue,
      );
    });

    test('回头路检测', () {
      final report = analyzeTrip(_guide(), [
        _card('天安门', time: '09:00', lat: 39.9087, lng: 116.3975, order: 0),
        _card('八达岭长城', time: '11:00', lat: 40.3592, lng: 116.0159, order: 1),
        _card('故宫', time: '16:00', lat: 39.9163, lng: 116.3972, order: 2),
      ]);
      expect(report.issues.any((i) => i.code == 'backtracking'), isTrue);
    });

    test('时间倒序/重叠/间隔过短', () {
      final reversed = analyzeTrip(_guide(), [
        _card('A地', time: '14:00', order: 0),
        _card('B地', time: '09:00', order: 1),
      ]);
      expect(reversed.issues.any((i) => i.code == 'time_out_of_order'), isTrue);

      final overlap = analyzeTrip(_guide(), [
        _card('A地', time: '09:00', order: 0),
        _card('B地', time: '09:00', order: 1),
      ]);
      expect(overlap.issues.any((i) => i.code == 'time_overlap'), isTrue);

      final tight = analyzeTrip(_guide(), [
        _card('A地', time: '09:00', order: 0),
        _card('B地', time: '09:15', order: 1),
      ]);
      expect(tight.issues.any((i) => i.code == 'time_too_tight'), isTrue);
    });

    test('缺坐标与日期越界', () {
      final report = analyzeTrip(_guide(), [
        _card('无坐标地', time: '09:00', order: 0),
        _card('越界地', day: 9, time: '09:00', lat: 39.9, lng: 116.4, order: 1),
      ]);
      expect(report.issues.any((i) => i.code == 'missing_location'), isTrue);
      expect(report.issues.any((i) => i.code == 'date_out_of_range'), isTrue);
    });

    test('住宿不在最后与重复地点', () {
      final report = analyzeTrip(_guide(), [
        _card('酒店', time: '09:00', lat: 39.9, lng: 116.4, order: 0, type: CardType.hotel),
        _card('故宫', time: '11:00', lat: 39.9163, lng: 116.3972, order: 1),
        _card('故宫', time: '15:00', lat: 39.9163, lng: 116.3972, order: 2),
      ]);
      expect(report.issues.any((i) => i.code == 'hotel_not_last'), isTrue);
      expect(report.issues.any((i) => i.code == 'duplicate_spot'), isTrue);
    });

    test('haversine 距离量级正确（北京-天津约 100km）', () {
      final km = haversineKm(39.9042, 116.4074, 39.1331, 117.2054);
      expect(km, inInclusiveRange(90, 120));
    });
  });
}
