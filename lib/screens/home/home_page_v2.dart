// lib/screens/home/home_page_v2.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/guide_provider.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/ui_v2/feature/guide_card.dart';
import '../../widgets/ui_v2/base/primary_button.dart';
import '../../widgets/ui/loading_animation.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/app_toast.dart';

/// Home page with warm theme design
///
/// Features:
/// - Warm earth-tone color scheme
/// - Guide cards with flip animation
/// - Refresh indicator
/// - Empty state with create button
/// - FAB for quick create
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late AnimationController _fabController;

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(
      duration: DesignTokens.animationNormal,
      vsync: this,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GuideProvider>().loadGuides(refresh: true);
    });
  }

  @override
  void dispose() {
    _fabController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await context.read<GuideProvider>().loadGuides(refresh: true);
  }

  Future<void> _deleteGuide(String guideId) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: '删除攻略',
      content: '确定要删除这个攻略吗？关联的行程安排也会一并删除，此操作不可恢复。',
      confirmText: '删除',
      confirmColor: Colors.red,
    );

    if (confirmed == true && mounted) {
      final provider = context.read<GuideProvider>();
      final success = await provider.deleteGuide(guideId);

      if (success && mounted) {
        AppToast.success(context, message: '攻略已删除');
      } else if (mounted) {
        AppToast.error(context, message: '删除失败');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              DesignTokens.coralPink.withValues(alpha: 0.1),
              DesignTokens.creamWhite,
            ],
            stops: const [0.0, 0.3],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildAppBar(context),
              Expanded(
                child: Consumer<GuideProvider>(
                  builder: (context, provider, child) {
                    if (provider.isLoading && provider.guides.isEmpty) {
                      return _buildLoadingList();
                    }

                    if (provider.guides.isEmpty) {
                      return _buildEmptyState(context);
                    }

                    return RefreshIndicator(
                      onRefresh: _onRefresh,
                      color: DesignTokens.coralPink,
                      child: ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          DesignTokens.spacingMd,
                          0,
                          DesignTokens.spacingMd,
                          100.h,
                        ),
                        itemCount: provider.guides.length,
                        itemBuilder: (context, index) {
                          final guide = provider.guides[index];
                          return TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: Duration(
                              milliseconds: 300 + (index * 100),
                            ),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 20 * (1 - value)),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8.h),
                                    child: GuideCard(
                                      guide: guide,
                                      onTap: () => context.push('/guide/${guide.objectId}'),
                                      onEdit: () => context.push('/guide/edit/${guide.objectId}'),
                                      onDelete: () => _deleteGuide(guide.objectId ?? ''),
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _buildFAB(context),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: DesignTokens.spacingMd,
        vertical: 12.h,
      ),
      child: Row(
        children: [
          // Logo with warm gradient
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              gradient: DesignTokens.warmGradient,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              boxShadow: [
                BoxShadow(
                  color: DesignTokens.coralPink.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.flight_takeoff_rounded,
              color: Colors.white,
              size: 24.sp,
            ),
          ),
          SizedBox(width: DesignTokens.spacingSm),
          // Title
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TravelCraft',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: DesignTokens.deepBrown,
                  ),
                ),
                Text(
                  '我的旅行攻略',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: DesignTokens.lightBrown,
                  ),
                ),
              ],
            ),
          ),
          // Search button
          _buildIconButton(
            icon: Icons.search_rounded,
            onTap: () {
              AppToast.show(context, message: '搜索功能开发中...');
            },
          ),
          SizedBox(width: 8.w),
          // Profile button
          _buildIconButton(
            icon: Icons.person_outline_rounded,
            onTap: () => context.push('/profile'),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44.w,
        height: 44.w,
        decoration: BoxDecoration(
          color: DesignTokens.warmGray.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        child: Icon(
          icon,
          size: 22.sp,
          color: DesignTokens.deepBrown,
        ),
      ),
    );
  }

  Widget _buildLoadingList() {
    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      itemCount: 3,
      itemBuilder: (context, index) => const GuideCardSkeleton(),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120.w,
            height: 120.w,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  DesignTokens.coralPink.withValues(alpha: 0.2),
                  DesignTokens.peachOrange.withValues(alpha: 0.2),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.map_outlined,
              size: 60.sp,
              color: DesignTokens.coralPink,
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            '还没有攻略',
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: DesignTokens.deepBrown,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '点击下方按钮创建您的第一个旅行攻略',
            style: TextStyle(
              fontSize: 14.sp,
              color: DesignTokens.lightBrown,
            ),
          ),
          SizedBox(height: 32.h),
          SizedBox(
            width: 160.w,
            child: PrimaryButton(
              text: '创建攻略',
              icon: Icons.add_rounded,
              onPressed: () => context.push('/guide/edit'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFAB(BuildContext context) {
    return Container(
      width: 60.w,
      height: 60.w,
      decoration: BoxDecoration(
        gradient: DesignTokens.warmGradient,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: DesignTokens.coralPink.withValues(alpha: 0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/guide/edit'),
          borderRadius: BorderRadius.circular(20.r),
          child: Center(
            child: Icon(
              Icons.add_rounded,
              color: Colors.white,
              size: 32.sp,
            ),
          ),
        ),
      ),
    );
  }
}