import 'dart:math' as math;

import '../models/card_item.dart';
import '../models/guide.dart';

/// 双端对齐共享规则（规格附录参数表，客户端实现）。
/// 规格：docs/superpowers/specs/2026-12-25-dual-end-alignment-design.md 附录。
/// 改参数必须先改规格两仓同步。

// ---- 预算默认估算（1.9）----
/// 类型默认预计花费：景点 60 / 美食 80 / 住宿 320。
/// 客户端无交通/笔记卡片类型（规格表交通 50 / 笔记 0 仅小程序）。
double defaultEstimatedCost(CardType type) => switch (type) {
      CardType.spot => 60,
      CardType.food => 80,
      CardType.hotel => 320,
    };

/// 预计花费为空时预填默认值并标记 auto；用户填了任何值（含 0）不覆盖。
({double cost, bool auto}) fillEstimatedCost(CardType type, double? userCost) {
  if (userCost != null) return (cost: userCost, auto: false);
  return (cost: defaultEstimatedCost(type), auto: true);
}

// ---- 自动排时段（1.7）----
/// 默认停留时长（分钟）：景点 120 / 美食 90 / 住宿 0。
int defaultDwellMinutes(CardType type) => switch (type) {
      CardType.spot => 120,
      CardType.food => 90,
      CardType.hotel => 0,
    };

class SchedulePlan {
  /// card objectId（或索引键）→ 新时间 HH:mm，仅含被排时段的站点。
  final Map<String, String> updates;

  /// 冲突描述（赶不上锚点 / 超过 22:30）。
  final List<String> conflicts;
  const SchedulePlan(this.updates, this.conflicts);
}

int? _parseMinutes(String? time) {
  if (time == null) return null;
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time.trim());
  if (m == null) return null;
  return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

String _fmt(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

double _haversineKm(CardItem a, CardItem b) {
  const r = 6371.0;
  final dLat = (b.latitude! - a.latitude!) * math.pi / 180;
  final dLng = (b.longitude! - a.longitude!) * math.pi / 180;
  final la1 = a.latitude! * math.pi / 180;
  final la2 = b.latitude! * math.pi / 180;
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(la1) * math.cos(la2) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(h));
}

/// 相邻路程分钟：有坐标 haversine ÷ 30km/h + 10 缓冲，无坐标默认 30。
int travelMinutes(CardItem from, CardItem to) {
  if (!from.hasLocation || !to.hasLocation) return 30;
  return (_haversineKm(from, to) / 30 * 60).round() + 10;
}

/// 单日自动排时段：已定时间站点锚定不改；无时间站点按顺序顺排。
/// 首站无时间默认 09:00（住宿首站 20:00）；住宿无时间最早排 18:00。
/// 排到锚点之后或超过 22:30 列冲突，仍给出计划由用户确认。
SchedulePlan planSchedule(List<CardItem> dayCards) {
  final updates = <String, String>{};
  final conflicts = <String>[];
  int? cursor; // 下一站最早可开始分钟
  CardItem? prev;
  for (var i = 0; i < dayCards.length; i++) {
    final card = dayCards[i];
    final key = card.objectId ?? 'idx-$i';
    final anchored = _parseMinutes(card.time);
    int start;
    if (anchored != null) {
      start = anchored;
      if (cursor != null && cursor > anchored) {
        conflicts.add(
            '「${card.locationName}」${_fmt(anchored)} 前赶不到（预计 ${_fmt(cursor)} 才到）');
      }
    } else {
      if (cursor == null) {
        start = card.type == CardType.hotel ? 20 * 60 : 9 * 60;
      } else {
        start = cursor;
        if (card.type == CardType.hotel && start < 18 * 60) start = 18 * 60;
      }
      updates[key] = _fmt(start);
      if (start > 22 * 60 + 30) {
        conflicts.add('「${card.locationName}」排到 ${_fmt(start)}，超过 22:30');
      }
    }
    final dwell = defaultDwellMinutes(card.type);
    final next = i + 1 < dayCards.length ? dayCards[i + 1] : null;
    cursor = start + dwell + (next == null ? 0 : travelMinutes(card, next));
    prev = card;
  }
  if (prev == null) return const SchedulePlan({}, []);
  return SchedulePlan(updates, conflicts);
}

// ---- 碎片自动归类（1.8）----
class GuideRecommendation {
  final Guide guide;
  final String reason;
  const GuideRecommendation(this.guide, this.reason);
}

/// 推荐顺序：目的地关键词命中（同目的地优先尚未出发、开始最近）>
/// 即将开始最近（含进行中）> 最近创建。
GuideRecommendation? recommendGuide(String fragmentText, List<Guide> guides,
    {DateTime? now}) {
  if (guides.isEmpty) return null;
  final today = now ?? DateTime.now();
  final day = DateTime(today.year, today.month, today.day);
  bool notDeparted(Guide g) =>
      !DateTime(g.endDate.year, g.endDate.month, g.endDate.day).isBefore(day);

  final hits = guides
      .where((g) =>
          g.destination.trim().isNotEmpty &&
          fragmentText.contains(g.destination.trim()))
      .toList()
    ..sort((a, b) {
      final na = notDeparted(a) ? 0 : 1;
      final nb = notDeparted(b) ? 0 : 1;
      if (na != nb) return na - nb;
      return a.startDate.compareTo(b.startDate);
    });
  if (hits.isNotEmpty) {
    return GuideRecommendation(hits.first, '目的地「${hits.first.destination}」命中');
  }
  final upcoming = guides.where(notDeparted).toList()
    ..sort((a, b) => a.startDate.compareTo(b.startDate));
  if (upcoming.isNotEmpty) {
    return GuideRecommendation(upcoming.first, '即将开始最近');
  }
  final byCreated = [...guides]
    ..sort((a, b) => (b.createdAt ?? b.startDate)
        .compareTo(a.createdAt ?? a.startDate));
  return GuideRecommendation(byCreated.first, '最近创建');
}

/// 碎片日期映射：「第 X 天/DayX」→ 首日+X-1（超界钳制）；
/// 「明天/后天」落在攻略范围内才用；「周六」等取范围内第一个该星期几；
/// 都没有用首日。
DateTime fragmentDate(String text, Guide guide, {DateTime? now}) {
  final start = DateTime(guide.startDate.year, guide.startDate.month, guide.startDate.day);
  final end = DateTime(guide.endDate.year, guide.endDate.month, guide.endDate.day);
  DateTime clamp(DateTime d) => d.isBefore(start)
      ? start
      : (d.isAfter(end) ? end : d);

  final dayMatch = RegExp(r'第\s*(\d+)\s*天|[Dd]ay\s*(\d+)').firstMatch(text);
  if (dayMatch != null) {
    final n = int.parse(dayMatch.group(1) ?? dayMatch.group(2)!);
    return clamp(start.add(Duration(days: n - 1)));
  }
  final today = now ?? DateTime.now();
  final todayDay = DateTime(today.year, today.month, today.day);
  if (text.contains('后天')) {
    final d = todayDay.add(const Duration(days: 2));
    if (!d.isBefore(start) && !d.isAfter(end)) return d;
  } else if (text.contains('明天')) {
    final d = todayDay.add(const Duration(days: 1));
    if (!d.isBefore(start) && !d.isAfter(end)) return d;
  }
  const weekdays = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '日': 7, '天': 7};
  final wdMatch = RegExp(r'(?:周|星期)([一二三四五六日天])').firstMatch(text);
  if (wdMatch != null) {
    final target = weekdays[wdMatch.group(1)!]!;
    var d = start;
    while (!d.isAfter(end)) {
      if (d.weekday == target) return d;
      d = d.add(const Duration(days: 1));
    }
  }
  return start;
}

// ---- 记账一句话解析（1.10）----
class ParsedExpenseLine {
  final String title;
  final double amount;
  final String payer;
  final List<String> participants;
  const ParsedExpenseLine({
    required this.title,
    required this.amount,
    required this.payer,
    required this.participants,
  });
}

/// 「晚餐火锅 320 我付的」→ 金额/付款人/平摊。解析失败返回 null。
ParsedExpenseLine? parseExpenseLine(String line, List<String> members) {
  var text = line.trim();
  if (text.isEmpty || members.isEmpty) return null;

  // 金额：优先 ¥/￥/RMB 数字 或 数字 元/块，否则最后一个数字。
  double? amount;
  String? amountText;
  final patterns = [
    RegExp(r'[¥￥]\s*(\d+(?:\.\d+)?)'),
    RegExp(r'RMB\s*(\d+(?:\.\d+)?)', caseSensitive: false),
    RegExp(r'(\d+(?:\.\d+)?)\s*[元块]'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(text);
    if (m != null) {
      amount = double.parse(m.group(1)!);
      amountText = m.group(0);
      break;
    }
  }
  if (amount == null) {
    final all = RegExp(r'\d+(?:\.\d+)?').allMatches(text).toList();
    if (all.isEmpty) return null;
    amount = double.parse(all.last.group(0)!);
    amountText = all.last.group(0);
  }
  if (amount <= 0) return null;

  // 付款人：「X 付的/付了/付款/买单/垫付」，X 为成员名或「我」。
  String? payer;
  String? payerPhrase;
  for (final name in [...members, '我']) {
    for (final verb in ['付的', '付了', '付款', '买单', '垫付']) {
      final phrase = '$name$verb';
      final spaced = '$name $verb';
      if (text.contains(phrase)) {
        payer = name;
        payerPhrase = phrase;
        break;
      }
      if (text.contains(spaced)) {
        payer = name;
        payerPhrase = spaced;
        break;
      }
    }
    if (payer != null) break;
  }
  payer ??= members.contains('我') ? '我' : members.first;
  if (!members.contains(payer)) payer = members.first;

  // 参与人：默认全员；「和 X 平摊」只算付款人+X。
  var participants = [...members];
  String? sharePhrase;
  for (final name in members) {
    for (final phrase in ['和$name平摊', '和 $name 平摊', '跟$name平摊']) {
      if (text.contains(phrase)) {
        participants = [payer, if (name != payer) name];
        sharePhrase = phrase;
        break;
      }
    }
    if (sharePhrase != null) break;
  }

  // 标题：剥掉金额、付款与平摊短语。
  var title = text;
  if (amountText != null) title = title.replaceFirst(amountText, ' ');
  if (payerPhrase != null) title = title.replaceFirst(payerPhrase, ' ');
  if (sharePhrase != null) title = title.replaceFirst(sharePhrase, ' ');
  title = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (title.isEmpty) title = '一笔支出';

  return ParsedExpenseLine(
    title: title,
    amount: amount,
    payer: payer,
    participants: participants,
  );
}

// ---- 天气打包清单（1.12）----
class WeatherSummary {
  final double maxTemp;
  final double minTemp;
  final double precipProbability; // 0..100
  final bool hasRain;
  final bool hasSnow;
  final bool hasThunder;
  const WeatherSummary({
    required this.maxTemp,
    required this.minTemp,
    this.precipProbability = 0,
    this.hasRain = false,
    this.hasSnow = false,
    this.hasThunder = false,
  });
}

/// 按多日预报聚合生成打包清单（规格附录规则）。
List<String> packingChecklist(WeatherSummary w) {
  final items = <String>['证件', '充电宝'];
  if (w.maxTemp >= 28) items.addAll(['防晒霜', '遮阳帽/墨镜']);
  if (w.maxTemp >= 32) items.add('补水（水杯/电解质）');
  if (w.precipProbability >= 30 || w.hasRain) items.add('折叠伞');
  if (w.precipProbability >= 60) items.add('防水袋');
  if (w.minTemp <= 10) items.add('厚外套');
  if (w.minTemp <= 0) items.addAll(['羽绒服', '保暖内衣', '手套围巾']);
  if (w.maxTemp - w.minTemp >= 10 && w.minTemp > 10) items.add('薄外套');
  if (w.hasSnow) items.add('防滑鞋');
  return items;
}

/// 出发前提醒文案（雨/雷/雪/温差组合），无特别天气返回 null。
String? departureReminder(WeatherSummary w) {
  final parts = <String>[];
  if (w.hasThunder) parts.add('有雷雨，户外站点可考虑与室内对调');
  if (w.hasRain || w.precipProbability >= 30) parts.add('记得带伞，鞋子选防水的');
  if (w.hasSnow) parts.add('有雪，穿防滑鞋、预留路程时间');
  if (w.maxTemp - w.minTemp >= 10) parts.add('昼夜温差大，带一件外套');
  if (parts.isEmpty) return null;
  return parts.join('；');
}
