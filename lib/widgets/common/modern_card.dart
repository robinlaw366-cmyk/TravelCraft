// lib/widgets/common/modern_card.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/design_tokens.dart';
import '../../theme/app_tokens.dart';

/// 现代卡片组件：不透明卡面 + 弱描边 + 柔和阴影（令牌驱动）。
/// 玻璃只用于导航层，内容卡保持不透明；[useGlassEffect] 为兼容旧 API 保留，
/// 不再改变卡面材质。
class ModernCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isPressed;
  final bool enableHaptic;
  final bool useGlassEffect;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final double borderRadius;

  const ModernCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.isPressed = false,
    this.enableHaptic = true,
    this.useGlassEffect = false,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderRadius = DesignTokens.radiusLg,
  });

  @override
  State<ModernCard> createState() => _ModernCardState();
}

class _ModernCardState extends State<ModernCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.enableHaptic) {
      HapticFeedback.lightImpact();
    }
    setState(() => _isPressed = true);
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    setState(() => _isPressed = false);
    _controller.reverse();
  }

  void _handleTapCancel() {
    setState(() => _isPressed = false);
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final isPressed = widget.isPressed || _isPressed;

    return GestureDetector(
      onTapDown: widget.onTap != null ? _handleTapDown : null,
      onTapUp: widget.onTap != null ? _handleTapUp : null,
      onTapCancel: widget.onTap != null ? _handleTapCancel : null,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: child,
          );
        },
        child: Container(
          margin: widget.margin ?? EdgeInsets.symmetric(vertical: 8.h),
          child: _buildCard(isPressed),
        ),
      ),
    );
  }

  Widget _buildCard(bool isPressed) {
    final t = context.tokens;
    return Container(
      padding: widget.padding ?? EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: widget.backgroundColor ?? t.card,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: t.outlineSoft),
        boxShadow: isPressed ? const [] : t.cardShadow,
      ),
      child: widget.child,
    );
  }
}

/// 状态徽章：青绿浅底胶囊（选中态语言），可传色覆盖。
class ModernBadge extends StatelessWidget {
  final String text;
  final Color? backgroundColor;
  final Color? textColor;
  final IconData? icon;

  const ModernBadge({
    super.key,
    required this.text,
    this.backgroundColor,
    this.textColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = textColor ?? t.onPrimaryContainer;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: backgroundColor ?? t.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.sp, color: fg),
            SizedBox(width: 4.w),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
