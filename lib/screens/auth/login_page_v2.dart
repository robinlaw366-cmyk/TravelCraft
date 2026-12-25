// lib/screens/auth/login_page_v2.dart
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/ui_v2/base/primary_button.dart';
import '../../widgets/common/app_toast.dart';
import '../../theme/app_tokens.dart';

/// 登录页面 - iOS 无卡布局：中性分组底 + 顶部景深、左对齐大标题、
/// 浅灰分组字段（圆角 10）、克制 tint 主按钮、微信入口缩小。
class LoginPageV2 extends StatefulWidget {
  const LoginPageV2({super.key});

  @override
  State<LoginPageV2> createState() => _LoginPageV2State();
}

class _LoginPageV2State extends State<LoginPageV2>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  int _countdown = 0;
  bool _agreed = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: DesignTokens.animationNormal,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _sendCode() async {
    if (_phoneController.text.length != 11) {
      AppToast.error(context, message: '请输入正确的手机号');
      return;
    }

    final success =
        await context.read<AuthProvider>().sendSmsCode(_phoneController.text);

    if (success && mounted) {
      setState(() {
        _countdown = 60;
      });
      _startCountdown();
      AppToast.success(context, message: '验证码已发送');
    } else if (mounted) {
      AppToast.error(context, message: '验证码发送失败，请稍后重试');
    }
  }

  void _startCountdown() {
    Future.delayed(const Duration(seconds: 1), () {
      if (_countdown > 0 && mounted) {
        setState(() => _countdown--);
        _startCountdown();
      }
    });
  }

  void _loginWithPhone() async {
    if (!_agreed) {
      AppToast.show(context, message: '请先同意用户协议和隐私政策');
      return;
    }
    if (_phoneController.text.length != 11) {
      AppToast.error(context, message: '请输入正确的手机号');
      return;
    }
    if (_codeController.text.length != 6) {
      AppToast.error(context, message: '请输入6位验证码');
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.loginWithSmsCode(
      _phoneController.text,
      _codeController.text,
    );

    if (success && mounted) {
      // 登录后切回云端数据通道（本地游客数据保留在本机，不自动合并）。
      context.read<GuideProvider>().setLocalMode(false);
      context.go('/main');
    } else if (mounted) {
      AppToast.error(context, message: authProvider.errorMessage ?? '登录失败');
    }
  }

  /// 游客模式：免登录先体验，攻略只存本机，之后可在个人中心登录。
  void _enterGuest() async {
    await context.read<AuthProvider>().enterGuestMode();
    if (!mounted) return;
    context.read<GuideProvider>().setLocalMode(true);
    context.go('/main');
  }

  void _loginWithWechat() {
    if (!_agreed) {
      AppToast.show(context, message: '请先同意用户协议和隐私政策');
      return;
    }
    AppToast.show(context, message: '微信登录开发中...');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 56.h),
                // 品牌：小 tint 圆 + 左对齐大标题（无 logo 大卡）。
                Container(
                  width: 56.w,
                  height: 56.w,
                  decoration: BoxDecoration(
                    color: t.buttonTint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(CupertinoIcons.airplane,
                      size: 26.sp, color: t.primary),
                ),
                SizedBox(height: 20.h),
                Text(
                  '旅记',
                  style: TextStyle(
                    fontSize: 34.sp,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    height: 1.15,
                    color: t.ink,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  '发现世界，记录美好',
                  style: TextStyle(fontSize: 15.sp, color: t.inkSecondary),
                ),
                SizedBox(height: 40.h),
                Text(
                  '欢迎回来',
                  style: TextStyle(
                    fontSize: 22.sp,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                    color: t.ink,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  '登录开启您的旅行计划',
                  style: TextStyle(fontSize: 15.sp, color: t.inkSecondary),
                ),
                SizedBox(height: 20.h),
                _buildPhoneInput(false),
                SizedBox(height: 12.h),
                _buildCodeInput(false),
                SizedBox(height: 20.h),
                PrimaryButton(
                  text: '登录',
                  onPressed: _loginWithPhone,
                  width: double.infinity,
                ),
                SizedBox(height: 8.h),
                Center(
                  child: TextButton.icon(
                    onPressed: _enterGuest,
                    icon: Icon(CupertinoIcons.compass,
                        color: t.primary, size: 18.sp),
                    label: Text(
                      '先逛逛 · 游客模式（只存在这台设备）',
                      style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w500,
                          color: t.primary),
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                _buildOtherLogin(false),
                const Spacer(),
                _buildAgreementCheckbox(),
                SizedBox(height: 20.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneInput(bool isDark) {
    return Container(
      height: 52.h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.tokens.backgroundAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        controller: _phoneController,
        keyboardType: TextInputType.phone,
        maxLength: 11,
        style: TextStyle(
          fontSize: 15.sp,
          color: context.tokens.ink,
        ),
        decoration: InputDecoration(
          filled: false,
          isDense: true,
          hintText: '请输入手机号',
          hintStyle: TextStyle(
            fontSize: 15.sp,
            color: context.tokens.inkSecondary.withValues(alpha: 0.6),
          ),
          prefixIcon: Icon(
            CupertinoIcons.device_phone_portrait,
            color: context.tokens.inkSecondary,
            size: 20.sp,
          ),
          prefixIconConstraints: BoxConstraints(minWidth: 48.w),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          counterText: '',
          contentPadding: EdgeInsets.symmetric(horizontal: 4.w),
        ),
      ),
    );
  }

  Widget _buildCodeInput(bool isDark) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 52.h,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.tokens.backgroundAlt,
              borderRadius: BorderRadius.circular(10),
            ),
            child: TextField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              style: TextStyle(
                fontSize: 15.sp,
                color: context.tokens.ink,
              ),
              decoration: InputDecoration(
                filled: false,
                isDense: true,
                hintText: '请输入验证码',
                hintStyle: TextStyle(
                  fontSize: 15.sp,
                  color: context.tokens.inkSecondary.withValues(alpha: 0.6),
                ),
                prefixIcon: Icon(
                  CupertinoIcons.lock,
                  color: context.tokens.inkSecondary,
                  size: 20.sp,
                ),
                prefixIconConstraints: BoxConstraints(minWidth: 48.w),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.symmetric(horizontal: 4.w),
              ),
            ),
          ),
        ),
        GestureDetector(
          onTap: _countdown > 0 ? null : _sendCode,
          child: Container(
            height: 52.h,
            padding: EdgeInsets.symmetric(horizontal: 14.w),
            alignment: Alignment.center,
            child: Text(
              _countdown > 0 ? '${_countdown}s后重发' : '获取验证码',
              style: TextStyle(
                fontSize: 15.sp,
                color: _countdown > 0
                    ? context.tokens.inkSecondary
                    : context.tokens.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOtherLogin(bool isDark) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Container(height: 1, color: context.tokens.outlineSoft),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Text(
                '其他登录方式',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: context.tokens.inkSecondary,
                ),
              ),
            ),
            Expanded(
              child: Container(height: 1, color: context.tokens.outlineSoft),
            ),
          ],
        ),
        SizedBox(height: 14.h),
        GestureDetector(
          onTap: _loginWithWechat,
          behavior: HitTestBehavior.opaque,
          child: Column(
            children: [
              Container(
                width: 44.w,
                height: 44.w,
                decoration: BoxDecoration(
                  color: const Color(0xFF07C160), // 微信品牌绿（第三方品牌色，不入令牌）
                  shape: BoxShape.circle,
                ),
                child: Icon(CupertinoIcons.chat_bubble_fill,
                    color: Colors.white, size: 22.sp),
              ),
              SizedBox(height: 6.h),
              Text(
                '微信登录',
                style: TextStyle(
                    fontSize: 13.sp, color: context.tokens.inkSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAgreementCheckbox() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => setState(() => _agreed = !_agreed),
            child: Container(
              width: 18.w,
              height: 18.w,
              decoration: BoxDecoration(
                color: _agreed ? context.tokens.primary : Colors.transparent,
                border: Border.all(
                  color:
                      _agreed ? context.tokens.primary : context.tokens.outline,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(3.r),
              ),
              child: _agreed
                  ? Icon(CupertinoIcons.checkmark,
                      size: 14.sp, color: Colors.white)
                  : null,
            ),
          ),
          SizedBox(width: 8.w),
          Flexible(
            child: GestureDetector(
              onTap: () => setState(() => _agreed = !_agreed),
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: context.tokens.inkSecondary,
                  ),
                  children: [
                    const TextSpan(text: '我已阅读并同意'),
                    TextSpan(
                      text: '《用户协议》',
                      style: TextStyle(
                        color: context.tokens.buttonForeground,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const TextSpan(text: '和'),
                    TextSpan(
                      text: '《隐私政策》',
                      style: TextStyle(
                        color: context.tokens.buttonForeground,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
