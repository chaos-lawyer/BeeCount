import 'dart:async';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../l10n/app_localizations.dart';

/// Only the journal's own scrollable can initiate a pull. Observing pointer
/// release avoids waiting for BouncingScrollPhysics to finish springing back.
class HomePullSearch extends StatefulWidget {
  const HomePullSearch({
    super.key,
    required this.child,
    required this.onSearch,
  });

  final Widget child;
  final VoidCallback onSearch;

  @override
  State<HomePullSearch> createState() => _HomePullSearchState();
}

class _HomePullSearchState extends State<HomePullSearch> {
  // The same finger travel produces different overscroll at different event
  // rates. Use the gap for layout only, and allow a small wobble on release.
  static const _armDistance = 88.0;
  static const _cancelDistance = 72.0;
  final _pointers = <int>{};
  bool _tracking = false;
  bool _buzzed = false;
  double? _downY;
  double _gap = 0;
  double _progress = 0;

  void _finish(PointerEvent event) {
    if (!_pointers.remove(event.pointer)) return;
    final open = event is PointerUpEvent && _tracking && _progress == 1;
    _tracking = false;
    _downY = null;
    if (open) {
      // Let the scroll recognizer handle the same up event before navigating.
      scheduleMicrotask(() {
        if (mounted && ModalRoute.isCurrentOf(context) != false) {
          widget.onSearch();
        }
      });
    }
  }

  bool _scroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    final metrics = notification.metrics;
    final distance = metrics.minScrollExtent - metrics.pixels;
    if (notification is ScrollStartNotification) {
      // Allow catching a spring already above the top. Never count that gap
      // toward the new gesture, or start a search by scrolling back to the top.
      _tracking = notification.dragDetails != null &&
          _downY != null &&
          distance >= -0.5;
      _progress = 0;
      _buzzed = false;
    } else if (notification is ScrollUpdateNotification) {
      final drag = notification.dragDetails;
      if (drag == null || distance < -0.5) _tracking = false;
      // A fling may overshoot after release. It can only shrink the hint.
      final gap = distance.clamp(0.0, _tracking ? 104.0 : _gap);
      var progress = _progress;
      if (_tracking && drag != null) {
        final travel = drag.globalPosition.dy - _downY!;
        final ready =
            travel >= (_progress == 1 ? _cancelDistance : _armDistance);
        progress = ready ? 1.0 : (travel / _armDistance).clamp(0.0, 1.0);
        if (ready && !_buzzed) {
          _buzzed = true;
          HapticFeedback.selectionClick();
        }
      }
      if (_gap != gap || _progress != progress) {
        setState(() {
          _gap = gap;
          _progress = progress;
        });
      }
    } else if (notification is ScrollEndNotification) {
      _tracking = false;
      if (_gap != 0) setState(() => _gap = 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        _pointers.add(event.pointer);
        _downY = _pointers.length == 1 ? event.position.dy : null;
        if (_downY == null) {
          _tracking = false;
          if (_gap != 0) setState(() => _gap = 0);
        }
      },
      onPointerUp: _finish,
      onPointerCancel: _finish,
      child: NotificationListener<ScrollNotification>(
        onNotification: _scroll,
        child: Stack(children: [
          widget.child,
          if (_gap > 12)
            Positioned(
              top: 0,
              left: 16,
              right: 16,
              height: _gap,
              child: IgnorePointer(
                child: _PullHint(progress: _progress),
              ),
            ),
        ]),
      ),
    );
  }
}

class _PullHint extends StatelessWidget {
  const _PullHint({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final ready = progress >= 1;
    final reduced = BeeMotion.reduced(context);
    final amount = ((progress - .2) / .8).clamp(0.0, 1.0);
    final color = ready ? colors.onPrimaryContainer : colors.onSurfaceVariant;
    return Center(
      child: Opacity(
        opacity: reduced ? 1 : Curves.easeOut.transform(amount),
        child: Transform.scale(
          scale: reduced ? 1 : .84 + .16 * amount,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedContainer(
              key: const ValueKey('home-pull-search-hint'),
              duration: BeeMotion.duration(context, BeeMotion.color),
              curve: BeeMotion.curve,
              padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
              decoration: ShapeDecoration(
                color: ready
                    ? colors.primaryContainer
                    : BeeCardTheme.of(context).surface,
                shape: const StadiumBorder(),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox.square(
                  dimension: 24,
                  child: Stack(alignment: Alignment.center, children: [
                    Positioned.fill(
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 1.6,
                        strokeCap: StrokeCap.round,
                        color: ready ? color : colors.primary,
                      ),
                    ),
                    Transform.rotate(
                      angle: reduced ? 0 : (amount - 1) * .55,
                      child: BeeLineIcon('Search', size: 14, color: color),
                    ),
                  ]),
                ),
                const SizedBox(width: 9),
                Text(ready ? l.homeReleaseSearch : l.homePullSearch,
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: color)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
