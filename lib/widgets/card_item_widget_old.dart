import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../models/card_item.dart';
import '../../theme/app_colors.dart';

class CardItemWidget extends StatelessWidget {
  final CardItem card;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const CardItemWidget({
    super.key,
    required this.card,
    this.onTap,
    this.onDelete,
  });

  Color get _typeColor {
    switch (card.type) {
      case CardType.spot:
        return AppColors.spotCard;
      case CardType.food:
        return AppColors.foodCard;
      case CardType.hotel:
        return AppColors.hotelCard;
      case CardType.transport:
        return AppColors.transportCard;
      case CardType.note:
        return AppColors.noteCard;
    }
  }

  IconData get _typeIcon {
    switch (card.type) {
      case CardType.spot:
        return Icons.place;
      case CardType.food:
        return Icons.restaurant;
      case CardType.hotel:
        return Icons.hotel;
      case CardType.transport:
        return Icons.directions_car;
      case CardType.note:
        return Icons.note;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.all(14.r),
            child: Row(
              children: [
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        _typeColor,
                        _typeColor.withOpacity(0.7),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12.r),
                    boxShadow: [
                      BoxShadow(
                        color: _typeColor.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(_typeIcon, color: Colors.white, size: 22.sp),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (card.time != null || card.locationName != null) ...[
                        SizedBox(height: 6.h),
                        Row(
                          children: [
                            if (card.time != null) ...[
                              Icon(Icons.access_time, size: 14.sp, color: AppColors.textSecondary),
                              SizedBox(width: 4.w),
                              Text(
                                card.time!,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              SizedBox(width: 12.w),
                            ],
                            if (card.locationName != null) ...[
                              Icon(Icons.place_outlined, size: 14.sp, color: AppColors.textSecondary),
                              SizedBox(width: 4.w),
                              Expanded(
                                child: Text(
                                  card.locationName!,
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (onDelete != null)
                  Container(
                    width: 32.w,
                    height: 32.w,
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: IconButton(
                      onPressed: onDelete,
                      icon: Icon(Icons.close, color: AppColors.textSecondary, size: 18.sp),
                      padding: EdgeInsets.zero,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}