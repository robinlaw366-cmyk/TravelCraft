/// 服务层错误分类。
///
/// 以前服务层把所有失败都吞成 null/[]/false，UI 无法区分
/// 「没登录」「网络不通」「服务端报错」和「真的没有数据」。
/// 现在统一抛 [ServiceException]，由 Provider 转成用户可读的
/// errorMessage；空数据仍正常返回空列表/null，不抛错。
enum ServiceErrorKind {
  /// 未登录或登录状态缺失
  notLoggedIn,

  /// 登录已过期 / token 无效
  unauthorized,

  /// 网络不通、超时
  network,

  /// 服务端返回非 2xx 或响应格式异常
  server,

  /// 其他未知错误
  unknown,
}

class ServiceException implements Exception {
  final ServiceErrorKind kind;

  /// 给用户看的中文提示
  final String message;

  /// 原始错误（仅调试用，不要直接展示给用户）
  final Object? cause;

  const ServiceException(this.kind, this.message, {this.cause});

  factory ServiceException.notLoggedIn() =>
      const ServiceException(ServiceErrorKind.notLoggedIn, '请先登录后再操作');

  factory ServiceException.unauthorized() =>
      const ServiceException(ServiceErrorKind.unauthorized, '登录已过期，请重新登录');

  factory ServiceException.network([Object? cause]) =>
      ServiceException(ServiceErrorKind.network, '网络连接失败，请检查网络后重试',
          cause: cause);

  factory ServiceException.server(String detail, [Object? cause]) =>
      ServiceException(ServiceErrorKind.server, '服务暂时不可用（$detail），请稍后重试',
          cause: cause);

  @override
  String toString() => 'ServiceException($kind, $message)';
}

/// 把任意异常转成用户可读提示；已是 [ServiceException] 则用其 message。
String serviceErrorMessage(Object error, String fallback) {
  if (error is ServiceException) return error.message;
  return fallback;
}
