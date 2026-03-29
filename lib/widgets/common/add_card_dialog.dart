import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/card_item.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../ui_v2/feature/hand_drawn/hand_drawn_icon.dart';
import '../../screens/map/location_picker_page.dart';
import 'app_toast.dart';

/// 添加/编辑行程弹窗
class AddCardDialog extends StatefulWidget {
  final String guideId;
  final DateTime startDate;
  final DateTime endDate;
  final CardItem? existingCard;
  final int? existingIndex;

  const AddCardDialog({
    super.key,
    required this.guideId,
    required this.startDate,
    required this.endDate,
    this.existingCard,
    this.existingIndex,
  });

  static Future<CardItem?> show({
    required BuildContext context,
    required String guideId,
    required DateTime startDate,
    required DateTime endDate,
    CardItem? existingCard,
    int? existingIndex,
  }) {
    return showModalBottomSheet<CardItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddCardDialog(
        guideId: guideId,
        startDate: startDate,
        endDate: endDate,
        existingCard: existingCard,
        existingIndex: existingIndex,
      ),
    );
  }

  @override
  State<AddCardDialog> createState() => _AddCardDialogState();
}

class _AddCardDialogState extends State<AddCardDialog> {
  late CardType _selectedType;
  late DateTime _selectedDate;
  final _locationController = TextEditingController();
  String? _selectedTime;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    if (widget.existingCard != null) {
      _selectedType = widget.existingCard!.type;
      _selectedDate = widget.existingCard!.travelDate;
      _locationController.text = widget.existingCard!.locationName;
      _selectedTime = widget.existingCard!.time;
      _latitude = widget.existingCard!.latitude;
      _longitude = widget.existingCard!.longitude;
    } else {
      _selectedType = CardType.spot;
      _selectedDate = widget.startDate;
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _selectTime() async {
    final initialTime = _selectedTime != null
        ? TimeOfDay(
            hour: int.parse(_selectedTime!.split(':')[0]),
            minute: int.parse(_selectedTime!.split(':')[1]),
          )
        : TimeOfDay.now();

    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: DesignTokens.forestGreen,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedTime = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _selectLocation() async {
    final result = await Navigator.push<LocationResult>(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerPage(
          initialLatitude: _latitude,
          initialLongitude: _longitude,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _locationController.text = result.name;
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
    }
  }

  void _submit() {
    if (!mounted) return;

    final location = _locationController.text.trim();

    if (location.isEmpty) {
      AppToast.error(context, message: '请选择地点');
      return;
    }

    if (_selectedTime == null || _selectedTime!.isEmpty) {
      AppToast.error(context, message: '请选择时间');
      return;
    }

    final card = CardItem(
      objectId: widget.existingCard?.objectId,
      type: _selectedType,
      locationName: location,
      travelDate: _selectedDate,
      time: _selectedTime,
      latitude: _latitude,
      longitude: _longitude,
      sortOrder: widget.existingIndex ?? 0,
      guideId: widget.guideId,
    );

    Navigator.pop(context, card);
  }

  Color _getTypeColor(CardType type) {
    switch (type) {
      case CardType.spot:
        return DesignTokens.spotCard;
      case CardType.food:
        return DesignTokens.foodCard;
      case CardType.hotel:
        return DesignTokens.hotelCard;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dates = AppDateUtils.getDateRange(widget.startDate, widget.endDate);

    // 确保 _selectedDate 在 dates 列表中存在（按日期比较，而非对象引用）
    DateTime selectedDateInList = _selectedDate;
    final matchingDate = dates.where((d) => AppDateUtils.isSameDay(d, _selectedDate)).firstOrNull;
    if (matchingDate != null) {
      selectedDateInList = matchingDate;
    } else {
      // 如果不在列表中，默认选择第一个日期
      selectedDateInList = dates.first;
    }

    return Container(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, MediaQuery.of(context).viewInsets.bottom + 16.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.existingCard != null ? '编辑行程' : '添加行程',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : DesignTokens.textPrimary,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, size: 24.sp, color: isDark ? Colors.white54 : null),
                ),
              ],
            ),
            SizedBox(height: 20.h),

            // 类型选择
            Text(
              '类型',
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white70 : DesignTokens.textSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 12.w,
              children: CardType.values.map((type) {
                final isSelected = _selectedType == type;
                final color = _getTypeColor(type);
                return GestureDetector(
                  onTap: () => setState(() => _selectedType = type),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: isSelected ? color.withValues(alpha: 0.2) : (isDark ? Colors.white10 : Colors.grey.withValues(alpha: 0.1)),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: isSelected ? color : (isDark ? Colors.white24 : Colors.grey.withValues(alpha: 0.3)),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildTypeIcon(type, isSelected ? color : (isDark ? Colors.white54 : DesignTokens.textSecondary)),
                        SizedBox(width: 6.w),
                        Text(
                          type.displayName,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: isSelected ? color : (isDark ? Colors.white54 : DesignTokens.textSecondary),
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            SizedBox(height: 16.h),

            // 地点选择
            Text(
              '地点',
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white70 : DesignTokens.textSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            GestureDetector(
              onTap: _selectLocation,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                ),
                child: Row(
                  children: [
                    Icon(Icons.place_outlined, size: 20.sp, color: isDark ? Colors.white54 : DesignTokens.textSecondary),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        _locationController.text.isEmpty ? '请点击选择地点' : _locationController.text,
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: _locationController.text.isEmpty
                              ? (isDark ? Colors.white38 : Colors.grey)
                              : (isDark ? Colors.white : DesignTokens.textPrimary),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 20.sp, color: isDark ? Colors.white38 : Colors.grey),
                  ],
                ),
              ),
            ),
            // 已选择的地点提示
            if (_locationController.text.isNotEmpty && _latitude != null) ...[
              SizedBox(height: 4.h),
              Text(
                '已选择: ${_locationController.text}',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: DesignTokens.forestGreen,
                ),
              ),
            ],
            SizedBox(height: 16.h),

            // 日期选择
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '日期',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white70 : DesignTokens.textSecondary,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                        ),
                        child: DropdownButton<DateTime>(
                          value: selectedDateInList,
                          isExpanded: true,
                          underline: const SizedBox(),
                          dropdownColor: isDark ? const Color(0xFF1E293B) : null,
                          style: TextStyle(fontSize: 15.sp, color: isDark ? Colors.white : DesignTokens.textPrimary),
                          items: dates.asMap().entries.map((entry) {
                            final index = entry.key;
                            final date = entry.value;
                            // 计算天数标签
                            final dayNumber = index + 1;
                            return DropdownMenuItem(
                              value: date,
                              child: Text('D$dayNumber - ${AppDateUtils.formatDateCN(date)}'),
                            );
                          }).toList(),
                          onChanged: (date) {
                            if (date != null) {
                              setState(() => _selectedDate = date);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '时间',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white70 : DesignTokens.textSecondary,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      GestureDetector(
                        onTap: _selectTime,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.access_time, size: 20.sp, color: isDark ? Colors.white54 : DesignTokens.textSecondary),
                              SizedBox(width: 8.w),
                              Text(
                                _selectedTime ?? '选择时间',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  color: _selectedTime != null
                                      ? (isDark ? Colors.white : DesignTokens.textPrimary)
                                      : (isDark ? Colors.white54 : DesignTokens.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 24.h),

            // 提交按钮
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: DesignTokens.forestGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  ),
                ),
                child: Text(
                  widget.existingCard != null ? '保存' : '添加',
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeIcon(CardType type, Color color) {
    switch (type) {
      case CardType.spot:
        return SpotIcon(color: color, size: 16);
      case CardType.food:
        return FoodIcon(color: color, size: 16);
      case CardType.hotel:
        return HotelIcon(color: color, size: 16);
    }
  }
}