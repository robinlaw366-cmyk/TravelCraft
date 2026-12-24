import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/services/service_exception.dart';

void main() {
  group('ServiceException', () {
    test('分类与用户提示对应', () {
      expect(ServiceException.notLoggedIn().kind, ServiceErrorKind.notLoggedIn);
      expect(ServiceException.notLoggedIn().message, contains('登录'));
      expect(
          ServiceException.unauthorized().kind, ServiceErrorKind.unauthorized);
      expect(ServiceException.network().kind, ServiceErrorKind.network);
      expect(ServiceException.server('HTTP 500').message, contains('500'));
    });

    test('serviceErrorMessage 优先用 ServiceException 的提示', () {
      expect(
        serviceErrorMessage(ServiceException.network(), '兜底文案'),
        contains('网络'),
      );
      expect(
        serviceErrorMessage(Exception('boom'), '兜底文案'),
        '兜底文案',
      );
    });
  });
}
