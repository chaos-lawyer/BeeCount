import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

/// The pointer may become a scroll, a swipe, a long press or a nested tap.
/// Preview contact without competing for the gesture. A static overlay also
/// avoids pausing an ink animation while a pushed route covers the list.
class BeeRowPress extends StatefulWidget {
  const BeeRowPress({
    super.key,
    required this.feedbackKey,
    this.borderRadius,
    this.immediate = true,
    required this.onTap,
    this.onLongPress,
    required this.child,
  });
  final Key feedbackKey;
  final BorderRadius? borderRadius;
  final bool immediate;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  @override
  State<BeeRowPress> createState() => _BeeRowPressState();
}

class _BeeRowPressState extends State<BeeRowPress> {
  int? _pointer;
  Offset _origin = Offset.zero;

  void _clear([int? pointer]) {
    if (_pointer != null && (pointer == null || pointer == _pointer)) {
      setState(() => _pointer = null);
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
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final theme = Theme.of(context);
    return Listener(
      onPointerDown: !enabled
          ? null
          : (event) {
              if (_pointer != null) return;
              _origin = event.position;
              setState(() => _pointer = event.pointer);
            },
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
        child: DecoratedBox(
          key: widget.feedbackKey,
          decoration: BoxDecoration(
            color: enabled && _pointer != null
                ? theme.colorScheme.onSurface.withValues(
                    alpha: theme.brightness == Brightness.dark ? .12 : .065)
                : Colors.transparent,
            borderRadius: widget.borderRadius ?? BorderRadius.circular(12),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
