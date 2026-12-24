import '../models/card_item.dart';
import 'card_order.dart';
import 'trip_health.dart' show haversineKm;

/// 行程顺序一键优化（纯逻辑，可单测）。
///
/// 规则：
/// - 按天优化，不跨天搬动站点；
/// - 住宿（hotel）固定排在当天最后（晚上回酒店），相对顺序不变；
/// - 无坐标站点无法算距离，保持它在当天序列中的原位置（锚定），
///   其余有坐标站点填入剩下的位置；
/// - 有坐标的非住宿站点用「最近邻 + 2-opt」重排，起点保持当天
///   第一个有坐标站点（出发点不动）；
/// - 已定时间的站点允许被重排（否则手动添加的站点全都有时间，
///   优化永远无事可做），但结果里会列出位置变化的定时间站点，
///   由 UI 在确认弹窗里明确提示用户复核时间；时间本身不改；
/// - 保证优化后总距离不增：候选方案与原顺序比，取更短的。
///
/// 距离为站点间直线距离（haversine，坐标 GCJ-02 直接可用），
/// 只用于相对比较，不代表实际路程。

class DayOptimization {
  final DateTime day;

  /// 优化前的当天顺序（展示顺序）。
  final List<CardItem> before;

  /// 优化后的当天顺序。
  final List<CardItem> after;

  /// 优化前后当天有坐标站点间的直线总距离（公里）。
  final double beforeKm;
  final double afterKm;

  /// 位置发生变化、且已定时间的站点名（提示复核时间）。
  final List<String> movedTimedNames;

  /// 当天无坐标站点数（保持原位，未参与距离优化）。
  final int noLocationCount;

  const DayOptimization({
    required this.day,
    required this.before,
    required this.after,
    required this.beforeKm,
    required this.afterKm,
    required this.movedTimedNames,
    required this.noLocationCount,
  });

  bool get changed {
    if (before.length != after.length) return true;
    for (var i = 0; i < before.length; i++) {
      if (!isSameCard(before[i], after[i])) return true;
    }
    return false;
  }

  double get savedKm => beforeKm - afterKm;
}

class GuideOptimization {
  final List<DayOptimization> days;

  const GuideOptimization(this.days);

  double get beforeKm => days.fold(0, (sum, d) => sum + d.beforeKm);
  double get afterKm => days.fold(0, (sum, d) => sum + d.afterKm);
  double get savedKm => beforeKm - afterKm;
  bool get anyChanged => days.any((d) => d.changed);
  List<String> get movedTimedNames =>
      days.expand((d) => d.movedTimedNames).toList();
  int get noLocationCount => days.fold(0, (sum, d) => sum + d.noLocationCount);

  /// 生成应用优化后要持久化的卡片：全攻略按新顺序重新编号 sortOrder，
  /// 只返回 sortOrder 或交通指标实际变化的卡片。
  ///
  /// 顺序变了的当天，站点间的交通距离/时长是旧路段的，清空指标
  /// （交通方式与备注保留），避免副驾拿旧距离估算新路段。
  List<CardItem> cardsToPersist() {
    final changedDays = days.where((d) => d.changed).map((d) => d.day).toSet();
    final result = <CardItem>[];
    var order = 0;
    for (final day in days) {
      for (final card in day.after) {
        final clearMetrics = changedDays.contains(day.day) &&
            (card.transportDistance != null || card.transportDuration != null);
        if (card.sortOrder != order || clearMetrics) {
          result.add(card.copyWith(
            sortOrder: order,
            clearTransportMetrics: clearMetrics,
          ));
        }
        order++;
      }
    }
    return result;
  }
}

/// 对整份攻略按天优化。入参顺序不限，内部按展示顺序处理。
GuideOptimization optimizeGuide(List<CardItem> cards) {
  final sorted = sortedForDisplay(cards);
  final byDay = <DateTime, List<CardItem>>{};
  for (final card in sorted) {
    byDay.putIfAbsent(dayOf(card.travelDate), () => []).add(card);
  }
  final days = byDay.entries.map((e) => optimizeDay(e.key, e.value)).toList()
    ..sort((a, b) => a.day.compareTo(b.day));
  return GuideOptimization(days);
}

/// 优化单日。[dayCards] 应为当天卡片（任意顺序，内部按展示顺序排）。
DayOptimization optimizeDay(DateTime day, List<CardItem> dayCards) {
  final before = sortedForDisplay(dayCards);
  final hotels = before.where((c) => c.type == CardType.hotel).toList();
  final rest = before.where((c) => c.type != CardType.hotel).toList();
  final located = rest.where((c) => c.hasLocation).toList();
  final noLocationCount = rest.where((c) => !c.hasLocation).length;

  final tailHotel = hotels.where((c) => c.hasLocation).firstOrNull;
  final optimizedLocated = _optimizeLocated(located, tail: tailHotel);

  // 无坐标站点锚定原位置，有坐标站点按优化顺序填空位，住宿置后。
  final after = <CardItem>[];
  var cursor = 0;
  for (final card in rest) {
    if (card.hasLocation) {
      after.add(optimizedLocated[cursor++]);
    } else {
      after.add(card);
    }
  }
  after.addAll(hotels);

  final beforeKm = _pathKm(before);
  var afterKm = _pathKm(after);
  var finalAfter = after;
  if (afterKm > beforeKm + 1e-9) {
    // 理论上不会发生（候选里含原顺序），兜底保证距离不增。
    finalAfter = before;
    afterKm = beforeKm;
  }

  final movedTimed = <String>[];
  for (var i = 0; i < finalAfter.length; i++) {
    final card = finalAfter[i];
    final oldIndex = before.indexWhere((c) => isSameCard(c, card));
    if (oldIndex != i &&
        card.time != null &&
        card.time!.isNotEmpty &&
        card.type != CardType.hotel) {
      movedTimed.add('${card.time} ${card.locationName}');
    }
  }

  return DayOptimization(
    day: dayOf(day),
    before: before,
    after: finalAfter,
    beforeKm: beforeKm,
    afterKm: afterKm,
    movedTimedNames: movedTimed,
    noLocationCount: noLocationCount,
  );
}

/// 有坐标站点间的直线总距离（无坐标站点跳过，不打断链路）。
double _pathKm(List<CardItem> cards) {
  final located = cards.where((c) => c.hasLocation).toList();
  var total = 0.0;
  for (var i = 1; i < located.length; i++) {
    total += _dist(located[i - 1], located[i]);
  }
  return total;
}

double _dist(CardItem a, CardItem b) =>
    haversineKm(a.latitude!, a.longitude!, b.latitude!, b.longitude!);

/// 最近邻 + 2-opt；同时对原顺序做 2-opt，取三者最短。
/// 第一个站点固定为出发点，不参与重排；[tail] 是当天最后要回的
/// 住宿（有坐标时），评分与 2-opt 都把回酒店那段算进去。
List<CardItem> _optimizeLocated(List<CardItem> located, {CardItem? tail}) {
  if (located.length < 3) return List.of(located);

  double score(List<CardItem> route) =>
      _pathKm([...route, if (tail != null) tail]);

  final candidates = <List<CardItem>>[
    List.of(located),
    _twoOpt(List.of(located), tail: tail),
    _twoOpt(_nearestNeighbor(located), tail: tail),
  ];
  candidates.sort((a, b) => score(a).compareTo(score(b)));
  return candidates.first;
}

List<CardItem> _nearestNeighbor(List<CardItem> located) {
  final remaining = List<CardItem>.from(located.skip(1));
  final result = [located.first];
  while (remaining.isNotEmpty) {
    var bestIndex = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < remaining.length; i++) {
      final d = _dist(result.last, remaining[i]);
      if (d < bestDist) {
        bestDist = d;
        bestIndex = i;
      }
    }
    result.add(remaining.removeAt(bestIndex));
  }
  return result;
}

/// 开放路径 2-opt（不回起点），下标 0 固定。
List<CardItem> _twoOpt(List<CardItem> route, {CardItem? tail}) {
  var improved = true;
  var guard = 0;
  while (improved && guard++ < 100) {
    improved = false;
    for (var i = 1; i < route.length - 1; i++) {
      for (var j = i + 1; j < route.length; j++) {
        final nextAfterJ = j + 1 < route.length ? route[j + 1] : tail;
        final before = _dist(route[i - 1], route[i]) +
            (nextAfterJ != null ? _dist(route[j], nextAfterJ) : 0);
        final after = _dist(route[i - 1], route[j]) +
            (nextAfterJ != null ? _dist(route[i], nextAfterJ) : 0);
        if (after < before - 1e-9) {
          final segment = route.sublist(i, j + 1).reversed.toList();
          route.replaceRange(i, j + 1, segment);
          improved = true;
        }
      }
    }
  }
  return route;
}
