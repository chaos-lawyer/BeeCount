import 'package:beecount/styles/android_theme_polish.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('applyAndroidMaterialPolish', () {
    test('applies predictive back, padded tap targets, and sparkle on Android',
        () {
      final base = ThemeData(platform: TargetPlatform.android);
      final polished = applyAndroidMaterialPolish(base);

      expect(polished.materialTapTargetSize, MaterialTapTargetSize.padded);
      expect(polished.splashFactory, InkSparkle.splashFactory);
      expect(
        polished.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<PredictiveBackPageTransitionsBuilder>(),
      );
    });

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
