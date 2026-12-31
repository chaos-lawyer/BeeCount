import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';

/// The pointer may become a scroll, a swipe, a long press or a nested tap.
/// Preview contact without competing for the gesture. A static overlay also
/// avoids pausing an ink animation while a pushed route covers the list.
class BeeRowPress extends StatelessWidget {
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
  Widget build(BuildContext context) => BeePressable(
        feedbackKey: feedbackKey,
        borderRadius: borderRadius,
        immediate: immediate,
        releaseDuration: Duration.zero,
        onTap: onTap,
        onLongPress: onLongPress,
        child: child,
      );
}
