import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'dart:io';
import 'package:flutter/material.dart';
import '../../utils/example_guide.dart';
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
import '../../widgets/ui/ios_grouped_list.dart';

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
                  padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 6.h),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '我的',
                      style: TextStyle(
                        fontSize: 34.sp,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        height: 1.15,
                        color: context.tokens.ink,
                      ),
                    ),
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

                // 退出/登录：iOS 分组白行，居中文字（退出红、登录主色）。
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Material(
                    color: context.tokens.card,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      onTap: auth.isLoggedIn
                          ? () => _logout(context)
                          : () => context.go('/login'),
                      child: SizedBox(
                        height: 50.h,
                        child: Center(
                          child: Text(
                            auth.isLoggedIn ? '退出登录' : '登录并云端同步',
                            style: TextStyle(
                              fontSize: 17.sp,
                              color: auth.isLoggedIn
                                  ? context.tokens.error
                                  : context.tokens.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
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
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.cloud_upload,
              color: context.tokens.inkSecondary, size: 20.sp),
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
    // iOS 分组用户卡：白色分组卡靠底色差分层，无渐变无描边；
    // 名字 20 semibold，状态 13 次级纯文本，右侧灰 chevron。
    final avatarPresetId = _userProfile?.avatarPresetId;
    final avatarUrl = _userProfile?.avatarUrl;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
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
                _buildAvatarWidget(avatarUrl, avatarPresetId, 60.w),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.all(3.r),
                    decoration: BoxDecoration(
                      color: context.tokens.card,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.pencil,
                      size: 11.sp,
                      color: context.tokens.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 14.w),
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
                    fontWeight: FontWeight.w600,
                    color: context.tokens.ink,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  auth.isLoggedIn ? '已绑定 · 云端同步中' : '游客模式 · 只存在这台设备',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: context.tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_right,
              size: 15.sp, color: context.tokens.inkHint),
        ],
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
      padding: EdgeInsets.symmetric(vertical: 16.h),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          _buildStatItem(
              label: '我的攻略', value: '${guideProvider.guides.length}'),
          Container(
              width: 0.5, height: 36.h, color: context.tokens.outlineSoft),
          _buildStatItem(label: '去过的城市', value: '${footprint.cities}'),
          Container(
              width: 0.5, height: 36.h, color: context.tokens.outlineSoft),
          _buildStatItem(label: '旅行天数', value: '$totalDays'),
        ],
      ),
    );
  }

  Widget _buildStatItem({required String label, required String value}) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.w600,
              color: context.tokens.ink,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 13.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard(
      BuildContext context, ThemeProvider themeProvider, bool isDark) {
    final t = context.tokens;
    // muted 图标砖色板（iOS 设置式小砖，饱和度克制）。
    return IosGroupedCard(
      children: [
        IosListRow(
          icon: themeProvider.isDarkMode
              ? CupertinoIcons.moon_fill
              : CupertinoIcons.sun_max_fill,
          brickColor: context.tokens.brickIndigo,
          title: '深色模式',
          trailing: Switch(
            value: themeProvider.isDarkMode,
            onChanged: (value) => themeProvider.toggleTheme(),
          ),
        ),
        const IosRowDivider(),
        IosListRow(
          icon: CupertinoIcons.compass_fill,
          brickColor: context.tokens.brickTeal,
          title: '足迹与回忆',
          showChevron: true,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MemoryPage()),
            );
          },
        ),
        const IosRowDivider(),
        // 旧工具退幕后：不占首屏，需要时展开找。
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text('幕后工具 · 旧攻略功能都在这里',
              style: TextStyle(fontSize: 12, color: t.inkHint)),
        ),
        IosListRow(
          icon: CupertinoIcons.sparkles,
          brickColor: context.tokens.brickAmber,
          title: '生成示例行程',
          showChevron: true,
          onTap: () async {
            final provider = context.read<GuideProvider>();
            final auth = context.read<AuthProvider>();
            final created = await provider.createGuide(
                buildExampleGuide(ownerId: auth.userId ?? 'local-guest'));
            if (!context.mounted || created?.objectId == null) return;
            await provider.createCards(
                buildExampleCards(created!.objectId!, created.startDate));
            if (!context.mounted) return;
            AppToast.success(context, message: '示例行程已生成');
            context.push('/guide/${created.objectId}');
          },
        ),
        const IosRowDivider(),
        IosListRow(
          icon: CupertinoIcons.arrow_down_circle_fill,
          brickColor: context.tokens.brickBlue,
          title: '离线行程包',
          showChevron: true,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const OfflinePacksPage()),
            );
          },
        ),
        const IosRowDivider(),
        IosListRow(
          icon: CupertinoIcons.gear_solid,
          brickColor: context.tokens.brickGray,
          title: '设置',
          showChevron: true,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            );
          },
        ),
        const IosRowDivider(),
        IosListRow(
          icon: CupertinoIcons.question_circle_fill,
          brickColor: context.tokens.brickAmber,
          title: '帮助与反馈',
          showChevron: true,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HelpPage()),
            );
          },
        ),
        const IosRowDivider(),
        IosListRow(
          icon: CupertinoIcons.info_circle_fill,
          brickColor: t.inkHint,
          title: '关于',
          showChevron: true,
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
    );
  }
}
