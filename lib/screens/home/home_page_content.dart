import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/guide.dart';
import '../../models/card_item.dart';
import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../services/fragment_store.dart';
import '../../utils/example_guide.dart';
import '../../services/card_service.dart';
import '../../services/service_exception.dart';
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
  int _fragmentCount = 0;

  Future<void> _loadFragmentCount() async {
    final fragments = await FragmentStore().load();
    if (mounted) setState(() => _fragmentCount = fragments.length);
  }

  Future<void> _generateExample() async {
    final provider = context.read<GuideProvider>();
    final auth = context.read<AuthProvider>();
    final guide = buildExampleGuide(ownerId: auth.userId ?? 'local-guest');
    final created = await provider.createGuide(guide);
    if (!mounted || created?.objectId == null) {
      if (mounted) AppToast.error(context, message: '示例生成失败，请重试');
      return;
    }
    await provider.createCards(
        buildExampleCards(created!.objectId!, created.startDate));
    if (!mounted) return;
    AppToast.success(context, message: '示例行程已生成');
    context.push('/guide/${created.objectId}');
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadFragmentCount();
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
          _buildEntryCards(),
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
                    padding: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 110.h),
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
    // iOS 大标题层级：左对齐 34 粗体紧字距「旅记」替代 logo app bar，
    // 操作钮为玻璃圆钮，压在顶部景深层上。
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 10.h, 16.w, 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '攻略',
                  style: TextStyle(
                    fontSize: 34.sp,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    height: 1.15,
                    color: context.tokens.ink,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  '旅记 · 我的旅行攻略',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: context.tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          // 创建入口（无中央加号后移到大标题旁，tint 玻璃钮）
          GlassIconButton(
            icon: CupertinoIcons.plus,
            size: 40,
            tooltip: '新建攻略',
            onTap: () async {
              final guide = await CreateGuideDialog.show(context);
              if (guide == null || !context.mounted) return;
              final provider = context.read<GuideProvider>();
              final created = await provider.createGuide(guide);
              if (!context.mounted) return;
              if (created?.objectId != null) {
                AppToast.success(context, message: '攻略创建成功');
                context.push('/guide/${created!.objectId}');
              } else {
                AppToast.error(context, message: '创建失败，请重试');
              }
            },
          ),
          SizedBox(width: 10.w),
          GlassIconButton(
            icon: _searching ? CupertinoIcons.xmark : CupertinoIcons.search,
            size: 40,
            tooltip: '搜索',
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

  /// 双入口卡（对齐规格）：碎片收件箱带待整理计数 + 粘贴导入。
  Widget _buildEntryCards() {
    final t = context.tokens;
    Widget card({
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      int? badge,
    }) {
      return Expanded(
        child: Material(
          color: t.card,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
              child: Row(
                children: [
                  Container(
                    width: 36.w,
                    height: 36.w,
                    decoration: BoxDecoration(
                      color: t.buttonTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 19.sp, color: t.buttonForeground),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w600,
                                      color: t.ink)),
                            ),
                            if (badge != null && badge > 0) ...[
                              SizedBox(width: 6.w),
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 6.w, vertical: 1.h),
                                decoration: BoxDecoration(
                                  color: t.accent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text('$badge',
                                    style: TextStyle(
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white)),
                              ),
                            ],
                          ],
                        ),
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12.sp, color: t.inkSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 12.h),
      child: Row(
        children: [
          card(
            icon: CupertinoIcons.tray,
            title: '碎片收件箱',
            subtitle: _fragmentCount > 0 ? '$_fragmentCount 条待整理' : '随手记灵感',
            badge: _fragmentCount,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InboxPage()),
              );
              _loadFragmentCount();
            },
          ),
          SizedBox(width: 12.w),
          card(
            icon: CupertinoIcons.doc_text,
            title: '粘贴导入',
            subtitle: '笔记自动抽地点',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PasteImportPage()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLocalModeBanner(bool isDark) {
    // iOS 式提示卡：图标砖 + 主文案一行 + 副文案一行 + 右侧行动，
    // 不再一句话硬折行（旧版末字「步」孤行）；整卡可点去登录。
    // 大字体下副文案自然换行、行动文案收缩省略，不溢出。
    final t = context.tokens;
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 12.h),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go('/login'),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 56.h),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              child: Row(
                children: [
                  Container(
                    width: 32.w,
                    height: 32.w,
                    decoration: BoxDecoration(
                      color: t.buttonTint,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      CupertinoIcons.device_phone_portrait,
                      size: 18.sp,
                      color: t.buttonForeground,
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 标题行带行动，副文案独占整行不被行动挤折行。
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '游客模式',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w600,
                                  height: 1.25,
                                  color: t.ink,
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Text(
                              '登录',
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w600,
                                color: t.primary,
                              ),
                            ),
                            SizedBox(width: 2.w),
                            Icon(
                              CupertinoIcons.chevron_forward,
                              size: 14.sp,
                              color: t.inkHint,
                            ),
                          ],
                        ),
                        SizedBox(height: 1.h),
                        Text(
                          '攻略只存在这台设备，登录后云端同步',
                          style: TextStyle(
                            fontSize: 13.sp,
                            height: 1.3,
                            color: t.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(bool isDark) {
    // iOS 搜索字段：浅灰填充圆角 10，细线放大镜。
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 12.h),
      height: 40.h,
      decoration: BoxDecoration(
        color: context.tokens.backgroundAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        autofocus: true,
        onChanged: (value) => setState(() => _searchQuery = value),
        style: TextStyle(fontSize: 15.sp, color: context.tokens.ink),
        decoration: InputDecoration(
          icon: Padding(
            padding: EdgeInsets.only(left: 10.w),
            child: Icon(CupertinoIcons.search,
                size: 17.sp, color: context.tokens.inkSecondary),
          ),
          hintText: '搜索攻略标题或目的地',
          hintStyle:
              TextStyle(fontSize: 15.sp, color: context.tokens.inkSecondary),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 10.h),
        ),
      ),
    );
  }

  Widget _buildTabBar(bool isDark) {
    // iOS 分段控件：灰轨道 + 白色滑块（深色深灰轨道 + 浅灰滑块），
    // 选中只加粗着墨，不用青绿填充。
    final t = context.tokens;
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 4.h),
      padding: EdgeInsets.all(2.r),
      decoration: BoxDecoration(
        color: t.backgroundAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: TabBar(
        controller: _tabController,
        onTap: (index) => setState(() {}),
        labelColor: t.ink,
        unselectedLabelColor: t.inkSecondary,
        labelStyle: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
        unselectedLabelStyle:
            TextStyle(fontSize: 13.sp, fontWeight: FontWeight.normal),
        indicator: BoxDecoration(
          color: t.isDark ? t.cardAlt : t.card,
          borderRadius: BorderRadius.circular(8),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelPadding: EdgeInsets.zero,
        tabs: _tabs.map((tab) => Tab(height: 30.h, text: tab)).toList(),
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
            Icon(CupertinoIcons.cloud,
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
              icon: const Icon(CupertinoIcons.arrow_clockwise),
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
            Icon(
              CupertinoIcons.line_horizontal_3_decrease_circle,
              size: 44.sp,
              color: context.tokens.inkHint,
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
          const RouteMotif(width: 180, height: 48),
          SizedBox(height: 20.h),
          Icon(
            CupertinoIcons.map,
            size: 52.sp,
            color: context.tokens.inkHint,
          ),
          SizedBox(height: 24.h),
          Text(
            '还没有攻略',
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.w600,
              color: context.tokens.ink,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            provider.isLocalMode
                ? '游客模式也能创建，攻略只存在这台设备；\n也可以粘贴导入笔记，或先看看示例'
                : '点击下方按钮创建您的第一个旅行攻略，\n或粘贴导入笔记，或先看看示例',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 28.h),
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
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.plus,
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
          SizedBox(height: 14.h),
          OutlinedButton.icon(
            onPressed: _generateExample,
            icon: const Icon(CupertinoIcons.sparkles, size: 17),
            label: const Text('生成示例行程，先看看长什么样'),
            style: OutlinedButton.styleFrom(
                minimumSize: Size(0, 44.h)),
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
          SizedBox(width: 14.w),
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
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w600,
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
                      CupertinoIcons.calendar,
                      size: 13.sp,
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
                          fontSize: 13.sp,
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
                      CupertinoIcons.placemark,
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
              CupertinoIcons.ellipsis,
              size: 20.sp,
              color: context.tokens.inkHint,
            ),
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(CupertinoIcons.pencil, size: 20),
                    SizedBox(width: 8),
                    Text('编辑'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(CupertinoIcons.trash,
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
        width: 64.w,
        height: 64.w,
        decoration: BoxDecoration(
          gradient: preset.gradient,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          preset.icon,
          color: Colors.white.withValues(alpha: 0.8),
          size: 28.sp,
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
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            File(widget.guide.coverImageUrl!),
            width: 64.w,
            height: 64.w,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildDefaultThumbnail(),
          ),
        );
      }

      // 网络图片
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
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
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        CupertinoIcons.placemark_fill,
        color: context.tokens.buttonForeground,
        size: 28.sp,
      ),
    );
  }
}
