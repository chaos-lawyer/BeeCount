import 'package:flutter/material.dart';

/// Isolated Android Material 3 polish layer.
///
/// Kept in a standalone file so upstream theme/component updates merge cleanly
/// with only a single-line hook in [main.dart].
ThemeData applyAndroidMaterialPolish(ThemeData theme) {
  if (theme.platform != TargetPlatform.android) return theme;
  return theme.copyWith(
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        ...theme.pageTransitionsTheme.builders,
        TargetPlatform.android: const PredictiveBackPageTransitionsBuilder(),
      },
    ),
  );
}

/// Restores Android 12+ Material 3 stretch overscroll instead of the legacy
/// Android 11 glow or a rigid dead-stop.
class AndroidStretchScrollBehavior extends MaterialScrollBehavior {
  const AndroidStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (getPlatform(context) == TargetPlatform.android) {
      return StretchingOverscrollIndicator(
        axisDirection: details.direction,
        clipBehavior: details.decorationClipBehavior ?? Clip.hardEdge,
        child: child,
      );
    }
    return child;
  }
}
