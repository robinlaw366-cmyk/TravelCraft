import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/guide.dart';
import '../../models/card_item.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../../utils/budget.dart';
import 'cover_picker.dart';
import 'app_toast.dart';
import '../../theme/app_tokens.dart';

/// 编辑攻略信息弹窗
class EditGuideDialog extends StatefulWidget {
  final Guide guide;

  /// 关联的行程卡片列表，用于验证时间范围
  final List<CardItem>? cards;

  const EditGuideDialog({super.key, required this.guide, this.cards});

  static Future<Guide?> show(BuildContext context, Guide guide,
      {List<CardItem>? cards}) {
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
  late final TextEditingController _budgetController;
  late DateTime _startDate;
  late DateTime _endDate;
  String? _coverUrl;
  String? _presetId;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.guide.title);
    _destinationController =
        TextEditingController(text: widget.guide.destination);
    _budgetController = TextEditingController(
        text: widget.guide.totalBudget?.round().toString() ?? '');
    _startDate = widget.guide.startDate;
    _endDate = widget.guide.endDate;
    _coverUrl = widget.guide.coverImageUrl;
    _presetId = widget.guide.coverPresetId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _destinationController.dispose();
    _budgetController.dispose();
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

    final newStart =
        DateTime(_startDate.year, _startDate.month, _startDate.day);
    final newEnd = DateTime(_endDate.year, _endDate.month, _endDate.day);

    for (final card in cards) {
      final cardDate = DateTime(
          card.travelDate.year, card.travelDate.month, card.travelDate.day);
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

    final newStart =
        DateTime(_startDate.year, _startDate.month, _startDate.day);
    final newEnd = DateTime(_endDate.year, _endDate.month, _endDate.day);

    return cards.where((card) {
      final cardDate = DateTime(
          card.travelDate.year, card.travelDate.month, card.travelDate.day);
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
      final dates = outOfRangeCards
          .map((c) => AppDateUtils.formatDateCN(c.travelDate))
          .toSet()
          .take(3)
          .join('、');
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
      totalBudget: parseMoneyInput(_budgetController.text),
      clearTotalBudget: parseMoneyInput(_budgetController.text) == null,
    );

    Navigator.pop(context, guide);
  }

  @override
  Widget build(BuildContext context) {
    final hasCards = widget.cards != null && widget.cards!.isNotEmpty;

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
                  '编辑攻略',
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

            // 封面选择
            GestureDetector(
              onTap: _selectCover,
              child: Container(
                height: 100.h,
                decoration: BoxDecoration(
                  color: context.tokens.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  border: Border.all(
                    color: context.tokens.primary.withValues(alpha: 0.3),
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
              style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
              decoration: InputDecoration(
                labelText: '攻略标题',
                labelStyle: TextStyle(color: context.tokens.inkSecondary),
                filled: true,
                fillColor: context.tokens.cardAlt,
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
              style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
              decoration: InputDecoration(
                labelText: '目的地',
                labelStyle: TextStyle(color: context.tokens.inkSecondary),
                filled: true,
                fillColor: context.tokens.cardAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SizedBox(height: 12.h),

            SizedBox(height: 12.h),
            // 总预算（可选）
            TextField(
              controller: _budgetController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
              decoration: InputDecoration(
                labelText: '总预算（可选，元）',
                hintText: '例如：5000，清空表示不设预算',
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

            // 日期选择
            GestureDetector(
              onTap: _selectDateRange,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                decoration: BoxDecoration(
                  color: context.tokens.cardAlt,
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                ),
                child: Row(
                  children: [
                    Icon(CupertinoIcons.calendar,
                        size: 20.sp, color: context.tokens.inkSecondary),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppDateUtils.formatDateRange(_startDate, _endDate),
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: context.tokens.ink,
                            ),
                          ),
                          if (hasCards)
                            Padding(
                              padding: EdgeInsets.only(top: 4.h),
                              child: Text(
                                '已有${widget.cards!.length}个行程，请确保时间范围包含所有行程',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: context.tokens.inkSecondary,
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
                  backgroundColor: context.tokens.buttonTintStrong,
                  foregroundColor: context.tokens.buttonForeground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  ),
                ),
                child: _isLoading
                    ? SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.tokens.buttonForeground),
                      )
                    : Text('保存',
                        style: TextStyle(
                            fontSize: 16.sp, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
