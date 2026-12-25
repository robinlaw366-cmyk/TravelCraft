import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:io' show Platform;

import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../providers/guide_provider.dart';
import '../../services/local_guide_store.dart';
import '../../services/weather_service.dart';
import '../../widgets/guide/weather_strip.dart';
import '../../utils/app_date_utils.dart';
import '../../utils/budget.dart';
import '../../utils/today_copilot.dart';
import '../../widgets/common/app_toast.dart';
import '../map/location_picker_page.dart';
import '../../theme/app_tokens.dart';

/// 今日副驾：当天站点时间线 + 下一站突出 + 打勾 + 相邻段估算。
class TodayCopilotPage extends StatefulWidget {
  final Guide guide;
  final List<CardItem> cards;

  /// 测试/截图可注入固定时间。
  final DateTime? nowOverride;

  /// 测试/截图注入假天气服务；null 走真实 Open-Meteo。
  final WeatherService? weatherService;

  const TodayCopilotPage({
    super.key,
    required this.guide,
    required this.cards,
    this.nowOverride,
    this.weatherService,
  });

  @override
  State<TodayCopilotPage> createState() => _TodayCopilotPageState();
}

class _TodayCopilotPageState extends State<TodayCopilotPage> {
  final LocalGuideStore _store = LocalGuideStore();
  Set<String> _checked = {};
  Set<String> _skipped = {};
  late List<CardItem> _cards;

  DateTime get _now => widget.nowOverride ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _cards = List.of(widget.cards);
    _loadChecked();
  }

  Future<void> _loadChecked() async {
    final id = widget.guide.objectId;
    if (id == null) return;
    final checked = await _store.loadCheckedStops(id);
    final skipped = await _store.loadSkippedStops(id);
    if (mounted) {
      setState(() {
        _checked = checked;
        _skipped = skipped;
      });
    }
  }

  Future<void> _toggleChecked(CardItem card) async {
    final id = card.objectId;
    if (id == null) return;
    setState(() {
      if (!_checked.remove(id)) _checked.add(id);
    });
    final guideId = widget.guide.objectId;
    if (guideId != null) {
      await _store.saveCheckedStops(guideId, _checked);
    }
  }

  Future<void> _toggleSkipped(CardItem card) async {
    final id = card.objectId;
    if (id == null) return;
    setState(() {
      if (!_skipped.remove(id)) _skipped.add(id);
    });
    final guideId = widget.guide.objectId;
    if (guideId != null) await _store.saveSkippedStops(guideId, _skipped);
    if (mounted) {
      AppToast.show(context,
          message: _skipped.contains(id) ? '已跳过本站，可随时恢复' : '已恢复本站');
    }
  }

  Future<void> _delayNextStop(CardItem next, List<CardItem> dayCards) async {
    var delay = 30;
    List<ShiftedStop> preview() => shiftStopTimes(dayCards,
        fromCardId: next.objectId ?? '', delayMinutes: delay);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final shifted = preview();
          return AlertDialog(
            title: const Text('延误顺延'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final minutes in [15, 30, 60])
                      ChoiceChip(
                        label: Text('$minutes 分钟'),
                        selected: delay == minutes,
                        onSelected: (_) =>
                            setDialogState(() => delay = minutes),
                      ),
                  ],
                ),
                SizedBox(height: 12.h),
                if (shifted.isEmpty)
                  const Text('后续站点没有填时间，无需顺延')
                else
                  for (final item in shifted)
                    Padding(
                      padding: EdgeInsets.only(bottom: 4.h),
                      child: Text(
                        '${item.card.locationName}：${item.oldTime} → ${item.newTime}'
                        '${item.capped ? '（封顶）' : ''}',
                        style: TextStyle(fontSize: 13.sp),
                      ),
                    ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: shifted.isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: const Text('确认顺延'),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;
    final shifted = preview();
    final updated = [
      for (final item in shifted) item.card.copyWith(time: item.newTime)
    ];
    final provider = context.read<GuideProvider>();
    final ok = await provider.updateCards(updated);
    if (!mounted) return;
    if (ok) {
      setState(() {
        final byId = {for (final c in updated) c.objectId: c};
        _cards = [for (final c in _cards) byId[c.objectId] ?? c];
      });
      AppToast.success(context, message: '已顺延 $delay 分钟');
    } else {
      AppToast.error(context, message: '顺延失败，请重试');
    }
  }

  Future<void> _copyCoordinates(CardItem card) async {
    if (!card.hasLocation) return;
    await Clipboard.setData(ClipboardData(
      text: '${card.locationName} '
          '${card.latitude!.toStringAsFixed(6)},'
          '${card.longitude!.toStringAsFixed(6)}',
    ));
    if (mounted) AppToast.success(context, message: '坐标已复制，可粘贴到导航 app');
  }

  /// 一键导航：调起系统地图（规格：不复制坐标为默认路径）。
  /// 存储坐标为 GCJ-02：高德/苹果地图直接可用；失败回退复制坐标。
  Future<void> _navigate(CardItem card) async {
    if (!card.hasLocation) return;
    final lat = card.latitude!;
    final lng = card.longitude!;
    final name = Uri.encodeComponent(card.locationName);
    final candidates = <Uri>[
      if (Platform.isIOS)
        Uri.parse('https://maps.apple.com/?daddr=$lat,$lng&q=$name'),
      Uri.parse(
          'amapuri://route/plan/?dlat=$lat&dlon=$lng&dname=$name&dev=0&t=0'),
      if (Platform.isAndroid)
        Uri.parse('geo:$lat,$lng?q=$lat,$lng($name)'),
      Uri.parse('https://maps.apple.com/?daddr=$lat,$lng&q=$name'),
    ];
    for (final uri in candidates) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {}
    }
    await _copyCoordinates(card);
  }

  void _openMap(CardItem card) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerPage(
          initialLatitude: card.latitude,
          initialLongitude: card.longitude,
          initialName: card.locationName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final copilot = pickCopilotDay(widget.guide, _cards, _now);
    final next = copilot.isToday
        ? nextStop(copilot.cards, _now, _checked, skippedIds: _skipped)
        : (copilot.cards.isEmpty ? null : copilot.cards.first);
    final doneCount =
        copilot.cards.where((c) => _checked.contains(c.objectId)).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(CupertinoIcons.chevron_back,
              color: context.tokens.ink, size: 22),
          tooltip: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Text(copilot.isToday ? '今日副驾' : '行程副驾'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 32.h),
        children: [
          Text(
            widget.guide.title,
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: context.tokens.ink,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            AppDateUtils.formatDateCN(copilot.day),
            style: TextStyle(
              fontSize: 15.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            '${copilot.note}'
            '${copilot.cards.isEmpty ? '' : ' · 已完成 $doneCount/${copilot.cards.length} 站'}',
            style: TextStyle(
              fontSize: 13.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          // 当天天气（失败静默隐藏）
          WeatherStrip(
            cards: copilot.cards.isEmpty ? _cards : copilot.cards,
            startDate: widget.guide.startDate,
            endDate: widget.guide.endDate,
            onlyDay: copilot.day,
            service: widget.weatherService,
            margin: EdgeInsets.only(top: 12.h),
          ),
          SizedBox(height: 16.h),
          if (next != null) _buildNextStopCard(next, copilot.isToday, isDark),
          if (copilot.cards.isEmpty)
            Padding(
              padding: EdgeInsets.only(top: 48.h),
              child: Center(
                child: Text(
                  copilot.isToday ? '今天没有安排，睡个懒觉或去攻略里加一站' : '这一天还没有站点，去攻略里添加吧',
                  style: TextStyle(
                    color: context.tokens.inkSecondary,
                  ),
                ),
              ),
            ),
          for (var i = 0; i < copilot.cards.length; i++) ...[
            _buildStopRow(copilot.cards[i],
                isNext: copilot.cards[i] == next, isDark: isDark),
            if (i < copilot.cards.length - 1)
              _buildLeg(copilot.cards[i], copilot.cards[i + 1], isDark),
          ],
        ],
      ),
    );
  }

  Widget _buildNextStopCard(CardItem next, bool isToday, bool isDark) {
    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isToday ? '下一站' : '第一站',
            style: TextStyle(fontSize: 13.sp, color: context.tokens.primary),
          ),
          SizedBox(height: 4.h),
          Text(
            '${next.time ?? ''} ${next.locationName}'.trim(),
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.w600,
              color: context.tokens.ink,
            ),
          ),
          if (isToday) ...[
            SizedBox(height: 4.h),
            Text(
              nextStopCountdown(next, _now),
              style: TextStyle(
                  fontSize: 13.sp, color: context.tokens.inkSecondary),
            ),
          ],
          if (isToday) ...[
            SizedBox(height: 12.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _delayNextStop(
                      next, pickCopilotDay(widget.guide, _cards, _now).cards),
                  icon: const Icon(CupertinoIcons.clock, size: 16),
                  label: const Text('延误顺延'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.tokens.buttonForeground,
                    side: BorderSide(color: context.tokens.buttonBorder),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _toggleSkipped(next),
                  icon: const Icon(CupertinoIcons.forward_end, size: 16),
                  label: const Text('跳过本站'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.tokens.buttonForeground,
                    side: BorderSide(color: context.tokens.buttonBorder),
                  ),
                ),
                if (next.hasLocation)
                  FilledButton.icon(
                    onPressed: () => _navigate(next),
                    icon: const Icon(CupertinoIcons.location_fill, size: 16),
                    label: const Text('一键导航'),
                    style: FilledButton.styleFrom(
                      backgroundColor: context.tokens.buttonTintStrong,
                      foregroundColor: context.tokens.buttonForeground,
                    ),
                  ),
                if (next.hasLocation)
                  OutlinedButton.icon(
                    onPressed: () => _openMap(next),
                    icon: const Icon(CupertinoIcons.map, size: 16),
                    label: const Text('在地图看'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.tokens.buttonForeground,
                      side: BorderSide(color: context.tokens.buttonBorder),
                    ),
                  ),
                if (next.hasLocation)
                  OutlinedButton.icon(
                    onPressed: () => _copyCoordinates(next),
                    icon: const Icon(CupertinoIcons.doc_on_doc, size: 16),
                    label: const Text('复制坐标'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.tokens.buttonForeground,
                      side: BorderSide(color: context.tokens.buttonBorder),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStopRow(CardItem card,
      {required bool isNext, required bool isDark}) {
    final checked = _checked.contains(card.objectId);
    final skipped = _skipped.contains(card.objectId);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: isNext
            ? Border.all(color: context.tokens.primary, width: 1.5)
            : null,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _toggleChecked(card),
            icon: Icon(
              checked
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.circle,
              color: checked ? context.tokens.primary : context.tokens.inkHint,
            ),
            tooltip: checked ? '取消完成' : '标记完成',
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.locationName,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: isNext ? FontWeight.w600 : FontWeight.normal,
                    color: (checked || skipped)
                        ? context.tokens.inkHint
                        : context.tokens.ink,
                    decoration: (checked || skipped)
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                Text(
                  [
                    if (card.time != null) card.time!,
                    card.type.displayName,
                    if (card.estimatedCost != null)
                      '预计 ${card.estimatedCostAuto ? '约' : ''}${formatMoney(card.estimatedCost!)}',
                    if (!card.hasLocation) '无坐标',
                    if (skipped) '已跳过',
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: context.tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (skipped)
            TextButton(
              onPressed: () => _toggleSkipped(card),
              child: const Text('恢复'),
            ),
          if (card.hasLocation)
            IconButton(
              onPressed: () => _navigate(card),
              icon: Icon(CupertinoIcons.location_fill,
                  size: 18.sp, color: context.tokens.primary),
              tooltip: '一键导航',
            ),
        ],
      ),
    );
  }

  Widget _buildLeg(CardItem from, CardItem to, bool isDark) {
    final leg = estimateLeg(from, to);
    final transport = from.nextTransport;
    return Padding(
      padding: EdgeInsets.only(left: 36.w, top: 6.h, bottom: 6.h),
      child: Row(
        children: [
          Icon(CupertinoIcons.arrow_down,
              size: 12.sp, color: context.tokens.inkHint),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              leg == null
                  ? '距离未知（缺坐标）'
                  : '${transport?.displayName ?? '前往下一站'} '
                      '${leg.distanceText} · ${leg.durationText}（估算）',
              style: TextStyle(
                fontSize: 13.sp,
                color: context.tokens.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
