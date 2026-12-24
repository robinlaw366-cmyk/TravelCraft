import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 开源地图服务：OpenStreetMap + Nominatim + OSRM，均无需 key。
///
/// 使用政策（必须遵守）：
/// - OSM 瓦片：显示 © OpenStreetMap contributors 署名，
///   瓦片请求带可识别的 User-Agent，不要批量下载瓦片做离线包。
/// - Nominatim：自定义 User-Agent、≤1 请求/秒、结果缓存、
///   禁止自动补全式高频请求（只在用户提交搜索时请求）。
/// - OSRM 公共服务仅供合理用量演示/轻量使用，大流量请自托管。
///
/// 坐标系：数据库里历史坐标来自高德（GCJ-02）。为兼容老数据，
/// 存储格式继续用 GCJ-02；与 OSM（WGS-84）交互时用
/// [CoordinateConverter] 互转。中国境外转换自动为恒等。
class MapConfig {
  /// 默认地图中心（北京，WGS-84）
  static const double defaultLatitude = 39.9042;
  static const double defaultLongitude = 116.4074;
  static const double defaultZoom = 12.0;

  static const String userAgent =
      'TravelCraft/1.0 (open-source travel guide app; '
      'https://github.com/robinlaw366-cmyk/TravelCraft)';

  static const String tileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
}

/// GCJ-02 ↔ WGS-84 坐标转换（中国境内偏移修正）。
class CoordinateConverter {
  static const double _a = 6378245.0;
  static const double _ee = 0.00669342162296594323;

  static bool _outOfChina(double lat, double lng) =>
      lng < 72.004 || lng > 137.8347 || lat < 0.8293 || lat > 55.8271;

  static double _transformLat(double x, double y) {
    var ret = -100.0 +
        2.0 * x +
        3.0 * y +
        0.2 * y * y +
        0.1 * x * y +
        0.2 * math.sqrt(x.abs());
    ret += (20.0 * math.sin(6.0 * x * math.pi) +
            20.0 * math.sin(2.0 * x * math.pi)) *
        2.0 /
        3.0;
    ret += (20.0 * math.sin(y * math.pi) + 40.0 * math.sin(y / 3.0 * math.pi)) *
        2.0 /
        3.0;
    ret += (160.0 * math.sin(y / 12.0 * math.pi) +
            320 * math.sin(y * math.pi / 30.0)) *
        2.0 /
        3.0;
    return ret;
  }

  static double _transformLng(double x, double y) {
    var ret = 300.0 +
        x +
        2.0 * y +
        0.1 * x * x +
        0.1 * x * y +
        0.1 * math.sqrt(x.abs());
    ret += (20.0 * math.sin(6.0 * x * math.pi) +
            20.0 * math.sin(2.0 * x * math.pi)) *
        2.0 /
        3.0;
    ret += (20.0 * math.sin(x * math.pi) + 40.0 * math.sin(x / 3.0 * math.pi)) *
        2.0 /
        3.0;
    ret += (150.0 * math.sin(x / 12.0 * math.pi) +
            300.0 * math.sin(x / 30.0 * math.pi)) *
        2.0 /
        3.0;
    return ret;
  }

  /// WGS-84 → GCJ-02（存储格式）
  static (double, double) wgs84ToGcj02(double lat, double lng) {
    if (_outOfChina(lat, lng)) return (lat, lng);
    var dLat = _transformLat(lng - 105.0, lat - 35.0);
    var dLng = _transformLng(lng - 105.0, lat - 35.0);
    final radLat = lat / 180.0 * math.pi;
    var magic = math.sin(radLat);
    magic = 1 - _ee * magic * magic;
    final sqrtMagic = math.sqrt(magic);
    dLat = (dLat * 180.0) / ((_a * (1 - _ee)) / (magic * sqrtMagic) * math.pi);
    dLng = (dLng * 180.0) / (_a / sqrtMagic * math.cos(radLat) * math.pi);
    return (lat + dLat, lng + dLng);
  }

  /// GCJ-02（存储格式）→ WGS-84（OSM 显示/请求）
  static (double, double) gcj02ToWgs84(double lat, double lng) {
    if (_outOfChina(lat, lng)) return (lat, lng);
    // 迭代求逆，精度足够地图显示使用
    var wgsLat = lat;
    var wgsLng = lng;
    for (var i = 0; i < 3; i++) {
      final (gLat, gLng) = wgs84ToGcj02(wgsLat, wgsLng);
      wgsLat -= gLat - lat;
      wgsLng -= gLng - lng;
    }
    return (wgsLat, wgsLng);
  }
}

/// 地点搜索结果（坐标为 WGS-84，来自 Nominatim）。
class PlaceResult {
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  const PlaceResult({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  String get fullAddress => address;
}

/// Nominatim 地点搜索（无 key，遵守限速与缓存政策）。
class PlaceSearchService {
  static final Map<String, List<PlaceResult>> _cache = {};
  static DateTime _lastRequest = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> _throttle() async {
    final elapsed = DateTime.now().difference(_lastRequest);
    const minInterval = Duration(milliseconds: 1100);
    if (elapsed < minInterval) {
      await Future<void>.delayed(minInterval - elapsed);
    }
    _lastRequest = DateTime.now();
  }

  /// 关键字搜索。只应在用户提交搜索时调用，不要做输入自动补全。
  static Future<List<PlaceResult>> search({
    required String keywords,
    double? nearLatitude,
    double? nearLongitude,
    int limit = 10,
  }) async {
    final query = keywords.trim();
    if (query.isEmpty) return [];

    final cacheKey =
        '$query|${nearLatitude?.toStringAsFixed(2)}|${nearLongitude?.toStringAsFixed(2)}';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    await _throttle();
    try {
      final params = <String, String>{
        'format': 'jsonv2',
        'q': query,
        'limit': '$limit',
        'addressdetails': '1',
        'accept-language': 'zh-CN',
      };
      if (nearLatitude != null && nearLongitude != null) {
        // 以当前位置为中心约 0.5 度范围做 viewbox 偏好（不强制限定）
        params['viewbox'] =
            '${nearLongitude - 0.5},${nearLatitude + 0.5},${nearLongitude + 0.5},${nearLatitude - 0.5}';
      }
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', params);
      final response = await http.get(uri, headers: {
        'User-Agent': MapConfig.userAgent
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        if (kDebugMode) debugPrint('Nominatim 搜索失败: ${response.statusCode}');
        return [];
      }
      final data = json.decode(response.body) as List<dynamic>;
      final results = data.map((item) {
        final map = item as Map<String, dynamic>;
        final displayName = map['display_name'] as String? ?? '';
        final name = (map['name'] as String?)?.isNotEmpty == true
            ? map['name'] as String
            : displayName.split(',').first.trim();
        return PlaceResult(
          name: name,
          address: displayName,
          latitude: double.tryParse('${map['lat']}') ?? 0,
          longitude: double.tryParse('${map['lon']}') ?? 0,
        );
      }).toList();
      _cache[cacheKey] = results;
      return results;
    } catch (e) {
      if (kDebugMode) debugPrint('Nominatim 搜索异常: $e');
      return [];
    }
  }

  /// 逆地理编码（WGS-84 → 地址文本），带缓存与限速。
  static Future<String?> reverse(double latitude, double longitude) async {
    final cacheKey =
        'rev|${latitude.toStringAsFixed(5)}|${longitude.toStringAsFixed(5)}';
    final cached = _cache[cacheKey];
    if (cached != null && cached.isNotEmpty) return cached.first.address;

    await _throttle();
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '$latitude',
        'lon': '$longitude',
        'accept-language': 'zh-CN',
      });
      final response = await http.get(uri, headers: {
        'User-Agent': MapConfig.userAgent
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      final data = json.decode(response.body) as Map<String, dynamic>;
      final address = data['display_name'] as String?;
      if (address != null) {
        _cache[cacheKey] = [
          PlaceResult(
              name: address,
              address: address,
              latitude: latitude,
              longitude: longitude),
        ];
      }
      return address;
    } catch (e) {
      if (kDebugMode) debugPrint('Nominatim 逆地理异常: $e');
      return null;
    }
  }
}

/// 路径规划结果
class RouteResult {
  final double distanceMeters;
  final int durationSeconds;
  final String? taxiCost;

  /// true 表示直线距离/速度估算（公交/地铁/火车/飞机或 OSRM 不可用时）
  final bool isEstimate;

  const RouteResult({
    required this.distanceMeters,
    required this.durationSeconds,
    this.taxiCost,
    this.isEstimate = false,
  });

  double get distanceKm => distanceMeters / 1000;

  String get distanceText {
    if (distanceMeters < 1000) {
      return '${distanceMeters.toInt()}米';
    } else {
      return '${(distanceMeters / 1000).toStringAsFixed(1)}公里';
    }
  }

  String get durationText {
    final hours = durationSeconds ~/ 3600;
    final minutes = (durationSeconds % 3600) ~/ 60;
    if (hours > 0) {
      return '$hours小时${minutes > 0 ? '$minutes分钟' : ''}';
    } else if (minutes > 0) {
      return '$minutes分钟';
    } else {
      return '$durationSeconds秒';
    }
  }
}

/// 路径规划：驾车/步行走 OSRM 公共服务，其余交通方式用直线估算。
///
/// 输入坐标为存储格式 GCJ-02，内部转 WGS-84 再请求 OSRM。
class RouteService {
  static Future<RouteResult?> calculateRoute({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    required String transportType, // walk, car, bus, metro, train, flight
  }) async {
    final (fLat, fLng) = CoordinateConverter.gcj02ToWgs84(fromLat, fromLng);
    final (tLat, tLng) = CoordinateConverter.gcj02ToWgs84(toLat, toLng);

    final profile = switch (transportType) {
      'car' => 'driving',
      'walk' => 'foot',
      _ => null,
    };

    if (profile != null) {
      try {
        final uri = Uri.https(
          'router.project-osrm.org',
          '/route/v1/$profile/$fLng,$fLat;$tLng,$tLat',
          {'overview': 'false'},
        );
        final response = await http.get(uri, headers: {
          'User-Agent': MapConfig.userAgent
        }).timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final data = json.decode(response.body) as Map<String, dynamic>;
          final routes = data['routes'] as List<dynamic>?;
          if (routes != null && routes.isNotEmpty) {
            final route = routes.first as Map<String, dynamic>;
            return RouteResult(
              distanceMeters: (route['distance'] as num?)?.toDouble() ?? 0,
              durationSeconds: (route['duration'] as num?)?.round() ?? 0,
            );
          }
        }
      } catch (e) {
        if (kDebugMode) debugPrint('OSRM 路径规划异常，改用估算: $e');
      }
    }

    return _estimate(fLat, fLng, tLat, tLng, transportType);
  }

  /// 直线距离 + 经验速度估算
  static RouteResult _estimate(
      double fromLat, double fromLng, double toLat, double toLng, String type) {
    const earthRadius = 6371000.0;
    final dLat = (toLat - fromLat) * math.pi / 180;
    final dLng = (toLng - fromLng) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(fromLat * math.pi / 180) *
            math.cos(toLat * math.pi / 180) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final distance =
        earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    // 经验速度 km/h，并对道路绕行做粗略放大
    final (speedKmh, detour) = switch (type) {
      'walk' => (5.0, 1.2),
      'car' => (40.0, 1.3),
      'bus' => (25.0, 1.3),
      'metro' => (35.0, 1.1),
      'train' => (120.0, 1.1),
      'flight' => (700.0, 1.0),
      _ => (30.0, 1.3),
    };
    final roadDistance = distance * detour;
    final seconds = (roadDistance / 1000 / speedKmh * 3600).round();
    return RouteResult(
      distanceMeters: roadDistance,
      durationSeconds: seconds,
      isEstimate: true,
    );
  }
}
