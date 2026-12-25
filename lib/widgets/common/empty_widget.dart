import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/paper_tokens.dart';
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
    final paper = context.paper;
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: paper.paperCard,
          borderRadius: BorderRadius.circular(PaperRadius.card),
          border: Border.all(color: paper.hairlineWarm, width: 0.8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const RouteMotif(),
            SizedBox(height: 16.h),
            Icon(
              icon,
              size: 64.sp,
              color: paper.inkWarmSecondary,
            ),
            SizedBox(height: 16.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.sp,
                color: paper.inkWarmSecondary,
              ),
            ),
            if (action != null) ...[
              SizedBox(height: 24.h),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
