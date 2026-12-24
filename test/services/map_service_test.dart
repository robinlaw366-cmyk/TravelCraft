import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/services/map_service.dart';

void main() {
  group('CoordinateConverter', () {
    test('中国境内 WGS-84 转 GCJ-02 有偏移且可逆', () {
      // 北京天安门附近 WGS-84
      const lat = 39.9087;
      const lng = 116.3975;
      final (gLat, gLng) = CoordinateConverter.wgs84ToGcj02(lat, lng);
      // GCJ-02 在北京约偏移数百米
      expect((gLat - lat).abs(), greaterThan(0.0005));
      expect((gLng - lng).abs(), greaterThan(0.0005));

      final (wLat, wLng) = CoordinateConverter.gcj02ToWgs84(gLat, gLng);
      expect(wLat, closeTo(lat, 0.00001));
      expect(wLng, closeTo(lng, 0.00001));
    });

    test('中国境外恒等转换', () {
      // 伦敦
      const lat = 51.5074;
      const lng = -0.1278;
      expect(CoordinateConverter.wgs84ToGcj02(lat, lng), (lat, lng));
      expect(CoordinateConverter.gcj02ToWgs84(lat, lng), (lat, lng));
    });
  });

  group('RouteResult', () {
    test('距离与时长文案', () {
      const r = RouteResult(distanceMeters: 850, durationSeconds: 600);
      expect(r.distanceText, '850米');
      expect(r.durationText, '10分钟');
      const r2 = RouteResult(distanceMeters: 12345, durationSeconds: 3900);
      expect(r2.distanceText, '12.3公里');
      expect(r2.durationText, '1小时5分钟');
    });
  });
}
