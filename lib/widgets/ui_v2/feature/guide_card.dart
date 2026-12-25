// lib/widgets/ui_v2/feature/guide_card.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../models/guide.dart';
import '../../../config/preset_assets.dart';
import '../base/base_card.dart';
import '../../../theme/app_tokens.dart';

/// Guide card - simple click to view details
///
/// Features:
/// - Cover image with gradient overlay
/// - Title, destination, dates
/// - Days badge
/// - Click to enter detail page
class GuideCard extends StatelessWidget {
  final Guide guide;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final int? cardCount;

  const GuideCard({
    super.key,
    required this.guide,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.cardCount,
  });

  @override
  Widget build(BuildContext context) {
    return BaseCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          // Cover image
          SizedBox(
            width: double.infinity,
            height: 180.h,
            child: _buildCoverImage(context),
          ),

          // Gradient overlay
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 90.h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.7),
                  ],
                ),
              ),
            ),
          ),

          // Title and info
          Positioned(
            bottom: 12.h,
            left: 16.w,
            right: 16.w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  guide.title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (guide.destination.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        color: context.tokens.primary,
                        size: 16.sp,
                      ),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: Text(
                          guide.destination,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 14.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: 4.h),
                Text(
                  _formatDateRange(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12.sp,
                  ),
                ),
              ],
            ),
          ),

          // Days badge
          Positioned(
            top: 12.h,
            right: 12.w,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                gradient: context.tokens.primaryGradient,
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 2),
                    spreadRadius: -6,
                  ),
                ],
              ),
              child: Text(
                '${guide.days}天',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          // Card count badge (if available)
          if (cardCount != null && cardCount! > 0)
            Positioned(
              top: 12.h,
              left: 12.w,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.place,
                      color: context.tokens.primary,
                      size: 14.sp,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      '$cardCount个地点',
                      style: TextStyle(
                        color: context.tokens.primary,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCoverImage(BuildContext context) {
    // 如果有预设封面
    if (guide.coverPresetId != null) {
      final preset = PresetAssets.defaultCovers.firstWhere(
        (c) => c.id == guide.coverPresetId,
        orElse: () => PresetAssets.defaultCovers.first,
      );
      return Container(
        decoration: BoxDecoration(
          gradient: preset.gradient,
        ),
        child: Center(
          child: Icon(
            preset.icon,
            size: 60.sp,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        ),
      );
    }

    // 如果有自定义封面URL
    if (guide.coverImageUrl != null && guide.coverImageUrl!.isNotEmpty) {
      // 检查是否是本地文件
      if (guide.coverImageUrl!.startsWith('/') ||
          guide.coverImageUrl!.startsWith('file://')) {
        return Image.file(
          File(guide.coverImageUrl!),
          fit: BoxFit.cover,
          errorBuilder: (context, _, __) => _buildPlaceholder(context),
        );
      }

      // 网络图片
      return Image.network(
        guide.coverImageUrl!,
        fit: BoxFit.cover,
        errorBuilder: (context, _, __) => _buildPlaceholder(context),
      );
    }

    // 默认封面
    return _buildPlaceholder(context);
  }

  Widget _buildPlaceholder(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: context.tokens.primaryGradient,
      ),
      child: Center(
        child: Icon(
          Icons.map,
          size: 60.sp,
          color: Colors.white.withValues(alpha: 0.3),
        ),
      ),
    );
  }

  String _formatDateRange() {
    final start = guide.startDate;
    final end = guide.endDate;
    return '${start.month}月${start.day}日 - ${end.month}月${end.day}日';
  }
}
