class Guide {
  final String? objectId;
  final String title;
  final String destination;
  final DateTime startDate;
  final DateTime endDate;
  final String ownerId;
  final String? coverImageUrl;
  final String? coverPresetId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 可选总预算（元）。null 表示没填，体检不做预算检查。
  final double? totalBudget;

  Guide({
    this.objectId,
    required this.title,
    required this.destination,
    required this.startDate,
    required this.endDate,
    required this.ownerId,
    this.coverImageUrl,
    this.coverPresetId,
    this.createdAt,
    this.updatedAt,
    this.totalBudget,
  });

  factory Guide.fromMap(Map<String, dynamic> map) {
    DateTime parseDateField(dynamic value) {
      if (value == null) return DateTime.now();
      if (value is DateTime) return value;
      if (value is String) {
        try {
          return DateTime.parse(value);
        } catch (_) {
          return DateTime.now();
        }
      }
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      return DateTime.now();
    }

    String? asString(dynamic v) => v?.toString();
    double? asDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

    return Guide(
      objectId: asString(map['objectId'] ?? map['_id']),
      title: asString(map['title']) ?? '',
      destination: asString(map['destination']) ?? '',
      startDate: parseDateField(map['startDate']),
      endDate: parseDateField(map['endDate']),
      ownerId: asString(map['ownerId'] ?? map['_openid']) ?? '',
      coverImageUrl: asString(map['coverImageUrl']),
      coverPresetId: asString(map['coverPresetId']),
      createdAt:
          map['createdAt'] != null ? parseDateField(map['createdAt']) : null,
      updatedAt:
          map['updatedAt'] != null ? parseDateField(map['updatedAt']) : null,
      totalBudget: asDouble(map['totalBudget']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (objectId != null) 'objectId': objectId,
      'title': title,
      'destination': destination,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'ownerId': ownerId,
      if (coverImageUrl != null) 'coverImageUrl': coverImageUrl,
      if (coverPresetId != null) 'coverPresetId': coverPresetId,
      if (totalBudget != null) 'totalBudget': totalBudget,
    };
  }

  Guide copyWith({
    String? objectId,
    String? title,
    String? destination,
    DateTime? startDate,
    DateTime? endDate,
    String? ownerId,
    String? coverImageUrl,
    String? coverPresetId,
    DateTime? createdAt,
    DateTime? updatedAt,
    double? totalBudget,
    bool clearTotalBudget = false,
  }) {
    return Guide(
      objectId: objectId ?? this.objectId,
      title: title ?? this.title,
      destination: destination ?? this.destination,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      ownerId: ownerId ?? this.ownerId,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      coverPresetId: coverPresetId ?? this.coverPresetId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      totalBudget: clearTotalBudget ? null : (totalBudget ?? this.totalBudget),
    );
  }

  /// 行程天数（含首尾）；结束早于开始时按 1 天计，避免显示负数。
  int get days {
    final diff = DateTime(endDate.year, endDate.month, endDate.day)
        .difference(DateTime(startDate.year, startDate.month, startDate.day))
        .inDays;
    return diff < 0 ? 1 : diff + 1;
  }

  /// 获取攻略状态
  /// - 'ongoing': 进行中
  /// - 'completed': 已完成
  /// - 'upcoming': 即将开始
  String get status {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);

    if (today.isAfter(end)) {
      return 'completed';
    } else if (today.isBefore(start)) {
      return 'upcoming';
    } else {
      return 'ongoing';
    }
  }
}
