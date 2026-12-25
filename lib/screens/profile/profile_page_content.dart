import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/storage_service.dart';
import '../../services/user_profile_service.dart';
import '../../theme/design_tokens.dart';
import '../../utils/memory_stats.dart';
import '../../widgets/common/avatar_picker.dart';
import '../../widgets/common/pixel_avatar.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/app_toast.dart';
import 'help_page.dart';
import 'memory_page.dart';
import 'offline_packs_page.dart';
import '../../services/guest_merge_service.dart';
import '../../widgets/common/confirm_dialog.dart';
import 'settings_page.dart';
import '../../theme/app_tokens.dart';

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
  int _pendingMergeCount = 0;
  bool _merging = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadPendingMerge();
  }

  /// 登录后若有未同步的游客攻略，提示用户确认合并（不静默上传）。
  Future<void> _loadPendingMerge() async {
    if (!context.read<AuthProvider>().isLoggedIn) return;
    final count = await GuestMergeService().pendingCount();
    if (mounted) setState(() => _pendingMergeCount = count);
  }

  Future<void> _confirmMerge() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: '同步本地攻略',
      content: '将 $_pendingMergeCount 份游客模式的本地攻略上传到云端？'
          '本地副本会保留，失败的可以重试。',
      confirmText: '开始同步',
    );
    if (confirmed != true || !mounted) return;
    setState(() => _merging = true);
    final result = await GuestMergeService().mergePending();
    if (!mounted) return;
    setState(() => _merging = false);
    if (result.allSucceeded) {
      AppToast.success(context, message: '已同步 ${result.succeeded} 份攻略到云端');
    } else {
      AppToast.error(
        context,
        message: '成功 ${result.succeeded} 份，失败 ${result.failed} 份'
            '（${result.failedTitles.join('、')}），稍后可重试',
      );
    }
    await _loadPendingMerge();
    if (mounted) {
      await context.read<GuideProvider>().loadGuides(refresh: true);
    }
  }

  Future<void> _loadProfile() async {
    // 游客/未登录不请求云端资料，直接展示本地模式。
    if (!context.read<AuthProvider>().isLoggedIn) {
      if (mounted) setState(() => _isLoadingProfile = false);
      return;
    }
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
            style: TextButton.styleFrom(foregroundColor: context.tokens.error),
            child: const Text('退出'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<AuthProvider>().logout();
      if (context.mounted) {
        context.read<GuideProvider>().setLocalMode(false);
        context.go('/login');
      }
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
          AppToast.success(this.context, message: '头像已更新');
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
              AppToast.success(this.context, message: '头像已更新');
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

    return SafeArea(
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
                          color: context.tokens.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 8.h),

                // 用户卡片 - 青绿渐变品牌卡（内容卡不透明）
                _buildGlassUserCard(context, auth, isDark),
                SizedBox(height: 20.h),

                // 统计卡片
                _buildStatsCard(guideProvider, isDark),
                if (auth.isLoggedIn && _pendingMergeCount > 0) ...[
                  SizedBox(height: 16.h),
                  _buildMergeBanner(isDark),
                ],
                SizedBox(height: 20.h),

                // 菜单卡片
                _buildMenuCard(context, themeProvider, isDark),
                SizedBox(height: 24.h),

                // 退出按钮
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.w),
                  child: OutlinedButton(
                    onPressed: auth.isLoggedIn
                        ? () => _logout(context)
                        : () => context.go('/login'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: context.tokens.buttonTint,
                      foregroundColor: auth.isLoggedIn
                          ? context.tokens.error
                          : context.tokens.buttonForeground,
                      side: BorderSide(
                          color: auth.isLoggedIn
                              ? context.tokens.error.withValues(alpha: 0.4)
                              : context.tokens.buttonBorder,
                          width: 1),
                      minimumSize: Size(double.infinity, 48.h),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusMd),
                      ),
                    ),
                    child: Text(auth.isLoggedIn ? '退出登录' : '登录并云端同步'),
                  ),
                ),
                SizedBox(height: 100.h), // 底部安全区域
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMergeBanner(bool isDark) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: context.tokens.primaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_upload_outlined,
              color: context.tokens.primary, size: 22.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              '有 $_pendingMergeCount 份游客模式的本地攻略，'
              '同步到云端后换设备也能看',
              style: TextStyle(
                fontSize: 13.sp,
                color: context.tokens.ink,
              ),
            ),
          ),
          TextButton(
            onPressed: _merging ? null : _confirmMerge,
            child: Text(_merging ? '同步中…' : '同步'),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassUserCard(
      BuildContext context, AuthProvider auth, bool isDark) {
    // 从云端加载的头像信息
    final avatarPresetId = _userProfile?.avatarPresetId;
    final avatarUrl = _userProfile?.avatarUrl;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      child: Container(
        padding: EdgeInsets.all(20.r),
        decoration: BoxDecoration(
          gradient: context.tokens.softGradient,
          borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
          border: Border.all(
            color: context.tokens.buttonBorder,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: context.tokens.primary.withValues(alpha: 0.13),
              blurRadius: 20,
              offset: const Offset(0, 10),
              spreadRadius: -6,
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
                            color:
                                context.tokens.shadow.withValues(alpha: 0.10),
                            blurRadius: 10,
                            spreadRadius: -2,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.edit,
                        size: 14.sp,
                        color: context.tokens.primary,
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
                    auth.isLoggedIn
                        ? (_userProfile?.nickname ?? auth.nickname ?? '旅行者')
                        : '游客',
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.bold,
                      color: context.tokens.ink,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: context.tokens.buttonTint,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.phone_android_rounded,
                          size: 14.sp,
                          color: context.tokens.inkSecondary,
                        ),
                        SizedBox(width: 4.w),
                        Flexible(
                          child: Text(
                            auth.isLoggedIn ? '已绑定' : '游客模式 · 只存在这台设备',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: context.tokens.inkSecondary,
                            ),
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
                color: context.tokens.buttonTint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.edit_outlined,
                color: context.tokens.ink,
                size: 18.sp,
              ),
            ),
          ],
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
    final footprint = computeFootprint(guideProvider.guides, const []);
    final totalDays = footprint.travelDays +
        guideProvider.guides
            .where((g) => g.status != 'completed')
            .fold<int>(0, (sum, g) => sum + g.days);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: context.tokens.cardShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            icon: Icons.map_outlined,
            label: '我的攻略',
            value: '${guideProvider.guides.length}',
            color: context.tokens.primary,
            isDark: isDark,
          ),
          Container(
              width: 1.w, height: 36.h, color: context.tokens.outlineSoft),
          _buildStatItem(
            icon: Icons.place_outlined,
            label: '去过的城市',
            value: '${footprint.cities}',
            color: context.tokens.primaryDeep,
            isDark: isDark,
          ),
          Container(
              width: 1.w, height: 36.h, color: context.tokens.outlineSoft),
          _buildStatItem(
            icon: Icons.calendar_today_outlined,
            label: '旅行天数',
            value: '$totalDays',
            color: context.tokens.primary,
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
            color: context.tokens.ink,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            color: context.tokens.inkSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuCard(
      BuildContext context, ThemeProvider themeProvider, bool isDark) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        boxShadow: context.tokens.cardShadow,
      ),
      child: Column(
        children: [
          // 深色模式开关
          _buildThemeSwitchItem(themeProvider, isDark),
          Divider(height: 1.h, indent: 56.w, color: context.tokens.outlineSoft),
          _buildMenuItem(
            icon: Icons.explore_outlined,
            title: '足迹与回忆',
            color: context.tokens.primary,
            isDark: isDark,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MemoryPage()),
              );
            },
          ),
          Divider(height: 1.h, indent: 56.w, color: context.tokens.outlineSoft),
          _buildMenuItem(
            icon: Icons.offline_pin_outlined,
            title: '离线行程包',
            color: context.tokens.primaryDeep,
            isDark: isDark,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const OfflinePacksPage()),
              );
            },
          ),
          Divider(height: 1.h, indent: 56.w, color: context.tokens.outlineSoft),
          _buildMenuItem(
            icon: Icons.settings_outlined,
            title: '设置',
            color: context.tokens.primary,
            isDark: isDark,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              );
            },
          ),
          Divider(height: 1.h, indent: 56.w, color: context.tokens.outlineSoft),
          _buildMenuItem(
            icon: Icons.help_outline,
            title: '帮助与反馈',
            color: context.tokens.primaryDeep,
            isDark: isDark,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HelpPage()),
              );
            },
          ),
          Divider(height: 1.h, indent: 56.w, color: context.tokens.outlineSoft),
          _buildMenuItem(
            icon: Icons.info_outline,
            title: '关于',
            color: context.tokens.primary,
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
          color: context.tokens.primary.withValues(alpha: isDark ? 0.2 : 0.1),
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Icon(
          isThemeDark ? Icons.dark_mode : Icons.light_mode,
          color: context.tokens.primary,
          size: 20.sp,
        ),
      ),
      title: Text(
        '深色模式',
        style: TextStyle(
          fontSize: 15.sp,
          fontWeight: FontWeight.w500,
          color: context.tokens.ink,
        ),
      ),
      trailing: Switch(
        value: isThemeDark,
        onChanged: (value) => themeProvider.toggleTheme(),
        activeColor: context.tokens.primary,
        activeTrackColor: context.tokens.primary.withValues(alpha: 0.4),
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
          color: context.tokens.ink,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 16.sp,
        color: context.tokens.inkSecondary,
      ),
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
    );
  }
}
