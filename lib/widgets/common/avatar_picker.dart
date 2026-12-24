import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/preset_assets.dart';
import '../../theme/design_tokens.dart';
import '../common/pixel_avatar.dart';
import '../../theme/app_tokens.dart';

/// 头像选择器组件
///
/// 支持:
/// - 从预设像素头像中选择
/// - 从相册/相机上传自定义头像
class AvatarPicker extends StatelessWidget {
  final String? currentAvatarUrl;
  final String? currentPresetId;
  final Function(String? avatarUrl, String? presetId) onAvatarSelected;

  const AvatarPicker({
    super.key,
    this.currentAvatarUrl,
    this.currentPresetId,
    required this.onAvatarSelected,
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
                '选择头像',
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

          // 预设像素头像网格
          Text(
            '像素风格头像',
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
              crossAxisCount: 4,
              mainAxisSpacing: 12.h,
              crossAxisSpacing: 12.w,
              childAspectRatio: 0.85,
            ),
            itemCount: PresetAssets.defaultAvatars.length,
            itemBuilder: (context, index) {
              final avatar = PresetAssets.defaultAvatars[index];
              final isSelected = currentPresetId == avatar.id;

              return GestureDetector(
                onTap: () {
                  onAvatarSelected(null, avatar.id);
                  Navigator.pop(context);
                },
                child: Column(
                  children: [
                    Container(
                      width: 56.w,
                      height: 56.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: isSelected
                            ? Border.all(
                                color: context.tokens.primary, width: 3)
                            : Border.all(
                                color: context.tokens.backgroundAlt, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color:
                                context.tokens.shadow.withValues(alpha: 0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: PixelAvatar(
                        avatarId: avatar.id,
                        size: 56.w,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      avatar.name,
                      style: TextStyle(
                        fontSize: 10.sp,
                        color: isSelected
                            ? context.tokens.primary
                            : context.tokens.inkSecondary,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
          SizedBox(height: 24.h),

          // 自定义上传
          Text(
            '自定义头像',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              _buildUploadButton(
                context,
                icon: Icons.photo_library_outlined,
                label: '从相册选择',
                onTap: () => _pickFromGallery(context),
              ),
              SizedBox(width: 16.w),
              _buildUploadButton(
                context,
                icon: Icons.camera_alt_outlined,
                label: '拍照',
                onTap: () => _pickFromCamera(context),
              ),
            ],
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }

  Widget _buildUploadButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 16.h),
          decoration: BoxDecoration(
            color: context.tokens.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            border: Border.all(
              color: context.tokens.primary.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: context.tokens.primary, size: 28.sp),
              SizedBox(height: 8.h),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: context.tokens.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickFromGallery(BuildContext context) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );

    if (image != null && context.mounted) {
      onAvatarSelected(image.path, null);
      Navigator.pop(context);
    }
  }

  Future<void> _pickFromCamera(BuildContext context) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );

    if (image != null && context.mounted) {
      onAvatarSelected(image.path, null);
      Navigator.pop(context);
    }
  }

  /// 显示头像选择器底部弹窗
  static Future<void> show({
    required BuildContext context,
    String? currentAvatarUrl,
    String? currentPresetId,
    required Function(String? avatarUrl, String? presetId) onAvatarSelected,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AvatarPicker(
        currentAvatarUrl: currentAvatarUrl,
        currentPresetId: currentPresetId,
        onAvatarSelected: onAvatarSelected,
      ),
    );
  }
}
