// lib/widgets/ui_v2/feature/flip_card.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../theme/design_tokens.dart';
import 'flip_card_controller.dart';

/// A card that can be flipped to reveal content on the back
///
/// Features:
/// - 3D flip animation (horizontal axis)
/// - Gesture triggers: tap, horizontal swipe
/// - Programmatic control via FlipCardController
/// - Accessibility support
/// - Smooth animation with perspective transform
class FlipCard extends StatefulWidget {
  final Widget front;
  final Widget back;
  final FlipCardController? controller;
  final Duration flipDuration;
  final VoidCallback? onFlip;
  final bool enableSwipeGesture;
  final bool enableTapGesture;
  final double swipeThreshold;

  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    this.controller,
    this.flipDuration = const Duration(milliseconds: 600),
    this.onFlip,
    this.enableSwipeGesture = true,
    this.enableTapGesture = true,
    this.swipeThreshold = 50.0,
  });

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _isFront = true;
  double _dragDistance = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.flipDuration,
      vsync: this,
    );

    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
      ),
    );

    if (widget.controller != null) {
      widget.controller!.animationController = _controller;
      widget.controller!.addListener(_handleControllerChange);
    }
  }

  @override
  void dispose() {
    if (widget.controller != null) {
      widget.controller!.removeListener(_handleControllerChange);
      widget.controller!.animationController = null;
    }
    _controller.dispose();
    super.dispose();
  }

  void _handleControllerChange() {
    if (widget.controller != null && _isFront != widget.controller!.isFront) {
      _flip();
    }
  }

  Future<void> _flip() async {
    if (widget.onFlip != null) {
      widget.onFlip!();
    }

    HapticFeedback.lightImpact();

    if (_isFront) {
      await _controller.forward();
    } else {
      await _controller.reverse();
    }

    setState(() {
      _isFront = !_isFront;
    });
  }

  void _handleTap() {
    if (widget.enableTapGesture) {
      _flip();
    }
  }

  void _handleHorizontalDragStart(DragStartDetails details) {
    _dragDistance = 0.0;
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    _dragDistance += details.delta.dx;
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    if (widget.enableSwipeGesture &&
        _dragDistance.abs() > widget.swipeThreshold) {
      _flip();
    }
    _dragDistance = 0.0;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: _isFront ? 'Flip card to see back' : 'Flip card to see front',
      hint: 'Double tap to flip',
      child: GestureDetector(
        onTap: widget.enableTapGesture ? _handleTap : null,
        onHorizontalDragStart: widget.enableSwipeGesture
            ? _handleHorizontalDragStart
            : null,
        onHorizontalDragUpdate: widget.enableSwipeGesture
            ? _handleHorizontalDragUpdate
            : null,
        onHorizontalDragEnd:
            widget.enableSwipeGesture ? _handleHorizontalDragEnd : null,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            final angle = _animation.value * 3.14159; // π radians = 180 degrees
            final isFrontVisible = angle < 1.5708; // < π/2

            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001) // Perspective
                ..rotateY(angle),
              child: isFrontVisible
                  ? widget.front
                  : Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()..rotateY(3.14159), // 旋转180度使背面文字正常
                      child: widget.back,
                    ),
            );
          },
        ),
      ),
    );
  }
}