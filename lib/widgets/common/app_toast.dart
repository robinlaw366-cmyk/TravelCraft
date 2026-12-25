import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/app_tokens.dart';

/// 轻量级 Toast 提示
///
/// 特点:
/// - 显示在屏幕顶部中央，不遮挡底部操作
/// - 自动消失（默认 2 秒）
/// - 轻量级动画，不影响性能
/// - 支持成功/错误/普通三种类型
class AppToast {
  /// 显示普通提示
  static void show(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
  }) {
    _showToast(context,
        message: message, duration: duration, type: _ToastType.info);
  }

  /// 显示成功提示
  static void success(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
  }) {
    _showToast(context,
        message: message, duration: duration, type: _ToastType.success);
  }

  /// 显示错误提示
  static void error(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
  }) {
    _showToast(context,
        message: message, duration: duration, type: _ToastType.error);
  }

  /// 统一复制出口（规格第八节）：成功/失败都有反馈，复制失败不无声。
  static Future<bool> copy(
    BuildContext context, {
    required String text,
    required String successMessage,
  }) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      if (context.mounted) {
        error(context, message: '复制失败，请长按内容手动复制');
      }
      return false;
    }
    if (context.mounted) success(context, message: successMessage);
    return true;
  }

  static void _showToast(
    BuildContext context, {
    required String message,
    required Duration duration,
    required _ToastType type,
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => _ToastWidget(
        message: message,
        type: type,
        duration: duration,
        onDismiss: () {
          overlayEntry.remove();
        },
      ),
    );

    overlay.insert(overlayEntry);
  }
}

enum _ToastType { success, error, info }

class _ToastWidget extends StatefulWidget {
  final String message;
  final _ToastType type;
  final Duration duration;
  final VoidCallback onDismiss;

  const _ToastWidget({
    required this.message,
    required this.type,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _controller.forward();

    // 自动消失
    Future.delayed(widget.duration, () {
      if (mounted) {
        _controller.reverse().then((_) {
          widget.onDismiss();
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color get _backgroundColor {
    // 成功/错误/提示统一出口但颜色可区分（旧版三者同色）。
    switch (widget.type) {
      case _ToastType.success:
        return context.tokens.primary;
      case _ToastType.error:
        return context.tokens.error;
      case _ToastType.info:
        return context.tokens.ink;
    }
  }

  Color get _foregroundColor {
    final t = context.tokens;
    switch (widget.type) {
      case _ToastType.success:
        return t.onPrimary;
      case _ToastType.error:
        // 深色 error 为浅珊瑚，配深红字；浅色 error 深红配白字。
        return t.isDark ? t.errorContainer : t.onAccent;
      case _ToastType.info:
        return t.background;
    }
  }

  IconData get _icon {
    switch (widget.type) {
      case _ToastType.success:
        return CupertinoIcons.checkmark_circle;
      case _ToastType.error:
        return CupertinoIcons.exclamationmark_circle;
      case _ToastType.info:
        return CupertinoIcons.info_circle;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 30.h,
      left: 0,
      right: 0,
      child: Center(
        child: SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Material(
              color: Colors.transparent,
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: 24.w),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: _backgroundColor,
                  borderRadius: BorderRadius.circular(24.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _icon,
                      color: _foregroundColor,
                      size: 18.sp,
                    ),
                    SizedBox(width: 8.w),
                    Flexible(
                      child: Text(
                        widget.message,
                        style: TextStyle(
                          color: _foregroundColor,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
