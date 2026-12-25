import '../models/card_item.dart';
import '../models/guide.dart';
import 'app_date_utils.dart';

/// 足迹统计 + 分享卡文案（记忆尾巴的纯逻辑，可单测）。

class FootprintStats {
  final int completedGuides;
  final int totalGuides;

  /// 去过的城市/目的地数（已完成攻略的目的地去重，取「·」前段）。
  final int cities;

  /// 去过的地点数（已完成攻略的卡片地点去重；无卡片数据时为 0）。
  final int places;

  final int travelDays;

  const FootprintStats({
    required this.completedGuides,
    required this.totalGuides,
    required this.cities,
    required this.places,
    required this.travelDays,
  });
}

String _cityOf(String destination) {
  final head = destination.split(RegExp(r'[·•\-—/]')).first.trim();
  return head.isEmpty ? destination.trim() : head;
}

FootprintStats computeFootprint(List<Guide> guides, List<CardItem> cards) {
  final completed = guides.where((g) => g.status == 'completed').toList();
  final completedIds =
      completed.map((g) => g.objectId).whereType<String>().toSet();
  final cities = completed
      .map((g) => _cityOf(g.destination))
      .where((c) => c.isNotEmpty)
      .toSet();
  final places = cards
      .where((c) => completedIds.contains(c.guideId))
      .map((c) => c.locationName.trim())
      .where((n) => n.isNotEmpty)
      .toSet();
  final days = completed.fold<int>(0, (sum, g) => sum + g.days);
  return FootprintStats(
    completedGuides: completed.length,
    totalGuides: guides.length,
    cities: cities.length,
    places: places.length,
    travelDays: days,
  );
}

/// 分享卡文本摘要（share_plus 分享用，纯文本不依赖图片生成）。
String buildGuideShareText(
  Guide guide,
  List<CardItem> cards, {
  List<String> nightlyNote = const [],
}) {
  final buffer = StringBuffer()
    ..writeln('【${guide.title}】')
    ..writeln('📍 ${guide.destination}')
    ..writeln(
        '📅 ${AppDateUtils.formatDateRange(guide.startDate, guide.endDate)} · ${guide.days}天');

  final sorted = List<CardItem>.from(cards)
    ..sort((a, b) {
      final byDay = a.travelDate.compareTo(b.travelDate);
      if (byDay != 0) return byDay;
      return a.sortOrder.compareTo(b.sortOrder);
    });

  DateTime? currentDay;
  var dayIndex = 0;
  for (final card in sorted) {
    final day = DateTime(
        card.travelDate.year, card.travelDate.month, card.travelDate.day);
    if (day != currentDay) {
      currentDay = day;
      dayIndex++;
      buffer.writeln('\n第$dayIndex天 ${AppDateUtils.formatDateCN(day)}');
    }
    final time =
        (card.time == null || card.time!.isEmpty) ? '' : '${card.time} ';
    buffer.writeln('· $time${card.locationName}');
  }

  final noteLines = nightlyNote.where((l) => l.trim().isNotEmpty).toList();
  if (noteLines.isNotEmpty) {
    buffer.writeln('\n🌙 每晚三句话');
    for (final line in noteLines) {
      buffer.writeln('· ${line.trim()}');
    }
  }

  buffer.writeln('\n—— 来自旅记 TravelCraft');
  return buffer.toString();
}

/// 已完成攻略的城市列表（去重、保序），城市墙点亮用。
List<String> completedCities(List<Guide> guides) {
  final seen = <String>{};
  final result = <String>[];
  for (final g in guides.where((g) => g.status == 'completed')) {
    final city = _cityOf(g.destination);
    if (city.isNotEmpty && seen.add(city)) result.add(city);
  }
  return result;
}

class Achievement {
  final String id;
  final String title;
  final String description;
  final int progress;
  final int target;
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.progress,
    required this.target,
  });
  bool get unlocked => progress >= target;
}

/// 成就徽章（基于足迹统计 + 三句话记录数）。
List<Achievement> computeAchievements(
  FootprintStats stats, {
  int nightlyNotesWritten = 0,
}) {
  return [
    Achievement(
        id: 'first_trip',
        title: '首次出发',
        description: '完成第一次旅行',
        progress: stats.completedGuides,
        target: 1),
    Achievement(
        id: 'trips_3',
        title: '旅行常客',
        description: '完成 3 次旅行',
        progress: stats.completedGuides,
        target: 3),
    Achievement(
        id: 'cities_5',
        title: '五城足迹',
        description: '点亮 5 座城市',
        progress: stats.cities,
        target: 5),
    Achievement(
        id: 'cities_10',
        title: '十城足迹',
        description: '点亮 10 座城市',
        progress: stats.cities,
        target: 10),
    Achievement(
        id: 'days_7',
        title: '一周在路上',
        description: '累计旅行 7 天',
        progress: stats.travelDays,
        target: 7),
    Achievement(
        id: 'nightly',
        title: '留住回忆',
        description: '写下每晚三句话',
        progress: nightlyNotesWritten,
        target: 1),
  ];
}
