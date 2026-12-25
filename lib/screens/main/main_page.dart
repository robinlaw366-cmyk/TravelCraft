import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../widgets/ui/glass_surface.dart';
import '../journal/journal_screens.dart';
import '../profile/profile_page_content.dart';

/// 主页面 - 悬浮玻璃胶囊底栏（iOS 形态）
///
/// - 手账本 / 素材 / 我的三个 Tab，选中只着色 + 极淡胶囊；
/// - 无中央加号，创建入口在书架大标题旁；
/// - 胶囊左右内缩、底部悬空，内容滚动从其下透出。
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;

  // 页面缓存，避免重复构建
  // 手账本 / 素材 / 我的。旧版工具已整体删除，只留手账核心。
  final List<Widget> _pages = [
    const BookshelfPage(),
    const MaterialsPage(),
    const ProfilePageContent(),
  ];

  void _onTabChanged(int index) {
    HapticFeedback.lightImpact();
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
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
