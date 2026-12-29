import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// A vertical stroke commits once, on release. Let taps and horizontal
/// drags continue to the picker and the surrounding toolbar respectively.
class BeeVerticalStepper extends StatefulWidget {
  const BeeVerticalStepper({
    super.key,
    required this.child,
    required this.onStep,
    required this.hint,
  });

  final Widget child;
  final ValueChanged<int> onStep;
  final String hint;

  @override
  State<BeeVerticalStepper> createState() => _BeeVerticalStepperState();
}

class _BeeVerticalStepperState extends State<BeeVerticalStepper> {
  double? _distance;

  @override
  Widget build(BuildContext context) => Semantics(
        hint: widget.hint,
        onIncrease: () => widget.onStep(1),
        onDecrease: () => widget.onStep(-1),
        child: Listener(
          onPointerCancel: (_) => _distance = null,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onVerticalDragStart: (_) => _distance = 0,
            onVerticalDragUpdate: (details) {
              if (_distance != null) _distance = _distance! + details.delta.dy;
            },
            onVerticalDragCancel: () => _distance = null,
            onVerticalDragEnd: (details) {
              final distance = _distance ?? 0;
              _distance = null;
              if (distance.abs() < 24) return;
              widget.onStep(distance < 0 ? 1 : -1);
            },
            child: widget.child,
          ),
        ),
      );
}
