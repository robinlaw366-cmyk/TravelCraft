import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/card_item.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../../utils/alignment_rules.dart';
import '../../utils/budget.dart';
import '../../utils/experience_rules.dart';
import '../../utils/paste_import.dart';
import '../ui_v2/feature/hand_drawn/hand_drawn_icon.dart';
import '../../screens/map/location_picker_page.dart';
import 'app_toast.dart';
import '../../theme/app_tokens.dart';

/// 添加/编辑行程弹窗
class AddCardDialog extends StatefulWidget {
  final String guideId;
  final DateTime startDate;
  final DateTime endDate;
  final CardItem? existingCard;

  /// 攻略已有站点：新站点日期选最空一天、时间顺排建议（规格第八节）。
  final List<CardItem> existingCards;

  const AddCardDialog({
    super.key,
    required this.guideId,
    required this.startDate,
    required this.endDate,
    this.existingCard,
    this.existingCards = const [],
  });

  static Future<CardItem?> show({
    required BuildContext context,
    required String guideId,
    required DateTime startDate,
    required DateTime endDate,
    CardItem? existingCard,
    List<CardItem> existingCards = const [],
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
        existingCards: existingCards,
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
  final _costController = TextEditingController();
  String? _selectedTime;
  double? _latitude;
  double? _longitude;

  // 机器预填的 dirty 标记：用户手改后不再覆盖（规格第八节）。
  bool _typeDirty = false;
  bool _timeDirty = false;
  bool _dateDirty = false;

  List<CardItem> get _dayCards => widget.existingCards
      .where((c) =>
          c.travelDate.year == _selectedDate.year &&
          c.travelDate.month == _selectedDate.month &&
          c.travelDate.day == _selectedDate.day)
      .toList();

  /// 名称变化时推断类型并顺排时间（未手改才生效）。
  void _applyNamePrefill(String name) {
    if (widget.existingCard != null) return;
    setState(() {
      if (!_typeDirty) _selectedType = inferPlaceType(name);
      if (!_timeDirty) {
        _selectedTime = suggestedTimeForDay(_dayCards, _selectedType);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.existingCard != null) {
      _selectedType = widget.existingCard!.type;
      _selectedDate = widget.existingCard!.travelDate;
      _locationController.text = widget.existingCard!.locationName;
      _selectedTime = widget.existingCard!.time;
      _latitude = widget.existingCard!.latitude;
      _costController.text =
          widget.existingCard!.estimatedCost?.round().toString() ?? '';
      _longitude = widget.existingCard!.longitude;
    } else {
      _selectedType = CardType.spot;
      // 日期预填最空一天，时间顺排建议，用户改过不再覆盖。
      _selectedDate =
          emptiestDay(widget.startDate, widget.endDate, widget.existingCards);
      _selectedTime = suggestedTimeForDay(_dayCards, _selectedType);
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _costController.dispose();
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
            colorScheme: ColorScheme(
              brightness: Theme.of(context).brightness,
              primary: context.tokens.primary,
              onPrimary: context.tokens.onPrimary,
              secondary: context.tokens.accent,
              onSecondary: context.tokens.onAccent,
              error: context.tokens.error,
              onError: context.tokens.onAccent,
              surface: context.tokens.card,
              onSurface: context.tokens.ink,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _timeDirty = true;
        _selectedTime =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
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
      _applyNamePrefill(result.name);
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

    final userCost = parseMoneyInput(_costController.text);
    final fill = fillEstimatedCost(_selectedType, userCost);
    final keepAuto = widget.existingCard?.estimatedCostAuto == true &&
        userCost == widget.existingCard?.estimatedCost;
    final card = CardItem(
      objectId: widget.existingCard?.objectId,
      type: _selectedType,
      locationName: location,
      travelDate: _selectedDate,
      time: _selectedTime,
      latitude: _latitude,
      longitude: _longitude,
      // 编辑时保留原顺序
      sortOrder: widget.existingCard?.sortOrder ?? 0,
      guideId: widget.guideId,
      estimatedCost: fill.cost,
      estimatedCostAuto: fill.auto || keepAuto,
      nextTransport: widget.existingCard?.nextTransport,
      nextTransportNotes: widget.existingCard?.nextTransportNotes,
      transportDistance: widget.existingCard?.transportDistance,
      transportDuration: widget.existingCard?.transportDuration,
    );

    Navigator.pop(context, card);
  }

  Color _getTypeColor(CardType type) {
    switch (type) {
      case CardType.spot:
        return context.tokens.spot;
      case CardType.food:
        return context.tokens.food;
      case CardType.hotel:
        return context.tokens.hotel;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = AppDateUtils.getDateRange(widget.startDate, widget.endDate);

    // 确保 _selectedDate 在 dates 列表中存在（按日期比较，而非对象引用）
    DateTime selectedDateInList = _selectedDate;
    final matchingDate = dates
        .where((d) => AppDateUtils.isSameDay(d, _selectedDate))
        .firstOrNull;
    if (matchingDate != null) {
      selectedDateInList = matchingDate;
    } else {
      // 如果不在列表中，默认选择第一个日期
      selectedDateInList = dates.first;
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
          20.w, 16.h, 20.w, MediaQuery.of(context).viewInsets.bottom + 16.h),
      decoration: BoxDecoration(
        color: context.tokens.card,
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
                    fontWeight: FontWeight.w600,
                    color: context.tokens.ink,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(CupertinoIcons.xmark,
                      size: 24.sp, color: context.tokens.inkSecondary),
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
                color: context.tokens.inkSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 12.w,
              children: CardType.values.map((type) {
                final isSelected = _selectedType == type;
                final color = _getTypeColor(type);
                return GestureDetector(
                  onTap: () => setState(() {
                    _typeDirty = true;
                    _selectedType = type;
                  }),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? color.withValues(alpha: 0.2)
                          : context.tokens.backgroundAlt,
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: isSelected ? color : context.tokens.outline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildTypeIcon(type,
                            isSelected ? color : context.tokens.inkSecondary),
                        SizedBox(width: 6.w),
                        Text(
                          type.displayName,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: isSelected
                                ? color
                                : context.tokens.inkSecondary,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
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
                color: context.tokens.inkSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            // 地点：可手填名称（推断类型），也可点右侧选点补坐标；
            // 定位被拒/搜不到时手填就是手动替代路径。
            TextField(
              controller: _locationController,
              onChanged: _applyNamePrefill,
              style: TextStyle(fontSize: 15.sp, color: context.tokens.ink),
              decoration: InputDecoration(
                hintText: '输入地点名，或点右侧在地图选点',
                hintStyle:
                    TextStyle(fontSize: 14.sp, color: context.tokens.inkHint),
                filled: true,
                fillColor: context.tokens.cardAlt,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: Icon(CupertinoIcons.placemark,
                      size: 20.sp, color: context.tokens.primary),
                  tooltip: '在地图选点',
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  onPressed: _selectLocation,
                ),
              ),
            ),
            if (!_dateDirty && widget.existingCard == null) ...[
              SizedBox(height: 6.h),
              Text(
                '日期已选最空的一天、时间按顺序排好，都可改',
                style: TextStyle(
                    fontSize: 12.sp, color: context.tokens.inkSecondary),
              ),
            ],
            // 已选择的地点提示
            if (_locationController.text.isNotEmpty && _latitude != null) ...[
              SizedBox(height: 4.h),
              Text(
                '已选择: ${_locationController.text}',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: context.tokens.primary,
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
                          color: context.tokens.inkSecondary,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 14.h),
                        decoration: BoxDecoration(
                          color: context.tokens.cardAlt,
                          borderRadius:
                              BorderRadius.circular(DesignTokens.radiusSm),
                        ),
                        child: DropdownButton<DateTime>(
                          value: selectedDateInList,
                          isExpanded: true,
                          underline: const SizedBox(),
                          dropdownColor: context.tokens.card,
                          style: TextStyle(
                              fontSize: 15.sp, color: context.tokens.ink),
                          items: dates.asMap().entries.map((entry) {
                            final index = entry.key;
                            final date = entry.value;
                            // 计算天数标签
                            final dayNumber = index + 1;
                            return DropdownMenuItem(
                              value: date,
                              child: Text(
                                  'D$dayNumber - ${AppDateUtils.formatDateCN(date)}'),
                            );
                          }).toList(),
                          onChanged: (date) {
                            if (date != null) {
                              setState(() {
                                _dateDirty = true;
                                _selectedDate = date;
                                if (!_timeDirty &&
                                    widget.existingCard == null) {
                                  _selectedTime = suggestedTimeForDay(
                                      _dayCards, _selectedType);
                                }
                              });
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
                          color: context.tokens.inkSecondary,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      GestureDetector(
                        onTap: _selectTime,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 12.w, vertical: 14.h),
                          decoration: BoxDecoration(
                            color: context.tokens.cardAlt,
                            borderRadius:
                                BorderRadius.circular(DesignTokens.radiusSm),
                          ),
                          child: Row(
                            children: [
                              Icon(CupertinoIcons.clock,
                                  size: 20.sp,
                                  color: context.tokens.inkSecondary),
                              SizedBox(width: 8.w),
                              Text(
                                _selectedTime ?? '选择时间',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  color: _selectedTime != null
                                      ? context.tokens.ink
                                      : context.tokens.inkSecondary,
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

            SizedBox(height: 16.h),
            // 预计花费（可选）
            TextField(
              controller: _costController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
              decoration: InputDecoration(
                labelText: '预计花费（元，留空按类型估算）',
                hintText: '例如：门票 60，不填也可以',
                labelStyle: TextStyle(color: context.tokens.inkSecondary),
                hintStyle: TextStyle(color: context.tokens.inkHint),
                filled: true,
                fillColor: context.tokens.cardAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SizedBox(height: 24.h),

            // 提交按钮
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tokens.buttonTintStrong,
                  foregroundColor: context.tokens.buttonForeground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  ),
                ),
                child: Text(
                  widget.existingCard != null ? '保存' : '添加',
                  style:
                      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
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
