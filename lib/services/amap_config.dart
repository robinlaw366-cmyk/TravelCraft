import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:amap_flutter_base_plus/amap_flutter_base_plus.dart';

/// 高德地图配置
/// 申请Key: https://console.amap.com/dev/key/app
class AMapConfig {
  /// Android平台Key
  /// 需要在高德开放平台申请Android SDK Key
  static const String androidKey = '3cf74d19c8b965772b8861ee29274f37';

  /// iOS平台Key
  /// 需要在高德开放平台申请iOS SDK Key
  static const String iosKey = 'YOUR_AMAP_IOS_KEY';

  /// Web端Key
  /// 需要在高德开放平台申请Web端JS API Key
  static const String webKey = '4846c26bdfa44a3295362091347d4d5e';

  /// Web服务Key (用于POI搜索等API调用)
  /// 需要在高德开放平台申请Web服务Key
  static const String webServiceKey = '4846c26bdfa44a3295362091347d4d5e';

  /// 默认地图中心点 (北京)
  static const double defaultLatitude = 39.9042;
  static const double defaultLongitude = 116.4074;

  /// 默认缩放级别
  static const double defaultZoom = 12.0;

  /// 隐私合规声明
  /// 首次使用地图前必须设置隐私合规
  static const AMapPrivacyStatement privacyStatement = AMapPrivacyStatement(
    hasContains: true,  // 隐私权政策是否包含高德开平隐私权政策
    hasShow: true,      // 是否已经弹窗展示给用户
    hasAgree: true,     // 隐私权政策是否已经取得用户同意
  );

  /// 检查Key是否已配置
  static bool get isConfigured {
    return androidKey != 'YOUR_AMAP_ANDROID_KEY' ||
        iosKey != 'YOUR_AMAP_IOS_KEY' ||
        webKey != 'YOUR_AMAP_WEB_KEY';
  }

  /// POI搜索结果
  static List<PoiItem> parsePoiResults(List<dynamic> data) {
    return data.map((item) => PoiItem.fromJson(item)).toList();
  }
}

/// POI搜索服务
class PoiService {
  /// 关键字搜索POI
  /// [keywords] 搜索关键词
  /// [city] 城市名称（可选）
  /// [location] 中心点坐标，格式：经度,纬度（可选）
  static Future<List<PoiItem>> search({
    required String keywords,
    String? city,
    String? location,
    int pageSize = 20,
  }) async {
    if (AMapConfig.webServiceKey.isEmpty ||
        AMapConfig.webServiceKey == 'YOUR_AMAP_WEB_SERVICE_KEY') {
      return [];
    }

    try {
      final uri = Uri.https('restapi.amap.com', '/v3/place/text', {
        'key': AMapConfig.webServiceKey,
        'keywords': keywords,
        if (city != null) 'city': city,
        if (location != null) 'location': location,
        'offset': pageSize.toString(),
        'page': '1',
        'extensions': 'all',
      });

      final response = await http.get(uri);
      final data = json.decode(response.body);

      if (data['status'] == '1' && data['pois'] != null) {
        return AMapConfig.parsePoiResults(data['pois']);
      }

      return [];
    } catch (e) {
      if (kDebugMode) debugPrint('POI搜索异常: $e');
      return [];
    }
  }

  /// 周边搜索POI
  /// [location] 中心点坐标，格式：经度,纬度
  /// [keywords] 搜索关键词（可选）
  /// [radius] 搜索半径，单位米，默认1000
  static Future<List<PoiItem>> searchAround({
    required String location,
    String? keywords,
    int radius = 1000,
    int pageSize = 20,
  }) async {
    if (AMapConfig.webServiceKey.isEmpty ||
        AMapConfig.webServiceKey == 'YOUR_AMAP_WEB_SERVICE_KEY') {
      return [];
    }

    try {
      final uri = Uri.https('restapi.amap.com', '/v3/place/around', {
        'key': AMapConfig.webServiceKey,
        'location': location,
        if (keywords != null) 'keywords': keywords,
        'radius': radius.toString(),
        'offset': pageSize.toString(),
        'page': '1',
        'extensions': 'all',
      });

      final response = await http.get(uri);
      final data = json.decode(response.body);

      if (data['status'] == '1' && data['pois'] != null) {
        return AMapConfig.parsePoiResults(data['pois']);
      }

      return [];
    } catch (e) {
      if (kDebugMode) debugPrint('周边搜索异常: $e');
      return [];
    }
  }
}

/// POI数据项
class PoiItem {
  final String id;
  final String name;
  final String type;
  final String typeCode;
  final String address;
  final String location;
  final double longitude;
  final double latitude;
  final String pname; // 省份
  final String cityname; // 城市
  final String adname; // 区域
  final String tel;
  final String? rating;

  const PoiItem({
    required this.id,
    required this.name,
    this.type = '',
    this.typeCode = '',
    this.address = '',
    this.location = '',
    this.longitude = 0,
    this.latitude = 0,
    this.pname = '',
    this.cityname = '',
    this.adname = '',
    this.tel = '',
    this.rating,
  });

  factory PoiItem.fromJson(Map<String, dynamic> json) {
    final location = json['location'] as String? ?? '';
    final parts = location.split(',');
    final lon = parts.isNotEmpty ? double.tryParse(parts[0]) ?? 0.0 : 0.0;
    final lat = parts.length > 1 ? double.tryParse(parts[1]) ?? 0.0 : 0.0;

    // 处理电话字段，可能是字符串或数组
    String tel = '';
    final telData = json['tel'];
    if (telData is String) {
      tel = telData;
    } else if (telData is List && telData.isNotEmpty) {
      tel = telData.first.toString();
    }

    return PoiItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? '',
      typeCode: json['typecode'] as String? ?? '',
      address: json['address'] as String? ?? '',
      location: location,
      longitude: lon,
      latitude: lat,
      pname: json['pname'] as String? ?? '',
      cityname: json['cityname'] as String? ?? '',
      adname: json['adname'] as String? ?? '',
      tel: tel,
      rating: json['biz_ext']?['rating']?.toString(),
    );
  }

  /// 获取完整地址
  String get fullAddress {
    final parts = [pname, cityname, adname, address];
    return parts.where((p) => p.isNotEmpty).join('');
  }

  /// 转换为LatLng
  LatLng toLatLng() => LatLng(latitude, longitude);
}

/// 路径规划结果
class RouteResult {
  final double distanceMeters;  // 距离（米）
  final int durationSeconds;    // 时长（秒）
  final String? taxiCost;       // 打车费用（驾车时有）

  const RouteResult({
    required this.distanceMeters,
    required this.durationSeconds,
    this.taxiCost,
  });

  /// 距离（公里）
  double get distanceKm => distanceMeters / 1000;

  /// 格式化距离显示
  String get distanceText {
    if (distanceMeters < 1000) {
      return '${distanceMeters.toInt()}米';
    } else {
      return '${(distanceMeters / 1000).toStringAsFixed(1)}公里';
    }
  }

  /// 格式化时长显示
  String get durationText {
    final hours = durationSeconds ~/ 3600;
    final minutes = (durationSeconds % 3600) ~/ 60;

    if (hours > 0) {
      return '$hours小时${minutes > 0 ? '$minutes分钟' : ''}';
    } else if (minutes > 0) {
      return '$minutes分钟';
    } else {
      return '${durationSeconds}秒';
    }
  }
}

/// 路径规划服务
class RouteService {
  /// 根据交通类型获取路径规划
  static Future<RouteResult?> calculateRoute({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    required String transportType, // walk, car, bus, metro, train, flight
  }) async {
    if (AMapConfig.webServiceKey.isEmpty) {
      return null;
    }

    final origin = '$fromLng,$fromLat';
    final destination = '$toLng,$toLat';

    try {
      switch (transportType) {
        case 'walk':
          return await _walkingRoute(origin, destination);
        case 'car':
          return await _drivingRoute(origin, destination);
        case 'bus':
          return await _transitRoute(origin, destination, strategy: '4'); // 不乘地铁
        case 'metro':
          return await _transitRoute(origin, destination, strategy: '5'); // 地铁优先
        // 火车和飞机不支持，使用步行估算
        case 'train':
        case 'flight':
        default:
          return await _walkingRoute(origin, destination);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('路径规划异常: $e');
      return null;
    }
  }

  /// 步行路径规划
  static Future<RouteResult?> _walkingRoute(String origin, String destination) async {
    final uri = Uri.https('restapi.amap.com', '/v3/direction/walking', {
      'key': AMapConfig.webServiceKey,
      'origin': origin,
      'destination': destination,
    });

    final response = await http.get(uri);
    final data = json.decode(response.body);

    if (data['status'] == '1' && data['route'] != null) {
      final route = data['route']['paths']?[0];
      if (route != null) {
        return RouteResult(
          distanceMeters: double.tryParse(route['distance'] ?? '0') ?? 0,
          durationSeconds: int.tryParse(route['duration'] ?? '0') ?? 0,
        );
      }
    }
    return null;
  }

  /// 驾车路径规划
  static Future<RouteResult?> _drivingRoute(String origin, String destination) async {
    final uri = Uri.https('restapi.amap.com', '/v3/direction/driving', {
      'key': AMapConfig.webServiceKey,
      'origin': origin,
      'destination': destination,
      'strategy': '0', // 推荐策略
    });

    final response = await http.get(uri);
    final data = json.decode(response.body);

    if (data['status'] == '1' && data['route'] != null) {
      final route = data['route']['paths']?[0];
      if (route != null) {
        return RouteResult(
          distanceMeters: double.tryParse(route['distance'] ?? '0') ?? 0,
          durationSeconds: int.tryParse(route['duration'] ?? '0') ?? 0,
          taxiCost: route['taxi_cost']?.toString(),
        );
      }
    }
    return null;
  }

  /// 公交/地铁路径规划
  /// [strategy] 策略: 0推荐, 1最少时间, 2最少换乘, 3最少步行, 4不乘地铁, 5地铁优先
  static Future<RouteResult?> _transitRoute(
    String origin,
    String destination,
    {String strategy = '0'}
  ) async {
    final uri = Uri.https('restapi.amap.com', '/v3/direction/transit/integrated', {
      'key': AMapConfig.webServiceKey,
      'origin': origin,
      'destination': destination,
      'city': '全国', // 公交需要城市，用全国表示不限
      'strategy': strategy,
    });

    final response = await http.get(uri);
    final data = json.decode(response.body);

    if (data['status'] == '1' && data['route'] != null) {
      final route = data['route']['transits']?[0];
      if (route != null) {
        return RouteResult(
          distanceMeters: double.tryParse(route['distance'] ?? '0') ?? 0,
          durationSeconds: int.tryParse(route['duration'] ?? '0') ?? 0,
        );
      }
    }
    return null;
  }
}