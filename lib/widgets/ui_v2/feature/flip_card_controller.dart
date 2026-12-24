// lib/widgets/ui_v2/feature/flip_card_controller.dart
import 'package:flutter/material.dart';

/// Controller for programmatically controlling FlipCard animations
class FlipCardController extends ChangeNotifier {
  bool _isFront = true;
  AnimationController? _animationController;

  /// Whether the front side is currently visible
  bool get isFront => _isFront;

  /// Whether the back side is currently visible
  bool get isBack => !_isFront;

  /// The current animation controller (set by FlipCard)
  set animationController(AnimationController? controller) {
    _animationController = controller;
  }

  /// Flip to the front side
  void showFront() {
    if (!_isFront) {
      flip();
    }
  }

  /// Flip to the back side
  void showBack() {
    if (_isFront) {
      flip();
    }
  }

  /// Toggle between front and back
  void flip() {
    _isFront = !_isFront;
    notifyListeners();
  }

  /// Flip with animation
  Future<void> flipAnimated() async {
    if (_animationController == null) {
      flip();
      return;
    }

    if (_isFront) {
      await _animationController!.forward();
      _isFront = false;
      notifyListeners();
    } else {
      await _animationController!.reverse();
      _isFront = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _animationController = null;
    super.dispose();
  }
}
