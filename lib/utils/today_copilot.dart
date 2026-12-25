import '../models/card_item.dart';
import '../models/guide.dart';
import 'trip_health.dart' show haversineKm;

/// 今日副驾纯逻辑（可单测）：选哪天、下一站、倒计时、相邻段估算。

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

int? parseTimeMinutes(String? time) {
  if (time == null) return null;
  final m = RegExp(r'^(\d{1,2})[:：](\d{2})').firstMatch(time.trim());
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return null;
  return h * 60 + min;
}

class CopilotDay {
  /// 实际展示的日期（零点）。
  final DateTime day;

  /// 是否就是今天。
  final bool isToday;

  /// 给用户看的说明（非旅行日期时解释为什么展示这一天）。
  final String note;

  /// 当天站点（已按 sortOrder/时间排序）。
  final List<CardItem> cards;

  const CopilotDay({
    required this.day,
    required this.isToday,
    required this.note,
    required this.cards,
  });
}

List<CardItem> _sortedDayCards(List<CardItem> cards, DateTime day) {
  final list = cards.where((c) => dayOf(c.travelDate) == day).toList()
    ..sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      if (byOrder != 0) return byOrder;
      return (a.time ?? '').compareTo(b.time ?? '');
    });
  return list;
}

/// 选副驾要展示的那一天：
/// - 今天在攻略日期内 → 今天；
/// - 还没出发 → 第一天（预告）；
/// - 已经结束 → 最后一天（回顾）；
/// - 攻略日期内但今天没排站点 → 仍展示今天（空状态说明），不跳天。
CopilotDay pickCopilotDay(Guide guide, List<CardItem> cards, DateTime now) {
  final today = dayOf(now);
  final start = dayOf(guide.startDate);
  final end = dayOf(guide.endDate);
  if (today.isBefore(start)) {
    final days = start.difference(today).inDays;
    return CopilotDay(
      day: start,
      isToday: false,
      note: '还没出发（还有 $days 天），先看第一天的安排',
      cards: _sortedDayCards(cards, start),
    );
  }
  if (today.isAfter(end)) {
    return CopilotDay(
      day: end,
      isToday: false,
      note: '旅行已结束，这是最后一天的回顾',
      cards: _sortedDayCards(cards, end),
    );
  }
  final todayCards = _sortedDayCards(cards, today);
  return CopilotDay(
    day: today,
    isToday: true,
    note: todayCards.isEmpty ? '今天没有安排站点，自由活动' : '今天的行程',
    cards: todayCards,
  );
}

/// 下一站判定：未打勾且（没填时间，或时间还没过太久）的第一个站点。
/// 规则：优先取未打勾、时间 >= 现在-30分钟 的站点；都没有则取第一个未打勾的；
/// 全部打勾返回 null。
CardItem? nextStop(
  List<CardItem> dayCards,
  DateTime now,
  Set<String> checkedIds, {
  Set<String> skippedIds = const {},
}) {
  final unchecked = dayCards
      .where((c) =>
          !checkedIds.contains(c.objectId) && !skippedIds.contains(c.objectId))
      .toList();
  if (unchecked.isEmpty) return null;
  final nowMinutes = now.hour * 60 + now.minute;
  for (final card in unchecked) {
    final minutes = parseTimeMinutes(card.time);
    if (minutes == null || minutes >= nowMinutes - 30) return card;
  }
  return unchecked.first;
}

/// 下一站倒计时文案。
String nextStopCountdown(CardItem card, DateTime now) {
  final minutes = parseTimeMinutes(card.time);
  if (minutes == null) return '时间未定，准备好就出发';
  final diff = minutes - (now.hour * 60 + now.minute);
  if (diff > 60) return '还有 ${diff ~/ 60} 小时 ${diff % 60} 分钟';
  if (diff > 0) return '还有 $diff 分钟，建议提前出发';
  if (diff >= -30) return '就是现在，出发吧';
  return '已过计划时间 ${-diff} 分钟，别赶，安全第一';
}

class LegEstimate {
  final double distanceKm;
  final int durationMinutes;

  /// 恒为 true：直线距离+经验速度估算，界面必须标注「估算」。
  final bool isEstimate = true;

  const LegEstimate({required this.distanceKm, required this.durationMinutes});

  String get distanceText => distanceKm < 1
      ? '${(distanceKm * 1000).round()} 米'
      : '${distanceKm.toStringAsFixed(1)} 公里';

  String get durationText {
    if (durationMinutes >= 60) {
      return '约 ${durationMinutes ~/ 60} 小时 ${durationMinutes % 60} 分钟';
    }
    return '约 $durationMinutes 分钟';
  }
}

/// 相邻站点段估算。优先用卡片上已存的交通距离/时长（编辑交通时算好的），
/// 没有则直线距离 × 绕行系数 ÷ 经验速度。任一端无坐标返回 null。
LegEstimate? estimateLeg(CardItem from, CardItem to) {
  if (from.transportDistance != null && from.transportDuration != null) {
    return LegEstimate(
      distanceKm: from.transportDistance! / 1000,
      durationMinutes: (from.transportDuration! / 60).ceil(),
    );
  }
  if (!from.hasLocation || !to.hasLocation) return null;
  final straight =
      haversineKm(from.latitude!, from.longitude!, to.latitude!, to.longitude!);
  final (speedKmh, detour) = switch (from.nextTransport) {
    TransportType.walk => (5.0, 1.2),
    TransportType.car => (40.0, 1.3),
    TransportType.bus => (25.0, 1.3),
    TransportType.metro => (35.0, 1.1),
    null => (30.0, 1.3),
  };
  final roadKm = straight * detour;
  final minutes = (roadKm / speedKmh * 60).ceil().clamp(1, 24 * 60);
  return LegEstimate(distanceKm: roadKm, durationMinutes: minutes);
}

/// 延误顺延预览项：某站原时间 → 新时间。
class ShiftedStop {
  final CardItem card;
  final String oldTime;
  final String newTime;

  /// 顺延跨午夜被封顶到 23:59（日期不变，界面须标注）。
  final bool capped;
  const ShiftedStop({
    required this.card,
    required this.oldTime,
    required this.newTime,
    required this.capped,
  });
}

/// 从 [fromCardId] 起（含）后续有时间的站点整体顺延 [delayMinutes] 分钟。
/// 无时间的站点不动；找不到起始站返回空。纯函数，确认后由调用方落库。
List<ShiftedStop> shiftStopTimes(
  List<CardItem> dayCards, {
  required String fromCardId,
  required int delayMinutes,
}) {
  final startIndex = dayCards.indexWhere((c) => c.objectId == fromCardId);
  if (startIndex == -1 || delayMinutes <= 0) return const [];
  final result = <ShiftedStop>[];
  for (final card in dayCards.sublist(startIndex)) {
    final minutes = parseTimeMinutes(card.time);
    if (minutes == null) continue;
    final shifted = minutes + delayMinutes;
    final capped = shifted > 23 * 60 + 59;
    final target = capped ? 23 * 60 + 59 : shifted;
    result.add(ShiftedStop(
      card: card,
      oldTime: card.time!,
      newTime:
          '${(target ~/ 60).toString().padLeft(2, '0')}:${(target % 60).toString().padLeft(2, '0')}',
      capped: capped,
    ));
  }
  return result;
}
