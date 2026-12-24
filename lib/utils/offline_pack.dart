import 'dart:convert';

import '../models/card_item.dart';
import '../models/guide.dart';
import 'memory_stats.dart';
import 'trip_health.dart';

/// 离线行程包：把一份攻略打包成本机可查看的数据。
///
/// 合规说明：离线包只含攻略/卡片/坐标/体检/分享文本，
/// **不预下载 OpenStreetMap 瓦片**（OSM 公共瓦片政策禁止批量下载做离线包），
/// 断网时地图底图可能空白，但行程内容完整可看。
class OfflinePack {
  static const int currentVersion = 1;
  static const String kind = 'travelcraft-offline-pack';

  final Guide guide;
  final List<CardItem> cards;
  final DateTime exportedAt;
  final int healthScore;
  final List<String> healthIssueTitles;
  final String shareText;

  const OfflinePack({
    required this.guide,
    required this.cards,
    required this.exportedAt,
    required this.healthScore,
    required this.healthIssueTitles,
    required this.shareText,
  });

  factory OfflinePack.build(Guide guide, List<CardItem> cards,
      {DateTime? now}) {
    final report = analyzeTrip(guide, cards);
    return OfflinePack(
      guide: guide,
      cards: List.unmodifiable(cards),
      exportedAt: now ?? DateTime.now(),
      healthScore: report.score,
      healthIssueTitles: report.issues.map((i) => i.title).toList(),
      shareText: buildGuideShareText(guide, cards),
    );
  }

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'version': currentVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'guide': {
          ...guide.toMap(),
          if (guide.createdAt != null)
            'createdAt': guide.createdAt!.toIso8601String(),
          if (guide.updatedAt != null)
            'updatedAt': guide.updatedAt!.toIso8601String(),
        },
        'cards': cards.map((c) => c.toMap()).toList(),
        'healthScore': healthScore,
        'healthIssueTitles': healthIssueTitles,
        'shareText': shareText,
      };

  String encode() => jsonEncode(toJson());

  /// 解析离线包 JSON。格式不对抛 [FormatException]（中文原因，可直接提示用户）；
  /// 可选字段缺失时容错补默认值，坏卡片逐条跳过而不是整包失败。
  factory OfflinePack.decode(String text) {
    dynamic raw;
    try {
      raw = jsonDecode(text.trim());
    } catch (_) {
      throw const FormatException('不是有效的 JSON 文本，请确认复制完整');
    }
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('离线包格式不对：顶层应是对象');
    }
    if (raw['kind'] != kind) {
      throw const FormatException('这不是旅记的离线行程包');
    }
    final version = raw['version'];
    if (version is num && version > currentVersion) {
      throw const FormatException('离线包版本太新，请先更新 app');
    }
    final guideMap = raw['guide'];
    if (guideMap is! Map<String, dynamic>) {
      throw const FormatException('离线包缺少攻略信息');
    }
    final guide = Guide.fromMap(guideMap);
    if (guide.title.isEmpty && guide.destination.isEmpty) {
      throw const FormatException('离线包里的攻略是空的');
    }
    final cards = <CardItem>[];
    final rawCards = raw['cards'];
    if (rawCards is List) {
      for (final item in rawCards) {
        if (item is Map<String, dynamic>) {
          try {
            final card = CardItem.fromMap(item);
            if (card.locationName.isNotEmpty) cards.add(card);
          } catch (_) {
            // 坏卡片跳过，不整包失败。
          }
        }
      }
    }
    final exportedAt =
        DateTime.tryParse('${raw['exportedAt'] ?? ''}') ?? DateTime.now();
    final titles = raw['healthIssueTitles'];
    return OfflinePack(
      guide: guide,
      cards: cards,
      exportedAt: exportedAt,
      healthScore: (raw['healthScore'] as num?)?.toInt() ?? 0,
      healthIssueTitles:
          titles is List ? titles.map((e) => e.toString()).toList() : const [],
      shareText:
          raw['shareText']?.toString() ?? buildGuideShareText(guide, cards),
    );
  }
}
