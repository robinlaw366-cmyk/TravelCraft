import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../widgets/ui/glass_surface.dart';
import '../journal/journal_screens.dart';
import '../profile/profile_page_content.dart';
import '../../theme/app_tokens.dart';

/// 主页面 - 悬浮玻璃胶囊底栏（iOS 形态）
///
/// - 攻略 / 足迹 / 我的三个 Tab（双端对齐规格），选中只着色 + 极淡胶囊；
/// - 无中央加号（用户反馈突兀，双端一致去掉），创建入口在攻略页大标题旁；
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
  // 手账本重做：手账本 / 素材 / 我的。工具功能退幕后，旧页面保留路由可达。
  final List<Widget> _pages = [
    const BookshelfPage(),
    const MaterialsPage(),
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
    // 材质由 adaptive_liquid_glass 绘制（见 glass_surface.dart）。
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      height: 64.h,
      margin: EdgeInsets.fromLTRB(
          20.w, 0, 20.w, bottomInset > 0 ? bottomInset + 2 : 14.h),
      child: Stack(
        children: [
          GlassNavBar(
            height: 64.h,
            centerGapWidth: 0, // 无中央加号（用户反馈突兀，双端一致去掉）
            currentIndex: _currentIndex,
            onTap: _onTabChanged,
            tabs: const [
              GlassNavTab(
                icon: CupertinoIcons.book,
                activeIcon: CupertinoIcons.book_fill,
                label: '手账本',
              ),
              GlassNavTab(
                icon: CupertinoIcons.square_stack_3d_up,
                activeIcon: CupertinoIcons.square_stack_3d_up_fill,
                label: '素材',
              ),
              GlassNavTab(
                icon: CupertinoIcons.person,
                activeIcon: CupertinoIcons.person_fill,
                label: '我的',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
