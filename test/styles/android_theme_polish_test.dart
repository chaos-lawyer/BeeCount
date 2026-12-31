import 'package:beecount/styles/android_theme_polish.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('applyAndroidMaterialPolish', () {
    test('applies predictive back, padded tap targets, and crisp ripple on Android',
        () {
      final base = ThemeData(platform: TargetPlatform.android);
      final polished = applyAndroidMaterialPolish(base);

      expect(polished.materialTapTargetSize, MaterialTapTargetSize.padded);
      expect(polished.splashFactory, InkRipple.splashFactory);
      expect(
        polished.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<PredictiveBackPageTransitionsBuilder>(),
      );
    });

    for (final mode in Brightness.values) {
      test('readable amounts, actions and selection on $mode', () {
        void check(Color fg, Color bg) {
          final pair = [fg.computeLuminance(), bg.computeLuminance()]..sort();
          expect((pair.last + .05) / (pair.first + .05),
              greaterThanOrEqualTo(4.5));
        }

        for (final brand in const [
          Color(0xfff8c91c),
          Color(0xff1d3557),
          Color(0xff808080),
          Color(0xffeeffff)
        ]) {
          final scheme = applyAndroidMaterialPolish(ThemeData(
                  platform: TargetPlatform.android,
                  colorScheme: ColorScheme.fromSeed(
                      seedColor: brand, primary: brand, brightness: mode)))
              .colorScheme;
          expect(scheme.primary, brand);
          check(scheme.onPrimary, brand);
          check(scheme.onSurfaceVariant, scheme.surface);
          check(scheme.onPrimaryContainer, scheme.primaryContainer);
          check(scheme.secondary, scheme.surface);
          check(scheme.onTertiary, scheme.tertiary);
        }
      });
    }

    test('leaves non-Android themes untouched', () {
      final base = ThemeData(platform: TargetPlatform.iOS);
      final polished = applyAndroidMaterialPolish(base);

      expect(identical(polished, base), isTrue);
    });
  });

  group('AndroidStretchScrollBehavior', () {
    testWidgets('uses StretchingOverscrollIndicator on Android',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          scrollBehavior: const AndroidStretchScrollBehavior(),
          home: Scaffold(
            body: ListView.builder(
              itemCount: 5,
              itemBuilder: (_, i) => ListTile(title: Text('Item $i')),
            ),
          ),
        ),
      );

      expect(find.byType(StretchingOverscrollIndicator), findsOneWidget);
    });

    testWidgets('does not wrap with StretchingOverscrollIndicator on iOS',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          scrollBehavior: const AndroidStretchScrollBehavior(),
          home: Scaffold(
            body: ListView.builder(
              itemCount: 5,
              itemBuilder: (_, i) => ListTile(title: Text('Item $i')),
            ),
          ),
        ),
      );

      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    });
  });
}
