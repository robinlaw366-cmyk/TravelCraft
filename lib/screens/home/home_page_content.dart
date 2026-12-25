import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/guide.dart';
import '../../models/card_item.dart';
import '../../providers/guide_provider.dart';
import '../../services/card_service.dart';
import '../../services/service_exception.dart';
import '../../theme/design_tokens.dart';
import 'inbox_page.dart';
import '../../utils/app_date_utils.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/modern_card.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/create_guide_dialog.dart';
import '../../widgets/common/edit_guide_dialog.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../config/preset_assets.dart';
import '../guide/paste_import_page.dart';
import 'dart:io';
import '../../theme/app_tokens.dart';
import '../../widgets/ui/map_ambience_background.dart';
import '../../widgets/ui/glass_surface.dart';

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
  bool _searching = false;
  String _searchQuery = '';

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
    var result = guides;

    if (tabIndex != 0) {
      final statusMap = {
        1: 'ongoing',
        2: 'upcoming',
        3: 'completed',
      };
      final targetStatus = statusMap[tabIndex];
      result = result.where((g) => g.status == targetStatus).toList();
    }

    final query = _searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      result = result
          .where((g) =>
              g.title.toLowerCase().contains(query) ||
              g.destination.toLowerCase().contains(query))
          .toList();
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: Column(
        children: [
          // 自定义 AppBar
          _buildAppBar(context, isDark),
          if (context.watch<GuideProvider>().isLocalMode)
            _buildLocalModeBanner(isDark),
          if (_searching) _buildSearchBar(isDark),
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

                if (provider.guides.isEmpty && provider.errorMessage != null) {
                  return _buildErrorState(context, provider);
                }

                if (filteredGuides.isEmpty) {
                  return _buildEmptyState(context, provider, isDark);
                }

                return RefreshIndicator(
                  onRefresh: () => provider.loadGuides(refresh: true),
                  color: context.tokens.primary,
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
              color: context.tokens.buttonTintStrong,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              boxShadow: [
                BoxShadow(
                  color: context.tokens.primary.withValues(alpha: 0.13),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                  spreadRadius: -6,
                ),
              ],
            ),
            child: Icon(
              Icons.flight_takeoff_rounded,
              color: context.tokens.buttonForeground,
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
                    color: context.tokens.ink,
                  ),
                ),
                Text(
                  '我的旅行攻略',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: context.tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          // 碎片收件箱
          _buildIconButton(
            icon: Icons.inbox_outlined,
            isDark: isDark,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InboxPage()),
              );
            },
          ),
          SizedBox(width: 8.w),
          // 粘贴导入
          _buildIconButton(
            icon: Icons.content_paste_rounded,
            isDark: isDark,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PasteImportPage()),
              );
            },
          ),
          SizedBox(width: 8.w),
          // 搜索按钮
          _buildIconButton(
            icon: _searching ? Icons.close_rounded : Icons.search_rounded,
            isDark: isDark,
            onTap: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) _searchQuery = '';
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLocalModeBanner(bool isDark) {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: context.tokens.primaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(color: context.tokens.outlineSoft),
      ),
      child: Row(
        children: [
          Icon(Icons.phone_android_rounded,
              size: 16.sp, color: context.tokens.primary),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              '游客模式：攻略只存在这台设备，登录后可云端同步',
              style: TextStyle(
                fontSize: 12.sp,
                color: context.tokens.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(bool isDark) {
    // 搜索框属导航层：玻璃胶囊（plain 底图预设）。
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(999),
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        child: TextField(
          autofocus: true,
          onChanged: (value) => setState(() => _searchQuery = value),
          style: TextStyle(
            fontSize: 14.sp,
            color: context.tokens.ink,
          ),
          decoration: InputDecoration(
            icon: Icon(Icons.search_rounded,
                size: 20.sp, color: context.tokens.inkSecondary),
            hintText: '搜索攻略标题或目的地',
            hintStyle:
                TextStyle(fontSize: 14.sp, color: context.tokens.inkSecondary),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar(bool isDark) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.tokens.outlineSoft),
      ),
      child: TabBar(
        controller: _tabController,
        onTap: (index) => setState(() {}),
        labelColor: context.tokens.buttonForeground,
        unselectedLabelColor: context.tokens.inkSecondary,
        labelStyle: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w500,
        ),
        indicator: BoxDecoration(
          color: context.tokens.buttonTintStrong,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: context.tokens.primary.withValues(alpha: 0.13),
              blurRadius: 20,
              offset: const Offset(0, 2),
              spreadRadius: -6,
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
          color: context.tokens.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.tokens.outlineSoft),
        ),
        child: Icon(icon, size: 22.sp, color: context.tokens.ink),
      ),
    );
  }

  Widget _buildLoadingList() {
    return const ModernSkeletonList(itemCount: 3);
  }

  /// 加载失败（区别于「还没有攻略」）：说明原因并给重试入口。
  Widget _buildErrorState(BuildContext context, GuideProvider provider) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const RouteMotif(),
            SizedBox(height: 16.h),
            Icon(Icons.cloud_off_outlined,
                size: 44.sp, color: context.tokens.inkHint),
            SizedBox(height: 12.h),
            Text(
              provider.errorMessage ?? '加载失败',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15.sp, color: context.tokens.ink),
            ),
            SizedBox(height: 8.h),
            Text(
              provider.isLocalMode
                  ? '本地数据读取出了问题，重启 app 再试试'
                  : '检查网络后重试，游客模式下的数据不受影响',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13.sp, color: context.tokens.inkSecondary),
            ),
            SizedBox(height: 20.h),
            FilledButton.icon(
              onPressed: () => provider.loadGuides(refresh: true),
              icon: const Icon(Icons.refresh),
              label: const Text('重新加载'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
      BuildContext context, GuideProvider provider, bool isDark) {
    // 如果有攻略但当前 Tab 为空
    if (provider.guides.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const RouteMotif(),
            SizedBox(height: 16.h),
            Container(
              width: 100.w,
              height: 100.w,
              decoration: BoxDecoration(
                color: context.tokens.primary
                    .withValues(alpha: isDark ? 0.2 : 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.filter_alt_outlined,
                size: 48.sp,
                color: context.tokens.primary,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              _searchQuery.trim().isNotEmpty
                  ? '没有找到「${_searchQuery.trim()}」相关攻略'
                  : '当前分类暂无攻略',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
                color: context.tokens.ink,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              _searchQuery.trim().isNotEmpty ? '换个关键词试试' : '试试其他分类吧',
              style: TextStyle(
                fontSize: 14.sp,
                color: context.tokens.inkSecondary,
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
          const RouteMotif(width: 200, height: 52),
          SizedBox(height: 20.h),
          Container(
            width: 120.w,
            height: 120.w,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  context.tokens.primary.withValues(alpha: 0.2),
                  context.tokens.primaryDeep.withValues(alpha: 0.2),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.map_outlined,
              size: 60.sp,
              color: context.tokens.primary,
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            '还没有攻略',
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: context.tokens.ink,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            provider.isLocalMode
                ? '游客模式也能创建，攻略只存在这台设备；\n也可以点右上角粘贴导入笔记'
                : '点击下方按钮创建您的第一个旅行攻略，\n或点右上角粘贴导入笔记',
            style: TextStyle(
              fontSize: 14.sp,
              color: context.tokens.inkSecondary,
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
                color: context.tokens.buttonTintStrong,
                borderRadius: BorderRadius.circular(24.r),
                boxShadow: [
                  BoxShadow(
                    color: context.tokens.primary.withValues(alpha: 0.13),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                    spreadRadius: -6,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded,
                      color: context.tokens.buttonForeground, size: 20.sp),
                  SizedBox(width: 8.w),
                  Text(
                    '创建攻略',
                    style: TextStyle(
                      color: context.tokens.buttonForeground,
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
        try {
          cards = await CardService().getCardsByGuideId(widget.guide.objectId!);
        } catch (e) {
          if (mounted) {
            AppToast.error(context,
                message: serviceErrorMessage(e, '加载行程卡片失败'));
          }
          return;
        }
      }

      if (!mounted) return;

      final updatedGuide =
          await EditGuideDialog.show(context, guide, cards: cards);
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
        confirmColor: context.tokens.error,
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
    return ModernCard(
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
                    color: context.tokens.ink,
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
                      color: context.tokens.inkSecondary,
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
                          color: context.tokens.inkSecondary,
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
                      color: context.tokens.inkSecondary,
                    ),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        widget.guide.destination ?? '未知目的地',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: context.tokens.inkSecondary,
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
              color: context.tokens.inkSecondary,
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
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline,
                        color: context.tokens.error, size: 20),
                    SizedBox(width: 8),
                    Text('删除', style: TextStyle(color: context.tokens.error)),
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
              color: preset.gradientColors.first.withValues(alpha: 0.13),
              blurRadius: 20,
              offset: const Offset(0, 3),
              spreadRadius: -6,
            ),
          ],
        ),
        child: Icon(
          preset.icon,
          color: Colors.white.withValues(alpha: 0.8),
          size: 32.sp,
        ),
      );
    }

    // 如果有自定义封面URL
    if (widget.guide.coverImageUrl != null &&
        widget.guide.coverImageUrl!.isNotEmpty) {
      // 检查是否是本地文件
      if (widget.guide.coverImageUrl!.startsWith('/') ||
          widget.guide.coverImageUrl!.startsWith('file://')) {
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
        color: context.tokens.buttonTintStrong,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        boxShadow: [
          BoxShadow(
            color: context.tokens.primary.withValues(alpha: 0.13),
            blurRadius: 20,
            offset: const Offset(0, 3),
            spreadRadius: -6,
          ),
        ],
      ),
      child: Icon(
        Icons.place_rounded,
        color: context.tokens.buttonForeground,
        size: 32.sp,
      ),
    );
  }
}
