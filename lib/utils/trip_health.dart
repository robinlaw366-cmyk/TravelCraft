import 'dart:math' as math;

import '../models/card_item.dart';
import '../models/guide.dart';
import 'budget.dart';

/// 行程体检（出发前体检 + 旅途副驾的核心纯逻辑，可单测）。
///
/// 只用已有数据做规则检查，不依赖外部 POI 数据：
/// 同日站点过多、相邻距离过远、明显回头路、时间重叠/间隔过短、
/// 缺地点/缺时间、日期越界、住宿不在当天最后、重复地点、预算超支
/// （填了总预算才查）。
/// 坐标为存储格式 GCJ-02，haversine 距离估算直接可用（误差可忽略）。

enum HealthSeverity {
  serious, // 严重：大概率走不完/走错
  warning, // 提醒：体验会打折
  suggestion; // 建议：锦上添花

  String get label => switch (this) {
        HealthSeverity.serious => '严重',
        HealthSeverity.warning => '提醒',
        HealthSeverity.suggestion => '建议',
      };
}

class HealthIssue {
  final String code;
  final HealthSeverity severity;
  final String title;
  final String detail;
  final String action;

  const HealthIssue({
    required this.code,
    required this.severity,
    required this.title,
    required this.detail,
    required this.action,
  });
}

class TripHealthReport {
  final List<HealthIssue> issues;

  /// 0-100，100 为无任何问题。
  final int score;

  const TripHealthReport({required this.issues, required this.score});

  int countOf(HealthSeverity severity) =>
      issues.where((i) => i.severity == severity).length;

  bool get isHealthy => issues.isEmpty;

  String get summary {
    if (issues.isEmpty) return '行程节奏合理，可以出发';
    final serious = countOf(HealthSeverity.serious);
    if (serious > 0) return '有 $serious 处可能走不完，建议出发前调整';
    final warning = countOf(HealthSeverity.warning);
    if (warning > 0) return '整体可行，有 $warning 处可以更顺';
    return '整体不错，几个小建议供参考';
  }
}

/// 两点直线距离（公里）。
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  final dLat = _rad(lat2 - lat1);
  final dLng = _rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_rad(lat1)) *
          math.cos(_rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _rad(double deg) => deg * math.pi / 180;

int? _parseMinutes(String? time) {
  if (time == null) return null;
  final match = RegExp(r'^(\d{1,2})[:：](\d{2})').firstMatch(time.trim());
  if (match == null) return null;
  final h = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  if (h > 23 || m > 59) return null;
  return h * 60 + m;
}

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

String _dayLabel(Guide guide, DateTime day) {
  final index = _dayOf(day).difference(_dayOf(guide.startDate)).inDays + 1;
  return index >= 1 && index <= guide.days
      ? '第$index天'
      : '${day.month}月${day.day}日';
}

/// 对一份攻略做体检。卡片顺序以 sortOrder 为准（用户排的顺序），
/// 同 sortOrder 时按时间。
TripHealthReport analyzeTrip(Guide guide, List<CardItem> cards) {
  final issues = <HealthIssue>[];

  if (cards.isEmpty) {
    issues.add(const HealthIssue(
      code: 'empty',
      severity: HealthSeverity.suggestion,
      title: '还没有行程站点',
      detail: '空攻略没法体检，先加几个想去的地方。',
      action: '点右下角添加，或用「粘贴导入」把笔记变成行程',
    ));
    return TripHealthReport(issues: issues, score: 60);
  }

  final sorted = List<CardItem>.from(cards)
    ..sort((a, b) {
      final byDay = _dayOf(a.travelDate).compareTo(_dayOf(b.travelDate));
      if (byDay != 0) return byDay;
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      if (byOrder != 0) return byOrder;
      return (a.time ?? '').compareTo(b.time ?? '');
    });

  // 按天分组（保持顺序）。
  final byDay = <DateTime, List<CardItem>>{};
  for (final card in sorted) {
    byDay.putIfAbsent(_dayOf(card.travelDate), () => []).add(card);
  }

  final startDay = _dayOf(guide.startDate);
  final endDay = _dayOf(guide.endDate);

  // 日期越界
  final outOfRange = sorted
      .where((c) =>
          _dayOf(c.travelDate).isBefore(startDay) ||
          _dayOf(c.travelDate).isAfter(endDay))
      .toList();
  if (outOfRange.isNotEmpty) {
    issues.add(HealthIssue(
      code: 'date_out_of_range',
      severity: HealthSeverity.serious,
      title: '${outOfRange.length} 个站点不在攻略日期内',
      detail: '例如「${outOfRange.first.locationName}」的日期超出了攻略起止日期。',
      action: '调整站点日期，或把攻略日期范围改大',
    ));
  }

  // 缺地点 / 缺时间
  final noLocation = sorted.where((c) => !c.hasLocation).toList();
  if (noLocation.isNotEmpty) {
    issues.add(HealthIssue(
      code: 'missing_location',
      severity: noLocation.length == sorted.length
          ? HealthSeverity.warning
          : HealthSeverity.suggestion,
      title: '${noLocation.length} 个站点没有坐标',
      detail: '没有坐标就没法算距离和导航，例如「${noLocation.first.locationName}」。',
      action: '编辑站点，在地图上选一下位置',
    ));
  }
  final noTime = sorted.where((c) => _parseMinutes(c.time) == null).toList();
  if (noTime.isNotEmpty && noTime.length < sorted.length) {
    issues.add(HealthIssue(
      code: 'missing_time',
      severity: HealthSeverity.suggestion,
      title: '${noTime.length} 个站点没填时间',
      detail: '填上大致时间，体检才能帮你看节奏是否太赶。',
      action: '给主要站点补一个出发/到达时间即可，不用精确到分钟',
    ));
  }

  for (final entry in byDay.entries) {
    final day = entry.key;
    final dayCards = entry.value;
    final label = _dayLabel(guide, day);

    // 同日站点过多
    if (dayCards.length > 8) {
      issues.add(HealthIssue(
        code: 'too_many_spots',
        severity: HealthSeverity.serious,
        title: '$label排了 ${dayCards.length} 个站点',
        detail: '一天超过 8 个站点基本走不完，还没算吃饭和排队。',
        action: '删掉或挪走几个，留 4-6 个核心站点',
      ));
    } else if (dayCards.length > 6) {
      issues.add(HealthIssue(
        code: 'too_many_spots',
        severity: HealthSeverity.warning,
        title: '$label排了 ${dayCards.length} 个站点',
        detail: '节奏偏赶，路上稍有耽搁就会连环迟到。',
        action: '考虑把 1-2 个站点挪到相邻天，或标记为可选',
      ));
    }

    // 重复地点（同日）
    final seenNames = <String>{};
    for (final card in dayCards) {
      if (!seenNames.add(card.locationName.trim())) {
        issues.add(HealthIssue(
          code: 'duplicate_spot',
          severity: HealthSeverity.suggestion,
          title: '$label「${card.locationName}」出现了两次',
          detail: '同日重复安排同一地点，可能是粘贴导入时带进来的。',
          action: '删掉其中一个，或确认是想分两次去',
        ));
        break;
      }
    }

    // 住宿不在当天最后
    for (var i = 0; i < dayCards.length - 1; i++) {
      if (dayCards[i].type == CardType.hotel) {
        issues.add(HealthIssue(
          code: 'hotel_not_last',
          severity: HealthSeverity.suggestion,
          title: '$label住宿「${dayCards[i].locationName}」不在最后',
          detail: '住宿排在中间，后面还要再出门，行李和路线都别扭。',
          action: '把住宿挪到当天最后一个，或确认只是去放行李',
        ));
        break;
      }
    }

    // 相邻站点：时间与距离
    for (var i = 0; i < dayCards.length - 1; i++) {
      final a = dayCards[i];
      final b = dayCards[i + 1];

      final aMin = _parseMinutes(a.time);
      final bMin = _parseMinutes(b.time);
      if (aMin != null && bMin != null) {
        final gap = bMin - aMin;
        if (gap < 0) {
          issues.add(HealthIssue(
            code: 'time_out_of_order',
            severity: HealthSeverity.serious,
            title: '$label时间倒序',
            detail:
                '「${a.locationName}」${a.time} 在「${b.locationName}」${b.time} 之前，但顺序排反了。',
            action: '交换两站顺序，或改时间',
          ));
        } else if (gap == 0) {
          issues.add(HealthIssue(
            code: 'time_overlap',
            severity: HealthSeverity.warning,
            title: '$label两站同一时间',
            detail: '「${a.locationName}」和「${b.locationName}」都是 ${a.time}。',
            action: '给后一站留出游玩和路上时间',
          ));
        } else if (gap < 30) {
          issues.add(HealthIssue(
            code: 'time_too_tight',
            severity: HealthSeverity.warning,
            title: '$label两站只隔 $gap 分钟',
            detail: '「${a.locationName}」到「${b.locationName}」间隔太短，基本来不及。',
            action: '拉开间隔到 1 小时以上，或合并成一站',
          ));
        }
      }

      if (a.hasLocation && b.hasLocation) {
        final km =
            haversineKm(a.latitude!, a.longitude!, b.latitude!, b.longitude!);
        if (km > 80) {
          issues.add(HealthIssue(
            code: 'distance_too_far',
            severity: HealthSeverity.serious,
            title: '$label相邻两站相距约 ${km.round()} 公里',
            detail:
                '「${a.locationName}」到「${b.locationName}」直线就 ${km.round()} 公里，同日往返很吃力。',
            action: '拆到不同天，或在中间加一晚住宿',
          ));
        } else if (km > 30) {
          issues.add(HealthIssue(
            code: 'distance_far',
            severity: HealthSeverity.warning,
            title: '$label相邻两站相距约 ${km.round()} 公里',
            detail: '「${a.locationName}」到「${b.locationName}」路上要花不少时间。',
            action: '确认交通方式和出发时间，别把游玩时间挤没了',
          ));
        }
      }
    }

    // 回头路：A→B→C 绕远且 C 离 A 很近
    for (var i = 0; i < dayCards.length - 2; i++) {
      final a = dayCards[i];
      final b = dayCards[i + 1];
      final c = dayCards[i + 2];
      if (!a.hasLocation || !b.hasLocation || !c.hasLocation) continue;
      final ab =
          haversineKm(a.latitude!, a.longitude!, b.latitude!, b.longitude!);
      final bc =
          haversineKm(b.latitude!, b.longitude!, c.latitude!, c.longitude!);
      final ac =
          haversineKm(a.latitude!, a.longitude!, c.latitude!, c.longitude!);
      if (ab + bc > 10 && ac < 3 && (ab + bc) > ac * 4) {
        issues.add(HealthIssue(
          code: 'backtracking',
          severity: HealthSeverity.warning,
          title: '$label可能在走回头路',
          detail:
              '「${a.locationName}」→「${b.locationName}」→「${c.locationName}」绕了一大圈又回到附近。',
          action: '试试把「${b.locationName}」挪到当天开头或结尾',
        ));
        break; // 每天最多报一次，避免刷屏
      }
    }
  }

  // 预算：填了总预算才检查；合计只算填了预计花费的站点。
  final budget = guide.totalBudget;
  if (budget != null && budget > 0) {
    final total = estimatedCostTotal(sorted);
    final costed = costedCardCount(sorted);
    if (total > budget * 1.2) {
      issues.add(HealthIssue(
        code: 'budget_over_serious',
        severity: HealthSeverity.serious,
        title: '预计花费超出预算 20% 以上',
        detail:
            '已填的 $costed 个站点合计约 ${formatMoney(total)}，总预算 ${formatMoney(budget)}。',
        action: '砍掉高价站点，或把总预算调到现实水平',
      ));
    } else if (total > budget) {
      issues.add(HealthIssue(
        code: 'budget_over',
        severity: HealthSeverity.warning,
        title: '预计花费已超预算',
        detail:
            '已填的 $costed 个站点合计约 ${formatMoney(total)}，总预算 ${formatMoney(budget)}，还没算没填的站点。',
        action: '给剩余站点也估个价，或预留 10% 机动',
      ));
    } else if (total > budget * 0.9 && costed < sorted.length) {
      issues.add(HealthIssue(
        code: 'budget_tight',
        severity: HealthSeverity.suggestion,
        title: '预算快用满了',
        detail:
            '已填站点合计约 ${formatMoney(total)} / ${formatMoney(budget)}，还有 ${sorted.length - costed} 个站点没估价。',
        action: '把没填的站点补个大概花费，心里有数',
      ));
    }
  }

  issues.sort((a, b) => a.severity.index.compareTo(b.severity.index));

  var score = 100;
  for (final issue in issues) {
    score -= switch (issue.severity) {
      HealthSeverity.serious => 18,
      HealthSeverity.warning => 8,
      HealthSeverity.suggestion => 3,
    };
  }
  return TripHealthReport(issues: issues, score: score.clamp(5, 100));
}
