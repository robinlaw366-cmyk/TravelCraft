import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common/modern_loading.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/ui/map_ambience_background.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
      ),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 0.8, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
    _startNavigation();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startNavigation() {
    Future.delayed(const Duration(milliseconds: 1500), () async {
      if (!mounted) return;

      try {
        final authProvider = context.read<AuthProvider>();
        await authProvider.checkLoginStatus();

        if (!mounted) return;

        if (authProvider.isLoggedIn || authProvider.isGuest) {
          context.go('/main');
        } else {
          context.go('/login');
        }
      } catch (e) {
        if (mounted) {
          context.go('/login');
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: context.tokens.primaryGradient,
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo 动画
                ScaleTransition(
                  scale: _scaleAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Container(
                      width: 110.w,
                      height: 110.w,
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusLg),
                        color: context.tokens.card,
                        boxShadow: [
                          BoxShadow(
                            color:
                                context.tokens.shadow.withValues(alpha: 0.15),
                            blurRadius: 30,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.flight_takeoff_rounded,
                        size: 56.sp,
                        color: context.tokens.primary,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 28.h),

                // 标题动画
                SlideTransition(
                  position: _slideAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      children: [
                        Text(
                          'TravelCraft',
                          style: TextStyle(
                            fontSize: 36.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 2,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        Text(
                          '发现世界，记录美好',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.white.withValues(alpha: 0.9),
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 24.h),
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: const RouteMotif(width: 180, height: 40),
                ),
                SizedBox(height: 26.h),

                // 加载指示器
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: const PulsingLogoLoader(size: 48),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
