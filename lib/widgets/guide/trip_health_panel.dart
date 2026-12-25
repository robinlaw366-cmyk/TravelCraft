import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../utils/trip_health.dart';
import '../../theme/app_tokens.dart';

/// 行程体检面板：攻略详情内展示，内容层保持不透明（玻璃只给导航层）。
class TripHealthPanel extends StatefulWidget {
  final Guide guide;
  final List<CardItem> cards;

  const TripHealthPanel({super.key, required this.guide, required this.cards});

  @override
  State<TripHealthPanel> createState() => _TripHealthPanelState();
}

class _TripHealthPanelState extends State<TripHealthPanel> {
  bool _expanded = true;

  Color _severityColor(HealthSeverity severity) => switch (severity) {
        HealthSeverity.serious => context.tokens.error,
        HealthSeverity.warning => context.tokens.warning,
        HealthSeverity.suggestion => context.tokens.primary,
      };

  IconData _severityIcon(HealthSeverity severity) => switch (severity) {
        HealthSeverity.serious => CupertinoIcons.exclamationmark_circle,
        HealthSeverity.warning => CupertinoIcons.exclamationmark_triangle,
        HealthSeverity.suggestion => CupertinoIcons.lightbulb,
      };

  @override
  Widget build(BuildContext context) {
    final report = analyzeTrip(widget.guide, widget.cards);
    final scoreColor = report.score >= 85
        ? context.tokens.primary
        : report.score >= 65
            ? context.tokens.warning
            : context.tokens.error;

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: scoreColor, width: 2.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${report.score}',
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w600,
                      color: scoreColor,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '行程体检',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                          color: context.tokens.ink,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        report.summary,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: context.tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _expanded
                      ? CupertinoIcons.chevron_up
                      : CupertinoIcons.chevron_down,
                  color: context.tokens.inkSecondary,
                ),
              ],
            ),
          ),
          if (_expanded) ...[
            SizedBox(height: 12.h),
            if (report.isHealthy)
              Row(
                children: [
                  Icon(CupertinoIcons.checkmark_circle,
                      color: context.tokens.primary, size: 20.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      '站点数量、距离和时间节奏都没发现问题，出发吧。',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: context.tokens.inkSecondary,
                      ),
                    ),
                  ),
                ],
              )
            else
              for (final issue in report.issues.take(6))
                Padding(
                  padding: EdgeInsets.only(bottom: 12.h),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(_severityIcon(issue.severity),
                          color: _severityColor(issue.severity), size: 20.sp),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    issue.title,
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w600,
                                      color: context.tokens.ink,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 6.w),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 6.w, vertical: 1.h),
                                  decoration: BoxDecoration(
                                    color: _severityColor(issue.severity)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6.r),
                                  ),
                                  child: Text(
                                    issue.severity.label,
                                    style: TextStyle(
                                      fontSize: 11.sp,
                                      color: _severityColor(issue.severity),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              issue.detail,
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: context.tokens.inkSecondary,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              '改法：${issue.action}',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: context.tokens.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            if (report.issues.length > 6)
              Text(
                '还有 ${report.issues.length - 6} 条提示，改完上面几条再看。',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: context.tokens.inkSecondary,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
