import 'package:flutter/material.dart';

import 'package:beecount_ui/beecount_ui.dart' show BeeCardTheme;

/// Android keeps the configured brand color for fills. Text, focus and
/// selection use their own roles, including when a custom skin is active.
const _ink = Color(0xff14272e);

Color _onFill(Color fill) {
  final luminance = fill.computeLuminance();
  if ((luminance + .05) / (_ink.computeLuminance() + .05) >= 4.5) {
    return _ink;
  }
  return 1.05 / (luminance + .05) >= 4.5 ? Colors.white : Colors.black;
}

ThemeData applyAndroidMaterialPolish(ThemeData theme, {Color? systemSeed}) {
  if (theme.platform != TargetPlatform.android) return theme;
  final dark = theme.brightness == Brightness.dark;
  final baseCards = dark
      ? const BeeCardTheme(
          canvas: Color(0xff111b21),
          surface: Color(0xff1d292f),
          soft: Color(0xff29383e),
          divider: Color(0xff33434b))
      : const BeeCardTheme(
          canvas: Color(0xfff4f6f7),
          surface: Colors.white,
          soft: Color(0xffebf0f2),
          divider: Color(0xffe2e8ea));
  final dynamicScheme = systemSeed == null
      ? null
      : ColorScheme.fromSeed(
          seedColor: systemSeed, brightness: theme.brightness);
  final cards = dynamicScheme == null
      ? baseCards
      : baseCards.copyWith(
          canvas: dynamicScheme.surfaceContainerLow,
          surface: dark
              ? dynamicScheme.surfaceContainerHigh
              : dynamicScheme.surfaceContainerLowest,
          soft: dark
              ? dynamicScheme.surfaceContainerHighest
              : dynamicScheme.surfaceContainer,
          divider: dynamicScheme.outlineVariant);
  final ink = dark ? const Color(0xfff1f5f6) : _ink;
  final muted = dark ? const Color(0xffb8c6ca) : const Color(0xff55666e);
  final brand = theme.colorScheme.primary;
  final honey = brand == const Color(0xfff8c91c);
  final action = dark ? const Color(0xff8cdbce) : const Color(0xff09675d);
  final tonal = honey
      ? (dark ? const Color(0xff493c19) : const Color(0xfffff2c5))
      : Color.alphaBlend(
          brand.withValues(alpha: dark ? .18 : .14), cards.surface);
  final onTonal =
      honey ? (dark ? const Color(0xffffda68) : const Color(0xff775300)) : ink;
  final scheme = theme.colorScheme.copyWith(
    surface: cards.surface,
    onSurface: ink,
    onSurfaceVariant: muted,
    surfaceContainer: cards.soft,
    surfaceContainerHigh: cards.soft,
    surfaceContainerHighest: cards.soft,
    surfaceContainerLow: cards.canvas,
    surfaceContainerLowest: cards.canvas,
    surfaceTint: Colors.transparent,
    primaryContainer: dynamicScheme?.primaryContainer ?? tonal,
    onPrimaryContainer: dynamicScheme?.onPrimaryContainer ?? onTonal,
    onPrimary: _onFill(brand),
    secondary: action,
    onSecondary: dark ? _ink : Colors.white,
    secondaryContainer: cards.soft,
    onSecondaryContainer: ink,
    tertiary: dark ? const Color(0xffd7e8eb) : const Color(0xff173843),
    onTertiary: dark ? _ink : Colors.white,
    outline: muted,
    outlineVariant: cards.divider,
    error: dark ? const Color(0xffff9993) : const Color(0xffb03e3e),
  );
  final text = theme.textTheme.apply(bodyColor: ink, displayColor: ink);
  final buttonShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return theme.copyWith(
    extensions: [
      ...theme.extensions.values.where((e) => e is! BeeCardTheme),
      cards
    ],
    colorScheme: scheme,
    textTheme: text,
    iconTheme: theme.iconTheme.copyWith(color: ink),
    hintColor: dark ? const Color(0xffa7b6bd) : const Color(0xff606f78),
    dividerColor: cards.divider,
    dividerTheme: theme.dividerTheme.copyWith(color: cards.divider),
    scaffoldBackgroundColor: cards.canvas,
    canvasColor: cards.surface,
    appBarTheme: theme.appBarTheme.copyWith(
        foregroundColor: ink,
        backgroundColor: cards.canvas,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
    cardTheme: theme.cardTheme.copyWith(
        color: cards.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    listTileTheme: theme.listTileTheme
        .copyWith(textColor: ink, iconColor: muted, selectedColor: action),
    bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        backgroundColor: cards.surface,
        modalBackgroundColor: cards.surface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)))),
    dialogTheme: theme.dialogTheme.copyWith(
        backgroundColor: cards.surface,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: muted),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: action,
        selectionHandleColor: action,
        selectionColor: brand.withValues(alpha: .28)),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: action)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            foregroundColor: action, shape: buttonShape)),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: brand,
            foregroundColor: scheme.onPrimary,
            minimumSize: const Size(48, 48),
            shape: buttonShape)),
    floatingActionButtonTheme: theme.floatingActionButtonTheme
        .copyWith(foregroundColor: scheme.onPrimary, backgroundColor: brand),
    inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        floatingLabelStyle: TextStyle(color: action), focusColor: action),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkRipple.splashFactory,
    highlightColor: ink.withValues(alpha: dark ? .10 : .06),
    splashColor: ink.withValues(alpha: dark ? .14 : .08),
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
