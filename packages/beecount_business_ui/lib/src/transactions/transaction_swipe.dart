import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';

typedef BeeTransactionSwipeAction = ({
  String label,
  String icon,
  bool destructive,
  Future<void> Function() onPressed,
});

/// Reveal one button on either side. Sliding alone only reveals the button.
class TransactionSwipeAction extends StatefulWidget {
  const TransactionSwipeAction({
    super.key,
    required this.child,
    this.left,
    this.right,
  });

  final Widget child;
  final BeeTransactionSwipeAction? left, right;

  @override
  State<TransactionSwipeAction> createState() => _TransactionSwipeActionState();
}

class _TransactionSwipeActionState extends State<TransactionSwipeAction>
    with SingleTickerProviderStateMixin {
  static const extent = 78.0;
  late final _reveal = AnimationController(
      vsync: this,
      lowerBound: -1,
      upperBound: 1,
      value: 0,
      duration: const Duration(milliseconds: 180));
  bool _busy = false;
  bool _pointerCancelled = false;

  @override
  void didUpdateWidget(covariant TransactionSwipeAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.left?.icon != widget.left?.icon ||
        oldWidget.right?.icon != widget.right?.icon) {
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
      await _reveal.animateTo(0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    try {
      await action.onPressed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _button(BuildContext context, BeeTransactionSwipeAction action) {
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
        width: extent,
        height: double.infinity,
        child: Material(
            color: background,
            child: InkWell(
                key: ValueKey(action.destructive
                    ? 'transaction-swipe-delete'
                    : 'transaction-swipe-${action.icon}'),
                onTap: _busy ? null : () => _request(action),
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

  void _settle(DragEndDetails details) {
    if (_pointerCancelled) {
      _reveal.animateTo(0);
      return;
    }
    final velocity = details.velocity.pixelsPerSecond.dx;
    final target = velocity.abs() > 250
        ? velocity.sign
        : (_reveal.value.abs() > .45 ? _reveal.value.sign : 0.0);
    final available = target < 0 ? widget.left != null : widget.right != null;
    _reveal.animateTo(available ? target : 0);
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AnimatedBuilder(
          animation: _reveal,
          builder: (context, _) {
            final offset = _reveal.value;
            Widget strip(BeeTransactionSwipeAction action, Alignment edge,
                    double fraction) =>
                Positioned.fill(
                    child: ExcludeSemantics(
                        excluding: fraction == 0,
                        child: IgnorePointer(
                            ignoring: fraction == 0,
                            child: Align(
                                alignment: edge,
                                child: ClipRect(
                                    child: Align(
                                        alignment: edge,
                                        widthFactor: fraction,
                                        child: _button(context, action)))))));
            return Listener(
                onPointerDown: (_) => _pointerCancelled = false,
                onPointerCancel: (_) {
                  _pointerCancelled = true;
                  _reveal.animateTo(0);
                },
                child: GestureDetector(
                    key: const ValueKey('transaction-swipe'),
                    onTap:
                        offset.abs() > .01 ? () => _reveal.animateTo(0) : null,
                    onHorizontalDragStart: _busy ? null : (_) => _reveal.stop(),
                    onHorizontalDragUpdate: _busy
                        ? null
                        : (d) => _reveal.value =
                            (_reveal.value + d.delta.dx / extent).clamp(
                                widget.left == null ? 0.0 : -1.0,
                                widget.right == null ? 0.0 : 1.0),
                    onHorizontalDragCancel: () => _reveal.animateTo(0),
                    onHorizontalDragEnd: _busy ? null : _settle,
                    child: Stack(children: [
                      if (widget.left != null)
                        strip(widget.left!, Alignment.centerRight,
                            offset < 0 ? -offset : 0),
                      if (widget.right != null)
                        strip(widget.right!, Alignment.centerLeft,
                            offset > 0 ? offset : 0),
                      Transform.translate(
                          offset: Offset(extent * offset, 0),
                          child: AbsorbPointer(
                              absorbing: offset.abs() > .01,
                              child: ColoredBox(
                                  color: BeeCardTheme.of(context).surface.a < 1
                                      ? Colors.transparent
                                      : BeeCardTheme.of(context).surface,
                                  child: widget.child))),
                    ])));
          }));
}
