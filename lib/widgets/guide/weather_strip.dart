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
/// 状态机（规格第八节反馈原则）：加载骨架 → 成功逐日天气；
/// 失败区分离线/超时/请求失败并给重试；无坐标说明原因；
/// 超出预报窗口说明不给无效重试。不阻塞行程本身。
/// - 坐标取当天/全程第一个有坐标站点（GCJ-02，服务层转 WGS-84）；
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

enum _WeatherPhase { loading, success, failed, noCoordinates }

class _WeatherStripState extends State<WeatherStrip> {
  List<DailyWeather>? _data;
  _WeatherPhase _phase = _WeatherPhase.loading;
  WeatherFailure? _failure;

  @override
  void initState() {
    super.initState();
    _data = widget.initialData;
    if (_data != null) {
      _phase = _WeatherPhase.success;
    } else {
      _load();
    }
  }

  @override
  void didUpdateWidget(WeatherStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialData != null) {
      _data = widget.initialData;
      _phase = _WeatherPhase.success;
    }
  }

  Future<void> _load() async {
    final located = locatedInDisplayOrder(widget.cards);
    if (located.isEmpty) {
      if (mounted) setState(() => _phase = _WeatherPhase.noCoordinates);
      return;
    }
    if (mounted) setState(() => _phase = _WeatherPhase.loading);
    final anchor = located.first;
    final service = widget.service ?? WeatherService();
    final result = await service.fetchDailyResult(
      gcjLat: anchor.latitude!,
      gcjLng: anchor.longitude!,
      start: widget.onlyDay ?? widget.startDate,
      end: widget.onlyDay ?? widget.endDate,
    );
    if (!mounted) return;
    setState(() {
      if (result.isSuccess) {
        _data = result.data;
        _phase = _WeatherPhase.success;
        _failure = null;
      } else {
        _phase = _WeatherPhase.failed;
        _failure = result.failure ?? WeatherFailure.requestFailed;
      }
    });
  }

  Widget _statusCard({
    required IconData icon,
    required String message,
    bool showRetry = false,
    bool skeleton = false,
  }) {
    final tokens = context.tokens;
    return Container(
      margin: widget.margin ?? EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18.sp, color: tokens.inkSecondary),
          SizedBox(width: 8.w),
          Expanded(
            child: skeleton
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(message,
                          style: TextStyle(
                              fontSize: 13.sp, color: tokens.inkSecondary)),
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          for (var i = 0; i < 3; i++) ...[
                            Container(
                              width: 64.w,
                              height: 40.h,
                              decoration: BoxDecoration(
                                color: tokens.backgroundAlt,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            SizedBox(width: 8.w),
                          ],
                        ],
                      ),
                    ],
                  )
                : Text(message,
                    style:
                        TextStyle(fontSize: 13.sp, color: tokens.inkSecondary)),
          ),
          if (showRetry)
            TextButton.icon(
              onPressed: _load,
              icon: const Icon(CupertinoIcons.arrow_clockwise, size: 15),
              label: const Text('重试'),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                foregroundColor: tokens.primary,
              ),
            ),
        ],
      ),
    );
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
    switch (_phase) {
      case _WeatherPhase.loading:
        return _statusCard(
          icon: CupertinoIcons.thermometer,
          message: '目的地天气加载中…',
          skeleton: true,
        );
      case _WeatherPhase.noCoordinates:
        // 无站点/无坐标时不占位刷存在感：有站点但缺坐标才说明。
        if (widget.cards.isEmpty) return const SizedBox.shrink();
        return _statusCard(
          icon: CupertinoIcons.location_slash,
          message: '站点还没有坐标，补上坐标后这里会显示目的地天气',
        );
      case _WeatherPhase.failed:
        final failure = _failure ?? WeatherFailure.requestFailed;
        return _statusCard(
          icon: CupertinoIcons.cloud,
          message: weatherFailureMessage(failure),
          // 超出预报窗口重试也没用，不给无效按钮。
          showRetry: failure != WeatherFailure.outOfWindow,
        );
      case _WeatherPhase.success:
        break;
    }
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
              maxTemp:
                  data.map((d) => d.tempMax).reduce((a, b) => a > b ? a : b),
              minTemp:
                  data.map((d) => d.tempMin).reduce((a, b) => a < b ? a : b),
              precipProbability: data
                  .map((d) => (d.precipitationProbability ?? 0).toDouble())
                  .reduce((a, b) => a > b ? a : b),
              hasRain: data.any((d) => isRainyCode(d.code)),
              hasSnow: data.any((d) =>
                  (d.code >= 71 && d.code <= 77) ||
                  d.code == 85 ||
                  d.code == 86),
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
