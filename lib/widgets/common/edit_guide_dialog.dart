import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/guide.dart';
import '../../models/card_item.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import 'cover_picker.dart';
import 'app_toast.dart';

/// 编辑攻略信息弹窗
class EditGuideDialog extends StatefulWidget {
  final Guide guide;
  /// 关联的行程卡片列表，用于验证时间范围
  final List<CardItem>? cards;

  const EditGuideDialog({super.key, required this.guide, this.cards});

  static Future<Guide?> show(BuildContext context, Guide guide, {List<CardItem>? cards}) {
    return showModalBottomSheet<Guide>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EditGuideDialog(guide: guide, cards: cards),
    );
  }

  @override
  State<EditGuideDialog> createState() => _EditGuideDialogState();
}

class _EditGuideDialogState extends State<EditGuideDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _destinationController;
  late DateTime _startDate;
  late DateTime _endDate;
  String? _coverUrl;
  String? _presetId;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.guide.title);
    _destinationController = TextEditingController(text: widget.guide.destination);
    _startDate = widget.guide.startDate;
    _endDate = widget.guide.endDate;
    _coverUrl = widget.guide.coverImageUrl;
    _presetId = widget.guide.coverPresetId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: DesignTokens.forestGreen,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: DesignTokens.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  void _selectCover() {
    CoverPicker.show(
      context: context,
      currentCoverUrl: _coverUrl,
      currentPresetId: _presetId,
      onCoverSelected: (coverUrl, presetId) {
        setState(() {
          _coverUrl = coverUrl;
          _presetId = presetId;
        });
      },
    );
  }

  /// 验证新的时间范围是否包含所有行程卡片
  bool _validateDateRange() {
    final cards = widget.cards;
    if (cards == null || cards.isEmpty) return true;

    final newStart = DateTime(_startDate.year, _startDate.month, _startDate.day);
    final newEnd = DateTime(_endDate.year, _endDate.month, _endDate.day);

    for (final card in cards) {
      final cardDate = DateTime(card.travelDate.year, card.travelDate.month, card.travelDate.day);
      if (cardDate.isBefore(newStart) || cardDate.isAfter(newEnd)) {
        return false;
      }
    }
    return true;
  }

  /// 获取超出范围的行程卡片日期
  List<CardItem> _getOutOfRangeCards() {
    final cards = widget.cards;
    if (cards == null || cards.isEmpty) return [];

    final newStart = DateTime(_startDate.year, _startDate.month, _startDate.day);
    final newEnd = DateTime(_endDate.year, _endDate.month, _endDate.day);

    return cards.where((card) {
      final cardDate = DateTime(card.travelDate.year, card.travelDate.month, card.travelDate.day);
      return cardDate.isBefore(newStart) || cardDate.isAfter(newEnd);
    }).toList();
  }

  void _submit() {
    if (!mounted) return;

    final title = _titleController.text.trim();
    final destination = _destinationController.text.trim();

    if (title.isEmpty) {
      AppToast.error(context, message: '请输入攻略标题');
      return;
    }

    if (destination.isEmpty) {
      AppToast.error(context, message: '请输入目的地');
      return;
    }

    // 验证开始日期不能大于结束日期
    if (_startDate.isAfter(_endDate)) {
      AppToast.error(context, message: '开始日期不能晚于结束日期');
      return;
    }

    // 验证时间范围是否包含所有行程卡片
    if (!_validateDateRange()) {
      final outOfRangeCards = _getOutOfRangeCards();
      final dates = outOfRangeCards.map((c) => AppDateUtils.formatDateCN(c.travelDate)).toSet().take(3).join('、');
      AppToast.error(context, message: '存在行程日期($dates等)不在新的时间范围内，请先调整行程');
      return;
    }

    setState(() => _isLoading = true);

    final guide = widget.guide.copyWith(
      title: title,
      destination: destination,
      startDate: _startDate,
      endDate: _endDate,
      coverImageUrl: _coverUrl,
      coverPresetId: _presetId,
    );

    Navigator.pop(context, guide);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasCards = widget.cards != null && widget.cards!.isNotEmpty;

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
                  '编辑攻略',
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

            // 封面选择
            GestureDetector(
              onTap: _selectCover,
              child: Container(
                height: 100.h,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : DesignTokens.oceanBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  border: Border.all(
                    color: isDark ? Colors.white24 : DesignTokens.oceanBlue.withValues(alpha: 0.3),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  child: CoverPreview(
                    coverUrl: _coverUrl,
                    presetId: _presetId,
                    height: 100.h,
                  ),
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 标题输入
            TextField(
              controller: _titleController,
              style: TextStyle(fontSize: 16.sp, color: isDark ? Colors.white : null),
              decoration: InputDecoration(
                labelText: '攻略标题',
                labelStyle: TextStyle(color: isDark ? Colors.white54 : null),
                filled: true,
                fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SizedBox(height: 12.h),

            // 目的地输入
            TextField(
              controller: _destinationController,
              style: TextStyle(fontSize: 16.sp, color: isDark ? Colors.white : null),
              decoration: InputDecoration(
                labelText: '目的地',
                labelStyle: TextStyle(color: isDark ? Colors.white54 : null),
                filled: true,
                fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SizedBox(height: 12.h),

            // 日期选择
            GestureDetector(
              onTap: _selectDateRange,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_outlined,
                        size: 20.sp, color: isDark ? Colors.white54 : DesignTokens.textSecondary),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppDateUtils.formatDateRange(_startDate, _endDate),
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: isDark ? Colors.white : DesignTokens.textPrimary,
                            ),
                          ),
                          if (hasCards)
                            Padding(
                              padding: EdgeInsets.only(top: 4.h),
                              child: Text(
                                '已有${widget.cards!.length}个行程，请确保时间范围包含所有行程',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: isDark ? Colors.white38 : DesignTokens.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 24.h),

            // 保存按钮
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: DesignTokens.forestGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  ),
                ),
                child: _isLoading
                    ? SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text('保存', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}