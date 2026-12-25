// lib/screens/auth/login_page_v2.dart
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
import '../../widgets/ui/map_ambience_background.dart';

/// 登录页面 - 森绿色系 + 毛玻璃效果
/// 单屏适配，参考业界标准设计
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
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: context.tokens.softGradient,
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Column(
              children: [
                SizedBox(height: 48.h),
                _buildLogo(),
                SizedBox(height: 32.h),
                Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: DesignTokens.spacingLg),
                  child: _buildLoginCard(context),
                ),
                SizedBox(height: 20.h),
                TextButton.icon(
                  onPressed: _enterGuest,
                  icon: Icon(Icons.explore_outlined,
                      color: context.tokens.buttonForeground, size: 20.sp),
                  label: Text(
                    '先逛逛 · 游客模式（只存在这台设备）',
                    style: TextStyle(
                      fontSize: 15.sp,
                      color: context.tokens.buttonForeground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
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

  Widget _buildLogo() {
    return Column(
      children: [
        Container(
          width: 72.w,
          height: 72.w,
          decoration: BoxDecoration(
            color: context.tokens.card,
            borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
            boxShadow: [
              BoxShadow(
                color: context.tokens.shadow.withValues(alpha: 0.07),
                blurRadius: 32,
                offset: const Offset(0, 8),
                spreadRadius: -6,
              ),
            ],
          ),
          child: Icon(
            Icons.flight_takeoff_rounded,
            size: 40.sp,
            color: context.tokens.primary,
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          'TravelCraft',
          style: TextStyle(
            fontSize: 26.sp,
            fontWeight: FontWeight.bold,
            color: context.tokens.ink,
            letterSpacing: 1.5,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          '发现世界，记录美好',
          style: TextStyle(
            fontSize: 14.sp,
            color: context.tokens.inkSecondary,
          ),
        ),
        SizedBox(height: 12.h),
        const RouteMotif(width: 150, height: 36),
      ],
    );
  }

  Widget _buildLoginCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: [
          BoxShadow(
            color: context.tokens.shadow.withValues(alpha: 0.06),
            blurRadius: 32,
            offset: const Offset(0, 10),
            spreadRadius: -6,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '欢迎回来',
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.bold,
              color: context.tokens.ink,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            '登录开启您的旅行计划',
            style: TextStyle(
              fontSize: 14.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 24.h),
          _buildPhoneInput(isDark),
          SizedBox(height: 14.h),
          _buildCodeInput(isDark),
          SizedBox(height: 24.h),
          PrimaryButton(
            text: '登录',
            onPressed: _loginWithPhone,
            width: double.infinity,
          ),
          SizedBox(height: 20.h),
          _buildOtherLogin(isDark),
        ],
      ),
    );
  }

  Widget _buildPhoneInput(bool isDark) {
    return Container(
      height: 46.h,
      decoration: BoxDecoration(
        color: context.tokens.cardAlt,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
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
          hintText: '请输入手机号',
          hintStyle: TextStyle(
            fontSize: 14.sp,
            color: context.tokens.inkSecondary.withValues(alpha: 0.6),
          ),
          prefixIcon: Icon(
            Icons.phone_android_outlined,
            color: context.tokens.primary,
            size: 22.sp,
          ),
          prefixIconConstraints: BoxConstraints(minWidth: 48.w),
          border: InputBorder.none,
          counterText: '',
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12.w,
            vertical: 14.h,
          ),
        ),
      ),
    );
  }

  Widget _buildCodeInput(bool isDark) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 46.h,
            decoration: BoxDecoration(
              color: context.tokens.cardAlt,
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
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
                hintText: '请输入验证码',
                hintStyle: TextStyle(
                  fontSize: 14.sp,
                  color: context.tokens.inkSecondary.withValues(alpha: 0.6),
                ),
                prefixIcon: Icon(
                  Icons.lock_outline,
                  color: context.tokens.primary,
                  size: 22.sp,
                ),
                prefixIconConstraints: BoxConstraints(minWidth: 48.w),
                border: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 14.h,
                ),
              ),
            ),
          ),
        ),
        GestureDetector(
          onTap: _countdown > 0 ? null : _sendCode,
          child: Container(
            height: 46.h,
            padding: EdgeInsets.symmetric(horizontal: 14.w),
            alignment: Alignment.center,
            child: Text(
              _countdown > 0 ? '${_countdown}s后重发' : '获取验证码',
              style: TextStyle(
                fontSize: 14.sp,
                color: _countdown > 0
                    ? context.tokens.inkSecondary
                    : context.tokens.primary,
                fontWeight: FontWeight.w500,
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
        SizedBox(height: 20.h),
        GestureDetector(
          onTap: _loginWithWechat,
          child: Container(
            width: 52.w,
            height: 52.w,
            decoration: BoxDecoration(
              color: const Color(0xFF07C160), // 微信品牌绿（第三方品牌色，不入令牌）
              borderRadius: BorderRadius.circular(26.w),
            ),
            child: Icon(Icons.chat, color: Colors.white, size: 28.sp),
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
                  ? Icon(Icons.check, size: 14.sp, color: Colors.white)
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
                    fontSize: 11.sp,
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
