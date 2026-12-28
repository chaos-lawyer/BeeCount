import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/widgets.dart';

import 'bee_motion.dart';

/// Preserve the PageView and its children while moving to a distant page.
/// Only the destination fades in. Intermediate pages must not be announced.
mixin BeePageMotion<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController _arrival;

  @override
  void initState() {
    super.initState();
    _arrival =
        AnimationController(vsync: this, value: 1, duration: BeeMotion.fade);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (BeeMotion.reduced(context)) _arrival.value = 1;
  }

  Widget pageViewport(Widget child) =>
      FadeTransition(opacity: _arrival, child: child);

  void moveToPage(PageController pages, int target,
      {required Duration duration, Curve curve = Curves.easeOut}) {
    if (!pages.hasClients) return;
    final distance = ((pages.page ?? pages.initialPage) - target).abs();
    if (BeeMotion.reduced(context)) {
      pages.jumpToPage(target);
    } else if (distance > 1.01) {
      pages.jumpToPage(target);
      _arrival.value = .65;
      _arrival.animateTo(1, duration: BeeMotion.fade, curve: BeeMotion.curve);
    } else {
      pages.animateToPage(target, duration: duration, curve: curve);
    }
  }

  @override
  void dispose() {
    _arrival.dispose();
    super.dispose();
  }

  /// Only pan when the requested location is at most one viewport away.
  static Future<void> reveal(BuildContext target, Duration duration) {
    const alignment = .2;
    final position = Scrollable.of(target).position;
    final box = target.findRenderObject()!;
    final offset = RenderAbstractViewport.of(box)
        .getOffsetToReveal(box, alignment)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    final nearby =
        (offset - position.pixels).abs() <= position.viewportDimension;
    return Scrollable.ensureVisible(target,
        alignment: alignment,
        curve: BeeMotion.curve,
        duration:
            nearby ? BeeMotion.duration(target, duration) : Duration.zero);
  }
}
