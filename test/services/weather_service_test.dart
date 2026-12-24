import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/services/weather_service.dart';

const _fakeBody = '''
{
  "latitude": 25.69,
  "longitude": 100.16,
  "daily": {
    "time": ["2026-05-01", "2026-05-02", "2026-05-03"],
    "weather_code": [1, 61, 95],
    "temperature_2m_max": [26.4, 22.1, 24.0],
    "temperature_2m_min": [14.2, 15.0, 16.8],
    "precipitation_probability_max": [10, 80, null]
  }
}
''';

void main() {
  setUp(WeatherService.clearCache);

  group('parseDaily', () {
    test('解析逐日天气与中文映射', () {
      final days = WeatherService.parseDaily(_fakeBody);
      expect(days.length, 3);
      expect(days[0].label, '晴间多云');
      expect(days[0].tempRangeText, '14°~26°');
      expect(days[0].precipitationProbability, 10);
      expect(days[1].label, '小雨');
      expect(days[1].precipitationProbability, 80);
      expect(days[2].label, '雷阵雨');
      expect(days[2].precipitationProbability, isNull);
    });

    test('结构异常返回空列表不抛错', () {
      expect(WeatherService.parseDaily('not json'), isEmpty);
      expect(WeatherService.parseDaily('{}'), isEmpty);
      expect(WeatherService.parseDaily('{"daily": {"time": []}}'), isEmpty);
      expect(WeatherService.parseDaily('[]'), isEmpty);
    });

    test('缺字段的单日被跳过，其余保留', () {
      final body = json.encode({
        'daily': {
          'time': ['2026-05-01', 'bad-date'],
          'weather_code': [0, 0],
          'temperature_2m_max': [25, 25],
          'temperature_2m_min': [15, 15],
        }
      });
      expect(WeatherService.parseDaily(body).length, 1);
    });
  });

  group('weatherCodeLabel / isRainyCode', () {
    test('常见代码映射', () {
      expect(weatherCodeLabel(0), '晴');
      expect(weatherCodeLabel(3), '阴');
      expect(weatherCodeLabel(45), '雾');
      expect(weatherCodeLabel(65), '大雨');
      expect(weatherCodeLabel(75), '大雪');
      expect(weatherCodeLabel(999), '天气未知');
    });

    test('雨天判定', () {
      expect(isRainyCode(61), isTrue);
      expect(isRainyCode(95), isTrue);
      expect(isRainyCode(0), isFalse);
      expect(isRainyCode(71), isFalse);
    });
  });

  group('buildUri', () {
    test('GCJ-02 坐标转 WGS-84 后请求', () {
      // 大理古城 GCJ-02 存储坐标，转换后应有可见偏移
      final uri = WeatherService.buildUri(
        gcjLat: 25.6942,
        gcjLng: 100.1639,
        start: DateTime(2026, 5, 1),
        end: DateTime(2026, 5, 3),
      );
      expect(uri.host, 'api.open-meteo.com');
      expect(uri.path, '/v1/forecast');
      final lat = double.parse(uri.queryParameters['latitude']!);
      final lng = double.parse(uri.queryParameters['longitude']!);
      expect((lat - 25.6942).abs(), greaterThan(0.0005));
      expect((lng - 100.1639).abs(), greaterThan(0.0005));
      expect(uri.queryParameters['start_date'], '2026-05-01');
      expect(uri.queryParameters['end_date'], '2026-05-03');
      expect(uri.queryParameters['daily'],
          contains('precipitation_probability_max'));
    });
  });

  group('fetchDaily（假 fetcher，不发网络）', () {
    test('成功返回解析结果并缓存', () async {
      var calls = 0;
      final service = WeatherService(fetcher: (uri) async {
        calls++;
        return _fakeBody;
      });
      final now = DateTime(2026, 5, 1, 9);
      final first = await service.fetchDaily(
        gcjLat: 25.6942,
        gcjLng: 100.1639,
        start: DateTime(2026, 5, 1),
        end: DateTime(2026, 5, 3),
        now: now,
      );
      expect(first?.length, 3);
      final second = await service.fetchDaily(
        gcjLat: 25.6942,
        gcjLng: 100.1639,
        start: DateTime(2026, 5, 1),
        end: DateTime(2026, 5, 3),
        now: now,
      );
      expect(second?.length, 3);
      expect(calls, 1, reason: '第二次应走缓存');
    });

    test('请求失败静默返回 null', () async {
      final service = WeatherService(
        fetcher: (uri) async => throw StateError('offline'),
      );
      final result = await service.fetchDaily(
        gcjLat: 25.6942,
        gcjLng: 100.1639,
        start: DateTime(2026, 5, 1),
        end: DateTime(2026, 5, 3),
        now: DateTime(2026, 5, 1),
      );
      expect(result, isNull);
    });

    test('已结束的行程（全在过去）不请求、返回 null', () async {
      var called = false;
      final service = WeatherService(fetcher: (uri) async {
        called = true;
        return _fakeBody;
      });
      final result = await service.fetchDaily(
        gcjLat: 25.6942,
        gcjLng: 100.1639,
        start: DateTime(2026, 4, 1),
        end: DateTime(2026, 4, 3),
        now: DateTime(2026, 5, 1),
      );
      expect(result, isNull);
      expect(called, isFalse);
    });

    test('超出 16 天窗口的范围被夹取', () async {
      Uri? seen;
      final service = WeatherService(fetcher: (uri) async {
        seen = uri;
        return _fakeBody;
      });
      await service.fetchDaily(
        gcjLat: 25.6942,
        gcjLng: 100.1639,
        start: DateTime(2026, 4, 28),
        end: DateTime(2026, 6, 30),
        now: DateTime(2026, 5, 1),
      );
      expect(seen?.queryParameters['start_date'], '2026-05-01');
      expect(seen?.queryParameters['end_date'], '2026-05-16');
    });
  });
}
