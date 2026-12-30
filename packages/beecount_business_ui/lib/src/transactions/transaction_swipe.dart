import 'dart:math' as math;

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

typedef BeeTransactionSwipeAction = ({
  String label,
  String icon,
  bool destructive,
  Future<void> Function() onPressed,
});

typedef _Preview = ({BeeTransactionSwipeAction action, bool armed});

/// The release distance selects one of two actions in each direction.
class TransactionSwipeAction extends StatefulWidget {
  const TransactionSwipeAction({
    super.key,
    required this.child,
    this.shortLeft,
    this.left,
    this.shortRight,
    this.right,
    this.shortSwipeDistance,
    this.longSwipeDistance,
  });

  final Widget child;
  final BeeTransactionSwipeAction? shortLeft, left, shortRight, right;
  final double? shortSwipeDistance, longSwipeDistance;

  static ({double short, double long}) defaultSwipeDistances(double width) {
    final distance = (width * .34).clamp(84.0, 132.0);
    return (short: distance * .42, long: distance);
  }

  ({double short, double long}) _distances(double width) {
    final defaults = defaultSwipeDistances(width);
    final short = shortSwipeDistance ?? defaults.short;
    final long = longSwipeDistance ?? math.max(defaults.long, short + 32);
    // Leave a start margin on narrow rows and keep the two actions distinct.
    final reachable = math.min(long, math.max(84.0, width - 24));
    return (short: math.min(short, reachable - 32), long: reachable);
  }

  @override
  State<TransactionSwipeAction> createState() => _TransactionSwipeActionState();
}

class _TransactionSwipeActionState extends State<TransactionSwipeAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal;

  @override
  void initState() {
    super.initState();
    // Even an untouched list item can be disposed offscreen. Creating its
    // ticker lazily in dispose would look up an inactive TickerMode.
    _reveal = AnimationController.unbounded(vsync: this);
  }

  late ({double short, double long}) _thresholds;
  double _dragOffset = 0;
  bool _busy = false;
  bool _pointerCancelled = false;
  _Preview? _releasedPreview;

  @override
  void didUpdateWidget(covariant TransactionSwipeAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.left?.icon != widget.left?.icon ||
        oldWidget.right?.icon != widget.right?.icon ||
        oldWidget.shortLeft?.icon != widget.shortLeft?.icon ||
        oldWidget.shortRight?.icon != widget.shortRight?.icon ||
        oldWidget.shortSwipeDistance != widget.shortSwipeDistance ||
        oldWidget.longSwipeDistance != widget.longSwipeDistance) {
      _pointerCancelled = true;
      _reveal.value = 0;
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  Future<void> _request(BeeTransactionSwipeAction action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      try {
        await _returnToCenter().orCancel;
      } on TickerCanceled {
        return;
      }
      if (mounted) await action.onPressed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  TickerFuture _returnToCenter() {
    // Keep both the icon and its armed state while crossing thresholds back.
    _releasedPreview = _previewFor(_reveal.value);
    return _reveal.animateTo(0,
        duration: BeeMotion.duration(context, BeeMotion.color),
        curve: BeeMotion.curve);
  }

  void _cancel() {
    if (!_busy && !_reveal.isAnimating && _reveal.value != 0) {
      _returnToCenter();
    }
  }

  Widget _preview(BuildContext context, _Preview preview) {
    final (:action, :armed) = preview;
    final theme = Theme.of(context);
    final background = !armed
        ? theme.colorScheme.surfaceContainerHigh
        : action.destructive
            ? (theme.brightness == Brightness.dark
                ? const Color(0xffae4e43)
                : const Color(0xffcf6559))
            : theme.colorScheme.primaryContainer;
    final foreground = !armed
        ? theme.colorScheme.onSurfaceVariant
        : action.destructive
            ? const Color(0xfffff8f4)
            : theme.colorScheme.onPrimaryContainer;
    return ColoredBox(
      color: background,
      child: Center(
        key: ValueKey(action.destructive
            ? 'transaction-swipe-delete'
            : 'transaction-swipe-${action.icon}'),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              BeeLineIcon(action.icon, size: 18, color: foreground),
              const SizedBox(height: 5),
              Text(action.label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 11, color: foreground)),
            ]),
          ),
        ),
      ),
    );
  }

  _Preview? _previewFor(double offset) {
    if (offset == 0) return null;
    final short = offset < 0 ? widget.shortLeft : widget.shortRight;
    final long = offset < 0 ? widget.left : widget.right;
    final distance = offset.abs() + precisionErrorTolerance;
    final target = distance >= _thresholds.long
        ? long
        : distance >= _thresholds.short
            ? short
            : null;
    // Keep a lone action visible on both sides of its valid range. Only
    // highlight and execute an action when its own distance is reached.
    final action = target ?? short ?? long;
    return action == null ? null : (action: action, armed: target != null);
  }

  void _settle(DragEndDetails _) {
    final preview = _previewFor(_reveal.value);
    if (!_pointerCancelled && preview != null && preview.armed) {
      _request(preview.action);
    } else {
      _cancel();
    }
  }

  void _update(DragUpdateDetails details) {
    if (_pointerCancelled) return;
    _dragOffset += details.delta.dx;
    final enabled = _dragOffset < 0
        ? widget.left != null || widget.shortLeft != null
        : widget.right != null || widget.shortRight != null;
    _reveal.value = enabled ? _dragOffset : 0;
  }

  // Only the painted position eases near the far edge. Trigger distances
  // and reversals always use the actual displacement from pointer down.
  static double _translation(double offset, double width) {
    final linear = width * .75;
    if (offset.abs() <= linear) return offset;
    final beyond = offset.abs() - linear;
    final remaining = width - linear;
    return offset.sign * (linear + remaining * beyond / (remaining + beyond));
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        final semantics = <CustomSemanticsAction, VoidCallback>{
          for (final action in [
            widget.shortLeft,
            widget.left,
            widget.shortRight,
            widget.right
          ].whereType<BeeTransactionSwipeAction>())
            CustomSemanticsAction(label: action.label): () => _request(action),
        };
        final surface = BeeCardTheme.of(context).surface;
        return Semantics(
          customSemanticsActions: semantics,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Listener(
              onPointerDown: (_) => _pointerCancelled = false,
              onPointerCancel: (_) {
                _pointerCancelled = true;
                _cancel();
              },
              child: GestureDetector(
                key: const ValueKey('transaction-swipe'),
                behavior: HitTestBehavior.opaque,
                dragStartBehavior: DragStartBehavior.down,
                onHorizontalDragStart: _busy
                    ? null
                    : (_) {
                        _reveal.stop();
                        _dragOffset = 0;
                        _thresholds = widget._distances(bounds.maxWidth);
                      },
                onHorizontalDragUpdate: _busy ? null : _update,
                onHorizontalDragCancel: _cancel,
                onHorizontalDragEnd: _busy ? null : _settle,
                child: AnimatedBuilder(
                  animation: _reveal,
                  child: ColoredBox(
                    color: surface.a < 1 ? Colors.transparent : surface,
                    child: widget.child,
                  ),
                  builder: (context, child) {
                    final offset = _reveal.value;
                    final dx = _translation(offset, bounds.maxWidth);
                    final preview = _reveal.isAnimating
                        ? _releasedPreview
                        : _previewFor(offset);
                    return Stack(children: [
                      if (preview != null && dx != 0)
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: dx > 0 ? 0 : null,
                          right: dx < 0 ? 0 : null,
                          width: dx.abs(),
                          child:
                              IgnorePointer(child: _preview(context, preview)),
                        ),
                      Transform.translate(
                        offset: Offset(dx, 0),
                        child: AbsorbPointer(absorbing: dx != 0, child: child),
                      ),
                    ]);
                  },
                ),
              ),
            ),
          ),
        );
      });
}
