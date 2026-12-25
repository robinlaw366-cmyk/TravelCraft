import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../widgets/common/create_guide_dialog.dart';
import '../../widgets/ui/glass_surface.dart';
import '../guide/paste_import_page.dart';
import '../../widgets/common/app_toast.dart';
import '../home/home_page_content.dart';
import '../profile/profile_page_content.dart';
import '../../theme/app_tokens.dart';

/// 主页面 - 悬浮玻璃胶囊底栏（iOS 形态）
///
/// - 首页 / 我的两个 Tab，选中只着色 + 极淡胶囊；
/// - 中央创建钮融入胶囊高度（小圆玻璃钮），不再大凸起；
/// - 胶囊左右内缩、底部悬空，内容滚动从其下透出。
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
      builder: (context) => GlassDialog(
        title: Row(
          children: [
            Icon(CupertinoIcons.info_circle, color: context.tokens.primary),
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
    HapticFeedback.lightImpact();
    setState(() => _currentIndex = index);
  }

  void _onCreateTap() async {
    HapticFeedback.mediumImpact();
    final choice = await showGlassModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(CupertinoIcons.plus_circle),
              title: const Text('新建攻略'),
              subtitle: const Text('手动填写标题、目的地和日期'),
              onTap: () => Navigator.of(sheetContext).pop('create'),
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.doc_on_clipboard),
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
    // 悬浮玻璃胶囊：左右内缩 20、底部悬空（贴合安全区），全圆角；
    // 与中央创建钮同属一个 BackdropGroup，共享一次 backdrop 采样。
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return BackdropGroup(
      child: Container(
        height: 64.h,
        margin: EdgeInsets.fromLTRB(
            20.w, 0, 20.w, bottomInset > 0 ? bottomInset + 2 : 14.h),
        child: Stack(
          children: [
            GlassNavBar(
              height: 64.h,
              centerGapWidth: 56.w,
              currentIndex: _currentIndex,
              onTap: _onTabChanged,
              tabs: const [
                GlassNavTab(
                  icon: CupertinoIcons.map,
                  activeIcon: CupertinoIcons.map_fill,
                  label: '首页',
                ),
                GlassNavTab(
                  icon: CupertinoIcons.person,
                  activeIcon: CupertinoIcons.person_fill,
                  label: '我的',
                ),
              ],
            ),
            Positioned.fill(
              child: Center(child: _buildCreateButton()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateButton() {
    return _CreateButton(onTap: _onCreateTap);
  }
}

/// 中央创建钮：视觉 36 圆（与胶囊内 25 图标协调，不再 48 大圆抢眼），
/// 命中区 48×48（≥44），按压缩小 + tint 加深作反馈，尊重 reduce motion。
class _CreateButton extends StatefulWidget {
  const _CreateButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_CreateButton> createState() => _CreateButtonState();
}

class _CreateButtonState extends State<_CreateButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: '新建攻略',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: SizedBox(
          width: 48.w,
          height: 48.w,
          child: Center(
            child: AnimatedScale(
              scale: _pressed && !disableAnimations ? 0.9 : 1,
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              child: AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 120),
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  color: _pressed ? t.buttonTintStrong : t.buttonTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.plus,
                  color: t.buttonForeground,
                  size: 19.sp,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
