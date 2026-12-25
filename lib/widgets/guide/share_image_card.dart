import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../theme/app_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../../utils/memory_stats.dart';
import '../common/app_toast.dart';

/// 手账分享图卡片：固定宽约 340.w、高度随内容自适应，
/// 供 [shareGuideImage] 用 RepaintBoundary 截图后分享，
/// 也可单独预览。配色全部走 context.tokens（深浅色自动切换）。
///
/// 版式：青绿渐变头部（标题/目的地/日期）+ 浅薄荷底上的不透明白卡
/// （按天分组的站点、每晚三句话、足迹数据），珊瑚作路线点缀。
/// 站点最多展示 [_maxStations] 站，超出以「等 N 站」收尾，
/// 避免长行程把分享图拉得过长。所有文本都设了 ellipsis/maxLines，
/// 截图测试字体下也不会溢出。
class ShareImageCard extends StatelessWidget {
  final Guide guide;
  final List<CardItem> cards;

  /// 每晚三句话（可为空；空行会被过滤，最多展示 3 句）。
  final List<String> nightlyNote;

  /// 足迹数据；为 null 时不展示足迹行。
  final FootprintStats? stats;

  const ShareImageCard({
    super.key,
    required this.guide,
    required this.cards,
    this.nightlyNote = const [],
    this.stats,
  });

  static const int _maxStations = 12;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final noteLines = nightlyNote
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(3)
        .toList();

    return Container(
      width: 340.w,
      decoration: BoxDecoration(
        color: t.background,
        borderRadius: BorderRadius.circular(24.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(t),
          Padding(
            padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 12.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStationsCard(t),
                if (noteLines.isNotEmpty) ...[
                  SizedBox(height: 10.h),
                  _buildNightlyCard(t, noteLines),
                ],
                if (stats != null) ...[
                  SizedBox(height: 10.h),
                  _buildStatsCard(t, stats!),
                ],
                SizedBox(height: 12.h),
                Text(
                  '来自旅记 TravelCraft',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.inkHint,
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(AppTokens t) {
    // 渐变上统一用白色文字（深色令牌的 primaryGradient 已压暗保对比度），
    // 不用 onPrimary：深色下 onPrimary 是深绿字，配压暗渐变会糊。
    const onGradient = Colors.white;
    return Container(
      decoration: BoxDecoration(gradient: t.primaryGradient),
      padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 16.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7.w,
                height: 7.w,
                decoration: BoxDecoration(
                  color: t.accent,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  '旅记手账',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onGradient.withValues(alpha: 0.85),
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            guide.title.isEmpty ? '未命名行程' : guide.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: onGradient,
              fontSize: 21.sp,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              Icon(CupertinoIcons.placemark,
                  size: 14.sp, color: onGradient.withValues(alpha: 0.9)),
              SizedBox(width: 4.w),
              Expanded(
                child: Text(
                  guide.destination,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onGradient.withValues(alpha: 0.95),
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Row(
            children: [
              Icon(CupertinoIcons.calendar,
                  size: 14.sp, color: onGradient.withValues(alpha: 0.9)),
              SizedBox(width: 4.w),
              Expanded(
                child: Text(
                  '${AppDateUtils.formatDateRange(guide.startDate, guide.endDate)}'
                  ' · ${guide.days}天',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onGradient.withValues(alpha: 0.9),
                    fontSize: 12.sp,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStationsCard(AppTokens t) {
    final sorted = List<CardItem>.from(cards)
      ..sort((a, b) {
        final byDay =
            DateTime(a.travelDate.year, a.travelDate.month, a.travelDate.day)
                .compareTo(DateTime(
                    b.travelDate.year, b.travelDate.month, b.travelDate.day));
        if (byDay != 0) return byDay;
        return a.sortOrder.compareTo(b.sortOrder);
      });
    final shown = sorted.take(_maxStations).toList();
    final remaining = sorted.length - shown.length;

    final children = <Widget>[];
    if (shown.isEmpty) {
      children.add(
        Text(
          '还没有站点，先去添加行程吧',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: t.inkSecondary, fontSize: 13.sp),
        ),
      );
    } else {
      DateTime? currentDay;
      var dayIndex = 0;
      for (final card in shown) {
        final day = DateTime(
            card.travelDate.year, card.travelDate.month, card.travelDate.day);
        if (day != currentDay) {
          currentDay = day;
          dayIndex++;
          if (children.isNotEmpty) children.add(SizedBox(height: 10.h));
          children.add(_buildDayHeader(t, dayIndex, day));
          children.add(SizedBox(height: 6.h));
        }
        children.add(_buildStationRow(t, card));
      }
      if (remaining > 0) {
        children.add(SizedBox(height: 6.h));
        children.add(
          Padding(
            padding: EdgeInsets.only(left: 15.w),
            child: Text(
              '… 等 $remaining 站',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.accentInk,
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(AppRadius.card.r),
        boxShadow: t.cardShadow,
      ),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildDayHeader(AppTokens t, int dayIndex, DateTime day) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
          decoration: BoxDecoration(
            color: t.primaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.pill.r),
          ),
          child: Text(
            '第$dayIndex天',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.onPrimaryContainer,
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            AppDateUtils.formatDateCN(day),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.inkHint, fontSize: 11.sp),
          ),
        ),
      ],
    );
  }

  Widget _buildStationRow(AppTokens t, CardItem card) {
    final dotColor = switch (card.type) {
      CardType.spot => t.spot,
      CardType.food => t.food,
      CardType.hotel => t.hotel,
    };
    final time = card.time?.trim() ?? '';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 5.h),
            child: Container(
              width: 7.w,
              height: 7.w,
              decoration:
                  BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
          ),
          SizedBox(width: 8.w),
          if (time.isNotEmpty) ...[
            Text(
              time,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.inkHint,
                fontSize: 12.sp,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            SizedBox(width: 8.w),
          ],
          Expanded(
            child: Text(
              card.locationName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.ink,
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
          SizedBox(width: 8.w),
          Text(
            card.type.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.inkHint, fontSize: 11.sp),
          ),
        ],
      ),
    );
  }

  Widget _buildNightlyCard(AppTokens t, List<String> noteLines) {
    return Container(
      decoration: BoxDecoration(
        color: t.accentContainer,
        borderRadius: BorderRadius.circular(AppRadius.card.r),
      ),
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.moon_fill, size: 14.sp, color: t.accentInk),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  '每晚三句话',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.accentInk,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          for (final line in noteLines)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 2.h),
              child: Text(
                '· $line',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.ink,
                  fontSize: 13.sp,
                  height: 1.4,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatsCard(AppTokens t, FootprintStats stats) {
    final items = <(int, String)>[
      (stats.completedGuides, '趟旅行'),
      (stats.cities, '座城市'),
      (stats.places, '个地点'),
      (stats.travelDays, '天在路上'),
    ];
    return Container(
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(AppRadius.card.r),
        boxShadow: t.cardShadow,
      ),
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.h),
      child: Row(
        children: [
          for (final (value, label) in items)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$value',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.primary,
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.inkSecondary, fontSize: 11.sp),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 弹窗预览手账卡，点「分享图片」截图（3x）生成 PNG 并走系统分享。
/// 生成或分享失败时 toast 提示，不抛错给调用方。
Future<void> shareGuideImage(
  BuildContext context, {
  required Guide guide,
  required List<CardItem> cards,
  List<String> nightlyNote = const [],
  FootprintStats? stats,
}) async {
  final boundaryKey = GlobalKey();
  var sharing = false;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final t = dialogContext.tokens;
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 24.h),
        child: StatefulBuilder(
          builder: (context, setState) {
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RepaintBoundary(
                    key: boundaryKey,
                    child: ShareImageCard(
                      guide: guide,
                      cards: cards,
                      nightlyNote: nightlyNote,
                      stats: stats,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Container(
                    width: 340.w,
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: t.card,
                      borderRadius: BorderRadius.circular(AppRadius.card.r),
                      boxShadow: t.raisedShadow,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: sharing
                                ? null
                                : () => Navigator.of(dialogContext).pop(),
                            child: Text(
                              '取消',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.inkSecondary,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: sharing
                                ? null
                                : () async {
                                    setState(() => sharing = true);
                                    final ok = await _captureAndShare(
                                      boundaryKey,
                                      guide,
                                    );
                                    if (!dialogContext.mounted) return;
                                    if (ok) {
                                      Navigator.of(dialogContext).pop();
                                    } else {
                                      setState(() => sharing = false);
                                      AppToast.error(
                                        dialogContext,
                                        message: '生成分享图失败，请重试',
                                      );
                                    }
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: t.buttonTintStrong,
                              foregroundColor: t.buttonForeground,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill.r),
                              ),
                            ),
                            icon: sharing
                                ? SizedBox(
                                    width: 16.w,
                                    height: 16.w,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: t.onPrimary,
                                    ),
                                  )
                                : Icon(CupertinoIcons.share, size: 16.sp),
                            label: Text(
                              '分享图片',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

/// 截图并分享；成功返回 true，任何一步失败返回 false（由调用方 toast）。
Future<bool> _captureAndShare(GlobalKey boundaryKey, Guide guide) async {
  try {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return false;
    final image = await renderObject.toImage(pixelRatio: 3);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) return false;
    final bytes = byteData.buffer.asUint8List();
    final safeName = guide.destination
        .replaceAll(RegExp(r'[^\w\u4e00-\u9fa5-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    await Share.shareXFiles(
      [
        XFile.fromData(
          bytes,
          name: safeName.isEmpty
              ? 'travelcraft-share.png'
              : 'travelcraft-$safeName.png',
          mimeType: 'image/png',
        ),
      ],
      subject: guide.title,
    );
    return true;
  } catch (_) {
    return false;
  }
}
