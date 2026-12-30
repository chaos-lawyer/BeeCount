import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'motion/bee_motion.dart';

/// A vertical stroke commits once, on release. Taps and horizontal drags
/// continue to the picker and the surrounding toolbar respectively.
class BeeVerticalStepper extends StatefulWidget {
  const BeeVerticalStepper({
    super.key,
    required this.child,
    required this.onStep,
    required this.hint,
    this.value,
    this.enabled = true,
    this.contentOnly = false,
    this.threshold = defaultThreshold,
  }) : assert(threshold > 0);

  static const defaultThreshold = 24.0;
  final double threshold;

  final Widget child;
  final ValueChanged<int> onStep;
  final String hint;

  /// Identity of the displayed date/account. A rejected step (e.g. the
  /// earliest month) keeps the same identity and springs back in place.
  final Object? value;
  final bool enabled;

  /// For a control with a fixed background, move only its [content].
  final bool contentOnly;

  static Widget content(BuildContext context, Widget child) {
    final scope = context.dependOnInheritedWidgetOfExactType<_StepScope>();
    return scope == null
        ? child
        : _StepSlide(motion: scope.motion, child: child);
  }

  @override
  State<BeeVerticalStepper> createState() => _BeeVerticalStepperState();
}

class _BeeVerticalStepperState extends State<BeeVerticalStepper>
    with SingleTickerProviderStateMixin {
  late final _motion =
      AnimationController(vsync: this, lowerBound: -1, value: 0);
  double? _distance;
  int? _requested;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = BeeMotion.reduced(context);
    if (_reduced) _motion.value = 0;
  }

  @override
  void didUpdateWidget(BeeVerticalStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    final step = _requested;
    if (widget.value != oldWidget.value) {
      _distance = null;
      _requested = null;
      // Only animate a change made by this gesture, never a picker change,
      // a background refresh, or a month inferred while scrolling the feed.
      if (step != null && !_reduced) {
        _motion.value = step * .85;
        _settle(BeeMotion.standard);
      } else {
        _motion.value = 0;
      }
    } else if ((!widget.enabled && oldWidget.enabled) ||
        widget.threshold != oldWidget.threshold) {
      _cancel();
    }
  }

  void _settle(Duration duration) {
    if (_motion.value != 0) {
      _motion.animateTo(0, duration: duration, curve: BeeMotion.curve);
    }
  }

  void _update(DragUpdateDetails details) {
    if (_distance == null) return;
    final dy = _distance! + details.delta.dy;
    _distance = dy;
    if (_reduced) return;
    // The first half of the travel marks the user's release threshold.
    // Reserve the other half for longer strokes instead of saturating early.
    final extra = dy.abs() - widget.threshold;
    _motion.value = extra <= 0
        ? dy / (widget.threshold + dy.abs())
        : dy.sign * (.5 + .5 * extra / (96 + extra));
  }

  void _cancel() {
    if (_distance == null) return;
    _distance = null;
    _settle(BeeMotion.release);
  }

  void _end(DragEndDetails details) {
    final dy = _distance;
    _cancel();
    if (dy == null || dy.abs() < widget.threshold || !widget.enabled) return;
    final step = dy < 0 ? 1 : -1;
    _requested = step;
    widget.onStep(step);
    // The local selection is synchronous. A boundary or stale choice can
    // reject it without rebuilding this widget at all.
    WidgetsBinding.instance.addPostFrameCallback((_) => _requested = null);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        hint: widget.enabled ? widget.hint : null,
        onIncrease: widget.enabled ? () => widget.onStep(1) : null,
        onDecrease: widget.enabled ? () => widget.onStep(-1) : null,
        child: Listener(
          onPointerCancel: (_) => _cancel(),
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onVerticalDragStart: widget.enabled ? (_) => _distance = 0 : null,
            onVerticalDragUpdate: widget.enabled ? _update : null,
            onVerticalDragCancel: widget.enabled ? _cancel : null,
            onVerticalDragEnd: widget.enabled ? _end : null,
            child: widget.contentOnly
                ? _StepScope(motion: _motion, child: widget.child)
                : _StepSlide(motion: _motion, child: widget.child),
          ),
        ),
      );
}

class _StepScope extends InheritedWidget {
  const _StepScope({required this.motion, required super.child});
  final Animation<double> motion;

  @override
  bool updateShouldNotify(_StepScope oldWidget) => motion != oldWidget.motion;
}

/// Retain one live child, including its hit target, focus and semantics.
class _StepSlide extends StatelessWidget {
  const _StepSlide({required this.motion, required this.child});
  final Animation<double> motion;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: motion,
        child: child,
        builder: (_, child) {
          final t = motion.value;
          final initial = t.clamp(-.5, .5);
          return ClipRect(
            clipBehavior: t == 0 ? Clip.none : Clip.hardEdge,
            child: Transform.translate(
              offset: Offset(0, 16 * initial),
              transformHitTests: false,
              child: FractionalTranslation(
                translation: Offset(0, .6 * (t - initial)),
                transformHitTests: false,
                child: Opacity(opacity: 1 - .72 * t.abs(), child: child),
              ),
            ),
          );
        },
      );
}
