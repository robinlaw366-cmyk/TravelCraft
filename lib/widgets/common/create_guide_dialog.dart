import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/guide.dart';
import '../../theme/design_tokens.dart';
import '../../utils/budget.dart';
import '../../utils/experience_rules.dart';
import 'cover_picker.dart';
import 'app_toast.dart';
import '../../theme/app_tokens.dart';
import '../ui/glass_surface.dart';

/// 创建攻略弹窗
class CreateGuideDialog extends StatefulWidget {
  const CreateGuideDialog({super.key});

  static Future<Guide?> show(BuildContext context) {
    return showModalBottomSheet<Guide>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const CreateGuideDialog(),
    );
  }

  @override
  State<CreateGuideDialog> createState() => _CreateGuideDialogState();
}

class _CreateGuideDialogState extends State<CreateGuideDialog> {
  final _titleController = TextEditingController();
  final _destinationController = TextEditingController();
  final _budgetController = TextEditingController();
  // 机器预填（规格第八节）：默认一周后出发、3 天，用户改开始日
  // 时结束日平移保持天数；标题由目的地自动生成，用户手改后不再覆盖。
  late DateTime _startDate;
  late DateTime _endDate;
  bool _titleDirty = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 7));
    _endDate = _startDate.add(const Duration(days: 2));
  }

  void _onDestinationChanged(String value) {
    if (_titleDirty) return;
    final generated = guideTitleFromDestination(value);
    // setState 让标题输入框浮动标签正确上浮，不与预填值重叠。
    setState(() => _titleController.text = generated ?? '');
  }

  String? _coverUrl;
  String? _presetId;
  bool _isLoading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _destinationController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDay(DateTime initial) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: now.add(const Duration(days: 730)),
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
  }

  /// 改开始日：结束日平移保持天数（机器代劳，用户不用重选结束日）。
  Future<void> _selectStartDate() async {
    final picked = await _pickDay(_startDate);
    if (picked == null) return;
    final shifted = shiftDateRangeKeepingDays(_startDate, _endDate, picked);
    setState(() {
      _startDate = shifted.start;
      _endDate = shifted.end;
    });
  }

  Future<void> _selectEndDate() async {
    final picked = await _pickDay(_endDate);
    if (picked == null) return;
    if (picked.isBefore(_startDate)) {
      AppToast.error(context, message: '结束日期不能早于开始日期');
      return;
    }
    setState(() => _endDate = picked);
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

    setState(() => _isLoading = true);

    final guide = Guide(
      title: title,
      destination: destination,
      startDate: _startDate,
      endDate: _endDate,
      ownerId: '', // Will be set by service
      coverImageUrl: _coverUrl,
      coverPresetId: _presetId,
      totalBudget: parseMoneyInput(_budgetController.text),
    );

    Navigator.pop(context, guide);
  }

  Widget _dateField({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: context.tokens.cardAlt,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12.sp, color: context.tokens.inkSecondary)),
            SizedBox(height: 2.h),
            Row(
              children: [
                Icon(CupertinoIcons.calendar,
                    size: 16.sp, color: context.tokens.inkSecondary),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    '${date.year}年${date.month}月${date.day}日',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 15.sp, color: context.tokens.ink),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          12.w, 0, 12.w, MediaQuery.of(context).viewInsets.bottom + 12.h),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(20.r),
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 16.h),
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
                    '创建攻略',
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
                  child: _presetId != null || _coverUrl != null
                      ? ClipRRect(
                          borderRadius:
                              BorderRadius.circular(DesignTokens.radiusMd),
                          child: CoverPreview(
                            coverUrl: _coverUrl,
                            presetId: _presetId,
                            height: 100.h,
                          ),
                        )
                      : Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(CupertinoIcons.photo_on_rectangle,
                                  color: context.tokens.primary, size: 24.sp),
                              SizedBox(width: 8.w),
                              Text(
                                '选择封面（可选）',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: context.tokens.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              SizedBox(height: 16.h),

              // 目的地输入（先填目的地，标题自动生成）
              TextField(
                controller: _destinationController,
                onChanged: _onDestinationChanged,
                style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
                decoration: InputDecoration(
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  labelText: '目的地',
                  hintText: '例如：大理',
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
              SizedBox(height: 12.h),

              // 标题输入（目的地自动生成，手改后不再覆盖）
              TextField(
                controller: _titleController,
                onChanged: (_) => _titleDirty = true,
                style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
                decoration: InputDecoration(
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  labelText: '攻略标题',
                  hintText: '填目的地后自动生成，可改',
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
              SizedBox(height: 12.h),

              SizedBox(height: 12.h),
              // 总预算（可选）
              TextField(
                controller: _budgetController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
                decoration: InputDecoration(
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  labelText: '总预算（可选，元）',
                  hintText: '例如：5000，不填也可以',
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

              // 日期选择：开始/结束分开选，改开始日保持天数平移
              Row(
                children: [
                  Expanded(
                    child: _dateField(
                      label: '开始日期',
                      date: _startDate,
                      onTap: _selectStartDate,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _dateField(
                      label: '结束日期',
                      date: _endDate,
                      onTap: _selectEndDate,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Text(
                '共 ${_endDate.difference(_startDate).inDays + 1} 天 · 改开始日期，天数保持不变',
                style: TextStyle(
                    fontSize: 12.sp, color: context.tokens.inkSecondary),
              ),
              SizedBox(height: 24.h),

              // 创建按钮
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.tokens.buttonTintStrong,
                    foregroundColor: context.tokens.buttonForeground,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(DesignTokens.radiusMd),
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
                      : Text('创建攻略',
                          style: TextStyle(
                              fontSize: 16.sp, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
