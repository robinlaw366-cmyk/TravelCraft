/// 行程卡片类型（仅支持景点、住宿、美食）
enum CardType {
  spot,
  hotel,
  food;

  String get displayName {
    switch (this) {
      case CardType.spot:
        return '景点';
      case CardType.hotel:
        return '住宿';
      case CardType.food:
        return '美食';
    }
  }

  static CardType fromString(String value) {
    switch (value) {
      case 'spot':
        return CardType.spot;
      case 'hotel':
        return CardType.hotel;
      case 'food':
        return CardType.food;
      // 兼容旧数据：transport 和 note 默认转为 spot
      case 'transport':
      case 'note':
      default:
        return CardType.spot;
    }
  }
}

/// 交通类型（节点间的移动方式）
enum TransportType {
  walk,   // 步行
  car,    // 自驾
  bus,    // 公交
  metro;  // 地铁

  String get displayName {
    switch (this) {
      case TransportType.walk:
        return '步行';
      case TransportType.car:
        return '自驾';
      case TransportType.bus:
        return '公交';
      case TransportType.metro:
        return '地铁';
    }
  }

  String get icon {
    switch (this) {
      case TransportType.walk:
        return '🚶';
      case TransportType.car:
        return '🚗';
      case TransportType.bus:
        return '🚌';
      case TransportType.metro:
        return '🚇';
    }
  }

  static TransportType fromString(String value) {
    switch (value) {
      case 'walk':
        return TransportType.walk;
      case 'car':
        return TransportType.car;
      case 'bus':
        return TransportType.bus;
      case 'metro':
        return TransportType.metro;
      // 兼容旧数据：train 和 flight 默认转为 car
      case 'train':
      case 'flight':
      default:
        return TransportType.walk;
    }
  }
}

class CardItem {
  final String? objectId;
  final CardType type;
  final String locationName; // 地点名称（必填，作为主要显示文本）
  final DateTime travelDate; // 行程日期（用户选择的日期）
  final String? time;
  final double? latitude;
  final double? longitude;
  final int sortOrder;
  final String guideId;
  final DateTime? createdAt;

  /// 从此节点出发的交通方式（最后一个节点为空）
  final TransportType? nextTransport;

  /// 交通备注（如航班号、车牌等）
  final String? nextTransportNotes;

  /// 交通距离（米）
  final int? transportDistance;

  /// 交通时长（秒）
  final int? transportDuration;

  CardItem({
    this.objectId,
    required this.type,
    required this.locationName,
    required this.travelDate,
    this.time,
    this.latitude,
    this.longitude,
    required this.sortOrder,
    required this.guideId,
    this.createdAt,
    this.nextTransport,
    this.nextTransportNotes,
    this.transportDistance,
    this.transportDuration,
  });

  factory CardItem.fromMap(Map<String, dynamic> map) {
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

    return CardItem(
      objectId: map['objectId'] as String?,
      type: CardType.fromString(map['type'] as String? ?? 'spot'),
      locationName: map['locationName'] as String? ?? '',
      travelDate: parseDateField(map['travelDate'] ?? map['date']),
      time: map['time'] as String?,
      latitude: map['latitude'] as double?,
      longitude: map['longitude'] as double?,
      sortOrder: map['sortOrder'] as int? ?? 0,
      guideId: map['guideId'] as String? ?? '',
      createdAt: map['createdAt'] != null ? parseDateField(map['createdAt']) : null,
      nextTransport: map['nextTransport'] != null
          ? TransportType.fromString(map['nextTransport'] as String)
          : null,
      nextTransportNotes: (map['nextTransportNotes'] as String?)?.isEmpty == true
          ? null
          : map['nextTransportNotes'] as String?,
      transportDistance: map['transportDistance'] as int?,
      transportDuration: map['transportDuration'] as int?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (objectId != null) 'objectId': objectId,
      'type': type.name,
      'locationName': locationName,
      'travelDate': '${travelDate.year}-${travelDate.month.toString().padLeft(2, '0')}-${travelDate.day.toString().padLeft(2, '0')}',
      if (time != null) 'time': time,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'sortOrder': sortOrder,
      'guideId': guideId,
      if (nextTransport != null) 'nextTransport': nextTransport!.name,
      if (nextTransport != null) 'nextTransportNotes': nextTransportNotes ?? '',
      if (transportDistance != null) 'transportDistance': transportDistance,
      if (transportDuration != null) 'transportDuration': transportDuration,
    };
  }

  CardItem copyWith({
    String? objectId,
    CardType? type,
    String? locationName,
    DateTime? travelDate,
    String? time,
    double? latitude,
    double? longitude,
    int? sortOrder,
    String? guideId,
    DateTime? createdAt,
    TransportType? nextTransport,
    String? nextTransportNotes,
    int? transportDistance,
    int? transportDuration,
    bool clearNextTransport = false,
    bool clearNextTransportNotes = false,
  }) {
    return CardItem(
      objectId: objectId ?? this.objectId,
      type: type ?? this.type,
      locationName: locationName ?? this.locationName,
      travelDate: travelDate ?? this.travelDate,
      time: time ?? this.time,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      sortOrder: sortOrder ?? this.sortOrder,
      guideId: guideId ?? this.guideId,
      createdAt: createdAt ?? this.createdAt,
      nextTransport: clearNextTransport ? null : (nextTransport ?? this.nextTransport),
      nextTransportNotes: clearNextTransportNotes ? null : (nextTransportNotes ?? this.nextTransportNotes),
      transportDistance: clearNextTransport ? null : (transportDistance ?? this.transportDistance),
      transportDuration: clearNextTransport ? null : (transportDuration ?? this.transportDuration),
    );
  }

  bool get hasLocation => latitude != null && longitude != null;
}