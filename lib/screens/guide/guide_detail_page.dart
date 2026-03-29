import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/card_item.dart';
import '../../providers/guide_provider.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../../widgets/ui_v2/feature/winding_timeline/winding_timeline.dart';
import '../../widgets/map_widget.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/add_card_dialog.dart';
import '../../widgets/common/edit_guide_dialog.dart';
import '../../widgets/common/transport_dialog.dart';

class GuideDetailPage extends StatefulWidget {
  final String guideId;

  const GuideDetailPage({super.key, required this.guideId});

  @override
  State<GuideDetailPage> createState() => _GuideDetailPageState();
}

class _GuideDetailPageState extends State<GuideDetailPage> {
  CardItem? _selectedCard;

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

  Future<void> _editCard(CardItem card, int index) async {
    final provider = context.read<GuideProvider>();
    final guide = provider.currentGuide;
    if (guide == null) return;

    final updatedCard = await AddCardDialog.show(
      context: context,
      guideId: widget.guideId,
      startDate: guide.startDate,
      endDate: guide.endDate,
      existingCard: card,
      existingIndex: index,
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
      confirmColor: Colors.red,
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
      confirmColor: Colors.red,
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

    // 找到下一个卡片
    final sortedCards = List<CardItem>.from(cards)
      ..sort((a, b) {
        final dateCompare = a.travelDate.compareTo(b.travelDate);
        if (dateCompare != 0) return dateCompare;
        return (a.time ?? '').compareTo(b.time ?? '');
      });

    final currentIndex = sortedCards.indexWhere((c) => c.objectId == card.objectId);
    final nextCard = currentIndex < sortedCards.length - 1 ? sortedCards[currentIndex + 1] : null;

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

    // 构建分享内容
    final buffer = StringBuffer();
    buffer.writeln('【${guide.title}】');
    buffer.writeln('');
    buffer.writeln('📍 目的地：${guide.destination}');
    buffer.writeln('📅 日期：${AppDateUtils.formatDateRange(guide.startDate, guide.endDate)}');
    buffer.writeln('⏱ 天数：${guide.days}天');
    buffer.writeln('');

    // 按日期+时间分组卡片
    final sortedCards = List<CardItem>.from(provider.currentCards)
      ..sort((a, b) {
        final dateCompare = a.travelDate.compareTo(b.travelDate);
        if (dateCompare != 0) return dateCompare;
        return (a.time ?? '').compareTo(b.time ?? '');
      });

    if (sortedCards.isNotEmpty) {
      buffer.writeln('━━ 行程安排 ━━');
      buffer.writeln('');

      // 按日期分组
      final Map<DateTime, List<CardItem>> groupedCards = {};
      for (final card in sortedCards) {
        final dateKey = DateTime(card.travelDate.year, card.travelDate.month, card.travelDate.day);
        groupedCards.putIfAbsent(dateKey, () => []).add(card);
      }

      final sortedDates = groupedCards.keys.toList()..sort();

      for (int i = 0; i < sortedDates.length; i++) {
        final date = sortedDates[i];
        final cards = groupedCards[date]!;
        final dayNum = i + 1;

        buffer.writeln('【第$dayNum天】${AppDateUtils.formatDateCN(date)}');

        for (final card in cards) {
          final typeEmoji = _getTypeEmoji(card.type);
          buffer.writeln('  $typeEmoji ${card.locationName}');
          if (card.time != null) {
            buffer.writeln('      ⏰ ${card.time}');
          }
        }
        buffer.writeln('');
      }
    }

    buffer.writeln('━━');
    buffer.writeln('来自 TravelCraft - 让每一次旅行都成为创作');

    Share.share(buffer.toString(), subject: guide.title);
  }

  String _getTypeEmoji(CardType type) {
    switch (type) {
      case CardType.spot:
        return '🏛';
      case CardType.food:
        return '🍽';
      case CardType.hotel:
        return '🏨';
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
            backgroundColor: isDark ? const Color(0xFF0F172A) : null,
            appBar: AppBar(
              backgroundColor: isDark ? const Color(0xFF0F172A) : null,
            ),
            body: Center(
              child: Text(
                '攻略不存在',
                style: TextStyle(
                  color: isDark ? Colors.white : null,
                ),
              ),
            ),
          );
        }

        // 按日期+时间排序
        final sortedCards = List<CardItem>.from(provider.currentCards)
          ..sort((a, b) {
            final dateCompare = a.travelDate.compareTo(b.travelDate);
            if (dateCompare != 0) return dateCompare;
            return (a.time ?? '').compareTo(b.time ?? '');
          });

        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF0F172A) : null,
          body: RefreshIndicator(
            onRefresh: _loadData,
            color: DesignTokens.forestGreen,
            child: CustomScrollView(
              slivers: [
                // Simple app bar with title only
                SliverAppBar(
                  pinned: true,
                  floating: true,
                  backgroundColor: isDark ? const Color(0xFF1E293B) : DesignTokens.oceanBlue,
                  leading: IconButton(
                    icon: Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20.sp),
                    onPressed: () => context.pop(),
                  ),
                  actions: [
                    PopupMenuButton<String>(
                      color: isDark ? const Color(0xFF1E293B) : null,
                      onSelected: (value) {
                        if (value == 'edit') {
                          _editGuide();
                        } else if (value == 'share') {
                          _shareGuide();
                        } else if (value == 'delete') {
                          _deleteGuide();
                        }
                      },
                      itemBuilder: (context) => [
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
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, color: Colors.red),
                              SizedBox(width: 8),
                              Text('删除', style: TextStyle(color: Colors.red)),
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
                      color: Colors.white,
                    ),
                  ),
                ),
                // Map section
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 180.h,
                    child: MapWidget(
                      cards: provider.currentCards,
                      selectedCard: _selectedCard,
                      onCardSelected: (card) {
                        setState(() {
                          _selectedCard = card;
                        });
                      },
                    ),
                  ),
                ),
                // Cards list - WindingTimeline
                if (sortedCards.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 100.h), // 底部预留 FAB 空间
                      child: WindingTimeline(
                        cards: sortedCards,
                        selectedCard: _selectedCard,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        tripStartDate: guide.startDate,
                        tripEndDate: guide.endDate,
                        onCardTap: (card) {
                          setState(() {
                            _selectedCard = card;
                          });
                        },
                        onEditTransport: _editTransport,
                        cardBuilder: (card, index) {
                          return _buildCardWithActions(card, index, isDark);
                        },
                      ),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32.r),
                      child: Center(
                        child: Text(
                          '暂无行程安排，点击右下角按钮添加',
                          style: TextStyle(
                            color: isDark ? Colors.white54 : DesignTokens.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          floatingActionButton: Container(
            width: 56.w,
            height: 56.w,
            decoration: BoxDecoration(
              gradient: DesignTokens.primaryGradient,
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: DesignTokens.forestGreen.withValues(alpha: 0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _addCard,
                borderRadius: BorderRadius.circular(16.r),
                child: Center(
                  child: Icon(
                    Icons.add,
                    color: Colors.white,
                    size: 28.sp,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCardWithActions(CardItem card, int index, bool isDark) {
    final typeColor = _getTypeColor(card.type);
    final isSelected = _selectedCard?.objectId == card.objectId;

    return GestureDetector(
      onTap: () => setState(() => _selectedCard = card),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              border: isSelected
                  ? Border.all(color: typeColor, width: 2)
                  : Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.5),
                      width: 1,
                    ),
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
                  // 内容
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 地点名称
                        Text(
                          '📍 ${card.locationName}',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: isDark ? Colors.white : DesignTokens.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // 时间
                        if (card.time != null) ...[
                          SizedBox(height: 4.h),
                          Text(
                            '⏰ ${card.time}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: DesignTokens.forestGreen,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // 操作按钮
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => _editCard(card, index),
                        child: Container(
                          padding: EdgeInsets.all(6.r),
                          child: Icon(Icons.edit_outlined, size: 18.sp, color: DesignTokens.forestGreen),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _deleteCard(card),
                        child: Container(
                          padding: EdgeInsets.all(6.r),
                          child: Icon(Icons.delete_outline, size: 18.sp, color: Colors.red.withValues(alpha: 0.7)),
                        ),
                      ),
                    ],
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
        return DesignTokens.spotCard;
      case CardType.food:
        return DesignTokens.foodCard;
      case CardType.hotel:
        return DesignTokens.hotelCard;
    }
  }
}