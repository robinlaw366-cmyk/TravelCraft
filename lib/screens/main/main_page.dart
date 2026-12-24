import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common/create_guide_dialog.dart';
import '../../widgets/ui/glass_surface.dart';
import '../guide/paste_import_page.dart';
import '../../widgets/common/app_toast.dart';
import '../home/home_page_content.dart';
import '../profile/profile_page_content.dart';
import '../../theme/app_tokens.dart';

/// 主页面 - 带底部导航栏
///
/// 包含三个 Tab:
/// - 首页: 攻略列表
/// - 创建: 中间凸起按钮，快速创建攻略
/// - 我的: 个人中心
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;
  bool _tokenExpiredDialogShown = false;

  // 页面缓存，避免重复构建
  final List<Widget> _pages = [
    const HomePageContent(),
    const ProfilePageContent(),
  ];

  @override
  void initState() {
    super.initState();
    // 加载攻略数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final provider = context.read<GuideProvider>();
      // 未登录（含游客）走本地数据通道，与云端隔离。
      provider.setLocalMode(!auth.isLoggedIn);
      provider.loadGuides(refresh: true);
    });
  }

  /// 检查 Token 过期状态
  void _checkTokenExpired(AuthProvider authProvider) {
    // 如果 errorMessage 包含"过期"且未显示过对话框
    if (authProvider.errorMessage?.contains('过期') == true &&
        !_tokenExpiredDialogShown &&
        !authProvider.isLoggedIn &&
        !authProvider.isGuest) {
      _tokenExpiredDialogShown = true;
      _showTokenExpiredDialog();
    }
  }

  /// 显示 Token 过期对话框
  void _showTokenExpiredDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        title: Row(
          children: [
            Icon(Icons.info_outline, color: context.tokens.primary),
            SizedBox(width: 8.w),
            const Text('登录已过期'),
          ],
        ),
        content: const Text('您的登录状态已过期，请重新登录以继续使用。'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _tokenExpiredDialogShown = false;
              context.go('/login');
            },
            child: Text(
              '重新登录',
              style: TextStyle(color: context.tokens.primary),
            ),
          ),
        ],
      ),
    );
  }

  void _onTabChanged(int index) {
    if (index == 1) return; // 中间按钮不切换 Tab
    // 触觉反馈
    HapticFeedback.lightImpact();
    setState(() {
      // 映射: 首页=0, 我的(显示index=2)=1
      _currentIndex = index == 0 ? 0 : 1;
    });
  }

  void _onCreateTap() async {
    HapticFeedback.mediumImpact();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_circle_outline_rounded),
              title: const Text('新建攻略'),
              subtitle: const Text('手动填写标题、目的地和日期'),
              onTap: () => Navigator.of(sheetContext).pop('create'),
            ),
            ListTile(
              leading: const Icon(Icons.content_paste_rounded),
              title: const Text('粘贴导入'),
              subtitle: const Text('把笔记或聊天记录粘贴进来，自动抽地点'),
              onTap: () => Navigator.of(sheetContext).pop('paste'),
            ),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'paste') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PasteImportPage()),
      );
      return;
    }
    final guide = await CreateGuideDialog.show(context);
    if (guide != null && mounted) {
      final provider = context.read<GuideProvider>();
      final createdGuide = await provider.createGuide(guide);
      if (createdGuide != null && mounted) {
        AppToast.success(context, message: '攻略创建成功');
        // 创建成功后跳转到详情页，方便用户立即添加行程
        context.push('/guide/${createdGuide.objectId}');
      } else if (mounted) {
        AppToast.error(context, message: '创建失败，请重试');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 监听 AuthProvider 变化
    final authProvider = context.watch<AuthProvider>();
    _checkTokenExpired(authProvider);

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      extendBody: true, // 允许内容延伸到底部导航下方
      bottomNavigationBar: _buildGlassNavigationBar(),
    );
  }

  Widget _buildGlassNavigationBar() {
    // 液态玻璃悬浮底栏：导航层专用，档位在设置页可切换。
    return Container(
      height: 80.h,
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GlassSurface(
            borderRadius: BorderRadius.circular(28.r),
            child: SizedBox(
              height: 80.h,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildTabItem(
                    icon: Icons.map_outlined,
                    activeIcon: Icons.map,
                    label: '首页',
                    index: 0,
                  ),
                  SizedBox(width: 80.w),
                  _buildTabItem(
                    icon: Icons.person_outline,
                    activeIcon: Icons.person,
                    label: '我的',
                    index: 2,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: -20.h,
            left: 0,
            right: 0,
            child: Center(child: _buildCreateButton()),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateButton() {
    return Semantics(
      button: true,
      label: '新建攻略',
      child: GestureDetector(
        onTap: _onCreateTap,
        child: Container(
          width: 56.w,
          height: 56.w,
          decoration: BoxDecoration(
            gradient: context.tokens.primaryGradient,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: context.tokens.primary.withValues(alpha: 0.4),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.add_rounded,
            color: Colors.white,
            size: 32.sp,
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int index,
  }) {
    // 映射显示索引到实际索引: 首页(0)->0, 我的(2)->1
    final actualIndex = index == 0 ? 0 : 1;
    final isSelected = _currentIndex == actualIndex;
    final color =
        isSelected ? context.tokens.primary : context.tokens.inkSecondary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onTabChanged(index),
        child: Container(
          width: 80.w,
          padding: EdgeInsets.symmetric(vertical: 8.h),
          margin: EdgeInsets.symmetric(vertical: 10.h),
          decoration: BoxDecoration(
            color: isSelected
                ? context.tokens.primaryContainer.withValues(alpha: 0.75)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  isSelected ? activeIcon : icon,
                  key: ValueKey(isSelected),
                  color: color,
                  size: 24.sp,
                ),
              ),
              SizedBox(height: 4.h),
              // 标签
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: isSelected ? 12.sp : 11.sp,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: color,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
