import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/guide.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../../utils/budget.dart';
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
  DateTime? _startDate;
  DateTime? _endDate;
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

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: context.tokens.primary,
              onPrimary: Colors.white,
              surface: Colors.white,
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

    if (_startDate == null || _endDate == null) {
      AppToast.error(context, message: '请选择行程日期');
      return;
    }

    setState(() => _isLoading = true);

    final guide = Guide(
      title: title,
      destination: destination,
      startDate: _startDate!,
      endDate: _endDate!,
      ownerId: '', // Will be set by service
      coverImageUrl: _coverUrl,
      coverPresetId: _presetId,
      totalBudget: parseMoneyInput(_budgetController.text),
    );

    Navigator.pop(context, guide);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          12.w, 0, 12.w, MediaQuery.of(context).viewInsets.bottom + 12.h),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(20.r),
        density: 0.55,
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

              // 标题输入
              TextField(
                controller: _titleController,
                style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
                decoration: InputDecoration(
                  labelText: '攻略标题',
                  hintText: '例如：东京五日游',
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

              // 目的地输入
              TextField(
                controller: _destinationController,
                style: TextStyle(fontSize: 16.sp, color: context.tokens.ink),
                decoration: InputDecoration(
                  labelText: '目的地',
                  hintText: '例如：日本·东京',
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

              // 日期选择
              GestureDetector(
                onTap: _selectDateRange,
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                  decoration: BoxDecoration(
                    color: context.tokens.cardAlt,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  ),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.calendar,
                          size: 20.sp, color: context.tokens.inkSecondary),
                      SizedBox(width: 12.w),
                      Text(
                        _startDate != null && _endDate != null
                            ? AppDateUtils.formatDateRange(
                                _startDate!, _endDate!)
                            : '选择行程日期',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: _startDate != null
                              ? context.tokens.ink
                              : context.tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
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
                          child: const CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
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
