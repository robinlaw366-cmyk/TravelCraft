import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../services/local_guide_store.dart';
import '../../services/weather_service.dart';
import '../../widgets/guide/weather_strip.dart';
import '../../theme/design_tokens.dart';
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

  DateTime get _now => widget.nowOverride ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadChecked();
  }

  Future<void> _loadChecked() async {
    final id = widget.guide.objectId;
    if (id == null) return;
    final checked = await _store.loadCheckedStops(id);
    if (mounted) setState(() => _checked = checked);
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

  Future<void> _copyCoordinates(CardItem card) async {
    if (!card.hasLocation) return;
    await Clipboard.setData(ClipboardData(
      text: '${card.locationName} '
          '${card.latitude!.toStringAsFixed(6)},'
          '${card.longitude!.toStringAsFixed(6)}',
    ));
    if (mounted) AppToast.success(context, message: '坐标已复制，可粘贴到导航 app');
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
    final copilot = pickCopilotDay(widget.guide, widget.cards, _now);
    final next = copilot.isToday
        ? nextStop(copilot.cards, _now, _checked)
        : (copilot.cards.isEmpty ? null : copilot.cards.first);
    final doneCount =
        copilot.cards.where((c) => _checked.contains(c.objectId)).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(copilot.isToday ? '今日副驾' : '行程副驾'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 32.h),
        children: [
          Text(
            '${widget.guide.title} · ${AppDateUtils.formatDateCN(copilot.day)}',
            style: TextStyle(
              fontSize: 17.sp,
              fontWeight: FontWeight.bold,
              color: context.tokens.ink,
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
            cards: copilot.cards.isEmpty ? widget.cards : copilot.cards,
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
        gradient: context.tokens.primaryGradient,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isToday ? '下一站' : '第一站',
            style: TextStyle(fontSize: 12.sp, color: Colors.white70),
          ),
          SizedBox(height: 4.h),
          Text(
            '${next.time ?? ''} ${next.locationName}'.trim(),
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          if (isToday) ...[
            SizedBox(height: 4.h),
            Text(
              nextStopCountdown(next, _now),
              style: TextStyle(fontSize: 13.sp, color: Colors.white),
            ),
          ],
          if (next.hasLocation) ...[
            SizedBox(height: 12.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openMap(next),
                  icon: const Icon(Icons.map_outlined, size: 16),
                  label: const Text('在地图看'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _copyCoordinates(next),
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('复制坐标'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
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
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: isNext
            ? Border.all(color: context.tokens.primary, width: 1.5)
            : null,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _toggleChecked(card),
            icon: Icon(
              checked ? Icons.check_circle : Icons.radio_button_unchecked,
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
                    fontWeight: isNext ? FontWeight.bold : FontWeight.normal,
                    color:
                        checked ? context.tokens.inkHint : context.tokens.ink,
                    decoration: checked ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  [
                    if (card.time != null) card.time!,
                    card.type.displayName,
                    if (card.estimatedCost != null)
                      '预计 ${formatMoney(card.estimatedCost!)}',
                    if (!card.hasLocation) '无坐标',
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: context.tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (card.hasLocation)
            IconButton(
              onPressed: () => _copyCoordinates(card),
              icon: Icon(Icons.copy_outlined,
                  size: 18.sp, color: context.tokens.inkSecondary),
              tooltip: '复制导航坐标',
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
      child: Text(
        leg == null
            ? '↓ 距离未知（缺坐标）'
            : '↓ ${transport?.displayName ?? '前往下一站'} '
                '${leg.distanceText} · ${leg.durationText}（估算）',
        style: TextStyle(
          fontSize: 12.sp,
          color: context.tokens.inkSecondary,
        ),
      ),
    );
  }
}
