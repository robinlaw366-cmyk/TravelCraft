import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/preset_assets.dart';
import '../../theme/design_tokens.dart';
import '../../theme/app_tokens.dart';

/// 封面选择器组件
///
/// 支持:
/// - 从预设封面中选择
/// - 从相册上传自定义封面
class CoverPicker extends StatelessWidget {
  final String? currentCoverUrl;
  final String? currentPresetId;
  final Function(String? coverUrl, String? presetId) onCoverSelected;

  const CoverPicker({
    super.key,
    this.currentCoverUrl,
    this.currentPresetId,
    required this.onCoverSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '选择封面',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: context.tokens.ink,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close, size: 24.sp),
              ),
            ],
          ),
          SizedBox(height: 16.h),

          // 预设封面网格
          Text(
            '预设封面',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 12.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12.h,
              crossAxisSpacing: 12.w,
              childAspectRatio: 16 / 9,
            ),
            itemCount: PresetAssets.defaultCovers.length,
            itemBuilder: (context, index) {
              final cover = PresetAssets.defaultCovers[index];
              final isSelected = currentPresetId == cover.id;

              return GestureDetector(
                onTap: () {
                  onCoverSelected(null, cover.id);
                  Navigator.pop(context);
                },
                child: Container(
                  decoration: BoxDecoration(
                    gradient: cover.gradient,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                    border: isSelected
                        ? Border.all(color: context.tokens.primary, width: 3)
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color:
                            cover.gradientColors.first.withValues(alpha: 0.13),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                        spreadRadius: -6,
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // 图标
                      Center(
                        child: Icon(
                          cover.icon,
                          color: Colors.white.withValues(alpha: 0.8),
                          size: 36.sp,
                        ),
                      ),
                      // 名称
                      Positioned(
                        left: 8.w,
                        bottom: 8.h,
                        child: Text(
                          cover.name,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                      // 选中标记
                      if (isSelected)
                        Positioned(
                          right: 8.w,
                          top: 8.h,
                          child: Container(
                            padding: EdgeInsets.all(4.r),
                            decoration: BoxDecoration(
                              color: context.tokens.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 14.sp,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          SizedBox(height: 24.h),

          // 自定义上传
          Text(
            '自定义封面',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 12.h),
          GestureDetector(
            onTap: () => _pickFromGallery(context),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 16.h),
              decoration: BoxDecoration(
                color: context.tokens.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                border: Border.all(
                  color: context.tokens.primary.withValues(alpha: 0.13),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.photo_library_outlined,
                      color: context.tokens.primary, size: 24.sp),
                  SizedBox(width: 8.w),
                  Text(
                    '从相册选择封面图片',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: context.tokens.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }

  Future<void> _pickFromGallery(BuildContext context) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 675, // 16:9 ratio
      imageQuality: 85,
    );

    if (image != null && context.mounted) {
      onCoverSelected(image.path, null);
      Navigator.pop(context);
    }
  }

  /// 显示封面选择器底部弹窗
  static Future<void> show({
    required BuildContext context,
    String? currentCoverUrl,
    String? currentPresetId,
    required Function(String? coverUrl, String? presetId) onCoverSelected,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CoverPicker(
        currentCoverUrl: currentCoverUrl,
        currentPresetId: currentPresetId,
        onCoverSelected: onCoverSelected,
      ),
    );
  }
}

/// 封面预览组件
class CoverPreview extends StatelessWidget {
  final String? coverUrl;
  final String? presetId;
  final double height;
  final IconData? fallbackIcon;

  const CoverPreview({
    super.key,
    this.coverUrl,
    this.presetId,
    this.height = 120,
    this.fallbackIcon,
  });

  @override
  Widget build(BuildContext context) {
    // 如果有预设封面ID
    if (presetId != null) {
      final preset = PresetAssets.defaultCovers.firstWhere(
        (c) => c.id == presetId,
        orElse: () => PresetAssets.defaultCovers.first,
      );
      return Container(
        height: height,
        decoration: BoxDecoration(
          gradient: preset.gradient,
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        child: Center(
          child: Icon(
            preset.icon,
            color: Colors.white.withValues(alpha: 0.6),
            size: 48.sp,
          ),
        ),
      );
    }

    // 如果有自定义封面URL
    if (coverUrl != null && coverUrl!.isNotEmpty) {
      // 检查是否是本地文件
      if (coverUrl!.startsWith('/') || coverUrl!.startsWith('file://')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          child: Image.file(
            File(coverUrl!),
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        );
      }

      // 网络图片
      return ClipRRect(
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        child: Image.network(
          coverUrl!,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (context, _, __) => _buildFallback(context),
        ),
      );
    }

    return _buildFallback(context);
  }

  Widget _buildFallback(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        gradient: context.tokens.primaryGradient,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: Center(
        child: Icon(
          fallbackIcon ?? Icons.image,
          color: Colors.white.withValues(alpha: 0.6),
          size: 48.sp,
        ),
      ),
    );
  }
}
