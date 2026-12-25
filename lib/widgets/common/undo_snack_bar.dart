import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../theme/app_tokens.dart';

/// 统一撤销条（规格第八节删除原则）：非危险删除立即生效，
/// 5 秒内可撤销，不弹窗。整份攻略/清空等危险删除仍走确认框。
///
/// 形态：iOS 式深色悬浮胶囊（墨底 + 底色字，深浅色自动反转），
/// 零外阴影（阴影规范），撤销动作青绿点缀、热区 ≥44。
void showUndoSnackBar(
  BuildContext context, {
  required String message,
  required VoidCallback onUndo,
  Duration duration = const Duration(seconds: 5),
}) {
  final tokens = context.tokens;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: tokens.ink,
      elevation: 0,
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 96.h),
      padding: EdgeInsets.fromLTRB(16.w, 6.h, 8.w, 6.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      content: Text(
        message,
        // 继承主题字族（截图 harness/自定义字体下不豆腐）。
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(fontSize: 14.sp, color: tokens.background),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      action: SnackBarAction(
        label: '撤销',
        textColor: tokens.primaryContainer,
        onPressed: onUndo,
      ),
    ),
  );
}
