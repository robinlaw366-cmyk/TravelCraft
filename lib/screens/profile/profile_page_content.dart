import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../config/preset_assets.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/storage_service.dart';
import '../../services/user_profile_service.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common/avatar_picker.dart';
import '../../widgets/common/pixel_avatar.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/app_toast.dart';

/// 个人中心内容 (不含 Scaffold，用于嵌入 MainPage)
class ProfilePageContent extends StatefulWidget {
  const ProfilePageContent({super.key});

  @override
  State<ProfilePageContent> createState() => _ProfilePageContentState();
}

class _ProfilePageContentState extends State<ProfilePageContent> {
  final StorageService _storageService = StorageService();
  final UserProfileService _profileService = UserProfileService();
  UserProfile? _userProfile;
  bool _isLoadingProfile = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await _profileService.getProfile();
    if (mounted) {
      setState(() {
        _userProfile = profile;
        _isLoadingProfile = false;
      });
    }
  }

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

  /// 处理头像选择
  Future<void> _handleAvatarSelected(
    BuildContext context,
    String? avatarUrl,
    String? presetId,
  ) async {
    if (presetId != null) {
      // 预设头像 - 直接保存到云端
      final success = await _profileService.updateAvatar(
        avatarPresetId: presetId,
        avatarUrl: null,
      );

      if (success && mounted) {
        await _loadProfile();
        if (mounted) {
          AppToast.success(context, message: '头像已更新');
        }
      }
    } else if (avatarUrl != null) {
      // 自定义头像 - 先上传到云存储，再保存URL到云端
      final authProvider = context.read<AuthProvider>();
      if (authProvider.userId != null) {
        final uploadedUrl = await _storageService.uploadAvatar(
          filePath: avatarUrl,
          userId: authProvider.userId!,
        );

        if (uploadedUrl != null) {
          final success = await _profileService.updateAvatar(
            avatarUrl: uploadedUrl,
            avatarPresetId: null,
          );

          if (success && mounted) {
            await _loadProfile();
            if (mounted) {
              AppToast.success(context, message: '头像已更新');
            }
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 加载中显示骨架屏
    if (_isLoadingProfile) {
      return const ProfileSkeleton();
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
              : [
                  DesignTokens.oceanBlue.withValues(alpha: 0.08),
                  Colors.white,
                ],
          stops: const [0.0, 0.3],
        ),
      ),
      child: SafeArea(
        child: Consumer3<AuthProvider, GuideProvider, ThemeProvider>(
          builder: (context, auth, guideProvider, themeProvider, child) {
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
                        Text(
                          '个人中心',
                          style: TextStyle(
                            fontSize: 22.sp,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : DesignTokens.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 8.h),

                  // 用户卡片 - 毛玻璃效果
                  _buildGlassUserCard(context, auth, isDark),
                  SizedBox(height: 20.h),

                  // 统计卡片
                  _buildStatsCard(guideProvider, isDark),
                  SizedBox(height: 20.h),

                  // 菜单卡片
                  _buildMenuCard(context, themeProvider, isDark),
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
                  SizedBox(height: 100.h), // 底部安全区域
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildGlassUserCard(BuildContext context, AuthProvider auth, bool isDark) {
    // 从云端加载的头像信息
    final avatarPresetId = _userProfile?.avatarPresetId;
    final avatarUrl = _userProfile?.avatarUrl;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            padding: EdgeInsets.all(20.r),
            decoration: BoxDecoration(
              gradient: DesignTokens.primaryGradient,
              borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: DesignTokens.oceanBlue.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                // 头像 - 可点击更换
                GestureDetector(
                  onTap: () {
                    AvatarPicker.show(
                      context: context,
                      currentAvatarUrl: avatarUrl,
                      currentPresetId: avatarPresetId,
                      onAvatarSelected: (url, presetId) {
                        _handleAvatarSelected(context, url, presetId);
                      },
                    );
                  },
                  child: Stack(
                    children: [
                      _buildAvatarWidget(avatarUrl, avatarPresetId, 64.w),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: EdgeInsets.all(4.r),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.edit,
                            size: 14.sp,
                            color: DesignTokens.oceanBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 16.w),
                // 用户信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _userProfile?.nickname ?? auth.nickname ?? '旅行者',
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
          ),
        ),
      ),
    );
  }

  /// 构建头像组件
  Widget _buildAvatarWidget(String? avatarUrl, String? presetId, double size) {
    // 预设像素头像
    if (presetId != null) {
      return Container(
        width: size,
        height: size,
        key: ValueKey('avatar_$presetId'),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.4),
            width: 2,
          ),
        ),
        child: PixelAvatar(
          key: ValueKey('pixel_$presetId'),
          avatarId: presetId,
          size: size,
        ),
      );
    }

    // 自定义头像
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      if (avatarUrl.startsWith('/') || avatarUrl.startsWith('file://')) {
        return Container(
          width: size,
          height: size,
          key: ValueKey('avatar_$avatarUrl'),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.4),
              width: 2,
            ),
            image: DecorationImage(
              image: FileImage(File(avatarUrl)),
              fit: BoxFit.cover,
            ),
          ),
        );
      }
      // 网络图片
      return Container(
        width: size,
        height: size,
        key: ValueKey('avatar_$avatarUrl'),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.4),
            width: 2,
          ),
          image: DecorationImage(
            image: NetworkImage(avatarUrl),
            fit: BoxFit.cover,
          ),
        ),
      );
    }

    // 默认像素头像
    return Container(
      width: size,
      height: size,
      key: const ValueKey('avatar_default'),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.4),
          width: 2,
        ),
      ),
      child: PixelAvatar(
        key: const ValueKey('pixel_default'),
        avatarId: 'explorer',
        size: size,
      ),
    );
  }

  Widget _buildStatsCard(GuideProvider guideProvider, bool isDark) {
    // 计算旅行天数
    int totalDays = 0;
    for (final guide in guideProvider.guides) {
      if (guide.startDate != null && guide.endDate != null) {
        totalDays += guide.endDate.difference(guide.startDate).inDays + 1;
      }
    }

    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : Colors.white,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: isDark ? DesignTokens.neuRaisedDark : DesignTokens.shadowSm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            icon: Icons.map_outlined,
            label: '我的攻略',
            value: '${guideProvider.guides.length}',
            color: DesignTokens.oceanBlue,
            isDark: isDark,
          ),
          Container(width: 1.w, height: 36.h, color: isDark ? Colors.white24 : const Color(0xFFE8E8E8)),
          _buildStatItem(
            icon: Icons.place_outlined,
            label: '去过的城市',
            value: '0',
            color: DesignTokens.cyanTeal,
            isDark: isDark,
          ),
          Container(width: 1.w, height: 36.h, color: isDark ? Colors.white24 : const Color(0xFFE8E8E8)),
          _buildStatItem(
            icon: Icons.calendar_today_outlined,
            label: '旅行天数',
            value: '$totalDays',
            color: DesignTokens.skyBlue,
            isDark: isDark,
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
    required bool isDark,
  }) {
    return Column(
      children: [
        Container(
          width: 40.w,
          height: 40.w,
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.2 : 0.1),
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
            color: isDark ? Colors.white : DesignTokens.textPrimary,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            color: isDark ? Colors.white54 : DesignTokens.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuCard(BuildContext context, ThemeProvider themeProvider, bool isDark) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : Colors.white,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: isDark ? DesignTokens.neuRaisedDark : DesignTokens.shadowSm,
      ),
      child: Column(
        children: [
          // 深色模式开关
          _buildThemeSwitchItem(themeProvider, isDark),
          Divider(height: 1.h, indent: 56.w, color: isDark ? Colors.white12 : null),
          _buildMenuItem(
            icon: Icons.settings_outlined,
            title: '设置',
            color: DesignTokens.oceanBlue,
            isDark: isDark,
            onTap: () {
              AppToast.show(context, message: '设置功能开发中');
            },
          ),
          Divider(height: 1.h, indent: 56.w, color: isDark ? Colors.white12 : null),
          _buildMenuItem(
            icon: Icons.help_outline,
            title: '帮助与反馈',
            color: DesignTokens.cyanTeal,
            isDark: isDark,
            onTap: () {
              AppToast.show(context, message: '帮助功能开发中');
            },
          ),
          Divider(height: 1.h, indent: 56.w, color: isDark ? Colors.white12 : null),
          _buildMenuItem(
            icon: Icons.info_outline,
            title: '关于',
            color: DesignTokens.skyBlue,
            isDark: isDark,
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

  Widget _buildThemeSwitchItem(ThemeProvider themeProvider, bool isDark) {
    final isThemeDark = themeProvider.isDarkMode;

    return ListTile(
      leading: Container(
        width: 36.w,
        height: 36.w,
        decoration: BoxDecoration(
          color: (isThemeDark ? DesignTokens.skyBlue : DesignTokens.oceanBlue).withValues(alpha: isDark ? 0.2 : 0.1),
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Icon(
          isThemeDark ? Icons.dark_mode : Icons.light_mode,
          color: isThemeDark ? DesignTokens.skyBlue : DesignTokens.oceanBlue,
          size: 20.sp,
        ),
      ),
      title: Text(
        '深色模式',
        style: TextStyle(
          fontSize: 15.sp,
          fontWeight: FontWeight.w500,
          color: isDark ? Colors.white : DesignTokens.textPrimary,
        ),
      ),
      trailing: Switch(
        value: isThemeDark,
        onChanged: (value) => themeProvider.toggleTheme(),
        activeColor: DesignTokens.skyBlue,
        activeTrackColor: DesignTokens.skyBlue.withOpacity(0.4),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        width: 36.w,
        height: 36.w,
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.2 : 0.1),
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Icon(icon, color: color, size: 20.sp),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15.sp,
          fontWeight: FontWeight.w500,
          color: isDark ? Colors.white : DesignTokens.textPrimary,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 16.sp,
        color: isDark ? Colors.white54 : DesignTokens.textSecondary,
      ),
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
    );
  }
}