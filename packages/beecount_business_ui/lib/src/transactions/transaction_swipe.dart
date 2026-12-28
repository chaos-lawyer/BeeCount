import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

typedef BeeTransactionSwipeAction = ({
  String label,
  String icon,
  bool destructive,
  Future<void> Function() onPressed,
});

/// The release distance selects one of two actions in each direction.
class TransactionSwipeAction extends StatefulWidget {
  const TransactionSwipeAction({
    super.key,
    required this.child,
    this.shortLeft,
    this.left,
    this.shortRight,
    this.right,
  });

  final Widget child;
  final BeeTransactionSwipeAction? shortLeft, left, shortRight, right;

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
    _reveal = AnimationController(
        vsync: this, lowerBound: -1, upperBound: 1, value: 0);
  }

  static const _shortThreshold = .42;
  bool _busy = false;
  bool _pointerCancelled = false;
  BeeTransactionSwipeAction? _releasedPreview;

  @override
  void didUpdateWidget(covariant TransactionSwipeAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.left?.icon != widget.left?.icon ||
        oldWidget.right?.icon != widget.right?.icon ||
        oldWidget.shortLeft?.icon != widget.shortLeft?.icon ||
        oldWidget.shortRight?.icon != widget.shortRight?.icon) {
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
    final offset = _reveal.value;
    // On the way back a long swipe passes through the short swipe threshold.
    // Keep the released action visible, even when it was intentionally empty.
    _releasedPreview = offset < 0
        ? _previewFor(-offset, widget.shortLeft, widget.left)
        : _previewFor(offset, widget.shortRight, widget.right);
    return _reveal.animateTo(0,
        duration: BeeMotion.duration(context, BeeMotion.color),
        curve: BeeMotion.curve);
  }

  void _cancel() {
    if (!_busy && !_reveal.isAnimating && _reveal.value != 0) {
      _returnToCenter();
    }
  }

  Widget _preview(
      BuildContext context, BeeTransactionSwipeAction action, double distance) {
    final theme = Theme.of(context);
    final background = action.destructive
        ? (theme.brightness == Brightness.dark
            ? const Color(0xffae4e43)
            : const Color(0xffcf6559))
        : theme.colorScheme.primaryContainer;
    final foreground = action.destructive
        ? const Color(0xfffff8f4)
        : theme.colorScheme.onPrimaryContainer;
    return SizedBox(
        width: distance,
        height: double.infinity,
        child: Material(
            color: background,
            child: Center(
                key: ValueKey(action.destructive
                    ? 'transaction-swipe-delete'
                    : 'transaction-swipe-${action.icon}'),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      BeeLineIcon(action.icon, size: 18, color: foreground),
                      const SizedBox(height: 5),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Text(action.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: foreground)),
                      ),
                    ]))));
  }

  void _settle(DragEndDetails _) {
    final offset = _reveal.value;
    final distance = offset.abs();
    final action = distance >= 1
        ? (offset < 0 ? widget.left : widget.right)
        : distance >= _shortThreshold
            ? (offset < 0 ? widget.shortLeft : widget.shortRight)
            : null;
    if (!_pointerCancelled && action != null) {
      _request(action);
    } else {
      _cancel();
    }
  }

  // With only a long action configured, keep previewing it while the drag
  // approaches its threshold. A missing long action never runs a short one.
  BeeTransactionSwipeAction? _previewFor(double distance,
          BeeTransactionSwipeAction? short, BeeTransactionSwipeAction? long) =>
      distance >= 1 ? long : short ?? long;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        final distance = (bounds.maxWidth * .34).clamp(84.0, 132.0);
        final hasLeft = widget.left != null || widget.shortLeft != null;
        final hasRight = widget.right != null || widget.shortRight != null;
        final semantics = <CustomSemanticsAction, VoidCallback>{
          for (final action in [
            widget.shortLeft,
            widget.left,
            widget.shortRight,
            widget.right
          ].whereType<BeeTransactionSwipeAction>())
            CustomSemanticsAction(label: action.label): () => _request(action),
        };
        return Semantics(
            customSemanticsActions: semantics,
            child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AnimatedBuilder(
                    animation: _reveal,
                    builder: (context, _) {
                      final offset = _reveal.value;
                      final left = _reveal.isAnimating && offset < 0
                          ? _releasedPreview
                          : _previewFor(-offset, widget.shortLeft, widget.left);
                      final right = _reveal.isAnimating && offset > 0
                          ? _releasedPreview
                          : _previewFor(
                              offset, widget.shortRight, widget.right);
                      Widget strip(BeeTransactionSwipeAction action,
                              Alignment edge, double fraction) =>
                          Positioned.fill(
                              child: ExcludeSemantics(
                                  excluding: fraction == 0,
                                  child: IgnorePointer(
                                      ignoring: true,
                                      child: Align(
                                          alignment: edge,
                                          child: ClipRect(
                                              child: Align(
                                                  alignment: edge,
                                                  widthFactor: fraction,
                                                  child: _preview(context,
                                                      action, distance)))))));
                      return Listener(
                          onPointerDown: (_) => _pointerCancelled = false,
                          onPointerCancel: (_) {
                            _pointerCancelled = true;
                            _cancel();
                          },
                          child: GestureDetector(
                              key: const ValueKey('transaction-swipe'),
                              onHorizontalDragStart:
                                  _busy ? null : (_) => _reveal.stop(),
                              onHorizontalDragUpdate: _busy
                                  ? null
                                  : (d) => _reveal.value =
                                      (_reveal.value + d.delta.dx / distance)
                                          .clamp(hasLeft ? -1.0 : 0.0,
                                              hasRight ? 1.0 : 0.0),
                              onHorizontalDragCancel: _cancel,
                              onHorizontalDragEnd: _busy ? null : _settle,
                              child: Stack(children: [
                                if (left != null)
                                  strip(left, Alignment.centerRight,
                                      offset < 0 ? -offset : 0),
                                if (right != null)
                                  strip(right, Alignment.centerLeft,
                                      offset > 0 ? offset : 0),
                                Transform.translate(
                                    offset: Offset(distance * offset, 0),
                                    child: AbsorbPointer(
                                        absorbing: offset.abs() > .01,
                                        child: ColoredBox(
                                            color: BeeCardTheme.of(context)
                                                        .surface
                                                        .a <
                                                    1
                                                ? Colors.transparent
                                                : BeeCardTheme.of(context)
                                                    .surface,
                                            child: widget.child))),
                              ])));
                    })));
      });
}
