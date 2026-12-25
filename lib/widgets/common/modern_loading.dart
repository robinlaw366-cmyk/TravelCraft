// lib/widgets/common/modern_loading.dart
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/design_tokens.dart';
import '../../theme/app_tokens.dart';

/// 现代 Shimmer 加载效果
///
/// 特点:
/// - 渐变扫光动画
/// - 支持自定义颜色
/// - 符合 Material 3 风格
class ModernShimmer extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Color? baseColor;
  final Color? highlightColor;

  const ModernShimmer({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1500),
    this.baseColor,
    this.highlightColor,
  });

  @override
  State<ModernShimmer> createState() => _ModernShimmerState();
}

class _ModernShimmerState extends State<ModernShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    )..repeat();
    _animation = Tween<double>(begin: -2, end: 2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.baseColor ?? context.tokens.cardAlt;
    final highlightColor = widget.highlightColor ?? context.tokens.card;

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.centerRight,
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.0, 0.5, 1.0],
              transform: _SlideGradientTransform(_animation.value),
            ).createShader(bounds);
          },
          child: widget.child,
        );
      },
    );
  }
}

class _SlideGradientTransform extends GradientTransform {
  final double slidePercent;

  const _SlideGradientTransform(this.slidePercent);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * slidePercent, 0, 0);
  }
}

/// 攻略卡片骨架屏 - 现代风格
class ModernGuideCardSkeleton extends StatelessWidget {
  const ModernGuideCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 8.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: context.tokens.background,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
      ),
      child: Row(
        children: [
          // 图片占位
          Container(
            width: 72.w,
            height: 72.w,
            decoration: BoxDecoration(
              color: context.tokens.background,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            ),
          ),
          SizedBox(width: 16.w),
          // 内容占位
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题
                Container(
                  height: 18.h,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.tokens.background,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
                SizedBox(height: 12.h),
                // 副标题
                Container(
                  height: 14.h,
                  width: 0.6.sw,
                  decoration: BoxDecoration(
                    color: context.tokens.background,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
                SizedBox(height: 8.h),
                // 日期
                Container(
                  height: 12.h,
                  width: 0.4.sw,
                  decoration: BoxDecoration(
                    color: context.tokens.background,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 带动画的骨架屏列表
class ModernSkeletonList extends StatelessWidget {
  final int itemCount;

  const ModernSkeletonList({super.key, this.itemCount = 3});

  @override
  Widget build(BuildContext context) {
    return ModernShimmer(
      child: ListView.builder(
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        itemCount: itemCount,
        itemBuilder: (context, index) => const ModernGuideCardSkeleton(),
      ),
    );
  }
}

/// 脉冲 Logo 加载动画
class PulsingLogoLoader extends StatefulWidget {
  final double size;
  final Color? color;

  const PulsingLogoLoader({
    super.key,
    this.size = 80,
    this.color,
  });

  @override
  State<PulsingLogoLoader> createState() => _PulsingLogoLoaderState();
}

class _PulsingLogoLoaderState extends State<PulsingLogoLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _opacityAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.tokens.primary;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacityAnimation.value,
          child: Transform.scale(
            scale: _scaleAnimation.value,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                gradient: context.tokens.softGradient,
                borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
              ),
              child: Icon(
                CupertinoIcons.airplane,
                size: widget.size * 0.5,
                color: color,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 现代加载页面 - 仅显示脉冲 Logo
class ModernLoadingPage extends StatelessWidget {
  const ModernLoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final backgroundColor = context.tokens.background;

    return Container(
      width: double.infinity,
      height: double.infinity,
      color: backgroundColor,
      child: Center(
        child: PulsingLogoLoader(
          size: 80,
          color: context.tokens.primary,
        ),
      ),
    );
  }
}

/// 攻略详情页骨架屏
class GuideDetailSkeleton extends StatelessWidget {
  const GuideDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        slivers: [
          // 封面区域骨架
          SliverAppBar(
            expandedHeight: 200.h,
            pinned: true,
            backgroundColor: Colors.transparent,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [context.tokens.card, context.tokens.cardAlt]
                        : [
                            context.tokens.mapLand,
                            context.tokens.backgroundAlt
                          ],
                  ),
                ),
                child: Container(
                  alignment: Alignment.bottomLeft,
                  padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 60.h),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 标题骨架
                      Container(
                        height: 24.h,
                        width: 0.5.sw,
                        decoration: BoxDecoration(
                          color: context.tokens.backgroundAlt,
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                      ),
                      SizedBox(height: 12.h),
                      // 目的地骨架
                      Container(
                        height: 16.h,
                        width: 0.3.sw,
                        decoration: BoxDecoration(
                          color: context.tokens.backgroundAlt,
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      // 日期骨架
                      Container(
                        height: 14.h,
                        width: 0.25.sw,
                        decoration: BoxDecoration(
                          color: context.tokens.backgroundAlt,
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // 内容骨架
          SliverToBoxAdapter(
            child: ModernShimmer(
              child: Container(
                padding: EdgeInsets.all(16.r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 地图区域骨架
                    Container(
                      height: 150.h,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: context.tokens.background,
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusMd),
                      ),
                    ),
                    SizedBox(height: 24.h),
                    // 标题
                    Container(
                      height: 20.h,
                      width: 100.w,
                      decoration: BoxDecoration(
                        color: context.tokens.background,
                        borderRadius: BorderRadius.circular(4.r),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    // 卡片骨架列表
                    ...List.generate(
                        3, (index) => _buildCardSkeleton(context, isDark)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardSkeleton(BuildContext context, bool isDark) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: Row(
        children: [
          // 时间列
          Container(
            width: 50.w,
            height: 14.h,
            decoration: BoxDecoration(
              color: context.tokens.background,
              borderRadius: BorderRadius.circular(4.r),
            ),
          ),
          SizedBox(width: 12.w),
          // 节点圆圈
          Container(
            width: 28.w,
            height: 28.w,
            decoration: BoxDecoration(
              color: context.tokens.background,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 12.w),
          // 卡片内容
          Expanded(
            child: Container(
              height: 60.h,
              decoration: BoxDecoration(
                color: context.tokens.background,
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 个人中心骨架屏
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [context.tokens.background, context.tokens.card]
              : [
                  context.tokens.primary.withValues(alpha: 0.08),
                  context.tokens.card,
                ],
          stops: const [0.0, 0.3],
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // 标题栏
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: DesignTokens.spacingMd,
                  vertical: 12.h,
                ),
                child: Row(
                  children: [
                    Container(
                      height: 22.h,
                      width: 80.w,
                      decoration: BoxDecoration(
                        color: context.tokens.backgroundAlt,
                        borderRadius: BorderRadius.circular(4.r),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 8.h),

              // 用户卡片骨架
              ModernShimmer(
                child: Container(
                  margin:
                      EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
                  padding: EdgeInsets.all(20.r),
                  decoration: BoxDecoration(
                    gradient: context.tokens.softGradient,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
                  ),
                  child: Row(
                    children: [
                      // 头像骨架
                      Container(
                        width: 64.w,
                        height: 64.w,
                        decoration: BoxDecoration(
                          color: context.tokens.backgroundAlt,
                          shape: BoxShape.circle,
                        ),
                      ),
                      SizedBox(width: 16.w),
                      // 用户信息骨架
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 20.h,
                              width: 100.w,
                              decoration: BoxDecoration(
                                color: context.tokens.backgroundAlt,
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Container(
                              height: 14.h,
                              width: 150.w,
                              decoration: BoxDecoration(
                                color: context.tokens.backgroundAlt,
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20.h),

              // 统计卡片骨架
              ModernShimmer(
                child: Container(
                  margin:
                      EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
                  padding: EdgeInsets.all(20.r),
                  decoration: BoxDecoration(
                    color: context.tokens.card,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: List.generate(
                        3, (index) => _buildStatSkeleton(context)),
                  ),
                ),
              ),
              SizedBox(height: 20.h),

              // 菜单卡片骨架
              ModernShimmer(
                child: Container(
                  margin:
                      EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
                  padding: EdgeInsets.all(16.r),
                  decoration: BoxDecoration(
                    color: context.tokens.card,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
                  ),
                  child: Column(
                    children: List.generate(
                        4, (index) => _buildMenuItemSkeleton(context)),
                  ),
                ),
              ),
              SizedBox(height: 100.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatSkeleton(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 40.w,
          height: 28.h,
          decoration: BoxDecoration(
            color: context.tokens.background,
            borderRadius: BorderRadius.circular(4.r),
          ),
        ),
        SizedBox(height: 8.h),
        Container(
          width: 50.w,
          height: 12.h,
          decoration: BoxDecoration(
            color: context.tokens.background,
            borderRadius: BorderRadius.circular(4.r),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItemSkeleton(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Row(
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              color: context.tokens.background,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Container(
              height: 16.h,
              decoration: BoxDecoration(
                color: context.tokens.background,
                borderRadius: BorderRadius.circular(4.r),
              ),
            ),
          ),
          Container(
            width: 20.w,
            height: 16.h,
            decoration: BoxDecoration(
              color: context.tokens.background,
              borderRadius: BorderRadius.circular(4.r),
            ),
          ),
        ],
      ),
    );
  }
}

/// 通用骨架（足迹/收件箱/AA/离线包等列表页加载态，规格第八节）：
/// 标题条 + 若干卡片占位，深色靠令牌，零外阴影。
class AppSkeletonList extends StatelessWidget {
  final int itemCount;
  final EdgeInsets padding;
  const AppSkeletonList({
    super.key,
    this.itemCount = 3,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 32),
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: t.backgroundAlt,
            borderRadius: BorderRadius.circular(6),
          ),
        );
    return Semantics(
      label: '加载中',
      child: ModernShimmer(
        child: ListView(
          padding: padding,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            bar(120, 22),
            const SizedBox(height: 16),
            for (var i = 0; i < itemCount; i++) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    bar(160, 16),
                    const SizedBox(height: 10),
                    bar(240, 13),
                    const SizedBox(height: 8),
                    bar(180, 13),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
