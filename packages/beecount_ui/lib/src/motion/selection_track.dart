import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'bee_motion.dart';

/// Paint a single indicator under a Row or Wrap. Measure the laid-out segments
/// in their own coordinate space so text scaling, RTL and scrolling work alike.
class SelectionTrack extends StatelessWidget {
  const SelectionTrack({
    super.key,
    required this.index,
    required this.color,
    required this.child,
    this.position,
    this.height,
    this.underline = false,
    this.shadow = false,
    this.capsule = false,
  });

  final int index;
  final Color color;
  final Widget child;
  final Animation<double>? position;
  final double? height;
  final bool underline, shadow, capsule;

  @override
  Widget build(BuildContext context) {
    Widget track(_Selection selection) => _Track(style: (
          color: color,
          height: height,
          underline: underline,
          capsule: capsule,
          shadow: shadow
        ), selection: selection, child: child);
    final target = _Selection({index: 1});
    if (BeeMotion.reduced(context)) return track(target);
    final animation = position;
    if (animation != null) {
      return AnimatedBuilder(
          animation: animation,
          builder: (_, __) {
            final x = animation.value;
            final start = x.floor();
            return track(
                _Selection({start: 1 - (x - start), start + 1: x - start}));
          });
    }
    return TweenAnimationBuilder<_Selection>(
        tween: _SelectionTween(target),
        duration: BeeMotion.expand,
        curve: BeeMotion.curve,
        builder: (_, value, __) => track(value));
  }
}

// Preserve the in-flight mix when the user changes direction. Items on
// different Wrap lines fade independently rather than sliding diagonally.
class _Selection {
  const _Selection(this.weights);
  final Map<int, double> weights;

  @override
  bool operator ==(Object other) =>
      other is _Selection && mapEquals(weights, other.weights);
  @override
  int get hashCode => Object.hashAllUnordered(
      weights.entries.map((entry) => Object.hash(entry.key, entry.value)));
}

class _SelectionTween extends Tween<_Selection> {
  _SelectionTween(_Selection target) : super(end: target);

  @override
  _Selection lerp(double t) {
    final a = begin!.weights, b = end!.weights;
    return _Selection({
      for (final i in {...a.keys, ...b.keys})
        i: (a[i] ?? 0) * (1 - t) + (b[i] ?? 0) * t
    });
  }
}

typedef _Style = ({
  Color color,
  double? height,
  bool underline,
  bool capsule,
  bool shadow
});

class _Track extends SingleChildRenderObjectWidget {
  const _Track(
      {required this.style, required this.selection, required super.child});
  final _Style style;
  final _Selection selection;

  @override
  _RenderTrack createRenderObject(BuildContext context) =>
      _RenderTrack(style, selection);
  @override
  void updateRenderObject(BuildContext context, _RenderTrack renderObject) {
    renderObject.update(style, selection);
  }
}

class _RenderTrack extends RenderProxyBox {
  _RenderTrack(this._style, this._selection);

  _Style _style;
  _Selection _selection;

  void update(_Style style, _Selection selection) {
    if (_style == style && _selection == selection) return;
    _style = style;
    _selection = selection;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final lines = <double, (Rect, double)>{};
    var index = 0;
    child!.visitChildren((item) {
      final weight = _selection.weights[index++];
      if (weight == null || weight <= 0) return;
      final box = item as RenderBox;
      final rect = (box.parentData! as BoxParentData).offset & box.size;
      final line = _style.underline ? rect.top : 0.0;
      final (previous, opacity) = lines[line] ?? (rect, 0.0);
      lines[line] = (
        Rect.lerp(previous, rect, weight / (opacity + weight))!,
        opacity + weight,
      );
    });
    for (final (bounds, opacity) in lines.values) {
      final rect = _style.underline
          ? Rect.fromCenter(
              center: bounds.bottomCenter - const Offset(0, 1.5),
              width: 13,
              height: 3)
          : _style.height == null
              ? bounds
              : Rect.fromCenter(
                  center: bounds.center,
                  width: bounds.width - 4,
                  height: _style.height!);
      if (rect.isEmpty) continue;
      final pill = RRect.fromRectAndRadius(
          rect.shift(offset),
          Radius.circular(
              _style.underline ? 2 : (_style.capsule ? rect.height / 2 : 9)));
      final alpha = opacity.clamp(0.0, 1.0);
      if (_style.shadow) {
        context.canvas.drawRRect(
            pill.shift(const Offset(0, 1)),
            Paint()
              ..color = const Color(0x0b202a36).withAlpha((11 * alpha).round())
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
      }
      final color = _style.color;
      context.canvas.drawRRect(
          pill, Paint()..color = color.withValues(alpha: color.a * alpha));
    }
    super.paint(context, offset);
  }
}
