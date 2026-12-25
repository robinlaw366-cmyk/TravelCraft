import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../providers/guide_provider.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/ui_v2/feature/winding_timeline/winding_timeline.dart';
import '../../widgets/map_widget.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/add_card_dialog.dart';
import '../../widgets/common/edit_guide_dialog.dart';
import '../../widgets/common/transport_dialog.dart';
import '../../widgets/guide/trip_health_panel.dart';
import '../../widgets/ui/glass_surface.dart';
import '../../utils/card_order.dart';
import '../../utils/memory_stats.dart';
import '../../utils/route_optimizer.dart';
import '../../services/weather_service.dart';
import '../../widgets/guide/route_optimize_dialog.dart';
import '../../widgets/guide/weather_strip.dart';
import '../../widgets/ui/map_ambience_background.dart';
import '../../utils/budget.dart';
import '../../utils/offline_pack.dart';
import '../../services/offline_pack_store.dart';
import 'today_copilot_page.dart';
import 'aa_page.dart';
import '../../widgets/guide/share_image_card.dart';
import '../../theme/app_tokens.dart';

class GuideDetailPage extends StatefulWidget {
  final String guideId;

  /// 测试/截图注入假天气服务；null 走真实 Open-Meteo。
  final WeatherService? weatherService;

  const GuideDetailPage(
      {super.key, required this.guideId, this.weatherService});

  @override
  State<GuideDetailPage> createState() => _GuideDetailPageState();
}

class _GuideDetailPageState extends State<GuideDetailPage> {
  CardItem? _selectedCard;
  final ScrollController _scrollController = ScrollController();

  /// 顶栏玻璃浓度：随滚动加浓（变化量 >0.02 才 setState）。
  double _glassDensity = 0;

  /// 每张卡片的定位 key，点地图标记时滚动到对应卡片。
  final Map<String, GlobalKey> _cardKeys = {};

  GlobalKey _keyForCard(CardItem card) {
    final id = card.objectId ??
        '${card.locationName}|${card.travelDate.toIso8601String()}|${card.sortOrder}';
    return _cardKeys.putIfAbsent(id, () => GlobalKey());
  }

  void _onScrollDensity() {
    if (!_scrollController.hasClients) return;
    final density = glassDensityForOffset(_scrollController.offset);
    if ((density - _glassDensity).abs() > 0.02 && mounted) {
      setState(() => _glassDensity = density);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollDensity);
    _scrollController.dispose();
    super.dispose();
  }

  /// 点地图标记：选中并滚动列表到对应卡片（高亮由 selectedCard 驱动）。
  void _onMarkerTap(CardItem card) {
    setState(() => _selectedCard = card);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keyForCard(card).currentContext;
      if (ctx == null || !_scrollController.hasClients) return;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      // 不能用 Scrollable.ensureVisible：卡片在 shrinkWrap 的内层
      // ListView 里，它会以为已经可见。按外层滚动位置算目标偏移，
      // 让卡片停在视口约 45% 处，地图尽量还露着。
      final cardTopInViewport = box.localToGlobal(Offset.zero).dy;
      final viewportHeight = MediaQuery.of(context).size.height;
      final target =
          _scrollController.offset + cardTopInViewport - viewportHeight * 0.45;
      _scrollController.animateTo(
        target.clamp(0.0, _scrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  /// 点卡片：选中并让地图聚焦；无坐标时明确提示而不是无反应。
  void _onCardTap(CardItem card) {
    setState(() => _selectedCard = card);
    if (!card.hasLocation) {
      AppToast.show(context, message: '「${card.locationName}」还没有坐标，地图无法定位');
    }
  }

  /// 一键优化顺序：先算后弹确认，确认才应用。
  Future<void> _optimizeOrder() async {
    final provider = context.read<GuideProvider>();
    final cards = provider.currentCards;
    if (cards.length < 3) {
      AppToast.show(context, message: '站点太少，还不用优化顺序');
      return;
    }
    final result = optimizeGuide(cards);
    if (!result.anyChanged) {
      AppToast.success(context, message: '当前顺序已经很顺了，没有更短的排法');
      return;
    }
    final confirmed = await RouteOptimizeDialog.show(context, result);
    if (!confirmed || !mounted) return;
    final success = await provider.updateCards(result.cardsToPersist());
    if (!mounted) return;
    if (success) {
      AppToast.success(
        context,
        message: '顺序已优化，预计少走约 ${result.savedKm.toStringAsFixed(1)} 公里',
      );
    } else {
      AppToast.error(context, message: '应用新顺序失败，请重试');
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollDensity);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    await context.read<GuideProvider>().loadGuideDetail(widget.guideId);
  }

  Future<void> _addCard() async {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;

    final card = await AddCardDialog.show(
      context: context,
      guideId: widget.guideId,
      startDate: guide.startDate,
      endDate: guide.endDate,
    );

    if (card != null && mounted) {
      final success = await provider.addCard(card);
      if (success && mounted) {
        AppToast.success(context, message: '行程已添加');
      } else if (mounted) {
        AppToast.error(context, message: '添加失败');
      }
    }
  }

  Future<void> _editCard(CardItem card) async {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;

    final updatedCard = await AddCardDialog.show(
      context: context,
      guideId: widget.guideId,
      startDate: guide.startDate,
      endDate: guide.endDate,
      existingCard: card,
    );

    if (updatedCard != null && mounted) {
      final success = await provider.updateCard(updatedCard);
      if (success && mounted) {
        AppToast.success(context, message: '行程已更新');
      } else if (mounted) {
        AppToast.error(context, message: '更新失败');
      }
    }
  }

  Future<void> _deleteCard(CardItem card) async {
    if (card.objectId == null) return;

    final confirmed = await ConfirmDialog.show(
      context,
      title: '删除行程',
      content: '确定要删除这个行程吗？',
      confirmText: '删除',
      confirmColor: context.tokens.error,
    );

    if (confirmed == true && mounted) {
      final provider = context.read<GuideProvider>();
      final success = await provider.deleteCard(card.objectId!);
      if (success && mounted) {
        AppToast.success(context, message: '行程已删除');
        if (_selectedCard?.objectId == card.objectId) {
          setState(() => _selectedCard = null);
        }
      } else if (mounted) {
        AppToast.error(context, message: '删除失败');
      }
    }
  }

  Future<void> _editGuide() async {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;

    final updatedGuide = await EditGuideDialog.show(
      context,
      guide,
      cards: provider.currentCards, // 传递现有行程卡片用于日期范围验证
    );
    if (updatedGuide != null && mounted) {
      final success = await provider.updateGuide(updatedGuide);
      if (success && mounted) {
        AppToast.success(context, message: '攻略已更新');
      } else if (mounted) {
        AppToast.error(context, message: '更新失败');
      }
    }
  }

  Future<void> _deleteGuide() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: '删除攻略',
      content: '确定要删除这个攻略吗？关联的行程安排也会一并删除，此操作不可恢复。',
      confirmText: '删除',
      confirmColor: context.tokens.error,
    );

    if (confirmed == true && mounted) {
      final provider = context.read<GuideProvider>();
      final success = await provider.deleteGuide(widget.guideId);

      if (success && mounted) {
        AppToast.success(context, message: '攻略已删除');
        context.pop();
      } else if (mounted) {
        AppToast.error(context, message: '删除失败');
      }
    }
  }

  /// 编辑交通
  Future<void> _editTransport(CardItem card) async {
    final provider = context.read<GuideProvider>();
    final cards = provider.currentCards;

    // 找到下一个卡片（与列表展示顺序一致）
    final sortedCards = sortedForDisplay(cards);

    final currentIndex =
        sortedCards.indexWhere((c) => c.objectId == card.objectId);
    final nextCard = currentIndex < sortedCards.length - 1
        ? sortedCards[currentIndex + 1]
        : null;

    if (nextCard == null) {
      AppToast.error(context, message: '无法编辑：这是最后一个行程');
      return;
    }

    final result = await TransportDialog.show(
      context: context,
      fromLocation: card.locationName,
      toLocation: nextCard.locationName,
      fromLat: card.latitude,
      fromLng: card.longitude,
      toLat: nextCard.latitude,
      toLng: nextCard.longitude,
      currentTransport: card.nextTransport,
      currentNotes: card.nextTransportNotes,
    );

    // 用户取消了编辑
    if (result == null) return;

    if (!mounted) return;

    if (result.isDeleted) {
      // 用户选择了删除
      final updatedCard = card.copyWith(clearNextTransport: true);
      final success = await provider.updateCard(updatedCard);
      if (success && mounted) {
        AppToast.success(context, message: '交通已删除');
      } else if (mounted) {
        AppToast.error(context, message: '删除失败');
      }
    } else {
      // 用户保存了交通信息
      final updatedCard = card.copyWith(
        nextTransport: result.transport,
        nextTransportNotes: result.notes,
        clearNextTransportNotes: result.notes == null,
        transportDistance: result.distanceMeters,
        transportDuration: result.durationSeconds,
      );
      final success = await provider.updateCard(updatedCard);
      if (success && mounted) {
        AppToast.success(context, message: '交通已更新');
      } else if (mounted) {
        AppToast.error(context, message: '更新失败');
      }
    }
  }

  void _shareGuide() {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;
    Share.share(
      buildGuideShareText(guide, provider.currentCards),
      subject: guide.title,
    );
  }

  void _openTodayCopilot() {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TodayCopilotPage(
          guide: guide,
          cards: provider.currentCards,
        ),
      ),
    );
  }

  Future<void> _saveOfflinePack() async {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;
    final pack = OfflinePack.build(guide, provider.currentCards);
    await OfflinePackStore().savePack(pack);
    if (mounted) {
      AppToast.success(context, message: '离线包已保存，断网也能在个人中心打开');
    }
  }

  void _exportOfflineJson() {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;
    final pack = OfflinePack.build(guide, provider.currentCards);
    Share.share(pack.encode(), subject: '${guide.title} 离线包');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<GuideProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const GuideDetailSkeleton();
        }

        final guide = provider.currentGuide;
        if (guide == null) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
            ),
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(32.r),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const RouteMotif(),
                    SizedBox(height: 12.h),
                    Text(
                      provider.errorMessage ?? '攻略不存在或已被删除',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.tokens.ink),
                    ),
                    SizedBox(height: 16.h),
                    OutlinedButton(
                      onPressed: () => context.pop(),
                      child: const Text('返回'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // 展示顺序：日期 → sortOrder（用户/优化后的顺序）→ 时间
        final sortedCards = sortedForDisplay(provider.currentCards);

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: RefreshIndicator(
            onRefresh: _loadData,
            color: context.tokens.primary,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                // Simple app bar with title only
                SliverAppBar(
                  pinned: true,
                  floating: true,
                  elevation: 0,
                  backgroundColor: Colors.transparent,
                  // 液态玻璃顶栏（导航层），内容从其下滚过。
                  flexibleSpace: GlassSurface(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                    density: _glassDensity,
                    child: const SizedBox.expand(),
                  ),
                  leading: IconButton(
                    icon: Icon(Icons.arrow_back_ios_new,
                        color: context.tokens.ink, size: 20.sp),
                    onPressed: () => context.pop(),
                  ),
                  actions: [
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_horiz_rounded,
                          color: context.tokens.ink),
                      color: context.tokens.card,
                      onSelected: (value) {
                        if (value == 'edit') {
                          _editGuide();
                        } else if (value == 'aa') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => AaPage(guide: guide)),
                          );
                        } else if (value == 'share_image') {
                          shareGuideImage(context,
                              guide: guide, cards: provider.currentCards);
                        } else if (value == 'share') {
                          _shareGuide();
                        } else if (value == 'optimize') {
                          _optimizeOrder();
                        } else if (value == 'today') {
                          _openTodayCopilot();
                        } else if (value == 'offline') {
                          _saveOfflinePack();
                        } else if (value == 'export') {
                          _exportOfflineJson();
                        } else if (value == 'delete') {
                          _deleteGuide();
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'optimize',
                          child: Row(
                            children: [
                              Icon(Icons.route_outlined),
                              SizedBox(width: 8),
                              Text('优化行程顺序'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'today',
                          child: Row(
                            children: [
                              Icon(Icons.explore_outlined),
                              SizedBox(width: 8),
                              Text('今日副驾'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'offline',
                          child: Row(
                            children: [
                              Icon(Icons.offline_pin_outlined),
                              SizedBox(width: 8),
                              Text('保存离线包'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'export',
                          child: Row(
                            children: [
                              Icon(Icons.ios_share_outlined),
                              SizedBox(width: 8),
                              Text('导出离线包 JSON'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'aa',
                          child: Row(
                            children: [
                              Icon(Icons.receipt_long_outlined),
                              SizedBox(width: 8),
                              Text('AA 记账'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'share_image',
                          child: Row(
                            children: [
                              Icon(Icons.image_outlined),
                              SizedBox(width: 8),
                              Text('手账分享图'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'share',
                          child: Row(
                            children: [
                              Icon(Icons.share_outlined),
                              SizedBox(width: 8),
                              Text('分享'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined),
                              SizedBox(width: 8),
                              Text('编辑攻略信息'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline,
                                  color: context.tokens.error),
                              SizedBox(width: 8),
                              Text('删除',
                                  style:
                                      TextStyle(color: context.tokens.error)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  title: Text(
                    guide.title,
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: context.tokens.ink,
                    ),
                  ),
                ),
                // Map section：标记序号与列表顺序一致，点标记滚动到卡片
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 180.h,
                    child: MapWidget(
                      cards: sortedCards,
                      selectedCard: _selectedCard,
                      onCardSelected: _onMarkerTap,
                    ),
                  ),
                ),
                // 目的地天气（失败静默隐藏）
                SliverToBoxAdapter(
                  child: WeatherStrip(
                    cards: sortedCards,
                    startDate: guide.startDate,
                    endDate: guide.endDate,
                    service: widget.weatherService,
                  ),
                ),
                // 快捷动作：优化顺序 / 今日副驾
                if (sortedCards.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _optimizeOrder,
                              icon: const Icon(Icons.route_outlined, size: 18),
                              label: const Text('优化顺序'),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _openTodayCopilot,
                              icon:
                                  const Icon(Icons.explore_outlined, size: 18),
                              label: const Text('今日副驾'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // 预算进度（填了总预算或预计花费才显示）
                if (guide.totalBudget != null ||
                    costedCardCount(provider.currentCards) > 0)
                  SliverToBoxAdapter(
                    child:
                        _buildBudgetBar(guide, provider.currentCards, isDark),
                  ),
                // 行程体检（出发前体检）
                SliverToBoxAdapter(
                  child: TripHealthPanel(
                    guide: guide,
                    cards: provider.currentCards,
                  ),
                ),
                // Cards list - WindingTimeline
                if (sortedCards.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                          16.w, 4.h, 16.w, 100.h), // 底部预留 FAB 空间
                      child: WindingTimeline(
                        cards: sortedCards,
                        selectedCard: _selectedCard,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        tripStartDate: guide.startDate,
                        tripEndDate: guide.endDate,
                        onCardTap: _onCardTap,
                        onEditTransport: _editTransport,
                        cardBuilder: (card, index) {
                          return _buildCardWithActions(
                              card, index, isDark, sortedCards);
                        },
                      ),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32.r),
                      child: Column(
                        children: [
                          const RouteMotif(),
                          SizedBox(height: 12.h),
                          Text(
                            '还没有行程安排',
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w600,
                              color: context.tokens.ink,
                            ),
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            '添加第一个想去的地方，地图和路线会自动连起来',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.tokens.inkSecondary,
                            ),
                          ),
                          SizedBox(height: 16.h),
                          FilledButton.icon(
                            onPressed: _addCard,
                            icon: const Icon(Icons.add),
                            label: const Text('添加第一站'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          floatingActionButton: Semantics(
            button: true,
            label: '添加行程站点',
            child: Container(
              width: 56.w,
              height: 56.w,
              decoration: BoxDecoration(
                color: context.tokens.buttonTintStrong,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: context.tokens.primary.withValues(alpha: 0.13),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                    spreadRadius: -6,
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _addCard,
                  customBorder: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.add,
                      color: context.tokens.buttonForeground,
                      size: 28.sp,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBudgetBar(Guide guide, List<CardItem> cards, bool isDark) {
    final total = estimatedCostTotal(cards);
    final ratio = budgetRatio(guide, cards);
    final over = ratio != null && ratio > 1;
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '预算',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: context.tokens.ink,
                ),
              ),
              SizedBox(width: 12.w),
              Flexible(
                child: Text(
                  guide.totalBudget != null
                      ? '预计 ${formatMoney(total)} / ${formatMoney(guide.totalBudget!)}'
                      : '预计花费合计 ${formatMoney(total)}（未设总预算）',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: over
                        ? context.tokens.error
                        : context.tokens.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (ratio != null) ...[
            SizedBox(height: 8.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(4.r),
              child: LinearProgressIndicator(
                value: ratio.clamp(0.0, 1.0),
                minHeight: 8.h,
                backgroundColor: context.tokens.backgroundAlt,
                color: over ? context.tokens.error : context.tokens.primary,
              ),
            ),
            if (over)
              Padding(
                padding: EdgeInsets.only(top: 6.h),
                child: Text(
                  '已超预算 ${formatMoney(total - guide.totalBudget!)}',
                  style:
                      TextStyle(fontSize: 12.sp, color: context.tokens.error),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCardWithActions(
      CardItem card, int index, bool isDark, List<CardItem> allCards) {
    final tokens = context.tokens;
    final typeColor = _getTypeColor(card.type);
    final isSelected = isSameCard(_selectedCard, card);
    // 与地图标记一致的序号；无坐标为 null。
    final sequence = markerSequenceOf(allCards, card);

    return KeyedSubtree(
      key: _keyForCard(card),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '${sequence != null ? '第$sequence站 ' : ''}${card.locationName}'
            '${card.time != null ? ' ${card.time}' : ''}'
            '${card.hasLocation ? '' : '，无坐标'}',
        child: GestureDetector(
          onTap: () => _onCardTap(card),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: isSelected ? tokens.primaryContainer : tokens.card,
              borderRadius: BorderRadius.circular(18),
              border: isSelected
                  ? Border.all(color: tokens.primary, width: 2)
                  : Border.all(color: tokens.outlineSoft),
              boxShadow: tokens.cardShadow,
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  // 类型边框标记
                  Container(
                    width: 3.w,
                    decoration: BoxDecoration(
                      color: typeColor,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  // 序号徽标：与地图标记数字对应
                  Container(
                    width: 24.w,
                    height: 24.w,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sequence != null
                          ? (isSelected ? tokens.primary : tokens.accent)
                          : tokens.backgroundAlt,
                      shape: BoxShape.circle,
                    ),
                    child: sequence != null
                        ? Text(
                            '$sequence',
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          )
                        : Icon(Icons.location_off_outlined,
                            size: 14.sp, color: tokens.inkHint),
                  ),
                  SizedBox(width: 10.w),
                  // 内容
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          card.locationName,
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: tokens.ink,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (card.estimatedCost != null) ...[
                          SizedBox(height: 4.h),
                          Text(
                            '预计花费 ${formatMoney(card.estimatedCost!)}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ],
                        if (card.time != null) ...[
                          SizedBox(height: 4.h),
                          Text(
                            '⏰ ${card.time}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: tokens.primary,
                            ),
                          ),
                        ],
                        if (!card.hasLocation) ...[
                          SizedBox(height: 4.h),
                          Text(
                            '无坐标，地图上不显示',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: tokens.inkHint,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // 操作按钮：44 触控区 + tooltip/语义
                  IconButton(
                    onPressed: () => _editCard(card),
                    tooltip: '编辑 ${card.locationName}',
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    icon: Icon(Icons.edit_outlined,
                        size: 18.sp, color: tokens.primary),
                  ),
                  IconButton(
                    onPressed: () => _deleteCard(card),
                    tooltip: '删除 ${card.locationName}',
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    icon: Icon(Icons.delete_outline,
                        size: 18.sp,
                        color: tokens.error.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getTypeColor(CardType type) {
    switch (type) {
      case CardType.spot:
        return context.tokens.spot;
      case CardType.food:
        return context.tokens.food;
      case CardType.hotel:
        return context.tokens.hotel;
    }
  }
}
