// lib/widgets/swipe_back_detector.dart

import 'package:flutter/material.dart';

class SwipeBackDetector extends StatefulWidget {
  final Widget child;
  final VoidCallback? onSwipeBack;
  final bool enabled;

  const SwipeBackDetector({
    super.key,
    required this.child,
    this.onSwipeBack,
    this.enabled = true,
  });

  @override
  State<SwipeBackDetector> createState() => _SwipeBackDetectorState();
}

class _SwipeBackDetectorState extends State<SwipeBackDetector> {
  double _startX = 0.0;
  bool _isLeftEdgeDrag = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || widget.onSwipeBack == null) {
      return widget.child;
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (details) {
        _startX = details.globalPosition.dx;
        _isLeftEdgeDrag = _startX <= 60;
      },
      onHorizontalDragUpdate: (details) {
        if (_isLeftEdgeDrag && details.primaryDelta != null && details.primaryDelta! > 10) {
          _isLeftEdgeDrag = false;
          widget.onSwipeBack!();
        }
      },
      child: widget.child,
    );
  }
}
