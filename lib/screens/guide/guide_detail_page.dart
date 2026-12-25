import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../providers/guide_provider.dart';
import '../../widgets/ui_v2/feature/winding_timeline/winding_timeline.dart';
import '../../widgets/map_widget.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/undo_snack_bar.dart';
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
import '../../services/map_service.dart';
import '../../utils/alignment_rules.dart';
import '../../utils/budget.dart';
import '../../utils/offline_pack.dart';
import '../../services/offline_pack_store.dart';
import 'today_copilot_page.dart';
import 'aa_page.dart';
import 'paste_import_page.dart';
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

  /// 每张卡片的定位 key，点地图标记时滚动到对应卡片。
  final Map<String, GlobalKey> _cardKeys = {};

  GlobalKey _keyForCard(CardItem card) {
    final id = card.objectId ??
        '${card.locationName}|${card.travelDate.toIso8601String()}|${card.sortOrder}';
    return _cardKeys.putIfAbsent(id, () => GlobalKey());
  }

  @override
  void dispose() {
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
      existingCards: provider.currentCards,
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

  /// 非危险删除立即生效 + 5 秒撤销，不弹窗（规格第八节）；
  /// 整份攻略删除仍保留确认（见 _deleteGuide）。
  Future<void> _deleteCard(CardItem card) async {
    if (card.objectId == null) return;
    final provider = context.read<GuideProvider>();
    final success = await provider.deleteCard(card.objectId!);
    if (!mounted) return;
    if (!success) {
      AppToast.error(context, message: '删除失败，请重试');
      return;
    }
    if (_selectedCard?.objectId == card.objectId) {
      setState(() => _selectedCard = null);
    }
    showUndoSnackBar(
      context,
      message: '已删除「${card.locationName}」',
      onUndo: () async {
        final ok = await provider.restoreCard(card);
        if (mounted && !ok) {
          AppToast.error(context, message: '撤销失败，站点没能恢复');
        }
      },
    );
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
      // 非危险删除立即生效 + 撤销窗口，不再二次确认。
      final updatedCard = card.copyWith(clearNextTransport: true);
      final success = await provider.updateCard(updatedCard);
      if (success && mounted) {
        showUndoSnackBar(
          context,
          message: '交通已删除',
          onUndo: () => provider.updateCard(card),
        );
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

  Future<void> _copyGuideText() async {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;
    await AppToast.copy(
      context,
      text: buildGuideShareText(guide, provider.currentCards),
      successMessage: '行程文本已复制',
    );
  }

  /// 自动排时段：预览新时间+冲突，确认后应用（规格 1.7 双端同规则）。
  Future<void> _autoSchedule() async {
    final provider = context.read<GuideProvider>();
    final cards = sortedForDisplay(provider.currentCards);
    final byDay = <String, List<CardItem>>{};
    for (final c in cards) {
      final k =
          '${c.travelDate.year}-${c.travelDate.month}-${c.travelDate.day}';
      byDay.putIfAbsent(k, () => []).add(c);
    }
    final updates = <String, String>{};
    final conflicts = <String>[];
    for (final day in byDay.values) {
      final plan = planSchedule(day);
      updates.addAll(plan.updates);
      conflicts.addAll(plan.conflicts);
    }
    if (updates.isEmpty) {
      AppToast.show(context, message: '所有站点都有时间了');
      return;
    }
    final lines = [
      for (final c in cards)
        if (updates[c.objectId] != null)
          '${c.locationName} → ${updates[c.objectId]}',
      if (conflicts.isNotEmpty) ...['', '冲突提醒：', ...conflicts],
    ];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('自动排时段'),
        content: SingleChildScrollView(child: Text(lines.join('\n'))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('应用排时')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final updated = [
      for (final c in cards)
        if (updates[c.objectId] != null) c.copyWith(time: updates[c.objectId]),
    ];
    final ok = await provider.updateCards(updated);
    if (mounted) {
      if (ok) {
        AppToast.success(context, message: '已排好 ${updated.length} 个站点的时间');
      } else {
        AppToast.error(context, message: '排时失败，请重试');
      }
    }
  }

  /// 缺坐标站点批量自动补坐标（Nominatim 限频+缓存，失败保留提示）。
  Future<void> _autoGeocodeMissing() async {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;
    final missing = provider.currentCards.where((c) => !c.hasLocation).toList();
    if (missing.isEmpty) return;
    var filled = 0;
    final updated = <CardItem>[];
    for (final card in missing) {
      try {
        final results = await PlaceSearchService.search(
            keywords: '${card.locationName} ${guide.destination}', limit: 1);
        if (results.isNotEmpty) {
          final (gLat, gLng) = CoordinateConverter.wgs84ToGcj02(
              results.first.latitude, results.first.longitude);
          updated.add(card.copyWith(latitude: gLat, longitude: gLng));
          filled++;
        }
      } catch (_) {}
    }
    if (updated.isNotEmpty) await provider.updateCards(updated);
    if (mounted) {
      AppToast.show(context,
          message: filled == missing.length
              ? '已补齐 $filled 个站点坐标'
              : '补上 $filled/${missing.length} 个，其余可点站点手动选点');
    }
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
                    child: const SizedBox.expand(),
                  ),
                  leading: IconButton(
                    icon: Icon(CupertinoIcons.chevron_back,
                        color: context.tokens.ink, size: 22.sp),
                    tooltip: '返回',
                    onPressed: () => context.pop(),
                  ),
                  actions: [
                    PopupMenuButton<String>(
                      icon: GlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(CupertinoIcons.ellipsis,
                              color: context.tokens.ink, size: 20),
                        ),
                      ),
                      color: context.tokens.card,
                      onSelected: (value) {
                        // 菜单固定顺序与文案（对齐规格）：编辑攻略/粘贴导入/
                        // AA 记账/分享图/复制行程文本/离线行程包/删除攻略
                        if (value == 'edit') {
                          _editGuide();
                        } else if (value == 'paste') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    PasteImportPage(targetGuide: guide)),
                          );
                        } else if (value == 'aa') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => AaPage(guide: guide)),
                          );
                        } else if (value == 'share_image') {
                          shareGuideImage(context,
                              guide: guide, cards: provider.currentCards);
                        } else if (value == 'copy_text') {
                          _copyGuideText();
                        } else if (value == 'offline') {
                          _saveOfflinePack();
                        } else if (value == 'delete') {
                          _deleteGuide();
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(children: [
                            Icon(CupertinoIcons.pencil),
                            SizedBox(width: 8),
                            Text('编辑攻略'),
                          ]),
                        ),
                        const PopupMenuItem(
                          value: 'paste',
                          child: Row(children: [
                            Icon(CupertinoIcons.doc_text),
                            SizedBox(width: 8),
                            Text('粘贴导入'),
                          ]),
                        ),
                        const PopupMenuItem(
                          value: 'aa',
                          child: Row(children: [
                            Icon(CupertinoIcons.doc_text),
                            SizedBox(width: 8),
                            Text('AA 记账'),
                          ]),
                        ),
                        const PopupMenuItem(
                          value: 'share_image',
                          child: Row(children: [
                            Icon(CupertinoIcons.photo),
                            SizedBox(width: 8),
                            Text('分享图'),
                          ]),
                        ),
                        const PopupMenuItem(
                          value: 'copy_text',
                          child: Row(children: [
                            Icon(CupertinoIcons.doc_on_doc),
                            SizedBox(width: 8),
                            Text('复制行程文本'),
                          ]),
                        ),
                        const PopupMenuItem(
                          value: 'offline',
                          child: Row(children: [
                            Icon(CupertinoIcons.arrow_down_circle),
                            SizedBox(width: 8),
                            Text('离线行程包'),
                          ]),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(children: [
                            Icon(CupertinoIcons.trash,
                                color: context.tokens.error),
                            SizedBox(width: 8),
                            Text('删除攻略',
                                style: TextStyle(color: context.tokens.error)),
                          ]),
                        ),
                      ],
                    ),
                  ],
                  centerTitle: false,
                  titleSpacing: 0,
                  title: Text(
                    guide.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w600,
                      color: context.tokens.ink,
                    ),
                  ),
                ),
                // Map section：标记序号与列表顺序一致，点标记滚动到卡片
                SliverToBoxAdapter(
                  child: Container(
                    height: 180.h,
                    margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: MapWidget(
                        cards: sortedCards,
                        selectedCard: _selectedCard,
                        onCardSelected: _onMarkerTap,
                      ),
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
                // 操作区固定顺序（对齐规格）：今日副驾 → 顺序优化 → 地图
                if (sortedCards.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: FilledButton.icon(
                              onPressed: _openTodayCopilot,
                              icon:
                                  const Icon(CupertinoIcons.compass, size: 17),
                              label: const Text('今日副驾',
                                  maxLines: 1, softWrap: false),
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    context.tokens.buttonTintStrong,
                                foregroundColor:
                                    context.tokens.buttonForeground,
                                minimumSize: const Size.fromHeight(44),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                              ),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            flex: 3,
                            child: OutlinedButton.icon(
                              onPressed: _optimizeOrder,
                              icon: const Icon(
                                  CupertinoIcons.arrow_2_circlepath,
                                  size: 17),
                              label: const Text('顺序优化',
                                  maxLines: 1, softWrap: false),
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(44),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8)),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            flex: 2,
                            child: OutlinedButton.icon(
                              onPressed: () => _scrollController.animateTo(0,
                                  duration: const Duration(milliseconds: 400),
                                  curve: Curves.easeOut),
                              icon: const Icon(CupertinoIcons.map, size: 17),
                              label: const Text('地图',
                                  maxLines: 1, softWrap: false),
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(44),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // 自动排时段入口（有无时间站点时出现，与小程序一致）
                if (sortedCards.any((c) => c.time == null || c.time!.isEmpty))
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
                      child: OutlinedButton.icon(
                        onPressed: _autoSchedule,
                        icon: const Icon(CupertinoIcons.clock, size: 17),
                        label: Text(
                            '自动排时段（${sortedCards.where((c) => c.time == null || c.time!.isEmpty).length} 个站点没时间，按顺序顺排）'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44)),
                      ),
                    ),
                  ),
                // 缺坐标提示卡：一键自动补坐标，失败才手动选点
                if (sortedCards.any((c) => !c.hasLocation))
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
                      child: OutlinedButton.icon(
                        onPressed: _autoGeocodeMissing,
                        icon: const Icon(CupertinoIcons.placemark, size: 17),
                        label: Text(
                            '${sortedCards.where((c) => !c.hasLocation).length} 个站点缺坐标，自动补坐标'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44)),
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
                          Wrap(
                            spacing: 10.w,
                            runSpacing: 10.h,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: _addCard,
                                icon: const Icon(CupertinoIcons.plus),
                                label: const Text('添加第一站'),
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      context.tokens.buttonTintStrong,
                                  foregroundColor:
                                      context.tokens.buttonForeground,
                                  minimumSize: const Size(0, 44),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          PasteImportPage(targetGuide: guide)),
                                ),
                                icon: const Icon(CupertinoIcons.doc_text,
                                    size: 16),
                                label: const Text('粘贴笔记导入'),
                                style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 44)),
                              ),
                            ],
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
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _addCard,
              child: GlassSurface(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  width: 52.w,
                  height: 52.w,
                  child: Icon(
                    CupertinoIcons.plus,
                    color: context.tokens.primary,
                    size: 24.sp,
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
        borderRadius: BorderRadius.circular(AppRadius.card),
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
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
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
                    fontSize: 13.sp,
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
                minHeight: 6.h,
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
              color: tokens.card,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: isSelected
                  ? Border.all(color: tokens.primary, width: 1.5)
                  : null,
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
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? tokens.onPrimary
                                  : tokens.onAccent,
                            ),
                          )
                        : Icon(CupertinoIcons.location_slash,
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
                            fontSize: 15.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color: tokens.ink,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (card.estimatedCost != null) ...[
                          SizedBox(height: 4.h),
                          Text(
                            '预计花费 ${card.estimatedCostAuto ? '约' : ''}${formatMoney(card.estimatedCost!)}',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ],
                        if (card.time != null) ...[
                          SizedBox(height: 4.h),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.clock,
                                  size: 13.sp, color: tokens.inkSecondary),
                              SizedBox(width: 4.w),
                              Text(
                                card.time!,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: tokens.inkSecondary,
                                ),
                              ),
                            ],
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
                    icon: Icon(CupertinoIcons.pencil,
                        size: 18.sp, color: tokens.inkSecondary),
                  ),
                  IconButton(
                    onPressed: () => _deleteCard(card),
                    tooltip: '删除 ${card.locationName}',
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    icon: Icon(CupertinoIcons.trash,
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
