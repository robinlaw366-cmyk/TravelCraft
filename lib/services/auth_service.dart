import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloudbase_flutter/cloudbase_flutter.dart';
import '../utils/cloudbase_client.dart';
import 'tcb_config.dart';

/// 用户认证服务
///
/// 使用 CloudBase 提供认证功能
/// 单例模式，确保全局状态一致
class AuthService {
  // 单例实现
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  String? _userId;
  String? _nickname;
  String? _verificationId; // 保存验证码ID
  Map<String, dynamic>? _tokenPayload; // 保存 token payload

  String? get userId => _userId;
  String? get nickname => _nickname;
  bool get isLoggedIn => _userId != null;

  /// 从 JWT Token 解析用户ID
  String? _parseUserIdFromToken(String token) {
    try {
      // JWT 格式: header.payload.signature
      final parts = token.split('.');
      if (parts.length != 3) {
        return null;
      }

      // 解码 payload (第二部分)
      final payload = parts[1];
      // Base64 解码
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final Map<String, dynamic> payloadMap = json.decode(decoded);

      // 保存 payload 供后续使用
      _tokenPayload = payloadMap;

      // 尝试从 payload 中获取用户ID
      return payloadMap['sub'] ?? payloadMap['user_id'] ?? payloadMap['uid'];
    } catch (e) {
      if (kDebugMode) debugPrint('解析 Token 失败: $e');
      return null;
    }
  }

  /// 检查登录状态
  Future<void> checkLoginStatus() async {
    try {
      // 先尝试使用 REST API 获取用户信息
      final userInfo = await cloudbase.request(
        'GET',
        '/auth/v1/user',
      );

      if (userInfo != null && userInfo['user'] != null) {
        _userId = userInfo['user']['id'];
        _nickname = TcbConfig.prefs.getString('nickname') ?? '旅行者';
        return;
      }

      // 如果 REST API 失败，回退到 SDK 方法
      final sessionRes = await TcbConfig.app.auth.getSession();
      final user = sessionRes.data?.session?.user;

      if (user != null) {
        _userId = user.id;
        _nickname = TcbConfig.prefs.getString('nickname') ?? '旅行者';
      } else {
        _userId = null;
        _nickname = null;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('检查登录状态失败: $e');
      _userId = null;
      _nickname = null;
    }
  }

  /// 匿名登录
  Future<bool> signInAnonymously() async {
    try {
      final result = await TcbConfig.app.auth.signInAnonymously();

      if (result.isSuccess && result.data?.session != null) {
        _userId = result.data!.session!.user?.id;
        _nickname = '旅行者';

        // 保存昵称到本地
        await TcbConfig.prefs.setString('nickname', _nickname!);
        return true;
      }

      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('匿名登录失败: $e');
      return false;
    }
  }

  /// 发送短信验证码
  Future<bool> sendSmsCode(String phone) async {
    try {
      // 格式化手机号（添加 +86 前缀，并在国家码和号码之间加空格）
      String phoneNumber;
      if (phone.startsWith('+')) {
        // 已经有国际码，确保格式正确
        if (!phone.contains(' ')) {
          // 如果没有空格，添加空格：+86185... -> +86 185...
          phoneNumber = phone.replaceFirst(RegExp(r'^\+(\d{1,4})'), '+\$1 ');
        } else {
          phoneNumber = phone;
        }
      } else {
        // 没有国际码，添加 +86 和空格
        phoneNumber = '+86 $phone';
      }

      // 使用 CloudBase REST API 发送验证码
      final sendBody = {
        'phone_number': phoneNumber,
        'target': 'ANY', // "ANY" - 不限制，无论用户是否存在都发送
      };

      final sendResult = await cloudbase.request(
        'POST',
        '/auth/v1/verification',
        body: sendBody,
      );

      if (sendResult == null) {
        return false;
      }

      // 保存验证码ID用于后续验证
      _verificationId = sendResult['verification_id'];
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('发送验证码失败: $e');
      return false;
    }
  }

  /// 手机号验证码登录
  Future<bool> loginWithSmsCode(String phone, String code) async {
    try {
      // 如果没有保存的验证码ID，先发送验证码
      if (_verificationId == null) {
        final sendSuccess = await sendSmsCode(phone);
        if (!sendSuccess) {
          return false;
        }
      }

      // 格式化手机号（确保格式正确）
      String phoneNumber;
      if (phone.startsWith('+')) {
        if (!phone.contains(' ')) {
          phoneNumber = phone.replaceFirst(RegExp(r'^\+(\d{1,4})'), '+\$1 ');
        } else {
          phoneNumber = phone;
        }
      } else {
        phoneNumber = '+86 $phone';
      }

      // 步骤1: 验证验证码
      final verifyResult = await cloudbase.request(
        'POST',
        '/auth/v1/verification/verify',
        body: {
          'verification_id': _verificationId,
          'verification_code': code,
        },
      );

      if (verifyResult == null) {
        return false;
      }

      final verificationToken = verifyResult['verification_token'];

      // 步骤2: 尝试登录
      var loginResult = await cloudbase.request(
        'POST',
        '/auth/v1/signin',
        body: {
          'phone_number': phoneNumber,
          'verification_token': verificationToken,
        },
      );

      // 如果登录失败（用户不存在），尝试注册
      if (loginResult == null) {
        loginResult = await cloudbase.request(
          'POST',
          '/auth/v1/signup',
          body: {
            'phone_number': phoneNumber,
            'verification_token': verificationToken,
          },
        );
      }

      if (loginResult != null) {
        final accessToken = loginResult['access_token'];

        // 更新访问令牌
        cloudbase.updateAccessToken(accessToken);

        // 清除旧的昵称数据（如果用户没有自定义过）
        final hasCustomNickname = TcbConfig.prefs.getBool('has_custom_nickname') ?? false;
        if (!hasCustomNickname) {
          await TcbConfig.prefs.remove('nickname');
        }

        // 从 access_token 解析用户ID
        final parsedUserId = _parseUserIdFromToken(accessToken);
        if (parsedUserId != null) {
          _userId = parsedUserId;

          // 检查是否是首次登录（本地没有自定义昵称）
          final savedNickname = TcbConfig.prefs.getString('nickname');
          final hasCustomNickname = TcbConfig.prefs.getBool('has_custom_nickname') ?? false;

          if (hasCustomNickname && savedNickname != null) {
            // 用户已自定义昵称，使用自定义的
            _nickname = savedNickname;
          } else {
            // 首次登录，使用 token 中的 name（通常是手机号）
            _nickname = _tokenPayload?['name'] ?? '旅行者';
          }
        } else {
          // 使用手机号作为临时用户标识
          _userId = phoneNumber.replaceAll(' ', '');
          _nickname = _tokenPayload?['name'] ?? '旅行者';
        }

        // 保存昵称到本地
        await TcbConfig.prefs.setString('nickname', _nickname!);
        return true;
      }

      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('手机号登录失败: $e');
      return false;
    }
  }

  /// 退出登录
  Future<void> logout() async {
    try {
      await TcbConfig.app.auth.signOut();
    } catch (e) {
      // ignore
    }

    try {
      await TcbConfig.prefs.remove('nickname');
    } catch (e) {
      // ignore
    }

    _userId = null;
    _nickname = null;
  }

  /// 更新昵称
  Future<bool> updateNickname(String nickname) async {
    if (!isLoggedIn) return false;

    try {
      _nickname = nickname;
      await TcbConfig.prefs.setString('nickname', nickname);
      // 标记用户已自定义昵称
      await TcbConfig.prefs.setBool('has_custom_nickname', true);
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('更新昵称失败: $e');
      return false;
    }
  }
}