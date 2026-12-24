/// 用户配置模型
class UserProfile {
  final String? objectId;
  final String userId;
  final String? nickname;
  final String? avatarUrl;
  final String? avatarPresetId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  UserProfile({
    this.objectId,
    required this.userId,
    this.nickname,
    this.avatarUrl,
    this.avatarPresetId,
    this.createdAt,
    this.updatedAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    String? asString(dynamic v) => v?.toString();
    return UserProfile(
      objectId: asString(map['_id'] ?? map['objectId']),
      userId: asString(map['userId']) ?? '',
      nickname: asString(map['nickname']),
      avatarUrl: asString(map['avatarUrl']),
      avatarPresetId: asString(map['avatarPresetId']),
      createdAt: map['createdAt'] != null ? _parseDate(map['createdAt']) : null,
      updatedAt: map['updatedAt'] != null ? _parseDate(map['updatedAt']) : null,
    );
  }

  static DateTime _parseDate(dynamic value) {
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

  Map<String, dynamic> toMap() {
    return {
      if (objectId != null) 'objectId': objectId,
      'userId': userId,
      if (nickname != null) 'nickname': nickname,
      'avatarUrl': avatarUrl,
      'avatarPresetId': avatarPresetId,
    };
  }

  UserProfile copyWith({
    String? objectId,
    String? userId,
    String? nickname,
    String? avatarUrl,
    String? avatarPresetId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      objectId: objectId ?? this.objectId,
      userId: userId ?? this.userId,
      nickname: nickname ?? this.nickname,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      avatarPresetId: avatarPresetId ?? this.avatarPresetId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
