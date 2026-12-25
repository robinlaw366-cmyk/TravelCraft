import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'map_service.dart' show CoordinateConverter, MapConfig;

/// Open-Meteo 天气（免 key）。https://open-meteo.com
///
/// - 预报窗口约 16 天，过去日期查不到：调用方传行程日期范围，
///   本服务把范围夹到「今天 ~ 今天+15 天」，夹完为空直接返回 null；
/// - 入参坐标是存储格式 GCJ-02，请求前转 WGS-84；
/// - 失败不阻塞行程本身；[WeatherService.fetchDailyResult] 暴露失败
///   原因（离线/超时/请求失败/无数据/超出预报窗口），UI 给重试入口
///   （规格第八节：失败原因与重试，离线/超时/无数据区分）；
/// - 结果内存缓存（坐标取整到 0.01° + 日期范围），避免反复请求；
/// - UI 展示时须注明「数据来源 Open-Meteo」。

class DailyWeather {
  final DateTime date;

  /// WMO 天气代码（见 [weatherCodeLabel]）。
  final int code;
  final double tempMax;
  final double tempMin;

  /// 当日最大降水概率 %，可能缺失。
  final int? precipitationProbability;

  const DailyWeather({
    required this.date,
    required this.code,
    required this.tempMax,
    required this.tempMin,
    this.precipitationProbability,
  });

  String get label => weatherCodeLabel(code);

  /// 「18°~26°」形式。
  String get tempRangeText => '${tempMin.round()}°~${tempMax.round()}°';
}

/// WMO weather_code → 中文状况。
String weatherCodeLabel(int code) {
  switch (code) {
    case 0:
      return '晴';
    case 1:
      return '晴间多云';
    case 2:
      return '多云';
    case 3:
      return '阴';
    case 45:
    case 48:
      return '雾';
    case 51:
    case 53:
    case 55:
      return '毛毛雨';
    case 56:
    case 57:
      return '冻毛毛雨';
    case 61:
      return '小雨';
    case 63:
      return '中雨';
    case 65:
      return '大雨';
    case 66:
    case 67:
      return '冻雨';
    case 71:
      return '小雪';
    case 73:
      return '中雪';
    case 75:
      return '大雪';
    case 77:
      return '雪粒';
    case 80:
      return '阵雨';
    case 81:
      return '强阵雨';
    case 82:
      return '暴雨';
    case 85:
    case 86:
      return '阵雪';
    case 95:
      return '雷阵雨';
    case 96:
    case 99:
      return '雷阵雨伴冰雹';
    default:
      return '天气未知';
  }
}

/// 是否为需要带伞/防雨的天气（UI 提示用）。
bool isRainyCode(int code) =>
    (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95;

/// 注入式请求函数：给定 URI 返回响应体字符串，失败抛异常。
/// 测试传假响应，不真发网络。
typedef WeatherFetcher = Future<String> Function(Uri uri);

Future<String> _defaultFetcher(Uri uri) async {
  final response = await http.get(uri, headers: {
    'User-Agent': MapConfig.userAgent
  }).timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw StateError('Open-Meteo HTTP ${response.statusCode}');
  }
  return response.body;
}

/// 天气失败原因（规格第八节：离线/超时/无数据区分呈现）。
enum WeatherFailure {
  /// 无网络 / DNS 失败 / 连接被拒。
  offline,

  /// 请求超时。
  timeout,

  /// 服务端非 200 或其它请求错误。
  requestFailed,

  /// 请求成功但没有可用数据（解析为空）。
  noData,

  /// 行程日期完全落在预报窗口外（已结束或太远），重试也没用。
  outOfWindow,
}

/// 天气查询结果：成功带 [data]，失败带 [failure] 原因。
class WeatherResult {
  final List<DailyWeather>? data;
  final WeatherFailure? failure;
  const WeatherResult.success(this.data) : failure = null;
  const WeatherResult.failed(this.failure) : data = null;
  bool get isSuccess => data != null && data!.isNotEmpty;
}

/// 异常 → 失败原因分类（纯函数）。不 import dart:io（保 Web 可编译），
/// 按异常类型名/文案判离线与超时。
WeatherFailure classifyWeatherError(Object error) {
  final text = error.toString();
  if (text.contains('TimeoutException') || text.contains('timed out')) {
    return WeatherFailure.timeout;
  }
  if (text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('Connection refused') ||
      text.contains('Connection reset') ||
      text.contains('Network is unreachable') ||
      text.contains('ClientException')) {
    return WeatherFailure.offline;
  }
  return WeatherFailure.requestFailed;
}

/// 失败原因 → 用户文案（UI 与单测共用）。
String weatherFailureMessage(WeatherFailure failure) => switch (failure) {
      WeatherFailure.offline => '当前离线，天气加载不了',
      WeatherFailure.timeout => '天气请求超时了',
      WeatherFailure.requestFailed => '天气服务暂时不可用',
      WeatherFailure.noData => '这段时间还没有天气数据',
      WeatherFailure.outOfWindow => '行程不在未来 16 天预报范围内',
    };

class WeatherService {
  final WeatherFetcher _fetcher;

  WeatherService({WeatherFetcher? fetcher})
      : _fetcher = fetcher ?? _defaultFetcher;

  static final Map<String, List<DailyWeather>> _cache = {};

  /// 清缓存（测试用）。
  @visibleForTesting
  static void clearCache() => _cache.clear();

  /// 构建请求 URI（坐标已转 WGS-84）。纯函数，可单测。
  static Uri buildUri({
    required double gcjLat,
    required double gcjLng,
    required DateTime start,
    required DateTime end,
  }) {
    final (lat, lng) = CoordinateConverter.gcj02ToWgs84(gcjLat, gcjLng);
    String fmt(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': lat.toStringAsFixed(4),
      'longitude': lng.toStringAsFixed(4),
      'daily':
          'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
      'hourly': 'precipitation_probability',
      'timezone': 'auto',
      'start_date': fmt(start),
      'end_date': fmt(end),
    });
  }

  /// 解析 Open-Meteo 响应体。纯函数，可单测；结构异常返回空列表。
  static List<DailyWeather> parseDaily(String body) {
    try {
      final decoded = json.decode(body);
      if (decoded is! Map<String, dynamic>) return [];
      final daily = decoded['daily'];
      if (daily is! Map<String, dynamic>) return [];
      final times = daily['time'];
      final codes = daily['weather_code'];
      final maxs = daily['temperature_2m_max'];
      final mins = daily['temperature_2m_min'];
      final probs = daily['precipitation_probability_max'];
      if (times is! List || codes is! List || maxs is! List || mins is! List) {
        return [];
      }
      final result = <DailyWeather>[];
      for (var i = 0; i < times.length; i++) {
        final date = DateTime.tryParse('${times[i]}');
        final code = _asInt(i < codes.length ? codes[i] : null);
        final tMax = _asDouble(i < maxs.length ? maxs[i] : null);
        final tMin = _asDouble(i < mins.length ? mins[i] : null);
        if (date == null || code == null || tMax == null || tMin == null) {
          continue;
        }
        result.add(DailyWeather(
          date: DateTime(date.year, date.month, date.day),
          code: code,
          tempMax: tMax,
          tempMin: tMin,
          precipitationProbability:
              probs is List && i < probs.length ? _asInt(probs[i]) : null,
        ));
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  static int? _asInt(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('${v ?? ''}');
  static double? _asDouble(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

  /// 查 [start]~[end]（含首尾）的逐日天气，失败返回 null（兼容旧调用）。
  Future<List<DailyWeather>?> fetchDaily({
    required double gcjLat,
    required double gcjLng,
    required DateTime start,
    required DateTime end,
    DateTime? now,
  }) async {
    final result = await fetchDailyResult(
        gcjLat: gcjLat, gcjLng: gcjLng, start: start, end: end, now: now);
    return result.data;
  }

  /// 同 [fetchDaily]，但暴露失败原因供 UI 区分呈现与重试。
  /// 坐标为存储格式 GCJ-02。范围夹到预报窗口（今天起 16 天）；
  /// 完全落在窗口外返回 [WeatherFailure.outOfWindow]。[now] 可注入测试。
  Future<WeatherResult> fetchDailyResult({
    required double gcjLat,
    required double gcjLng,
    required DateTime start,
    required DateTime end,
    DateTime? now,
  }) async {
    final today = _day(now ?? DateTime.now());
    final windowEnd = today.add(const Duration(days: 15));
    final from = _day(start).isBefore(today) ? today : _day(start);
    final to = _day(end).isAfter(windowEnd) ? windowEnd : _day(end);
    if (from.isAfter(to)) {
      return const WeatherResult.failed(WeatherFailure.outOfWindow);
    }

    final cacheKey =
        '${gcjLat.toStringAsFixed(2)},${gcjLng.toStringAsFixed(2)}|'
        '${from.toIso8601String()}|${to.toIso8601String()}';
    final cached = _cache[cacheKey];
    if (cached != null) return WeatherResult.success(cached);

    try {
      final uri =
          buildUri(gcjLat: gcjLat, gcjLng: gcjLng, start: from, end: to);
      final body = await _fetcher(uri);
      final parsed = parseDaily(body);
      if (parsed.isEmpty) {
        return const WeatherResult.failed(WeatherFailure.noData);
      }
      _cache[cacheKey] = parsed;
      return WeatherResult.success(parsed);
    } catch (e) {
      if (kDebugMode) debugPrint('天气获取失败: $e');
      return WeatherResult.failed(classifyWeatherError(e));
    }
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
}

/// 穿衣/出行建议文案（纯函数）：温度区间 + 降水 + 温差。
String clothingAdvice(DailyWeather weather) {
  final parts = <String>[];
  final max = weather.tempMax;
  final min = weather.tempMin;
  if (max >= 30) {
    parts.add('炎热，短袖短裤，注意防晒补水');
  } else if (max >= 24) {
    parts.add('温暖，短袖加薄外套');
  } else if (max >= 17) {
    parts.add('舒适，长袖或薄外套');
  } else if (max >= 10) {
    parts.add('微凉，毛衣加外套');
  } else if (max >= 3) {
    parts.add('寒冷，厚外套加保暖内搭');
  } else {
    parts.add('严寒，羽绒服加帽子手套');
  }
  if (max - min >= 10) parts.add('温差大，洋葱式穿搭方便增减');
  final prob = weather.precipitationProbability ?? 0;
  if (isRainyCode(weather.code) || prob >= 60) {
    parts.add('记得带伞，鞋子选防水的');
  } else if (prob >= 30) {
    parts.add('可能下雨，包里塞把折叠伞');
  }
  if (weather.code == 45 || weather.code == 48) {
    parts.add('有雾，能见度低注意交通');
  }
  return parts.join('；');
}
