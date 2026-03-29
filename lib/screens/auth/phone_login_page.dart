import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/validators.dart';
import '../../widgets/common/app_toast.dart';

class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({super.key});

  @override
  State<PhoneLoginPage> createState() => _PhoneLoginPageState();
}

class _PhoneLoginPageState extends State<PhoneLoginPage>
    with SingleTickerProviderStateMixin {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _phoneFocusNode = FocusNode();
  final _codeFocusNode = FocusNode();

  bool _codeSent = false;
  int _countdown = 0;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    _phoneFocusNode.dispose();
    _codeFocusNode.dispose();
    super.dispose();
  }

  /// 发送验证码
  Future<void> _sendCode() async {
    final phone = _phoneController.text.trim();

    final error = Validators.validatePhone(phone);
    if (error != null) {
      AppToast.error(context, message: error);
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.sendSmsCode(phone);

    if (success && mounted) {
      setState(() {
        _codeSent = true;
        _countdown = 60;
      });

      _startCountdown();
      _codeFocusNode.requestFocus();

      AppToast.success(context, message: '验证码已发送');
    } else if (mounted) {
      AppToast.error(context, message: authProvider.errorMessage ?? '发送失败');
    }
  }

  /// 倒计时
  void _startCountdown() {
    Future.delayed(const Duration(seconds: 1), () {
      if (_countdown > 0 && mounted) {
        setState(() => _countdown--);
        _startCountdown();
      }
    });
  }

  /// 登录
  Future<void> _login() async {
    final phone = _phoneController.text.trim();
    final code = _codeController.text.trim();

    final phoneError = Validators.validatePhone(phone);
    if (phoneError != null) {
      AppToast.error(context, message: phoneError);
      return;
    }

    if (code.isEmpty || code.length < 4) {
      AppToast.error(context, message: '请输入正确的验证码');
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.loginWithSmsCode(phone, code);

    if (success && mounted) {
      context.go('/home');
    } else if (mounted) {
      AppToast.error(context, message: authProvider.errorMessage ?? '登录失败');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF667eea),
              Color(0xFF764ba2),
              Color(0xFFf093fb),
            ],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: 32.w),
              child: Column(
                children: [
                  SizedBox(height: 60.h),

                  // 返回按钮
                  Align(
                    alignment: Alignment.topLeft,
                    child: GestureDetector(
                      onTap: () => context.pop(),
                      child: Container(
                        width: 40.w,
                        height: 40.w,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new,
                          color: Colors.white,
                          size: 18.sp,
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: 80.h),

                  // Logo
                  Container(
                    width: 72.w,
                    height: 72.w,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.flight_takeoff_rounded,
                      color: const Color(0xFF667eea),
                      size: 36.sp,
                    ),
                  ),

                  SizedBox(height: 40.h),

                  // 标题
                  Text(
                    '欢迎回来',
                    style: TextStyle(
                      fontSize: 28.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),

                  SizedBox(height: 12.h),

                  Text(
                    '使用手机号登录您的账户',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.white.withOpacity(0.85),
                      height: 1.5,
                    ),
                  ),

                  SizedBox(height: 56.h),

                  // 登录卡片
                  Consumer<AuthProvider>(
                    builder: (context, auth, child) {
                      return Container(
                        padding: EdgeInsets.all(28.r),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 30,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 手机号输入
                            _buildInputField(
                              controller: _phoneController,
                              focusNode: _phoneFocusNode,
                              hint: '请输入手机号',
                              icon: Icons.phone_android_rounded,
                              keyboardType: TextInputType.phone,
                              enabled: !auth.isLoading,
                            ),

                            SizedBox(height: 16.h),

                            // 验证码输入
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: _buildInputField(
                                    controller: _codeController,
                                    focusNode: _codeFocusNode,
                                    hint: '请输入验证码',
                                    icon: Icons.lock_outline_rounded,
                                    keyboardType: TextInputType.number,
                                    enabled: !auth.isLoading,
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                // 发送验证码 - 紧凑的文字按钮
                                GestureDetector(
                                  onTap: _countdown > 0 || auth.isLoading
                                      ? null
                                      : _sendCode,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12.w,
                                      vertical: 12.h,
                                    ),
                                    child: Text(
                                      _countdown > 0
                                          ? '${_countdown}s后重发'
                                          : '获取验证码',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: _countdown > 0 || auth.isLoading
                                            ? Colors.grey[400]
                                            : const Color(0xFF667eea),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            SizedBox(height: 32.h),

                            // 登录按钮
                            Container(
                              height: 52.h,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF667eea),
                                    Color(0xFF764ba2),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF667eea).withOpacity(0.35),
                                    blurRadius: 12,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: auth.isLoading ? null : _login,
                                  borderRadius: BorderRadius.circular(14.r),
                                  child: Center(
                                    child: auth.isLoading
                                        ? SizedBox(
                                            width: 22.w,
                                            height: 22.w,
                                            child: const CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                            ),
                                          )
                                        : Text(
                                            '登录',
                                            style: TextStyle(
                                              fontSize: 17.sp,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                              letterSpacing: 1,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  SizedBox(height: 48.h),

                  // 用户协议
                  Text(
                    '登录即表示同意《用户协议》和《隐私政策》',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.white.withOpacity(0.8),
                      height: 1.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required IconData icon,
    required TextInputType keyboardType,
    required bool enabled,
  }) {
    return Container(
      height: 52.h,
      decoration: BoxDecoration(
        color: const Color(0xFFf9fafb),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        enabled: enabled,
        style: TextStyle(
          fontSize: 15.sp,
          color: const Color(0xFF1a1a2e),
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: const Color(0xFF9ca3af),
            fontSize: 15.sp,
            fontWeight: FontWeight.normal,
          ),
          prefixIcon: Icon(
            icon,
            color: const Color(0xFF667eea),
            size: 20.sp,
          ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 16.w,
            vertical: 16.h,
          ),
        ),
      ),
    );
  }
}