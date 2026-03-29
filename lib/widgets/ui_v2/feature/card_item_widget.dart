// lib/widgets/ui_v2/feature/card_item_widget.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../models/card_item.dart';
import '../../../theme/design_tokens.dart';
import '../base/base_card.dart';
import 'hand_drawn/hand_drawn_icon.dart';

/// Card item widget with warm theme and type-specific colors
///
/// Features:
/// - Hand-drawn type-specific icon
/// - Type-specific color (spot, food, hotel, transport, note)
/// - Warm earth-tone design
/// - Tap animation
/// - Optional delete button
/// - Displays time and location
class CardItemWidget extends StatelessWidget {
  final CardItem card;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const CardItemWidget({
    super.key,
    required this.card,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });

  Color get _typeColor {
    switch (card.type) {
      case CardType.spot:
        return DesignTokens.spotCard;
      case CardType.food:
        return DesignTokens.foodCard;
      case CardType.hotel:
        return DesignTokens.hotelCard;
      case CardType.transport:
        return DesignTokens.transportCard;
      case CardType.note:
        return DesignTokens.noteCard;
    }
  }

  Widget _buildTypeIcon() {
    final color = Colors.white;
    final iconSize = 24.0;

    switch (card.type) {
      case CardType.spot:
        return SpotIcon(color: color, size: iconSize);
      case CardType.food:
        return FoodIcon(color: color, size: iconSize);
      case CardType.hotel:
        return HotelIcon(color: color, size: iconSize);
      case CardType.transport:
        return TransportIcon(color: color, size: iconSize);
      case CardType.note:
        return NoteIcon(color: color, size: iconSize);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseCard(
      onTap: onTap,
      child: Row(
        children: [
          // Type icon with color
          Container(
            width: 48.w,
            height: 48.w,
            decoration: BoxDecoration(
              color: _typeColor,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            ),
            child: Center(
              child: _buildTypeIcon(),
            ),
          ),
          SizedBox(width: DesignTokens.spacingMd),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Type label
                Text(
                  card.type.displayName,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: _typeColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 2.h),
                // Title
                Text(
                  card.locationName,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: DesignTokens.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

                // Time
                if (card.time != null) ...[
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 12.sp,
                        color: DesignTokens.textSecondary,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        card.time!,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: DesignTokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Action buttons
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onEdit != null)
                IconButton(
                  icon: Icon(
                    Icons.edit,
                    color: DesignTokens.forestGreen,
                    size: 20.sp,
                  ),
                  onPressed: onEdit,
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints(
                    minWidth: 32.w,
                    minHeight: 32.w,
                  ),
                ),
              if (onDelete != null)
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: DesignTokens.textSecondary,
                    size: 20.sp,
                  ),
                  onPressed: onDelete,
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints(
                    minWidth: 32.w,
                    minHeight: 32.w,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}