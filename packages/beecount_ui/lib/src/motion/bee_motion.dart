import 'package:flutter/widgets.dart';

/// Timing shared by the app and business widgets. Scroll controllers require
/// a positive duration, so use reduced() and jump directly in those callers.
abstract final class BeeMotion {
  static const press = Duration(milliseconds: 60);
  static const release = Duration(milliseconds: 100);
  static const color = Duration(milliseconds: 120);
  static const fade = Duration(milliseconds: 140);
  static const standard = Duration(milliseconds: 160);
  static const expand = Duration(milliseconds: 180);
  static const curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration duration(BuildContext context, Duration normal) =>
      reduced(context) ? Duration.zero : normal;
}
