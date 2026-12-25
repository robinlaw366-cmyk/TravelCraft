import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/services/weather_service.dart';
import 'package:travelcraft/utils/memory_stats.dart';

Guide _guide(String id, String dest, DateTime start, DateTime end) => Guide(
      objectId: id,
      title: dest,
      destination: dest,
      startDate: start,
      endDate: end,
      ownerId: 'me',
    );

void main() {
  group('足迹城市墙与成就', () {
    final past = DateTime(2020, 1, 1);
    test('城市去重列表（仅已完成）', () {
      final guides = [
        _guide('1', '大理·洱海', past, past.add(const Duration(days: 2))),
        _guide('2', '大理', past, past),
        _guide('3', '成都', past, past),
        _guide('4', '京都', DateTime(2099), DateTime(2099)),
      ];
      expect(completedCities(guides), containsAll(['大理', '成都']));
      expect(completedCities(guides), hasLength(2));
    });

    test('成就达成与进度', () {
      final stats = FootprintStats(
          completedGuides: 3,
          totalGuides: 4,
          cities: 5,
          places: 20,
          travelDays: 9);
      final achievements = computeAchievements(stats, nightlyNotesWritten: 1);
      final byId = {for (final a in achievements) a.id: a};
      expect(byId['first_trip']!.unlocked, isTrue);
      expect(byId['cities_5']!.unlocked, isTrue);
      expect(byId['cities_10']!.unlocked, isFalse);
      expect(byId['cities_10']!.progress, 5);
      expect(byId['cities_10']!.target, 10);
      expect(byId['trips_3']!.unlocked, isTrue);
      expect(byId['days_7']!.unlocked, isTrue);
      expect(byId['nightly']!.unlocked, isTrue);
    });

    test('零数据全部未解锁', () {
      const stats = FootprintStats(
          completedGuides: 0,
          totalGuides: 0,
          cities: 0,
          places: 0,
          travelDays: 0);
      expect(computeAchievements(stats).every((a) => !a.unlocked), isTrue);
    });
  });

  group('天气穿衣建议', () {
    DailyWeather w(int code, double max, double min, [int? prob]) =>
        DailyWeather(
            date: DateTime(2026, 5, 1),
            code: code,
            tempMax: max,
            tempMin: min,
            precipitationProbability: prob);

    test('炎热晴天', () {
      final advice = clothingAdvice(w(0, 33, 26));
      expect(advice, contains('防晒'));
    });
    test('寒冷', () {
      expect(clothingAdvice(w(3, 2, -3)), contains('羽绒'));
    });
    test('下雨带伞', () {
      expect(clothingAdvice(w(63, 20, 15, 80)), contains('伞'));
    });
    test('降水概率高也提醒', () {
      expect(clothingAdvice(w(2, 22, 16, 70)), contains('伞'));
    });
    test('温差大提醒洋葱式', () {
      expect(clothingAdvice(w(1, 26, 12)), contains('温差'));
    });
  });
}
