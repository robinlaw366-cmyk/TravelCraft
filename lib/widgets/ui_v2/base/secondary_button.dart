// lib/widgets/ui_v2/base/secondary_button.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../theme/design_tokens.dart';
import '../../../theme/app_tokens.dart';
import 'primary_button.dart'; // For ButtonSize enum

/// Secondary button with transparent background and coral pink border
///
/// Features:
/// - 透明背景
/// - 珊瑚粉边框 (2dp)
/// - 点击缩放动画 + 触觉反馈
/// - 文字颜色：珊瑚粉
/// - 加载状态
/// - 可选图标
/// - 三种尺寸 (small, medium, large)
/// - 无障碍支持
class SecondaryButton extends StatefulWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final ButtonSize size;
  final double? width;

  const SecondaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.size = ButtonSize.medium,
    this.width,
  });

  @override
  State<SecondaryButton> createState() => _SecondaryButtonState();
}

class _SecondaryButtonState extends State<SecondaryButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: DesignTokens.animationFast,
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _height {
    switch (widget.size) {
      case ButtonSize.small:
        return 44.h;
      case ButtonSize.large:
        return 56.h;
      case ButtonSize.medium:
        return 48.h;
    }
  }

  double get _fontSize {
    switch (widget.size) {
      case ButtonSize.small:
        return 14.sp;
      case ButtonSize.large:
        return 18.sp;
      case ButtonSize.medium:
        return 16.sp;
    }
  }

  double get _iconSize {
    switch (widget.size) {
      case ButtonSize.small:
        return 16.sp;
      case ButtonSize.large:
        return 24.sp;
      case ButtonSize.medium:
        return 20.sp;
    }
  }

  double get _loadingIndicatorSize {
    switch (widget.size) {
      case ButtonSize.small:
        return 16.w;
      case ButtonSize.large:
        return 24.w;
      case ButtonSize.medium:
        return 20.w;
    }
  }

  void _handleTapDown(TapDownDetails details) {
    HapticFeedback.lightImpact();
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.onPressed == null || widget.isLoading;

    return Semantics(
      button: true,
      enabled: !isDisabled,
      label: widget.text,
      child: GestureDetector(
        onTapDown: !isDisabled ? _handleTapDown : null,
        onTapUp: !isDisabled ? _handleTapUp : null,
        onTapCancel: !isDisabled ? _handleTapCancel : null,
        onTap: !isDisabled && !widget.isLoading ? widget.onPressed : null,
        child: Opacity(
          opacity: widget.onPressed == null ? 0.5 : 1.0,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Container(
              height: _height,
              width: widget.width,
              decoration: BoxDecoration(
                color: context.tokens.buttonTint,
                border: Border.all(
                  color: context.tokens.buttonBorder,
                  width: 1.0,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Material(
                color: Colors.transparent,
                child: Center(
                  child: widget.isLoading
                      ? SizedBox(
                          width: _loadingIndicatorSize,
                          height: _loadingIndicatorSize,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              context.tokens.buttonForeground,
                            ),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (widget.icon != null) ...[
                              Icon(
                                widget.icon,
                                color: context.tokens.buttonForeground,
                                size: _iconSize,
                              ),
                              const SizedBox(width: DesignTokens.spacingSm),
                            ],
                            Text(
                              widget.text,
                              style: TextStyle(
                                color: context.tokens.buttonForeground,
                                fontSize: _fontSize,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
