import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../utils/cloudbase_client.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  bool _isLoading = false;
  bool _isLoggedIn = false;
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
    _isLoggedIn = false;
    _errorMessage = '登录已过期，请重新登录';
    notifyListeners();
  }

  Future<void> checkLoginStatus() async {
    _isLoading = true;
    notifyListeners();

    await _authService.checkLoginStatus();
    _isLoggedIn = _authService.isLoggedIn;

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
    notifyListeners();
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