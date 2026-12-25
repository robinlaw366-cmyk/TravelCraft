import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../models/card_item.dart';
import '../../services/weather_service.dart';
import '../../theme/app_tokens.dart';
import '../../utils/alignment_rules.dart';
import '../../utils/card_order.dart';

/// 目的地天气条：按行程日期横向展示逐日天气。
///
/// - 坐标取当天/全程第一个有坐标站点（GCJ-02，服务层转 WGS-84）；
/// - 加载中不占位、失败或超出预报窗口静默不显示，不阻塞行程；
/// - 注明数据来源 Open-Meteo。
class WeatherStrip extends StatefulWidget {
  /// 行程卡片（用来取坐标）；无坐标时不显示。
  final List<CardItem> cards;
  final DateTime startDate;
  final DateTime endDate;

  /// 只显示这一天（副驾页）；null 显示全程逐日。
  final DateTime? onlyDay;

  /// 测试/截图注入假数据或假请求；null 走真实服务。
  final WeatherService? service;
  final List<DailyWeather>? initialData;

  /// 外边距，默认与详情页卡片对齐；副驾页 ListView 已有边距时传零左右。
  final EdgeInsets? margin;

  const WeatherStrip({
    super.key,
    required this.cards,
    required this.startDate,
    required this.endDate,
    this.onlyDay,
    this.service,
    this.initialData,
    this.margin,
  });

  @override
  State<WeatherStrip> createState() => _WeatherStripState();
}

class _WeatherStripState extends State<WeatherStrip> {
  List<DailyWeather>? _data;

  @override
  void initState() {
    super.initState();
    _data = widget.initialData;
    if (_data == null) _load();
  }

  @override
  void didUpdateWidget(WeatherStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialData != null) {
      _data = widget.initialData;
    }
  }

  Future<void> _load() async {
    final located = locatedInDisplayOrder(widget.cards);
    if (located.isEmpty) return;
    final anchor = located.first;
    final service = widget.service ?? WeatherService();
    final data = await service.fetchDaily(
      gcjLat: anchor.latitude!,
      gcjLng: anchor.longitude!,
      start: widget.onlyDay ?? widget.startDate,
      end: widget.onlyDay ?? widget.endDate,
    );
    if (mounted && data != null) setState(() => _data = data);
  }

  IconData _iconFor(int code) {
    if (code == 0 || code == 1) return CupertinoIcons.sun_max;
    if (code == 2 || code == 3) return CupertinoIcons.cloud;
    if (code == 45 || code == 48) return CupertinoIcons.cloud_fog;
    if (code >= 71 && code <= 77 || code == 85 || code == 86) {
      return CupertinoIcons.snow;
    }
    if (code >= 95) return CupertinoIcons.cloud_bolt;
    return CupertinoIcons.umbrella;
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null || data.isEmpty) return const SizedBox.shrink();
    final tokens = context.tokens;
    final tripStart = dayOf(widget.startDate);

    return Container(
      margin: widget.margin ?? EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.thermometer,
                  size: 16.sp, color: tokens.inkSecondary),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  '目的地天气',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: tokens.ink,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  '数据来源 Open-Meteo',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 11.sp, color: tokens.inkHint),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final day in data) ...[
                  _buildDayChip(day, tripStart),
                  SizedBox(width: 8.w),
                ],
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: 8.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(CupertinoIcons.bag,
                    size: 15.sp, color: tokens.inkSecondary),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    '穿衣建议：${clothingAdvice(data.first)}',
                    style:
                        TextStyle(fontSize: 12.sp, color: tokens.inkSecondary),
                  ),
                ),
              ],
            ),
          ),
          // 天气打包清单 + 出发前提醒（规格 1.12 双端同规则）
          Builder(builder: (context) {
            final summary = WeatherSummary(
              maxTemp: data.map((d) => d.tempMax).reduce((a, b) => a > b ? a : b),
              minTemp: data.map((d) => d.tempMin).reduce((a, b) => a < b ? a : b),
              precipProbability: data
                  .map((d) => (d.precipitationProbability ?? 0).toDouble())
                  .reduce((a, b) => a > b ? a : b),
              hasRain: data.any((d) => isRainyCode(d.code)),
              hasSnow: data.any((d) =>
                  (d.code >= 71 && d.code <= 77) || d.code == 85 || d.code == 86),
              hasThunder: data.any((d) => d.code >= 95),
            );
            final reminder = departureReminder(summary);
            return Padding(
              padding: EdgeInsets.only(top: 10.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('打包清单',
                      style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          color: tokens.ink)),
                  SizedBox(height: 6.h),
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      for (final item in packingChecklist(summary))
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: tokens.backgroundAlt,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(item,
                              style: TextStyle(
                                  fontSize: 12.sp, color: tokens.inkSecondary)),
                        ),
                    ],
                  ),
                  if (reminder != null) ...[
                    SizedBox(height: 8.h),
                    Text(reminder,
                        style: TextStyle(
                            fontSize: 12.sp, color: tokens.warningInk)),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDayChip(DailyWeather day, DateTime tripStart) {
    final tokens = context.tokens;
    final dayIndex = day.date.difference(tripStart).inDays + 1;
    final rainy = isRainyCode(day.code);
    return Semantics(
      label: '第$dayIndex天 ${day.label} ${day.tempRangeText}'
          '${day.precipitationProbability != null ? ' 降水概率${day.precipitationProbability}%' : ''}',
      child: Container(
        constraints: BoxConstraints(minWidth: 76.w),
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: rainy ? tokens.warningContainer : tokens.backgroundAlt,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              dayIndex >= 1
                  ? 'D$dayIndex · ${day.date.month}/${day.date.day}'
                  : '${day.date.month}/${day.date.day}',
              style: TextStyle(fontSize: 11.sp, color: tokens.inkSecondary),
            ),
            SizedBox(height: 4.h),
            Icon(_iconFor(day.code),
                size: 20.sp,
                color: rainy ? tokens.warningInk : tokens.inkSecondary),
            SizedBox(height: 4.h),
            Text(
              day.label,
              style: TextStyle(fontSize: 12.sp, color: tokens.ink),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              day.tempRangeText,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: tokens.ink,
              ),
            ),
            if (day.precipitationProbability != null)
              Text(
                '降水 ${day.precipitationProbability}%',
                style: TextStyle(fontSize: 11.sp, color: tokens.inkSecondary),
              ),
          ],
        ),
      ),
    );
  }
}
