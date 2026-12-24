// lib/widgets/ui_v2/base/base_card.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../theme/design_tokens.dart';
import '../../../theme/app_tokens.dart';

/// Base card with cream white background and soft shadow
///
/// Features:
/// - 米白背景
/// - 柔和阴影（sm级）
/// - 圆角：16dp
/// - 点击动画：scale 0.98
/// - 长按动画：提升阴影 + scale 1.02
/// - 可选点击回调
class BaseCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? backgroundColor;
  final double? borderRadius;
  final bool enableHapticFeedback;

  const BaseCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.onLongPress,
    this.backgroundColor,
    this.borderRadius,
    this.enableHapticFeedback = true,
  });

  @override
  State<BaseCard> createState() => _BaseCardState();
}

class _BaseCardState extends State<BaseCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isLongPress = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: DesignTokens.animationFast,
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

  void _handleTapDown(TapDownDetails details) {
    if (widget.enableHapticFeedback) {
      HapticFeedback.lightImpact();
    }
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  void _handleLongPressStart(LongPressStartDetails details) {
    if (widget.enableHapticFeedback) {
      HapticFeedback.mediumImpact();
    }
    setState(() {
      _isLongPress = true;
    });
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    setState(() {
      _isLongPress = false;
    });
  }

  List<BoxShadow> get _boxShadow {
    if (_isLongPress) {
      return [
        BoxShadow(
          color: context.tokens.ink.withValues(alpha: 0.15),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];
    }
    return context.tokens.cardShadow;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBorderRadius = widget.borderRadius ?? DesignTokens.radiusLg;

    return GestureDetector(
      onTapDown: widget.onTap != null ? _handleTapDown : null,
      onTapUp: widget.onTap != null ? _handleTapUp : null,
      onTapCancel: widget.onTap != null ? _handleTapCancel : null,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onLongPressStart:
          widget.onLongPress != null ? _handleLongPressStart : null,
      onLongPressEnd: widget.onLongPress != null ? _handleLongPressEnd : null,
      child: AnimatedContainer(
        duration: DesignTokens.animationFast,
        decoration: BoxDecoration(
          color: widget.backgroundColor ?? context.tokens.card,
          borderRadius: BorderRadius.circular(effectiveBorderRadius),
          border: Border.all(color: context.tokens.outlineSoft),
          boxShadow: _boxShadow,
        ),
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: AnimatedScale(
            scale: _isLongPress ? 1.02 : 1.0,
            duration: DesignTokens.animationFast,
            child: Padding(
              padding: widget.padding ?? EdgeInsets.all(DesignTokens.spacingMd),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
