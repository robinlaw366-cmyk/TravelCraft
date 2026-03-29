import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/guide_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/ui_index.dart';
import '../../widgets/common/empty_widget.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/create_guide_dialog.dart';
import '../../widgets/common/edit_guide_dialog.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../utils/app_date_utils.dart';
import '../../config/preset_assets.dart';
import '../../models/guide.dart';
import 'dart:io';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late AnimationController _fabController;

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GuideProvider>().loadGuides(refresh: true);
    });
  }

  @override
  void dispose() {
    _fabController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await context.read<GuideProvider>().loadGuides(refresh: true);
  }

  Future<void> _createGuide() async {
    final guide = await CreateGuideDialog.show(context);
    if (guide != null && mounted) {
      final provider = context.read<GuideProvider>();
      final createdGuide = await provider.createGuide(guide);
      if (createdGuide != null && mounted) {
        AppToast.success(context, message: '攻略创建成功');
        // 创建成功后跳转到详情页
        context.push('/guide/${createdGuide.objectId}');
      } else if (mounted) {
        AppToast.error(context, message: '创建失败，请重试');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF667eea).withOpacity(0.1),
              Colors.white,
            ],
            stops: const [0.0, 0.3],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 自定义 AppBar
              _buildAppBar(context),
              // 内容区域
              Expanded(
                child: Consumer<GuideProvider>(
                  builder: (context, provider, child) {
                    if (provider.isLoading && provider.guides.isEmpty) {
                      return _buildLoadingList();
                    }

                    if (provider.guides.isEmpty) {
                      return _buildEmptyState(context);
                    }

                    return RefreshIndicator(
                      onRefresh: _onRefresh,
                      color: const Color(0xFF667eea),
                      child: ListView.builder(
                        padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 100.h),
                        itemCount: provider.guides.length,
                        // Cache extra items for smoother scrolling
                        cacheExtent: 500,
                        itemBuilder: (context, index) {
                          final guide = provider.guides[index];
                          return RepaintBoundary(
                            key: ValueKey(guide.objectId),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: Duration(
                                milliseconds: 300 + (index * 50).clamp(0, 200),
                              ),
                              builder: (context, value, child) {
                                return Opacity(
                                  opacity: value,
                                  child: Transform.translate(
                                    offset: Offset(0, 20 * (1 - value)),
                                    child: child,
                                  ),
                                );
                              },
                              child: _GuideCard(guide: guide),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _buildFAB(context),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: [
          // Logo
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF667eea), Color(0xFF764ba2)],
              ),
              borderRadius: BorderRadius.circular(12.r),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF667eea).withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.flight_takeoff_rounded,
              color: Colors.white,
              size: 24.sp,
            ),
          ),
          SizedBox(width: 12.w),
          // 标题
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TravelCraft',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '我的旅行攻略',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // 搜索按钮
          _buildIconButton(
            icon: Icons.search_rounded,
            onTap: () {
              AppToast.show(context, message: '搜索功能开发中...');
            },
          ),
          SizedBox(width: 8.w),
          // 个人中心按钮
          _buildIconButton(
            icon: Icons.person_outline_rounded,
            onTap: () => context.push('/profile'),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44.w,
        height: 44.w,
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Icon(icon, size: 22.sp, color: AppColors.textPrimary),
      ),
    );
  }

  Widget _buildLoadingList() {
    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      itemCount: 3,
      itemBuilder: (context, index) => const GuideCardSkeleton(),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120.w,
            height: 120.w,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF667eea).withOpacity(0.2),
                  const Color(0xFF764ba2).withOpacity(0.2),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.map_outlined,
              size: 60.sp,
              color: const Color(0xFF667eea),
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            '还没有攻略',
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '点击下方按钮创建您的第一个旅行攻略',
            style: TextStyle(
              fontSize: 14.sp,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: 32.h),
          GradientButton(
            text: '创建攻略',
            icon: Icons.add_rounded,
            width: 160.w,
            onPressed: _createGuide,
          ),
        ],
      ),
    );
  }

  Widget _buildFAB(BuildContext context) {
    return Container(
      width: 60.w,
      height: 60.w,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF667eea), Color(0xFF764ba2)],
        ),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF667eea).withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _createGuide,
          borderRadius: BorderRadius.circular(20.r),
          child: Center(
            child: Icon(
              Icons.add_rounded,
              color: Colors.white,
              size: 32.sp,
            ),
          ),
        ),
      ),
    );
  }
}

/// 攻略卡片组件
class _GuideCard extends StatefulWidget {
  final dynamic guide;

  const _GuideCard({required this.guide});

  @override
  State<_GuideCard> createState() => _GuideCardState();
}

class _GuideCardState extends State<_GuideCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 100),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleMenuAction(BuildContext context, String value) async {
    if (value == 'edit') {
      final guide = Guide(
        objectId: widget.guide.objectId,
        title: widget.guide.title,
        destination: widget.guide.destination,
        startDate: widget.guide.startDate,
        endDate: widget.guide.endDate,
        ownerId: widget.guide.ownerId,
        coverImageUrl: widget.guide.coverImageUrl,
        coverPresetId: widget.guide.coverPresetId,
        createdAt: widget.guide.createdAt,
        updatedAt: widget.guide.updatedAt,
      );

      final updatedGuide = await EditGuideDialog.show(context, guide);
      if (updatedGuide != null && context.mounted) {
        final provider = context.read<GuideProvider>();
        final success = await provider.updateGuide(updatedGuide);
        if (success && context.mounted) {
          AppToast.success(context, message: '攻略已更新');
        } else if (context.mounted) {
          AppToast.error(context, message: '更新失败');
        }
      }
    } else if (value == 'delete') {
      final confirmed = await ConfirmDialog.show(
        context,
        title: '删除攻略',
        content: '确定要删除这个攻略吗？关联的行程安排也会一并删除，此操作不可恢复。',
        confirmText: '删除',
        confirmColor: Colors.red,
      );

      if (confirmed == true && context.mounted) {
        final provider = context.read<GuideProvider>();
        final success = await provider.deleteGuide(widget.guide.objectId);
        if (success && context.mounted) {
          AppToast.success(context, message: '攻略已删除');
        } else if (context.mounted) {
          AppToast.error(context, message: '删除失败');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        onTapDown: (_) {
          setState(() => _isPressed = true);
          _controller.forward();
        },
        onTapUp: (_) {
          setState(() => _isPressed = false);
          _controller.reverse();
        },
        onTapCancel: () {
          setState(() => _isPressed = false);
          _controller.reverse();
        },
        onTap: () => context.push('/guide/${widget.guide.objectId}'),
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Container(
            margin: EdgeInsets.symmetric(vertical: 8.h),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.r),
              boxShadow: [
                BoxShadow(
                  color: _isPressed
                      ? const Color(0xFF667eea).withOpacity(0.2)
                      : Colors.black.withOpacity(0.08),
                  blurRadius: _isPressed ? 20 : 15,
                  offset: Offset(0, _isPressed ? 8 : 5),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(16.r),
              child: Row(
                children: [
                  // 图片或渐变背景
                  _buildCoverThumbnail(),
                  SizedBox(width: 16.w),
                  // 信息
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 标题行
                        Text(
                          widget.guide.title ?? '未命名攻略',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 6.h),
                        // 日期范围行（优先显示）
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 12.sp,
                              color: AppColors.textHint,
                            ),
                            SizedBox(width: 4.w),
                            Expanded(
                              child: Text(
                                AppDateUtils.formatDateRangeShort(
                                  widget.guide.startDate,
                                  widget.guide.endDate,
                                ),
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: AppColors.textHint,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 4.h),
                        // 目的地 + 天数行
                        Row(
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 14.sp,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(width: 4.w),
                            Expanded(
                              child: Text(
                                widget.guide.destination ?? '未知目的地',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: AppColors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10.w,
                                vertical: 4.h,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                                ),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Text(
                                '${widget.guide.days}天',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8.w),
                  // 更多菜单
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert,
                      size: 22.sp,
                      color: AppColors.textHint,
                    ),
                    onSelected: (value) => _handleMenuAction(context, value),
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 20),
                            SizedBox(width: 8),
                            Text('编辑'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            SizedBox(width: 8),
                            Text('删除', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建封面缩略图
  Widget _buildCoverThumbnail() {
    // 如果有预设封面
    if (widget.guide.coverPresetId != null) {
      final preset = PresetAssets.defaultCovers.firstWhere(
        (c) => c.id == widget.guide.coverPresetId,
        orElse: () => PresetAssets.defaultCovers.first,
      );
      return Container(
        width: 72.w,
        height: 72.w,
        decoration: BoxDecoration(
          gradient: preset.gradient,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Icon(
          preset.icon,
          color: Colors.white.withOpacity(0.8),
          size: 32.sp,
        ),
      );
    }

    // 如果有自定义封面URL
    if (widget.guide.coverImageUrl != null && widget.guide.coverImageUrl!.isNotEmpty) {
      // 检查是否是本地文件
      if (widget.guide.coverImageUrl!.startsWith('/') || widget.guide.coverImageUrl!.startsWith('file://')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(16.r),
          child: Image.file(
            File(widget.guide.coverImageUrl!),
            width: 72.w,
            height: 72.w,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildDefaultThumbnail(),
          ),
        );
      }

      // 网络图片
      return ClipRRect(
        borderRadius: BorderRadius.circular(16.r),
        child: Image.network(
          widget.guide.coverImageUrl!,
          width: 72.w,
          height: 72.w,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildDefaultThumbnail(),
        ),
      );
    }

    // 默认封面
    return _buildDefaultThumbnail();
  }

  /// 构建默认缩略图
  Widget _buildDefaultThumbnail() {
    return Container(
      width: 72.w,
      height: 72.w,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF667eea), Color(0xFF764ba2)],
        ),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Icon(
        Icons.place_rounded,
        color: Colors.white,
        size: 32.sp,
      ),
    );
  }
}