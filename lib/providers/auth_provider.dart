import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/local_guide_store.dart';
import '../utils/cloudbase_client.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  bool _isLoading = false;
  bool _isLoggedIn = false;

  /// 游客（免登录本地）模式：先体验后登录，数据只存本机。
  bool _isGuest = false;
  bool get isGuest => _isGuest && !_isLoggedIn;
  String? _errorMessage;
  int _smsCountdown = 0;
  Timer? _countdownTimer;

  bool get isLoading => _isLoading;
  bool get isLoggedIn => _isLoggedIn;
  String? get errorMessage => _errorMessage;
  int get smsCountdown => _smsCountdown;
  String? get nickname => _authService.nickname;
  String? get userId => _authService.userId;

  AuthProvider() {
    cloudbase.onTokenExpired = _handleTokenExpired;
  }

  /// 处理 Token 过期
  void _handleTokenExpired() {
    if (!_isLoggedIn) return; // 游客模式不受云端 token 影响
    _isLoggedIn = false;
    _errorMessage = '登录已过期，请重新登录';
    notifyListeners();
  }

  Future<void> checkLoginStatus() async {
    _isLoading = true;
    notifyListeners();

    await _authService.checkLoginStatus();
    _isLoggedIn = _authService.isLoggedIn;
    try {
      final prefs = await SharedPreferences.getInstance();
      _isGuest = prefs.getBool(LocalGuideStore.guestModeKey) ?? false;
    } catch (_) {
      // 读不到游客标记时按未开启处理，不阻断启动。
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> sendSmsCode(String phone) async {
    _errorMessage = null;
    notifyListeners();

    final success = await _authService.sendSmsCode(phone);

    if (success) {
      _startSmsCountdown();
      return true;
    } else {
      _errorMessage = '验证码发送失败，请稍后重试';
      notifyListeners();
      return false;
    }
  }

  void _startSmsCountdown() {
    _countdownTimer?.cancel();
    _smsCountdown = 60;
    notifyListeners();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_smsCountdown > 0) {
        _smsCountdown--;
        notifyListeners();
      } else {
        timer.cancel();
      }
    });
  }

  Future<bool> loginWithSmsCode(String phone, String code) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final success = await _authService.loginWithSmsCode(phone, code);

    _isLoading = false;

    if (success) {
      _isLoggedIn = true;
      _isGuest = false;
      _persistGuest(false);
      notifyListeners();
      return true;
    } else {
      _errorMessage = '登录失败，请重试';
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _authService.logout();
    cloudbase.clearAccessToken();
    _isLoggedIn = false;
    _isGuest = false;
    _persistGuest(false);
    notifyListeners();
  }

  /// 进入游客模式（免登录，先逛逛）。
  Future<void> enterGuestMode() async {
    _isGuest = true;
    _errorMessage = null;
    await _persistGuest(true);
    notifyListeners();
  }

  Future<void> _persistGuest(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(LocalGuideStore.guestModeKey, value);
    } catch (_) {
      // 持久化失败不阻断本次使用。
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    if (cloudbase.onTokenExpired != null) {
      cloudbase.onTokenExpired = null;
    }
    super.dispose();
  }
}
