import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/guide.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import 'cover_picker.dart';
import 'app_toast.dart';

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
  DateTime? _startDate;
  DateTime? _endDate;
  String? _coverUrl;
  String? _presetId;
  bool _isLoading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _destinationController.dispose();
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
    );

    Navigator.pop(context, guide);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                  '创建攻略',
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
                child: _presetId != null || _coverUrl != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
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
                            Icon(Icons.add_photo_alternate_outlined,
                                color: isDark ? Colors.white54 : DesignTokens.oceanBlue, size: 24.sp),
                            SizedBox(width: 8.w),
                            Text(
                              '选择封面（可选）',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: isDark ? Colors.white54 : DesignTokens.oceanBlue,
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
              style: TextStyle(fontSize: 16.sp, color: isDark ? Colors.white : null),
              decoration: InputDecoration(
                labelText: '攻略标题',
                hintText: '例如：东京五日游',
                labelStyle: TextStyle(color: isDark ? Colors.white54 : null),
                hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.grey),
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
                hintText: '例如：日本·东京',
                labelStyle: TextStyle(color: isDark ? Colors.white54 : null),
                hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.grey),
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
                    Text(
                      _startDate != null && _endDate != null
                          ? AppDateUtils.formatDateRange(_startDate!, _endDate!)
                          : '选择行程日期',
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: _startDate != null
                            ? (isDark ? Colors.white : DesignTokens.textPrimary)
                            : (isDark ? Colors.white54 : DesignTokens.textSecondary),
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
                    : Text('创建攻略', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}