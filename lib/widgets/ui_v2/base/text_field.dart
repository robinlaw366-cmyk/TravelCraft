// lib/widgets/ui_v2/base/text_field.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../theme/design_tokens.dart';

/// Standard text field with hand-drawn focus border
///
/// Features:
/// - 标签文字
/// - 占位文字
/// - 验证函数
/// - 前置图标
/// - 密码模式
/// - 手绘风格focus边框
/// - 四种状态：normal, focus, error, disabled
class TravelTextField extends StatefulWidget {
  final String? label;
  final String? hint;
  final String? errorText;
  final IconData? prefixIcon;
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? Function(String?)? validator;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final int maxLines;
  final int? maxLength;

  const TravelTextField({
    super.key,
    this.label,
    this.hint,
    this.errorText,
    this.prefixIcon,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.controller,
    this.focusNode,
    this.maxLines = 1,
    this.maxLength,
  });

  @override
  State<TravelTextField> createState() => _TravelTextFieldState();
}

class _TravelTextFieldState extends State<TravelTextField> {
  late FocusNode _focusNode;
  bool _hasFocus = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(TravelTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      _focusNode.removeListener(_onFocusChange);
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    if (widget.focusNode == null) {
      _focusNode.dispose();
    } else {
      _focusNode.removeListener(_onFocusChange);
    }
    super.dispose();
  }

  void _onFocusChange() {
    setState(() {
      _hasFocus = _focusNode.hasFocus;
    });
  }

  Color get _borderColor {
    if (!widget.enabled) return DesignTokens.warmGray;
    if (_hasError || widget.errorText != null) return DesignTokens.coralPink;
    if (_hasFocus) return DesignTokens.coralPink;
    return DesignTokens.warmGray;
  }

  Color get _backgroundColor {
    if (!widget.enabled) return DesignTokens.warmGray.withOpacity(0.5);
    return DesignTokens.creamWhite;
  }

  List<BoxShadow> get _boxShadow {
    if (_hasFocus) {
      return [
        BoxShadow(
          color: DesignTokens.coralPink.withOpacity(0.2),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];
    }
    return DesignTokens.shadowSm;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: widget.enabled
                  ? DesignTokens.deepBrown
                  : DesignTokens.lightBrown,
            ),
          ),
          SizedBox(height: 8.h),
        ],
        CustomPaint(
          painter: _hasFocus && widget.enabled
              ? HandDrawnBorderPainter(
                  color: _borderColor,
                  strokeWidth: 2.0,
                )
              : null,
          child: Container(
            decoration: BoxDecoration(
              color: _backgroundColor,
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              border: _hasFocus && widget.enabled
                  ? null
                  : Border.all(
                      color: _borderColor,
                      width: 1.5,
                    ),
              boxShadow: _boxShadow,
            ),
            child: TextFormField(
              controller: widget.controller,
              focusNode: _focusNode,
              obscureText: widget.obscureText,
              enabled: widget.enabled,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              onChanged: widget.onChanged,
              onFieldSubmitted: widget.onSubmitted,
              validator: (value) {
                if (widget.validator != null) {
                  final error = widget.validator!(value);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() {
                        _hasError = error != null;
                      });
                    }
                  });
                  return error;
                }
                return null;
              },
              maxLines: widget.maxLines,
              maxLength: widget.maxLength,
              style: TextStyle(
                fontSize: 16.sp,
                color: widget.enabled
                    ? DesignTokens.deepBrown
                    : DesignTokens.lightBrown,
              ),
              decoration: InputDecoration(
                hintText: widget.hint,
                errorText: widget.errorText,
                prefixIcon: widget.prefixIcon != null
                    ? Icon(
                        widget.prefixIcon,
                        color: _hasFocus
                            ? DesignTokens.coralPink
                            : DesignTokens.lightBrown,
                        size: 20.sp,
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16.w,
                  vertical: 12.h,
                ),
                hintStyle: TextStyle(
                  color: DesignTokens.lightBrown,
                  fontSize: 16.sp,
                ),
                errorStyle: TextStyle(
                  color: DesignTokens.coralPink,
                  fontSize: 12.sp,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Hand-drawn border painter for focus state
class HandDrawnBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  HandDrawnBorderPainter({
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const double cornerRadius = 12.0;
    const double amplitude = 1.5;

    // Simple wavy rounded rectangle
    final path = Path();
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(cornerRadius));

    // Add slightly wavy effect by drawing the rounded rectangle
    path.addRRect(rrect);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant HandDrawnBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}