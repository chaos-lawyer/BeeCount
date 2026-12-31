import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

import 'motion/bee_motion.dart';

/// Zero-delay touch feedback that previews contact on pointer down without
/// waiting for Scrollable's tap-arena timeout (~100ms) or competing with
/// scroll, swipe, or long-press gestures.
class BeePressable extends StatefulWidget {
  const BeePressable({
    super.key,
    this.feedbackKey,
    this.borderRadius,
    this.overlayColor,
    this.pressedScale = 1.0,
    this.immediate = true,
    this.releaseDuration,
    this.onTap,
    this.onLongPress,
    required this.child,
  });

  final Key? feedbackKey;
  final BorderRadius? borderRadius;
  final Color? overlayColor;
  final double pressedScale;
  final bool immediate;
  final Duration? releaseDuration;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  @override
  State<BeePressable> createState() => _BeePressableState();
}

class _BeePressableState extends State<BeePressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int? _pointer;
  Offset _origin = Offset.zero;
  bool _reduced = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, value: 0.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = BeeMotion.reduced(context);
  }

  @override
  void didUpdateWidget(covariant BeePressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && (_pointer != null || _controller.value != 0.0)) {
      _pointer = null;
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _press(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _origin = event.position;
    _controller.value = 1.0;
  }

  void _clear([int? pointer]) {
    if (_pointer == null || (pointer != null && pointer != _pointer)) return;
    _pointer = null;
    final release = widget.releaseDuration ?? BeeMotion.release;
    final duration = _reduced || !mounted ? Duration.zero : release;
    if (duration == Duration.zero) {
      _controller.value = 0.0;
    } else {
      _controller.animateTo(0.0, duration: duration, curve: BeeMotion.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.immediate) {
      return InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        borderRadius: widget.borderRadius,
        child: widget.child,
      );
    }
    final enabled = _enabled;
    final theme = Theme.of(context);
    final radius = widget.borderRadius ?? BorderRadius.circular(12);
    final activeOverlay = widget.overlayColor ??
        theme.colorScheme.onSurface.withValues(
            alpha: theme.brightness == Brightness.dark ? .12 : .065);
    final reduced = BeeMotion.reduced(context);
    final scaleTarget = !reduced && widget.pressedScale != 1.0
        ? widget.pressedScale
        : 1.0;

    return Listener(
      onPointerDown: enabled ? _press : null,
      onPointerMove: (event) {
        if ((event.position - _origin).distance > kTouchSlop) {
          _clear(event.pointer);
        }
      },
      onPointerCancel: (event) => _clear(event.pointer),
      onPointerUp: (event) => _clear(event.pointer),
      child: InkWell(
        borderRadius: widget.borderRadius,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        onTap: widget.onTap,
        onTapCancel: _clear,
        onLongPress: widget.onLongPress,
        child: AnimatedBuilder(
          animation: _controller,
          child: widget.child,
          builder: (_, child) {
            final t = enabled ? _controller.value : 0.0;
            final overlay = t <= 0
                ? Colors.transparent
                : activeOverlay.withValues(alpha: activeOverlay.a * t);
            Widget box = DecoratedBox(
              key: widget.feedbackKey,
              decoration: BoxDecoration(
                color: overlay,
                borderRadius: radius,
              ),
              child: child,
            );
            if (scaleTarget != 1.0) {
              final scale = 1.0 + (scaleTarget - 1.0) * t;
              box = Transform.scale(scale: scale, child: box);
            }
            return box;
          },
        ),
      ),
    );
  }
}

/// Adds zero-delay press-down scale + crisp release spring around Material
/// buttons (e.g. FilledButton / IconButton) without altering their semantics
/// or gesture arena participation.
class BeePressScale extends StatefulWidget {
  const BeePressScale({
    super.key,
    required this.enabled,
    this.pressedScale = 0.97,
    this.releaseDuration = const Duration(milliseconds: 80),
    required this.child,
  });

  final bool enabled;
  final double pressedScale;
  final Duration releaseDuration;
  final Widget child;

  @override
  State<BeePressScale> createState() => _BeePressScaleState();
}

class _BeePressScaleState extends State<BeePressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int? _pointer;
  Offset _origin = Offset.zero;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, value: 0.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = BeeMotion.reduced(context);
  }

  @override
  void didUpdateWidget(covariant BeePressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && (_pointer != null || _controller.value != 0.0)) {
      _pointer = null;
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _press(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _origin = event.position;
    _controller.value = 1.0;
  }

  void _clear([int? pointer]) {
    if (_pointer == null || (pointer != null && pointer != _pointer)) return;
    _pointer = null;
    final duration = _reduced || !mounted ? Duration.zero : widget.releaseDuration;
    if (duration == Duration.zero) {
      _controller.value = 0.0;
    } else {
      _controller.animateTo(0.0, duration: duration, curve: BeeMotion.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = BeeMotion.reduced(context);
    if (!widget.enabled || reduced) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _press,
      onPointerMove: (event) {
        if ((event.position - _origin).distance > kTouchSlop) {
          _clear(event.pointer);
        }
      },
      onPointerUp: (event) => _clear(event.pointer),
      onPointerCancel: (event) => _clear(event.pointer),
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (_, child) {
          final scale = 1.0 + (widget.pressedScale - 1.0) * _controller.value;
          return Transform.scale(scale: scale, child: child);
        },
      ),
    );
  }
}
