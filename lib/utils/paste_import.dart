/// 粘贴导入：从一段攻略笔记/聊天记录里规则抽取候选地点（纯函数，可单测）。
///
/// 策略：按行与标点切分 → 去序号/时间/emoji 前缀 → 过滤过短、过长、
/// 纯数字日期价格、常见无意义词 → 去重保序。抽取结果只是候选，
/// 必须经用户勾选确认后才生成卡片，所以宁可多给几个也不要漏太多。
library;

import '../models/card_item.dart';

const _stopWords = <String>{
  '推荐',
  '必去',
  '打卡',
  '攻略',
  '注意事项',
  '注意',
  '交通',
  '住宿',
  '美食',
  '门票',
  '开放时间',
  '地址',
  '电话',
  '人均',
  '预算',
  '行程',
  '路线',
  '第一天',
  '第二天',
  '第三天',
  '第四天',
  '第五天',
  '第六天',
  '第七天',
  '上午',
  '下午',
  '晚上',
  '中午',
  '早上',
  '傍晚',
  '夜里',
  '今天',
  '明天',
  '出发',
  '返回',
  '到达',
  '集合',
  '自由活动',
  '休息',
  '入住',
  '退房',
  '好吃',
  '好玩',
  '好看',
  '值得',
  '避坑',
  '收藏',
  '分享',
  '点赞',
  'day1',
  'day2',
  'day3',
  'day4',
  'day5',
  'day6',
  'day7',
};

final _separator = RegExp(r'[、，,；;·|/\\→>》\n\r\t]+');
final _sentenceEnd = RegExp(r'[。！？!?]+');
final _leadingNoise = RegExp(
  r'^[\s\-—–·•*+>#【\[(（]+|'
  r'^(?:day\s*\d+|第[一二三四五六七八九十\d]+天|d\d+)\s*[:：]?\s*|'
  r'^\d{1,2}[:：.]\d{2}\s*|'
  r'^\d+\s*[.、)）]\s*|'
  r'^[①②③④⑤⑥⑦⑧⑨⑩]\s*',
  caseSensitive: false,
);
final _trailingNoise = RegExp(r'[\s\-—–·•*+>#】\])）:：,，。.!！?？~～]+$');
final _emoji = RegExp(
  r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]',
  unicode: true,
);
final _pureNumberLike = RegExp(
  r'^[\d\s\-/.:：年月日号元¥$%~～]+$|^\d+\s*(元|块|人|天|晚|小时|分钟|km|公里|米)$',
);
final _verbPrefix = RegExp(
  r'^(?:去|到|前往|打卡|参观|游览|逛|吃|住|在|从|先去|再去|然后去|接着去|出发去)+',
);
final _timePrefix = RegExp(r'^(?:早上|上午|中午|下午|傍晚|晚上|夜里|清晨)+');

String _clean(String raw) {
  var s = raw.replaceAll(_emoji, ' ').trim();
  // 反复剥离行首噪声（序号/时间/Day 前缀可能叠加）。
  for (var i = 0; i < 3; i++) {
    final next = s.replaceFirst(_leadingNoise, '').trim();
    if (next == s) break;
    s = next;
  }
  s = s.replaceFirst(_trailingNoise, '').trim();
  // 「地点：说明」取冒号前；「说明（地点）」保留整体但去掉括号内容过长时截断。
  if (s.contains('：') || s.contains(':')) {
    final head = s.split(RegExp(r'[:：]')).first.trim();
    if (head.length >= 2 && head.length <= 20) s = head;
  }
  s = s.replaceFirst(_timePrefix, '').trim();
  s = s.replaceFirst(_verbPrefix, '').trim();
  s = s.replaceFirst(_trailingNoise, '').trim();
  return s;
}

bool _isCandidate(String s) {
  if (s.length < 2 || s.length > 24) return false;
  if (_pureNumberLike.hasMatch(s)) return false;
  if (_stopWords.contains(s.toLowerCase())) return false;
  // 「门票 60元」「人均 100」这类价格/说明行不是地点。
  if (RegExp(r'\d+\s*(元|块|人|天|晚|小时|分钟|km|公里)').hasMatch(s)) {
    return false;
  }
  if (_stopWords.any((w) => s.startsWith('$w ') || s.startsWith('$w：'))) {
    return false;
  }
  // 提醒句与标题行不是地点。
  if (RegExp(r'^(记得|注意|别忘|小心|建议|最好|一定要)').hasMatch(s)) return false;
  if (RegExp(r'(笔记|游记|攻略|行程单|清单)$').hasMatch(s)) return false;
  // 纯英文短词/链接不是地点。
  if (RegExp(r'^(https?|www\.)', caseSensitive: false).hasMatch(s)) {
    return false;
  }
  if (RegExp(r'^[a-zA-Z]{1,3}$').hasMatch(s)) return false;
  // 含明显句式词的长句不是地点名。
  if (s.length > 12 &&
      RegExp(r'(我们|你们|他们|觉得|真的|非常|可以|需要|记得|一定要|不要|如果|因为|所以)').hasMatch(s)) {
    return false;
  }
  // 至少含一个汉字或长度足够的字母组合（海外地名）。
  final hasHan = RegExp(r'[\u4e00-\u9fff]').hasMatch(s);
  if (!hasHan && s.length < 4) return false;
  return true;
}

/// 从粘贴文本抽取候选地点，保序去重，最多 [limit] 个。
List<String> extractPlaceCandidates(String text, {int limit = 50}) {
  if (text.trim().isEmpty) return const [];
  final seen = <String>{};
  final result = <String>[];

  void consider(String raw) {
    if (result.length >= limit) return;
    final cleaned = _clean(raw);
    if (!_isCandidate(cleaned)) return;
    if (seen.add(cleaned)) result.add(cleaned);
  }

  for (final line in text.split(RegExp(r'\r?\n'))) {
    for (final sentence in line.split(_sentenceEnd)) {
      for (final part in sentence.split(_separator)) {
        final cleaned = _clean(part);
        final andParts = cleaned.split(RegExp(r'[和与]'));
        if (andParts.length == 2 &&
            andParts.every((e) => e.trim().length >= 3)) {
          consider(andParts[0]);
          consider(andParts[1]);
        } else {
          consider(part);
        }
      }
    }
  }
  return result;
}

/// 粘贴导入增强：候选地点 + 识别出的时间/金额/类型。
class ParsedPlace {
  final String name;
  final String? time; // HH:mm
  final double? cost;
  final CardType type;

  /// 分日落位（规格第八节）：文本里 DayX/第X天 标记给出的 0 基天偏移，
  /// 无标记为 null（落首日）。落位时相对攻略首日钳制到攻略范围。
  final int? dayOffset;
  const ParsedPlace({
    required this.name,
    this.time,
    this.cost,
    this.type = CardType.spot,
    this.dayOffset,
  });
}

final _clockTime = RegExp(r'(\d{1,2})[:：](\d{2})');
final _chineseTime = RegExp(
  r'(凌晨|清晨|早上|上午|中午|下午|傍晚|晚上|夜里)?\s*(\d{1,2})\s*点\s*(半|(\d{1,2})\s*分?)?',
);

/// 从文本里识别时间，返回 HH:mm；识别不到或非法返回 null。
String? parseChineseTime(String text) {
  final clock = _clockTime.firstMatch(text);
  if (clock != null) {
    final h = int.parse(clock.group(1)!);
    final m = int.parse(clock.group(2)!);
    if (h > 23 || m > 59) return null;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }
  final match = _chineseTime.firstMatch(text);
  if (match == null) return null;
  final period = match.group(1);
  var hour = int.parse(match.group(2)!);
  if (hour > 24) return null;
  final minute =
      match.group(3) == '半' ? 30 : (int.tryParse(match.group(4) ?? '') ?? 0);
  if (minute > 59) return null;
  switch (period) {
    case '下午':
    case '傍晚':
    case '晚上':
    case '夜里':
      if (hour < 12) hour += 12;
    case '中午':
      if (hour < 11) hour += 12;
    case '凌晨':
      if (hour == 12) hour = 0;
    default:
      break;
  }
  if (hour > 23) return null;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

final _costPatterns = [
  RegExp(r'[¥￥]\s*(\d+(?:\.\d+)?)'),
  RegExp(r'人均\s*[¥￥]?\s*(\d+(?:\.\d+)?)'),
  RegExp(r'(\d+(?:\.\d+)?)\s*(?:元|块钱|块)'),
];

double? _parseCost(String text) {
  for (final pattern in _costPatterns) {
    final m = pattern.firstMatch(text);
    if (m != null) {
      final value = double.tryParse(m.group(1)!);
      if (value != null && value > 0 && value < 100000) return value;
    }
  }
  return null;
}

/// 站点名推断类型（吃/住关键词），表单预填与粘贴导入共用。
CardType inferPlaceType(String text) => _parseType(text);

CardType _parseType(String text) {
  final lower = text.toLowerCase();
  if (RegExp(r'酒店|民宿|宾馆|客栈|青旅|旅馆|入住|住宿|hotel|hostel').hasMatch(lower) ||
      RegExp(r'^住').hasMatch(text.trim())) {
    return CardType.hotel;
  }
  if (RegExp(r'餐厅|饭店|面馆|烤鸭|火锅|咖啡|奶茶|小吃|美食|菜馆|食堂|酒吧|烧烤|早餐|午餐|晚餐|brunch|cafe|restaurant')
          .hasMatch(lower) ||
      RegExp(r'吃').hasMatch(text)) {
    return CardType.food;
  }
  return CardType.spot;
}

/// 抽取候选地点并识别时间/金额/类型（与 [extractPlaceCandidates] 同序同名）。
List<ParsedPlace> extractPlaceDetails(String text, {int limit = 50}) {
  if (text.trim().isEmpty) return const [];
  final seen = <String>{};
  final result = <ParsedPlace>[];
  int? currentDayOffset;

  void consider(String raw) {
    if (result.length >= limit) return;
    // 先剥掉时间/金额 token 再判候选，否则「故宫 门票60元」会被价格过滤误杀。
    var stripped = raw
        .replaceAll(_clockTime, ' ')
        .replaceAll(_chineseTime, ' ')
        .replaceAll(RegExp(r'人均\s*[¥￥]?\s*\d+(?:\.\d+)?\s*(?:元|块)?'), ' ')
        .replaceAll(RegExp(r'[¥￥]\s*\d+(?:\.\d+)?'), ' ')
        .replaceAll(RegExp(r'\d+(?:\.\d+)?\s*(?:元|块钱|块)'), ' ')
        .replaceAll(RegExp(r'门票|人均'), ' ');
    final cleaned = _clean(stripped);
    if (!_isCandidate(cleaned)) return;
    if (!seen.add(cleaned)) return;
    result.add(ParsedPlace(
      name: cleaned,
      time: parseChineseTime(raw),
      cost: _parseCost(raw),
      type: _parseType(raw),
      dayOffset: parseDayMarker(raw) ?? currentDayOffset,
    ));
  }

  final lines = text.split(RegExp(r'\r?\n'));
  // 首行是「X之旅/X攻略」标题时不抽成地点（标题已用于预填）。
  final meta = inferPasteMeta(text);
  var titleLineSkipped = false;
  for (final line in lines) {
    if (!titleLineSkipped && meta.title != null && line.trim() == meta.title) {
      titleLineSkipped = true;
      continue;
    }
    // 行首/行内 DayX 标记决定本行及后续行的落位，直到下一个标记。
    final marker = parseDayMarker(line);
    if (marker != null) currentDayOffset = marker;
    for (final sentence in line.split(_sentenceEnd)) {
      for (final part in sentence.split(_separator)) {
        final cleaned = _clean(part);
        final andParts = cleaned.split(RegExp(r'[和与]'));
        if (andParts.length == 2 &&
            andParts.every((e) => e.trim().length >= 3)) {
          consider(andParts[0]);
          consider(andParts[1]);
        } else {
          consider(part);
        }
      }
    }
  }
  return result;
}

// ---- 分日落位与导入预填（规格第八节）----

const _chineseDigits = {
  '一': 1,
  '二': 2,
  '三': 3,
  '四': 4,
  '五': 5,
  '六': 6,
  '七': 7,
  '八': 8,
  '九': 9,
};

int? _chineseNumber(String text) {
  if (text == '十') return 10;
  if (text.startsWith('十') && text.length == 2) {
    final ones = _chineseDigits[text[1]];
    return ones == null ? null : 10 + ones;
  }
  if (text.endsWith('十') && text.length == 2) {
    final tens = _chineseDigits[text[0]];
    return tens == null ? null : tens * 10;
  }
  return _chineseDigits[text];
}

/// 识别 DayX / 第X天 / DX 标记，返回 0 基天偏移；无标记返回 null。
/// 只认行首或分隔符后的标记，避免把「一天」之类正文误判。
int? parseDayMarker(String text) {
  final m = RegExp(
    r'(?:^|[\s:：,，、;；\-—–·•*+>#【\[(（])'
    r'(?:[Dd]ay\s*(\d{1,2})|第\s*(\d{1,2}|[一二三四五六七八九十]{1,3})\s*天|[Dd]\s*(\d{1,2})(?=[\s:：,，、]))',
  ).firstMatch(text.trim());
  if (m == null) return null;
  final raw = m.group(1) ?? m.group(2) ?? m.group(3);
  if (raw == null) return null;
  final n = int.tryParse(raw) ?? _chineseNumber(raw);
  if (n == null || n < 1 || n > 60) return null;
  return n - 1;
}

/// 分日落位日期：首日 + 偏移，钳制到攻略 [start]..[end] 范围。
DateTime importDateForOffset(DateTime start, DateTime end, int? dayOffset) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final s = day(start);
  final e = day(end);
  final target = s.add(Duration(days: dayOffset ?? 0));
  if (target.isBefore(s)) return s;
  if (target.isAfter(e)) return e.isBefore(s) ? s : e;
  return target;
}

/// 粘贴文本预填信息：标题/目的地/天数（识别不到为 null，不硬猜）。
class PasteMeta {
  final String? title;
  final String? destination;

  /// 由最大 DayX 标记推出的天数（无标记为 null）。
  final int? days;
  const PasteMeta({this.title, this.destination, this.days});
}

/// 从粘贴文本推断攻略标题/目的地/天数，供导入表单预填（用户可改，
/// 手改后调用方不再覆盖）。保守策略：
/// - 「目的地：X」显式标注优先；
/// - 首行「X之旅/X攻略/X行程/X游」→ 标题整行、目的地取 X；
/// - 天数取全文最大 DayX 标记 +1。
PasteMeta inferPasteMeta(String text) {
  String? title;
  String? destination;
  int? days;

  for (final line in text.split(RegExp(r'\r?\n'))) {
    final marker = parseDayMarker(line);
    if (marker != null && (days == null || marker + 1 > days)) {
      days = marker + 1;
    }
  }

  final explicit =
      RegExp(r'目的地\s*[:：]\s*([^\s,，、;；。\n]{2,12})').firstMatch(text);
  if (explicit != null) destination = explicit.group(1);

  final firstLine = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .firstWhere((l) => l.isNotEmpty, orElse: () => '');
  final titleMatch =
      RegExp(r'^([\u4e00-\u9fffA-Za-z·]{2,10}?)(之旅|攻略|行程|游记|游)(?:\s|[:：,，、]|$)')
          .firstMatch(firstLine);
  if (titleMatch != null && parseDayMarker(firstLine) == null) {
    final head = titleMatch.group(1)!;
    // 「第一天」之类不是标题；head 含天/日数字词时放弃。
    if (!RegExp(r'[天日]').hasMatch(head)) {
      destination ??= head;
      title = '$head${titleMatch.group(2)}';
    }
  }
  return PasteMeta(title: title, destination: destination, days: days);
}
