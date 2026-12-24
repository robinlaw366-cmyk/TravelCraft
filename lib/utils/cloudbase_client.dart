import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../services/service_exception.dart';

/// Token 过期回调类型
typedef TokenExpiredCallback = void Function();

class CloudBaseClient {
  late String envId;
  late String accessToken;
  late String baseUrl;
  late Map<String, String> headers;

  /// Token 过期回调
  TokenExpiredCallback? onTokenExpired;

  /// 读取配置：优先 --dart-define 注入，其次本地 .env（仅开发调试）。
  ///
  /// 注意：access token 不应打包进发布包。正式构建请用
  /// `--dart-define=CLOUDBASE_ACCESS_TOKEN=...` 注入，或改为登录后
  /// 由服务端下发短期令牌。dotenv 未加载时访问 dotenv.env 会抛错，
  /// 这里统一兜底为空字符串。
  static String _config(String key) {
    const fromDefine = <String, String>{
      'CLOUDBASE_ENV_ID': String.fromEnvironment('CLOUDBASE_ENV_ID'),
      'CLOUDBASE_ACCESS_TOKEN':
          String.fromEnvironment('CLOUDBASE_ACCESS_TOKEN'),
    };
    final defined = fromDefine[key] ?? '';
    if (defined.isNotEmpty) return defined;
    try {
      return dotenv.env[key] ?? '';
    } catch (_) {
      return '';
    }
  }

  CloudBaseClient() {
    envId = _config('CLOUDBASE_ENV_ID');
    accessToken = _config('CLOUDBASE_ACCESS_TOKEN');
    baseUrl = 'https://$envId.api.tcloudbasegateway.com';
    headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $accessToken',
    };
  }

  /// 更新访问令牌
  ///
  /// [newToken] 新的访问令牌
  void updateAccessToken(String newToken) {
    accessToken = newToken;
    headers['Authorization'] = 'Bearer $newToken';
  }

  /// 清除访问令牌（用于退出登录）
  void clearAccessToken() {
    accessToken = '';
    headers['Authorization'] = '';
  }

  /// 统一的HTTP请求方法
  ///
  /// [method] 请求方法 (GET, POST, PUT, PATCH, DELETE)
  /// [path] API路径 (如 /v1/rdb/rest/table_name)
  /// [body] 请求体数据
  /// [customHeaders] 自定义headers
  ///
  /// 返回响应数据或null（兼容旧调用：失败返回 null）。
  ///
  /// 新代码请用 [requestStrict]，它会抛 [ServiceException]，
  /// 让 UI 能区分未登录/网络/服务端错误与空数据。
  Future<dynamic> request(
    String method,
    String path, {
    dynamic body,
    Map<String, String>? customHeaders,
  }) =>
      _request(method, path, body: body, customHeaders: customHeaders);

  /// 严格模式请求：失败抛 [ServiceException]，成功返回响应数据。
  Future<dynamic> requestStrict(
    String method,
    String path, {
    dynamic body,
    Map<String, String>? customHeaders,
  }) =>
      _request(method, path,
          body: body, customHeaders: customHeaders, strict: true);

  Future<dynamic> _request(
    String method,
    String path, {
    dynamic body,
    Map<String, String>? customHeaders,
    bool strict = false,
  }) async {
    final url = Uri.parse('$baseUrl$path');
    final requestHeaders = Map<String, String>.from(headers);

    if (customHeaders != null) {
      requestHeaders.addAll(customHeaders);
    }

    try {
      Future<http.Response> pending;

      switch (method.toUpperCase()) {
        case 'GET':
          pending = http.get(url, headers: requestHeaders);
          break;
        case 'POST':
          pending = http.post(
            url,
            headers: requestHeaders,
            body: body != null ? jsonEncode(body) : null,
          );
          break;
        case 'PUT':
          pending = http.put(
            url,
            headers: requestHeaders,
            body: body != null ? jsonEncode(body) : null,
          );
          break;
        case 'PATCH':
          pending = http.patch(
            url,
            headers: requestHeaders,
            body: body != null ? jsonEncode(body) : null,
          );
          break;
        case 'DELETE':
          pending = http.delete(url, headers: requestHeaders);
          break;
        default:
          throw Exception('不支持的HTTP方法: $method');
      }

      final response = await pending.timeout(const Duration(seconds: 20));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isEmpty) {
          return true;
        }
        return jsonDecode(response.body);
      } else {
        // 检查是否是 Token 过期错误
        if (response.statusCode == 401) {
          try {
            final errorBody = jsonDecode(response.body);
            final errorCode = errorBody?['code'];

            if (errorCode == 'ACCESS_TOKEN_EXPIRED' ||
                errorCode == 'UNAUTHORIZED' ||
                errorCode == 'TOKEN_INVALID') {
              // 触发 Token 过期回调
              if (onTokenExpired != null) {
                onTokenExpired!();
              }

              if (strict) throw ServiceException.unauthorized();
              return null;
            }
          } catch (e) {
            if (e is ServiceException) rethrow;
            // JSON 解析失败，可能是其他 401 错误
          }
        }

        if (kDebugMode) debugPrint('请求失败: ${response.statusCode}');
        if (strict) {
          if (response.statusCode == 401) {
            throw ServiceException.unauthorized();
          }
          throw ServiceException.server('HTTP ${response.statusCode}');
        }
        return null;
      }
    } on ServiceException {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('请求异常: $e');
      if (strict) {
        if (e is TimeoutException || e is http.ClientException) {
          throw ServiceException.network(e);
        }
        throw ServiceException(ServiceErrorKind.unknown, '请求失败，请稍后重试',
            cause: e);
      }
      return null;
    }
  }
}

final cloudbase = CloudBaseClient();
