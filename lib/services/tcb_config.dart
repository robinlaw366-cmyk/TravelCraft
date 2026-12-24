import 'package:cloudbase_flutter/cloudbase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 腾讯云开发配置
///
/// 使用 cloudbase_flutter SDK (v1.0.7)
class TcbConfig {
  // 云开发环境 ID（标识符，非密钥；可用 --dart-define=CLOUDBASE_ENV_ID 覆盖）
  static const String envId = String.fromEnvironment(
    'CLOUDBASE_ENV_ID',
    defaultValue: 'travelcraft-4gclrs7ub9da33a9',
  );

  // 云开发区域
  static const String region = 'ap-shanghai';

  static CloudBase? _app;
  static SharedPreferences? _prefs;
  static bool _initialized = false;

  /// 初始化 CloudBase
  static Future<void> initialize() async {
    if (_initialized) return;

    // 初始化 SharedPreferences
    _prefs = await SharedPreferences.getInstance();

    // 初始化 CloudBase
    _app = await CloudBase.init(
      env: envId,
      region: region,
    );

    _initialized = true;
  }

  /// 获取 CloudBase 实例
  static CloudBase get app {
    _checkInitialized();
    return _app!;
  }

  /// 获取 SharedPreferences
  static SharedPreferences get prefs {
    _checkInitialized();
    return _prefs!;
  }

  /// 检查是否已初始化
  static bool get isInitialized => _initialized;

  /// 获取当前用户 ID
  static Future<String?> get currentUserId async {
    try {
      final sessionRes = await _app?.auth.getSession();
      return sessionRes?.data?.session?.user?.id;
    } catch (e) {
      return null;
    }
  }

  /// 检查是否已登录
  static Future<bool> get isLoggedIn async {
    try {
      final sessionRes = await _app?.auth.getSession();
      return sessionRes?.data?.session != null;
    } catch (e) {
      return false;
    }
  }

  static void _checkInitialized() {
    if (!_initialized || _app == null) {
      throw Exception('TcbConfig 未初始化，请先调用 TcbConfig.initialize()');
    }
  }
}
