import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/guide.dart';
import '../../models/card_item.dart';
import '../../providers/guide_provider.dart';
import '../../services/card_service.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/modern_card.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/create_guide_dialog.dart';
import '../../widgets/common/edit_guide_dialog.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../config/preset_assets.dart';
import 'dart:io';

/// 首页内容 (不含 Scaffold，用于嵌入 MainPage)
class HomePageContent extends StatefulWidget {
  const HomePageContent({super.key});

  @override
  State<HomePageContent> createState() => _HomePageContentState();
}

class _HomePageContentState extends State<HomePageContent>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _tabs = ['全部', '进行中', '即将开始', '已完成'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<dynamic> _filterGuides(List<dynamic> guides, int tabIndex) {
    if (tabIndex == 0) return guides;

    final statusMap = {
      1: 'ongoing',
      2: 'upcoming',
      3: 'completed',
    };

    final targetStatus = statusMap[tabIndex];
    return guides.where((g) => g.status == targetStatus).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
              : [
                  DesignTokens.forestGreen.withValues(alpha: 0.08),
                  Colors.white,
                ],
          stops: const [0.0, 0.3],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // 自定义 AppBar
            _buildAppBar(context, isDark),
            // Tab 栏
            _buildTabBar(isDark),
            // 内容区域
            Expanded(
              child: Consumer<GuideProvider>(
                builder: (context, provider, child) {
                  if (provider.isLoading && provider.guides.isEmpty) {
                    return _buildLoadingList();
                  }

                  final filteredGuides = _filterGuides(
                    provider.guides,
                    _tabController.index,
                  );

                  if (filteredGuides.isEmpty) {
                    return _buildEmptyState(context, provider, isDark);
                  }

                  return RefreshIndicator(
                    onRefresh: () => provider.loadGuides(refresh: true),
                    color: DesignTokens.forestGreen,
                    child: ListView.builder(
                      padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 100.h),
                      itemCount: filteredGuides.length,
                      cacheExtent: 500,
                      itemBuilder: (context, index) {
                        final guide = filteredGuides[index];
                        return RepaintBoundary(
                          key: ValueKey(guide.objectId),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: Duration(
                              milliseconds: 300 + (index * 50).clamp(0, 200),
                            ),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 20 * (1 - value)),
                                  child: child,
                                ),
                              );
                            },
                            child: _GuideCard(guide: guide),
                          ),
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
    );
  }

  Widget _buildAppBar(BuildContext context, bool isDark) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: [
          // Logo
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              gradient: DesignTokens.primaryGradient,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              boxShadow: [
                BoxShadow(
                  color: DesignTokens.forestGreen.withValues(alpha: 0.3),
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
          SizedBox(width: 12.w),
          // 标题
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TravelCraft',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : DesignTokens.textPrimary,
                  ),
                ),
                Text(
                  '我的旅行攻略',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: isDark ? Colors.white70 : DesignTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // 搜索按钮
          _buildIconButton(
            icon: Icons.search_rounded,
            isDark: isDark,
            onTap: () {
              AppToast.show(context, message: '搜索功能开发中');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(bool isDark) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : const Color(0xFFF5F7F5),
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: TabBar(
        controller: _tabController,
        onTap: (index) => setState(() {}),
        labelColor: Colors.white,
        unselectedLabelColor: isDark ? Colors.white60 : DesignTokens.textSecondary,
        labelStyle: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w500,
        ),
        indicator: BoxDecoration(
          gradient: DesignTokens.primaryGradient,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
          boxShadow: [
            BoxShadow(
              color: DesignTokens.forestGreen.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: EdgeInsets.all(4.r),
        dividerColor: Colors.transparent,
        tabs: _tabs.map((tab) => Tab(text: tab)).toList(),
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44.w,
        height: 44.w,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFF5F7F5),
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        child: Icon(icon, size: 22.sp, color: isDark ? Colors.white : DesignTokens.textPrimary),
      ),
    );
  }

  Widget _buildLoadingList() {
    return const ModernSkeletonList(itemCount: 3);
  }

  Widget _buildEmptyState(BuildContext context, GuideProvider provider, bool isDark) {
    // 如果有攻略但当前 Tab 为空
    if (provider.guides.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100.w,
              height: 100.w,
              decoration: BoxDecoration(
                color: DesignTokens.forestGreen.withValues(alpha: isDark ? 0.2 : 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.filter_alt_outlined,
                size: 48.sp,
                color: DesignTokens.forestGreen,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              '当前分类暂无攻略',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : DesignTokens.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '试试其他分类吧',
              style: TextStyle(
                fontSize: 14.sp,
                color: isDark ? Colors.white60 : DesignTokens.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    // 完全没有攻略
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
                  DesignTokens.forestGreen.withValues(alpha: 0.2),
                  DesignTokens.leafGreen.withValues(alpha: 0.2),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.map_outlined,
              size: 60.sp,
              color: DesignTokens.forestGreen,
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            '还没有攻略',
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : DesignTokens.textPrimary,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '点击下方按钮创建您的第一个旅行攻略',
            style: TextStyle(
              fontSize: 14.sp,
              color: isDark ? Colors.white60 : DesignTokens.textSecondary,
            ),
          ),
          SizedBox(height: 32.h),
          GestureDetector(
            onTap: () async {
              final guide = await CreateGuideDialog.show(context);
              if (guide != null && context.mounted) {
                final provider = context.read<GuideProvider>();
                final createdGuide = await provider.createGuide(guide);
                if (createdGuide != null && context.mounted) {
                  AppToast.success(context, message: '攻略创建成功');
                  // 创建成功后跳转到详情页
                  context.push('/guide/${createdGuide.objectId}');
                } else if (context.mounted) {
                  AppToast.error(context, message: '创建失败，请重试');
                }
              }
            },
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              decoration: BoxDecoration(
                gradient: DesignTokens.primaryGradient,
                borderRadius: BorderRadius.circular(24.r),
                boxShadow: [
                  BoxShadow(
                    color: DesignTokens.forestGreen.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: Colors.white, size: 20.sp),
                  SizedBox(width: 8.w),
                  Text(
                    '创建攻略',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 攻略卡片组件 - 现代新拟态风格
class _GuideCard extends StatefulWidget {
  final dynamic guide;

  const _GuideCard({required this.guide});

  @override
  State<_GuideCard> createState() => _GuideCardState();
}

class _GuideCardState extends State<_GuideCard> {
  bool _isPressed = false;

  void _handleMenuAction(String value) async {
    if (value == 'edit') {
      final guide = Guide(
        objectId: widget.guide.objectId,
        title: widget.guide.title,
        destination: widget.guide.destination,
        startDate: widget.guide.startDate,
        endDate: widget.guide.endDate,
        ownerId: widget.guide.ownerId,
        coverImageUrl: widget.guide.coverImageUrl,
        coverPresetId: widget.guide.coverPresetId,
        createdAt: widget.guide.createdAt,
        updatedAt: widget.guide.updatedAt,
      );

      // 加载该攻略关联的行程卡片，用于日期范围验证
      List<CardItem> cards = [];
      if (widget.guide.objectId != null) {
        cards = await CardService().getCardsByGuideId(widget.guide.objectId!);
      }

      if (!mounted) return;

      final updatedGuide = await EditGuideDialog.show(context, guide, cards: cards);
      if (updatedGuide != null && mounted) {
        final provider = context.read<GuideProvider>();
        final success = await provider.updateGuide(updatedGuide);
        if (success && mounted) {
          AppToast.success(context, message: '攻略已更新');
        } else if (mounted) {
          AppToast.error(context, message: '更新失败');
        }
      }
    } else if (value == 'delete') {
      final confirmed = await ConfirmDialog.show(
        context,
        title: '删除攻略',
        content: '确定要删除这个攻略吗？关联的行程安排也会一并删除，此操作不可恢复。',
        confirmText: '删除',
        confirmColor: Colors.red,
      );

      if (confirmed == true && mounted) {
        final provider = context.read<GuideProvider>();
        final success = await provider.deleteGuide(widget.guide.objectId);
        if (success && mounted) {
          AppToast.success(context, message: '攻略已删除');
        } else if (mounted) {
          AppToast.error(context, message: '删除失败');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ModernCard(
      isPressed: _isPressed,
      onTap: () => context.push('/guide/${widget.guide.objectId}'),
      child: Row(
        children: [
          // 图片或渐变背景
          _buildCoverThumbnail(),
          SizedBox(width: 16.w),
          // 信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 标题行
                Text(
                  widget.guide.title ?? '未命名攻略',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : DesignTokens.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 6.h),
                // 日期范围行（优先显示）
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 12.sp,
                      color: isDark ? Colors.white54 : DesignTokens.textSecondary,
                    ),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        AppDateUtils.formatDateRangeShort(
                          widget.guide.startDate,
                          widget.guide.endDate,
                        ),
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: isDark ? Colors.white54 : DesignTokens.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                // 目的地 + 天数行
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 14.sp,
                      color: isDark ? Colors.white54 : DesignTokens.textSecondary,
                    ),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        widget.guide.destination ?? '未知目的地',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: isDark ? Colors.white54 : DesignTokens.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    ModernBadge(text: '${widget.guide.days}天'),
                  ],
                ),
              ],
            ),
          ),
          // 更多菜单
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              size: 22.sp,
              color: isDark ? Colors.white54 : DesignTokens.textSecondary,
            ),
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 20),
                    SizedBox(width: 8),
                    Text('编辑'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: Colors.red, size: 20),
                    SizedBox(width: 8),
                    Text('删除', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建封面缩略图
  Widget _buildCoverThumbnail() {
    // 如果有预设封面
    if (widget.guide.coverPresetId != null) {
      final preset = PresetAssets.defaultCovers.firstWhere(
        (c) => c.id == widget.guide.coverPresetId,
        orElse: () => PresetAssets.defaultCovers.first,
      );
      return Container(
        width: 72.w,
        height: 72.w,
        decoration: BoxDecoration(
          gradient: preset.gradient,
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          boxShadow: [
            BoxShadow(
              color: preset.gradientColors.first.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(
          preset.icon,
          color: Colors.white.withOpacity(0.8),
          size: 32.sp,
        ),
      );
    }

    // 如果有自定义封面URL
    if (widget.guide.coverImageUrl != null && widget.guide.coverImageUrl!.isNotEmpty) {
      // 检查是否是本地文件
      if (widget.guide.coverImageUrl!.startsWith('/') || widget.guide.coverImageUrl!.startsWith('file://')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          child: Image.file(
            File(widget.guide.coverImageUrl!),
            width: 72.w,
            height: 72.w,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildDefaultThumbnail(),
          ),
        );
      }

      // 网络图片
      return ClipRRect(
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        child: Image.network(
          widget.guide.coverImageUrl!,
          width: 72.w,
          height: 72.w,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildDefaultThumbnail(),
        ),
      );
    }

    // 默认封面
    return _buildDefaultThumbnail();
  }

  /// 构建默认缩略图
  Widget _buildDefaultThumbnail() {
    return Container(
      width: 72.w,
      height: 72.w,
      decoration: BoxDecoration(
        gradient: DesignTokens.primaryGradient,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        boxShadow: [
          BoxShadow(
            color: DesignTokens.forestGreen.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        Icons.place_rounded,
        color: Colors.white,
        size: 32.sp,
      ),
    );
  }
}