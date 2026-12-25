import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/app_tokens.dart';
import '../ui/map_ambience_background.dart';

class EmptyWidget extends StatelessWidget {
  final String message;
  final IconData icon;
  final Widget? action;

  const EmptyWidget({
    super.key,
    required this.message,
    this.icon = CupertinoIcons.tray,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const RouteMotif(),
          SizedBox(height: 16.h),
          Icon(
            icon,
            size: 64.sp,
            color: context.tokens.outline,
          ),
          SizedBox(height: 16.h),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          if (action != null) ...[
            SizedBox(height: 24.h),
            action!,
          ],
        ],
      ),
    );
  }
}
