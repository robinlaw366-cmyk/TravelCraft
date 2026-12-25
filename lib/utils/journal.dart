import '../models/card_item.dart';
import '../models/guide.dart';

/// B 双核：系统按状态自动切换重点，用户不选。
enum TripPhase { preTrip, traveling, evening, postTrip, idle }

enum JournalStyle { collage, magazine, sticker }

extension JournalStyleLabel on JournalStyle {
  String get label => switch (this) {
        JournalStyle.collage => '纸质拼贴',
        JournalStyle.magazine => '极简杂志',
        JournalStyle.sticker => '可爱贴纸',
      };
}

TripPhase phaseFor(Guide? guide, DateTime now) {
  if (guide == null) return TripPhase.idle;
  final day = DateTime(now.year, now.month, now.day);
  final start = DateTime(guide.startDate.year, guide.startDate.month, guide.startDate.day);
  final end = DateTime(guide.endDate.year, guide.endDate.month, guide.endDate.day);
  if (day.isBefore(start)) return TripPhase.preTrip;
  if (day.isAfter(end)) return TripPhase.postTrip;
  return now.hour >= 18 ? TripPhase.evening : TripPhase.traveling;
}

/// 从多份攻略里挑当前重点：进行中 > 即将出发 > 最近完成。
Guide? focusGuide(List<Guide> guides, DateTime now) {
  if (guides.isEmpty) return null;
  final sorted = [...guides]..sort((a, b) => a.startDate.compareTo(b.startDate));
  for (final g in sorted) {
    final p = phaseFor(g, now);
    if (p == TripPhase.traveling || p == TripPhase.evening) return g;
  }
  for (final g in sorted) {
    if (phaseFor(g, now) == TripPhase.preTrip) return g;
  }
  return sorted.last;
}

String phaseHeadline(TripPhase phase) => switch (phase) {
      TripPhase.preTrip => '出发前 · 先做体检',
      TripPhase.traveling => '旅途中 · 副驾陪你走',
      TripPhase.evening => '今晚 · 手账草稿已生成',
      TripPhase.postTrip => '旅行后 · 手账成册',
      TripPhase.idle => '先有一份攻略，手账会自动长出来',
    };

class Mishap {
  final String text;
  final String? imagePath;
  final DateTime at;
  const Mishap({required this.text, this.imagePath, required this.at});
  Map<String, dynamic> toMap() =>
      {'text': text, 'imagePath': imagePath, 'at': at.toIso8601String()};
  factory Mishap.fromMap(Map<String, dynamic> m) => Mishap(
        text: '${m['text'] ?? ''}',
        imagePath: m['imagePath'] as String?,
        at: DateTime.tryParse('${m['at']}') ?? DateTime.now(),
      );
  /// 糗事成章：负面经历幽默化，只增不减。
  String get stamp {
    if (text.contains('迷路') || text.contains('走错')) return '迷路章';
    if (text.contains('排队') || text.contains('等')) return '排队章';
    if (text.contains('雨') || text.contains('淋')) return '淋雨章';
    if (text.contains('贵') || text.contains('坑')) return '踩坑章';
    return '糗事章';
  }
}

class JournalPageData {
  final String title;
  final String body;
  final String kind; // cover/day/mishap/ticket/ending
  const JournalPageData(this.title, this.body, this.kind);
}

/// 机器全自动生成手账：只用真实数据，数据不足留白，绝不编造。
List<JournalPageData> buildJournal(
  Guide guide,
  List<CardItem> cards,
  List<Mishap> mishaps, {
  List<String> nightlyNote = const [],
}) {
  final pages = <JournalPageData>[
    JournalPageData(
      guide.title.isEmpty ? '${guide.destination}之旅' : guide.title,
      '${guide.destination} · ${guide.days} 天 · ${cards.length} 个站点',
      'cover',
    ),
  ];
  final byDay = <int, List<CardItem>>{};
  for (final c in cards) {
    final d = c.travelDate.difference(DateTime(guide.startDate.year, guide.startDate.month, guide.startDate.day)).inDays;
    byDay.putIfAbsent(d < 0 ? 0 : d, () => []).add(c);
  }
  final days = byDay.keys.toList()..sort();
  for (final d in days) {
    final names = byDay[d]!.map((c) => c.locationName).where((t) => t.isNotEmpty);
    pages.add(JournalPageData('第 ${d + 1} 天', names.join(' → '), 'day'));
  }
  for (final m in mishaps) {
    pages.add(JournalPageData(m.stamp, m.text, 'mishap'));
  }
  final spent = cards.fold<double>(0, (s, c) => s + (c.estimatedCost ?? 0));
  if (spent > 0) {
    pages.add(JournalPageData('票根页', '预计花费约 ¥${spent.toStringAsFixed(0)}', 'ticket'));
  }
  final note = nightlyNote.where((s) => s.trim().isNotEmpty).join('\n');
  pages.add(JournalPageData('结尾页', note.isEmpty ? '把回忆留在这里。' : note, 'ending'));
  return pages;
}

/// 分享导出默认脱敏：去金额、去精确坐标；私藏保留全部。
String journalShareText(Guide guide, List<JournalPageData> pages,
    {required bool desensitized}) {
  final buf = StringBuffer('${guide.title} · ${guide.destination}手账\n');
  for (final p in pages.skip(1)) {
    if (desensitized && p.kind == 'ticket') continue;
    var body = p.body;
    if (desensitized) {
      body = body.replaceAll(RegExp(r'¥\d+'), '¥•••');
    }
    buf.writeln('${p.title}：$body');
  }
  return buf.toString();
}
