import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/services/weather_service.dart';

void main() {
  setUp(WeatherService.clearCache);

  final start = DateTime(2026, 12, 26);
  final end = DateTime(2026, 12, 28);
  final now = DateTime(2026, 12, 25);

  Future<WeatherResult> fetch(WeatherFetcher fetcher,
          {DateTime? s, DateTime? e}) =>
      WeatherService(fetcher: fetcher).fetchDailyResult(
        gcjLat: 25.6,
        gcjLng: 100.2,
        start: s ?? start,
        end: e ?? end,
        now: now,
      );

  group('天气失败原因区分（规格第八节）', () {
    test('离线：SocketException/ClientException → offline', () async {
      final r1 = await fetch(
          (_) async => throw Exception('SocketException: Failed host lookup'));
      expect(r1.failure, WeatherFailure.offline);
      final r2 = await fetch(
          (_) async => throw Exception('ClientException: Connection refused'));
      expect(r2.failure, WeatherFailure.offline);
    });

    test('超时 → timeout', () async {
      final r = await fetch((_) async => throw TimeoutException('slow'));
      expect(r.failure, WeatherFailure.timeout);
    });

    test('HTTP 非 200 → requestFailed', () async {
      final r =
          await fetch((_) async => throw StateError('Open-Meteo HTTP 500'));
      expect(r.failure, WeatherFailure.requestFailed);
    });

    test('空数据 → noData', () async {
      final r = await fetch((_) async => '{"daily":{"time":[]}}');
      expect(r.failure, WeatherFailure.noData);
    });

    test('超出预报窗口 → outOfWindow 且不发请求', () async {
      var called = false;
      final r = await fetch(
        (_) async {
          called = true;
          return '{}';
        },
        s: DateTime(2027, 6, 1),
        e: DateTime(2027, 6, 3),
      );
      expect(r.failure, WeatherFailure.outOfWindow);
      expect(called, isFalse);
    });

    test('成功带数据，旧 fetchDaily 兼容', () async {
      const body = '{"daily":{"time":["2026-12-26"],'
          '"weather_code":[0],"temperature_2m_max":[20.0],'
          '"temperature_2m_min":[10.0],'
          '"precipitation_probability_max":[0]}}';
      final r = await fetch((_) async => body);
      expect(r.isSuccess, isTrue);
      expect(r.data!.single.label, '晴');
      final legacy = await WeatherService(fetcher: (_) async => body)
          .fetchDaily(
              gcjLat: 25.6, gcjLng: 100.2, start: start, end: end, now: now);
      expect(legacy, isNotNull);
    });

    test('失败文案可区分', () {
      expect(weatherFailureMessage(WeatherFailure.offline), contains('离线'));
      expect(weatherFailureMessage(WeatherFailure.timeout), contains('超时'));
      expect(
          weatherFailureMessage(WeatherFailure.outOfWindow), contains('16 天'));
    });
  });
}
