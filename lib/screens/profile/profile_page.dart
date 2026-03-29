import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common/app_toast.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        title: const Text('确认退出'),
        content: const Text('确定要退出登录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('退出'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<AuthProvider>().logout();
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              DesignTokens.forestGreen.withValues(alpha: 0.08),
              Colors.white,
            ],
            stops: const [0.0, 0.3],
          ),
        ),
        child: SafeArea(
          child: Consumer2<AuthProvider, GuideProvider>(
            builder: (context, auth, guideProvider, child) {
              return SingleChildScrollView(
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
                          GestureDetector(
                            onTap: () => context.pop(),
                            child: Container(
                              width: 44.w,
                              height: 44.w,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F7F5),
                                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                              ),
                              child: Icon(
                                Icons.arrow_back_ios_new,
                                size: 20.sp,
                                color: DesignTokens.textPrimary,
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Text(
                            '个人中心',
                            style: TextStyle(
                              fontSize: 22.sp,
                              fontWeight: FontWeight.bold,
                              color: DesignTokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 8.h),

                    // 用户卡片
                    _buildUserCard(context, auth),
                    SizedBox(height: 20.h),

                    // 统计卡片
                    _buildStatsCard(guideProvider),
                    SizedBox(height: 20.h),

                    // 菜单卡片
                    _buildMenuCard(context),
                    SizedBox(height: 24.h),

                    // 退出按钮
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.w),
                      child: OutlinedButton(
                        onPressed: () => _logout(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red, width: 1.5),
                          minimumSize: Size(double.infinity, 48.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                          ),
                        ),
                        child: const Text('退出登录'),
                      ),
                    ),
                    SizedBox(height: 32.h),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildUserCard(BuildContext context, AuthProvider auth) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      padding: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        gradient: DesignTokens.primaryGradient,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: [
          BoxShadow(
            color: DesignTokens.forestGreen.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          // 头像
          Container(
            width: 64.w,
            height: 64.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.2),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.4),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.person,
              size: 36.sp,
              color: Colors.white,
            ),
          ),
          SizedBox(width: 16.w),
          // 用户信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  auth.nickname ?? '旅行者',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 6.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.phone_android_rounded,
                        size: 14.sp,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        '已绑定',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 编辑按钮
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.edit_outlined,
              color: Colors.white,
              size: 18.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard(GuideProvider guideProvider) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: DesignTokens.shadowSm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            icon: Icons.map_outlined,
            label: '我的攻略',
            value: '${guideProvider.guides.length}',
            color: DesignTokens.forestGreen,
          ),
          Container(width: 1.w, height: 36.h, color: const Color(0xFFE8E8E8)),
          _buildStatItem(
            icon: Icons.place_outlined,
            label: '去过的城市',
            value: '0',
            color: DesignTokens.leafGreen,
          ),
          Container(width: 1.w, height: 36.h, color: const Color(0xFFE8E8E8)),
          _buildStatItem(
            icon: Icons.calendar_today_outlined,
            label: '旅行天数',
            value: '0',
            color: DesignTokens.mintGreen,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          width: 40.w,
          height: 40.w,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
          ),
          child: Icon(icon, size: 20.sp, color: color),
        ),
        SizedBox(height: 8.h),
        Text(
          value,
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: DesignTokens.textPrimary,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            color: DesignTokens.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuCard(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: DesignTokens.shadowSm,
      ),
      child: Column(
        children: [
          _buildMenuItem(
            icon: Icons.settings_outlined,
            title: '设置',
            color: DesignTokens.forestGreen,
            onTap: () {
              AppToast.show(context, message: '设置功能开发中');
            },
          ),
          Divider(height: 1.h, indent: 56.w),
          _buildMenuItem(
            icon: Icons.help_outline,
            title: '帮助与反馈',
            color: DesignTokens.leafGreen,
            onTap: () {
              AppToast.show(context, message: '帮助功能开发中');
            },
          ),
          Divider(height: 1.h, indent: 56.w),
          _buildMenuItem(
            icon: Icons.info_outline,
            title: '关于',
            color: DesignTokens.mintGreen,
            onTap: () {
              showAboutDialog(
                context: context,
                applicationName: 'TravelCraft',
                applicationVersion: '1.0.0',
                applicationLegalese: '© 2026 TravelCraft',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        width: 36.w,
        height: 36.w,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Icon(icon, color: color, size: 20.sp),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15.sp,
          fontWeight: FontWeight.w500,
          color: DesignTokens.textPrimary,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 16.sp,
        color: DesignTokens.textSecondary,
      ),
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
    );
  }
}