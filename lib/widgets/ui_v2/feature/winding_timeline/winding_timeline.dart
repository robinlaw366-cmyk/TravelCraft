// lib/widgets/ui_v2/feature/winding_timeline/winding_timeline.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../theme/design_tokens.dart';
import '../../../../models/card_item.dart';
import '../../../../utils/app_date_utils.dart';
import '../hand_drawn/hand_drawn_icon.dart';

/// A timeline widget with winding path and alternating left/right cards
///
/// Features:
/// - Vertical timeline with curved connecting path
/// - Cards alternate left and right
/// - Pulse animation on nodes
/// - Date group headers
/// - Selected card highlight
/// - Gradient card backgrounds
/// - Transport display between nodes
class WindingTimeline extends StatefulWidget {
  final List<CardItem> cards;
  final Widget Function(CardItem card, int index)? cardBuilder;
  final void Function(CardItem card)? onCardTap;
  final CardItem? selectedCard;
  final ScrollController? scrollController;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  /// 攻略开始日期，用于计算正确的 D1, D2 标签
  final DateTime? tripStartDate;
  /// 攻略结束日期，用于验证日期范围
  final DateTime? tripEndDate;
  /// 编辑交通回调
  final void Function(CardItem card)? onEditTransport;

  const WindingTimeline({
    super.key,
    required this.cards,
    this.cardBuilder,
    this.onCardTap,
    this.selectedCard,
    this.scrollController,
    this.shrinkWrap = false,
    this.physics,
    this.tripStartDate,
    this.tripEndDate,
    this.onEditTransport,
  });

  @override
  State<WindingTimeline> createState() => _WindingTimelineState();
}

class _WindingTimelineState extends State<WindingTimeline>
    with SingleTickerProviderStateMixin {
  List<CardItem> _sortedCards = [];
  List<MapEntry<DateTime, List<CardItem>>> _groupedCards = [];

  /// Pulse animation controller for nodes
  AnimationController? _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _updateSortedCards();
  }

  @override
  void didUpdateWidget(WindingTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cards != widget.cards) {
      _updateSortedCards();
    }
  }

  @override
  void dispose() {
    _pulseController?.dispose();
    super.dispose();
  }

  void _updateSortedCards() {
    _sortedCards = List<CardItem>.from(widget.cards)
      ..sort((a, b) {
        // 先按日期排序
        final dateCompare = a.travelDate.compareTo(b.travelDate);
        if (dateCompare != 0) return dateCompare;

        // 同一日期按时间排序
        final timeA = a.time ?? '';
        final timeB = b.time ?? '';
        return timeA.compareTo(timeB);
      });

    // Group by travel date
    final Map<DateTime, List<CardItem>> groups = {};
    for (final card in _sortedCards) {
      final dateKey = DateTime(card.travelDate.year, card.travelDate.month, card.travelDate.day);
      groups.putIfAbsent(dateKey, () => []).add(card);
    }

    _groupedCards = groups.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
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

  Widget _buildTypeIcon(CardType type) {
    return _buildIcon(type, Colors.white, 14.0);
  }

  Widget _buildIcon(CardType type, Color color, double size) {
    switch (type) {
      case CardType.spot:
        return SpotIcon(color: color, size: size);
      case CardType.food:
        return FoodIcon(color: color, size: size);
      case CardType.hotel:
        return HotelIcon(color: color, size: size);
    }
  }

  /// Check if card is selected
  bool _isSelected(CardItem card) {
    return widget.selectedCard?.objectId == card.objectId;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_sortedCards.isEmpty) {
      return _buildEmptyState(isDark);
    }

    return ListView.builder(
      controller: widget.scrollController,
      shrinkWrap: widget.shrinkWrap,
      physics: widget.physics,
      itemCount: _groupedCards.length,
      cacheExtent: 500,
      itemBuilder: (context, groupIndex) {
        final group = _groupedCards[groupIndex];
        final date = group.key;
        final cards = group.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date header
            _buildDateHeader(date, groupIndex, isDark),

            // Cards in this date group with winding timeline
            _buildWindingTimelineGroup(cards, isDark, groupIndex),
          ],
        );
      },
    );
  }

  /// Build date header
  Widget _buildDateHeader(DateTime date, int groupIndex, bool isDark) {
    // 计算实际的日期天数（相对于攻略开始日期）
    int dayNumber;
    if (widget.tripStartDate != null) {
      // 使用攻略开始日期计算天数
      final tripStart = DateTime(widget.tripStartDate!.year, widget.tripStartDate!.month, widget.tripStartDate!.day);
      final cardDate = DateTime(date.year, date.month, date.day);
      dayNumber = cardDate.difference(tripStart).inDays + 1;
    } else {
      // 没有开始日期时使用分组索引
      dayNumber = groupIndex + 1;
    }

    return Padding(
      padding: EdgeInsets.only(left: 24.w, right: 24.w, top: 16.h, bottom: 8.h),
      child: Row(
        children: [
          // Day badge
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  DesignTokens.forestGreen,
                  DesignTokens.leafGreen,
                ],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: DesignTokens.forestGreen.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'D$dayNumber',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          // Date text
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppDateUtils.formatDateCN(date),
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : DesignTokens.textPrimary,
                  ),
                ),
                Text(
                  AppDateUtils.formatWeekday(date),
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: isDark ? Colors.white54 : DesignTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Build winding timeline group with cards on the same side
  Widget _buildWindingTimelineGroup(List<CardItem> cards, bool isDark, int groupIndex) {
    // 每行高度（卡片）+ 交通区域高度（增加以展示动画）
    const rowHeight = 90.0;
    const transportHeight = 48.0;
    // 节点中心 X 位置（ScreenUtil 单位）：padding(8) + 节点区域宽度(40) / 2 = 28
    const nodeXLogical = 28.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        // 计算节点中心在当前宽度中的实际像素位置
        // ScreenUtil 使用设计宽度 375，所以转换比例是 constraints.maxWidth / 375
        final screenWidth = MediaQuery.of(context).size.width;
        final nodeX = nodeXLogical * screenWidth / 375;

        return Stack(
          children: [
            // 曲线背景 - 在左侧
            Positioned.fill(
              child: CustomPaint(
                painter: _VerticalPathPainter(
                  cardsCount: cards.length,
                  color: DesignTokens.forestGreen.withValues(alpha: 0.5),
                  strokeWidth: 2.5,
                  rowHeight: rowHeight,
                  transportHeight: transportHeight,
                  nodeX: nodeX,
                ),
              ),
            ),

            // 卡片列表
            Column(
              children: cards.asMap().entries.map((entry) {
                final cardIndex = entry.key;
                final card = entry.value;
                final isLastCard = cardIndex == cards.length - 1;

                return TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: Duration(milliseconds: 300 + (cardIndex * 50)),
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value,
                      child: Transform.translate(
                        offset: Offset(20.w * (1 - value), 0),
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    children: [
                      // 卡片行
                      _buildTimelineRow(card, cardIndex, isDark, rowHeight),
                      // 交通区域（最后一个卡片不显示）
                      if (!isLastCard)
                        _buildTransportConnector(card, cards[cardIndex + 1], isDark, transportHeight),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        );
      },
    );
  }

  /// 构建单行时间线项（节点 + 卡片）
  Widget _buildTimelineRow(CardItem card, int index, bool isDark, double rowHeight) {
    final typeColor = _getTypeColor(card.type);
    final isSelected = _isSelected(card);

    return Container(
      height: rowHeight.h,
      padding: EdgeInsets.only(left: 8.w, right: 12.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 节点区域（固定宽度，节点居中）
          SizedBox(
            width: 40.w,
            child: Center(
              child: _buildNode(card, typeColor),
            ),
          ),

          // 间距
          SizedBox(width: 12.w),

          // 卡片
          Expanded(
            child: _buildCard(card, typeColor, isSelected, isDark),
          ),
        ],
      ),
    );
  }

  /// 格式化距离显示
  String _formatDistance(int? meters) {
    if (meters == null) return '';
    if (meters < 1000) {
      return '${meters}米';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)}公里';
    }
  }

  /// 格式化时长显示
  String _formatDuration(int? seconds) {
    if (seconds == null) return '';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;

    if (hours > 0) {
      return '$hours小时${minutes > 0 ? '$minutes分钟' : ''}';
    } else if (minutes > 0) {
      return '$minutes分钟';
    } else {
      return '${seconds}秒';
    }
  }

  /// 构建交通连接区域
  Widget _buildTransportConnector(CardItem fromCard, CardItem toCard, bool isDark, double height) {
    final hasTransport = fromCard.nextTransport != null;

    // 构建交通信息文本
    String transportText = '';
    if (hasTransport) {
      final parts = <String>[fromCard.nextTransport!.displayName];

      // 添加距离（如果有）
      if (fromCard.transportDistance != null) {
        parts.add(_formatDistance(fromCard.transportDistance));
      }

      // 添加时长（如果有）
      if (fromCard.transportDuration != null) {
        parts.add(_formatDuration(fromCard.transportDuration));
      }

      // 添加备注（如果有）
      if (fromCard.nextTransportNotes != null && fromCard.nextTransportNotes!.isNotEmpty) {
        parts.add(fromCard.nextTransportNotes!);
      }

      transportText = parts.join(' · ');
    }

    return GestureDetector(
      onTap: widget.onEditTransport != null
          ? () => widget.onEditTransport!(fromCard)
          : null,
      child: Container(
        height: height.h,
        margin: EdgeInsets.only(left: 8.w),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              children: [
                // 节点区域（显示连接线上的交通图标）
                SizedBox(
                  width: 40.w,
                  child: Center(
                    child: hasTransport
                        ? Text(
                            fromCard.nextTransport!.icon,
                            style: TextStyle(fontSize: 14.sp),
                          )
                        : Icon(
                            Icons.add_circle_outline,
                            size: 16.sp,
                            color: isDark ? Colors.white38 : DesignTokens.textSecondary,
                          ),
                  ),
                ),

                // 间距
                SizedBox(width: 12.w),

                // 交通信息
                Expanded(
                  child: hasTransport
                      ? Text(
                          transportText,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: isDark ? Colors.white54 : DesignTokens.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      : Text(
                          '添加交通',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: isDark ? Colors.white38 : DesignTokens.textSecondary,
                          ),
                        ),
                ),
              ],
            ),
            // 移动轨迹动画
            if (hasTransport)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 0,
                child: _TransportPathAnimation(
                  transportType: fromCard.nextTransport!,
                  color: _getTypeColor(fromCard.type),
                  duration: fromCard.transportDuration,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Build animated node
  Widget _buildNode(CardItem card, Color typeColor) {
    final isSelected = _isSelected(card);
    final controller = _pulseController;

    if (controller == null) {
      return _buildStaticNode(card, typeColor, isSelected);
    }

    return GestureDetector(
      onTap: widget.onCardTap != null ? () => widget.onCardTap!(card) : null,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final pulseValue = controller.value;
          final scale = 1.0 + (pulseValue * 0.08);

          return Transform.scale(
            scale: scale,
            child: Container(
              width: 32.w,
              height: 32.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: typeColor,
                border: Border.all(
                  color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.8),
                  width: isSelected ? 3 : 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: typeColor.withValues(alpha: 0.3 + pulseValue * 0.2),
                    blurRadius: 8 + pulseValue * 6,
                    spreadRadius: 1 + pulseValue * 2,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: _buildTypeIcon(card.type),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Build static node (no animation)
  Widget _buildStaticNode(CardItem card, Color typeColor, bool isSelected) {
    return Container(
      width: 32.w,
      height: 32.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: typeColor,
        border: Border.all(
          color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.8),
          width: isSelected ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: typeColor.withValues(alpha: 0.3),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Center(
        child: _buildTypeIcon(card.type),
      ),
    );
  }

  /// Build card with glass effect
  Widget _buildCard(CardItem card, Color typeColor, bool isSelected, bool isDark) {
    if (widget.cardBuilder != null) {
      return widget.cardBuilder!(card, _sortedCards.indexOf(card));
    }

    return GestureDetector(
      onTap: widget.onCardTap != null ? () => widget.onCardTap!(card) : null,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Container(
      padding: EdgeInsets.all(DesignTokens.spacingXl),
      child: Center(
        child: Column(
          children: [
            Container(
              width: 80.w,
              height: 80.w,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    DesignTokens.forestGreen.withValues(alpha: 0.2),
                    DesignTokens.leafGreen.withValues(alpha: 0.2),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_note_outlined,
                size: 40.sp,
                color: DesignTokens.forestGreen,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              '暂无行程安排',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : DesignTokens.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '点击编辑按钮添加行程',
              style: TextStyle(
                fontSize: 14.sp,
                color: isDark ? Colors.white54 : DesignTokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom painter for vertical path connecting nodes
class _VerticalPathPainter extends CustomPainter {
  final int cardsCount;
  final Color color;
  final double strokeWidth;
  final double rowHeight;
  final double transportHeight;
  final double nodeX; // 节点中心 X 位置（实际像素）

  _VerticalPathPainter({
    required this.cardsCount,
    required this.color,
    required this.strokeWidth,
    required this.rowHeight,
    required this.transportHeight,
    required this.nodeX,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (cardsCount < 1) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final x = nodeX;

    final path = Path();

    for (int i = 0; i < cardsCount; i++) {
      // 每个卡片的总高度 = rowHeight + transportHeight（最后一个没有transportHeight）
      final y = i * (rowHeight + transportHeight) + rowHeight / 2;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevY = (i - 1) * (rowHeight + transportHeight) + rowHeight / 2;
        final midY = (prevY + y) / 2;

        // 波浪曲线
        path.cubicTo(
          x + 6, midY - 12,
          x - 6, midY + 12,
          x, y,
        );
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _VerticalPathPainter oldDelegate) {
    return cardsCount != oldDelegate.cardsCount ||
        color != oldDelegate.color ||
        strokeWidth != oldDelegate.strokeWidth ||
        rowHeight != oldDelegate.rowHeight ||
        transportHeight != oldDelegate.transportHeight ||
        nodeX != oldDelegate.nodeX;
  }
}

/// 交通路径移动动画组件
/// 根据交通类型显示不同的动画效果，垂直方向移动
class _TransportPathAnimation extends StatefulWidget {
  final TransportType transportType;
  final Color color;
  final int? duration; // 交通时长（秒），用于调整动画速度

  const _TransportPathAnimation({
    required this.transportType,
    required this.color,
    this.duration,
  });

  @override
  State<_TransportPathAnimation> createState() => _TransportPathAnimationState();
}

class _TransportPathAnimationState extends State<_TransportPathAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    // 根据交通类型设置不同动画时长
    final baseDuration = _getAnimationDuration();

    _controller = AnimationController(
      duration: baseDuration,
      vsync: this,
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: _getAnimationCurve(),
      ),
    );
  }

  /// 根据交通类型返回动画时长
  Duration _getAnimationDuration() {
    switch (widget.transportType) {
      case TransportType.walk:
        return const Duration(milliseconds: 2500); // 步行慢
      case TransportType.car:
        return const Duration(milliseconds: 1800); // 自驾中速
      case TransportType.bus:
        return const Duration(milliseconds: 2000); // 公交中速
      case TransportType.metro:
        return const Duration(milliseconds: 1500); // 地铁快
    }
  }

  /// 根据交通类型返回动画曲线
  Curve _getAnimationCurve() {
    switch (widget.transportType) {
      case TransportType.walk:
        return Curves.easeInOut; // 步行平稳
      case TransportType.car:
        return Curves.easeInOutCubic; // 自驾平滑
      case TransportType.bus:
        return Curves.easeInOut; // 公交平稳
      case TransportType.metro:
        return Curves.easeInOutCubicEmphasized; // 地铁快速
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return CustomPaint(
          painter: _TransportAnimationPainter(
            progress: _animation.value,
            transportType: widget.transportType,
            color: widget.color,
          ),
        );
      },
    );
  }
}

/// 交通动画绘制器 - 垂直方向移动 + 不同交通类型效果
class _TransportAnimationPainter extends CustomPainter {
  final double progress;
  final TransportType transportType;
  final Color color;

  _TransportAnimationPainter({
    required this.progress,
    required this.transportType,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 节点中心 X 位置
    final nodeX = 20.w;
    // 垂直移动范围（从上到下）
    final startY = 4.h;
    final endY = size.height - 4.h;

    // 计算当前位置（垂直移动）
    final y = startY + (endY - startY) * progress;
    final x = nodeX;

    // 根据交通类型绘制不同的动画效果
    switch (transportType) {
      case TransportType.walk:
        _drawWalkingAnimation(canvas, size, x, y);
        break;
      case TransportType.car:
        _drawCarAnimation(canvas, size, x, y);
        break;
      case TransportType.bus:
        _drawBusAnimation(canvas, size, x, y);
        break;
      case TransportType.metro:
        _drawMetroAnimation(canvas, size, x, y);
        break;
    }
  }

  /// 步行动画 - 小脚印交替出现
  void _drawWalkingAnimation(Canvas canvas, Size size, double x, double y) {
    // 左右交替的脚印效果
    final offset = (progress * 4).toInt() % 2 == 0 ? -2.w : 2.w;

    // 绘制脚印形状
    final footPaint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.fill;

    // 脚印主体（椭圆形）
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x + offset, y), width: 6.w, height: 8.h),
      footPaint,
    );

    // 拖尾效果 - 淡出的小点
    for (int i = 1; i <= 3; i++) {
      final trailY = y - i * 6.h;
      final trailAlpha = 0.3 - i * 0.1;
      canvas.drawCircle(
        Offset(x, trailY),
        2.r,
        Paint()..color = color.withValues(alpha: trailAlpha.clamp(0, 1)),
      );
    }
  }

  /// 自驾动画 - 小车图标 + 水平轻微晃动
  void _drawCarAnimation(Canvas canvas, Size size, double x, double y) {
    // 小车轻微左右晃动
    final sway = 2.w * (progress - 0.5).abs() * 2;

    // 绘制小车形状（简化的矩形+圆角）
    final carPaint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;

    // 车身
    final carRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x + sway, y), width: 8.w, height: 5.h),
      Radius.circular(1.r),
    );
    canvas.drawRRect(carRect, carPaint);

    // 车轮（两个小圆点）
    final wheelPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(x + sway - 2.w, y + 2.h), 1.5.r, wheelPaint);
    canvas.drawCircle(Offset(x + sway + 2.w, y + 2.h), 1.5.r, wheelPaint);

    // 速度线效果
    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.3)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (int i = 1; i <= 2; i++) {
      canvas.drawLine(
        Offset(x + sway + 4.w, y - i.h),
        Offset(x + sway + 6.w, y - i.h),
        linePaint,
      );
    }
  }

  /// 公交动画 - 长条形 + 多个小窗户
  void _drawBusAnimation(Canvas canvas, Size size, double x, double y) {
    final busPaint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.fill;

    // 公交车身（长方形）
    final busRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, y), width: 10.w, height: 5.h),
      Radius.circular(1.r),
    );
    canvas.drawRRect(busRect, busPaint);

    // 窗户（3个小方块）
    final windowPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;
    for (int i = 0; i < 3; i++) {
      canvas.drawRect(
        Rect.fromCenter(center: Offset(x - 3.w + i * 3.w, y - 1.h), width: 2.w, height: 2.h),
        windowPaint,
      );
    }
  }

  /// 地铁动画 - 快速移动的光点 + 轨道线
  void _drawMetroAnimation(Canvas canvas, Size size, double x, double y) {
    // 轨道线（虚线效果）
    final trackPaint = Paint()
      ..color = color.withValues(alpha: 0.2)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(x - 4.w, 0), Offset(x - 4.w, size.height), trackPaint);
    canvas.drawLine(Offset(x + 4.w, 0), Offset(x + 4.w, size.height), trackPaint);

    // 地铁图标（圆头方尾）
    final metroPaint = Paint()
      ..color = color.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    final metroRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, y), width: 8.w, height: 4.h),
      Radius.circular(2.r),
    );
    canvas.drawRRect(metroRect, metroPaint);

    // 光晕效果（快速移动的感觉）
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.4),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(x, y), radius: 10.r));
    canvas.drawCircle(Offset(x, y), 10.r, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _TransportAnimationPainter oldDelegate) {
    return progress != oldDelegate.progress ||
        transportType != oldDelegate.transportType ||
        color != oldDelegate.color;
  }
}