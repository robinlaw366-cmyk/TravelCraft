import '../models/card_item.dart';
import 'alignment_rules.dart';

/// 体验共享原则（规格第八节，1.4.0 小程序先行、客户端跟进）的纯逻辑：
/// 表单机器预填、空状态分原因、多行拆条等。UI 只做呈现，
/// 规则在此单测锁定。核心约束：机器预填只在用户未手改时生效，
/// 用户改过的值绝不被覆盖（调用方以 dirty 标记保证）。

// ---- 创建攻略：目的地 → 攻略名预填 ----

/// 由目的地生成攻略名：「大理」→「大理之旅」；「大理 · 洱海」取首段；
/// 已带「之旅/游/行」后缀不重复加；空目的地返回 null（不预填）。
String? guideTitleFromDestination(String destination) {
  var head = destination.trim();
  if (head.isEmpty) return null;
  // 取分隔符前的主目的地（·/、/，/空格后的多为子区域）。
  head = head.split(RegExp(r'[·•、，,|/]')).first.trim();
  head = head.split(RegExp(r'\s+')).first.trim();
  if (head.isEmpty) return null;
  if (head.endsWith('之旅') || head.endsWith('游') || head.endsWith('行')) {
    return head;
  }
  return '$head之旅';
}

/// 开始日平移保持天数：改开始日时结束日等量平移（天数不变）。
/// [newStart] 归一到日；原范围非法（结束早于开始）时结束=新开始。
({DateTime start, DateTime end}) shiftDateRangeKeepingDays(
  DateTime start,
  DateTime end,
  DateTime newStart,
) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final s = day(start);
  final e = day(end);
  final ns = day(newStart);
  final span = e.difference(s).inDays;
  return (start: ns, end: ns.add(Duration(days: span < 0 ? 0 : span)));
}

// ---- 站点表单：日期选最空一天 / 时间顺排建议 ----

/// 攻略范围内站点最少的一天（并列取最早）；范围非法返回开始日。
DateTime emptiestDay(DateTime start, DateTime end, List<CardItem> cards) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final s = day(start);
  final e = day(end);
  if (e.isBefore(s)) return s;
  final counts = <DateTime, int>{};
  for (final c in cards) {
    final d = day(c.travelDate);
    counts[d] = (counts[d] ?? 0) + 1;
  }
  var best = s;
  var bestCount = counts[s] ?? 0;
  for (var d = s.add(const Duration(days: 1));
      !d.isAfter(e);
      d = d.add(const Duration(days: 1))) {
    final count = counts[d] ?? 0;
    if (count < bestCount) {
      best = d;
      bestCount = count;
    }
  }
  return best;
}

/// 新站点时间顺排建议：接在当天最后一站之后（停留+30 分钟路程），
/// 当天无定时间站点时按类型给默认（景点 09:00 / 美食 12:00 / 住宿 20:00）；
/// 住宿不早于 18:00；封顶 22:30。返回 HH:mm。
String suggestedTimeForDay(List<CardItem> dayCards, CardType type) {
  int? lastStart;
  CardItem? lastCard;
  for (final c in dayCards) {
    final m = _minutesOf(c.time);
    if (m != null && (lastStart == null || m >= lastStart)) {
      lastStart = m;
      lastCard = c;
    }
  }
  int start;
  if (lastStart == null || lastCard == null) {
    start = switch (type) {
      CardType.spot => 9 * 60,
      CardType.food => 12 * 60,
      CardType.hotel => 20 * 60,
    };
  } else {
    start = lastStart + defaultDwellMinutes(lastCard.type) + 30;
    if (type == CardType.hotel && start < 18 * 60) start = 18 * 60;
  }
  if (start > 22 * 60 + 30) start = 22 * 60 + 30;
  return '${(start ~/ 60).toString().padLeft(2, '0')}:'
      '${(start % 60).toString().padLeft(2, '0')}';
}

int? _minutesOf(String? time) {
  if (time == null) return null;
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time.trim());
  if (m == null) return null;
  return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

// ---- 碎片收件箱：多行拆多条 ----

/// 多行文本拆成多条碎片：逐行 trim、剥行首序号/项目符号、去空行、
/// 保序去重（同一行重复粘贴只记一条）。单行返回单元素列表。
List<String> splitFragmentLines(String text) {
  final seen = <String>{};
  final result = <String>[];
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    var line = raw.trim();
    line = line
        .replaceFirst(
            RegExp(r'^(?:[-—–·•*+>#]+|\d+\s*[.、)）]|[①②③④⑤⑥⑦⑧⑨⑩])\s*'), '')
        .trim();
    if (line.isEmpty) continue;
    if (seen.add(line)) result.add(line);
  }
  return result;
}

// ---- 空状态分原因 ----

/// 空状态原因（规格第八节）：无数据 / 搜索无果 / 筛选无果，
/// 文案与下一步动作随原因不同，不用一句「暂无数据」打发。
enum EmptyReason { noData, searchNoResult, filterNoResult }

/// 首页空状态判定：无攻略→无数据；有搜索词→搜索无果；
/// 否则是分类筛选无果。调用方保证当前列表为空时才问。
EmptyReason homeEmptyReason({
  required int totalGuides,
  required String searchQuery,
}) {
  if (totalGuides == 0) return EmptyReason.noData;
  if (searchQuery.trim().isNotEmpty) return EmptyReason.searchNoResult;
  return EmptyReason.filterNoResult;
}

// ---- 位置权限（规格第八节：用到才请求、先说明、拒绝给替代）----

/// 定位下一步动作。permission 取值与 geolocator LocationPermission
/// 名称一致（denied/deniedForever/whileInUse/always/unableToDetermine），
/// 纯逻辑层不依赖插件。
enum LocationNextAction {
  /// 先弹用途说明（记住已说明后不再弹）。
  explainPurpose,

  /// 定位服务未开启：引导去系统设置开启，或手动选点。
  openLocationSettings,

  /// 可以请求系统权限。
  requestPermission,

  /// 已拒绝（或永久拒绝）：给去设置 + 手动填写替代，不反复请求。
  deniedFallback,

  /// 已授权，直接定位。
  locate,
}

LocationNextAction locationNextAction({
  required bool purposeExplained,
  required bool serviceEnabled,
  required String permission,
}) {
  if (!purposeExplained) return LocationNextAction.explainPurpose;
  if (!serviceEnabled) return LocationNextAction.openLocationSettings;
  switch (permission) {
    case 'whileInUse':
    case 'always':
      return LocationNextAction.locate;
    case 'deniedForever':
      return LocationNextAction.deniedFallback;
    default:
      return LocationNextAction.requestPermission;
  }
}
