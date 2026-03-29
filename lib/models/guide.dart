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

    return Guide(
      objectId: map['objectId'] as String?,
      title: map['title'] as String? ?? '',
      destination: map['destination'] as String? ?? '',
      startDate: parseDateField(map['startDate']),
      endDate: parseDateField(map['endDate']),
      ownerId: map['ownerId'] as String? ?? '',
      coverImageUrl: map['coverImageUrl'] as String?,
      coverPresetId: map['coverPresetId'] as String?,
      createdAt: map['createdAt'] != null ? parseDateField(map['createdAt']) : null,
      updatedAt: map['updatedAt'] != null ? parseDateField(map['updatedAt']) : null,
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
    );
  }

  int get days => endDate.difference(startDate).inDays + 1;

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