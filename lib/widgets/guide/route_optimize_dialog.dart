import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../theme/app_tokens.dart';
import '../../utils/route_optimizer.dart';

/// 「一键优化顺序」确认弹窗：展示优化前后总距离与新顺序，
/// 用户确认后才应用（返回 true）。
class RouteOptimizeDialog extends StatelessWidget {
  final GuideOptimization result;

  const RouteOptimizeDialog({super.key, required this.result});

  static Future<bool> show(
    BuildContext context,
    GuideOptimization result,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RouteOptimizeDialog(result: result),
    );
    return confirmed ?? false;
  }

  String _km(double v) => v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final changedDays = result.days.where((d) => d.changed).toList();
    final savedPercent = result.beforeKm > 0
        ? (result.savedKm / result.beforeKm * 100).round()
        : 0;

    return AlertDialog(
      title: const Text('优化行程顺序'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 总距离对比
              Container(
                padding: EdgeInsets.all(12.r),
                decoration: BoxDecoration(
                  color: tokens.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('优化前',
                              style: TextStyle(
                                  fontSize: 12.sp,
                                  color: tokens.onPrimaryContainer)),
                          Text('${_km(result.beforeKm)} 公里',
                              style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.onPrimaryContainer)),
                        ],
                      ),
                    ),
                    Icon(CupertinoIcons.arrow_right,
                        color: tokens.onPrimaryContainer, size: 18.sp),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('优化后',
                              style: TextStyle(
                                  fontSize: 12.sp,
                                  color: tokens.onPrimaryContainer)),
                          Text('${_km(result.afterKm)} 公里',
                              style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.onPrimaryContainer)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                '预计少走约 ${_km(result.savedKm)} 公里（$savedPercent%），'
                '按站点间直线距离估算。住宿保持在当天最后。',
                style: TextStyle(fontSize: 12.sp, color: tokens.inkSecondary),
              ),
              for (final day in changedDays) ...[
                SizedBox(height: 14.h),
                Text(
                  '${day.day.month}月${day.day.day}日 · '
                  '${_km(day.beforeKm)} → ${_km(day.afterKm)} 公里',
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: tokens.ink,
                  ),
                ),
                SizedBox(height: 6.h),
                for (var i = 0; i < day.after.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: 4.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 20.w,
                          height: 20.w,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: tokens.accentContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w600,
                              color: tokens.accentInk,
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            day.after[i].locationName,
                            style:
                                TextStyle(fontSize: 13.sp, color: tokens.ink),
                          ),
                        ),
                        if (!day.after[i].hasLocation)
                          Text('无坐标·原位',
                              style: TextStyle(
                                  fontSize: 11.sp, color: tokens.inkHint)),
                      ],
                    ),
                  ),
              ],
              if (result.movedTimedNames.isNotEmpty) ...[
                SizedBox(height: 12.h),
                Container(
                  padding: EdgeInsets.all(10.r),
                  decoration: BoxDecoration(
                    color: tokens.warningContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(CupertinoIcons.clock,
                          size: 16.sp, color: tokens.warningInk),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Text(
                          '以下站点已定时间，顺序变化后时间不会自动改，'
                          '请复核：${result.movedTimedNames.join('、')}',
                          style: TextStyle(
                              fontSize: 12.sp, color: tokens.warningInk),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (result.noLocationCount > 0) ...[
                SizedBox(height: 8.h),
                Text(
                  '${result.noLocationCount} 个无坐标站点保持原位置，'
                  '补上坐标后优化更准。',
                  style: TextStyle(fontSize: 12.sp, color: tokens.inkSecondary),
                ),
              ],
              SizedBox(height: 8.h),
              Text(
                '应用后，变动当天的交通距离/时长会清空（交通方式保留）。',
                style: TextStyle(fontSize: 12.sp, color: tokens.inkSecondary),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('应用新顺序'),
        ),
      ],
    );
  }
}
