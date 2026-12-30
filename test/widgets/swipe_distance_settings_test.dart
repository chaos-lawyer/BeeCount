import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/settings/transaction_gesture_settings.dart';
import 'package:beecount/providers/transaction_gesture_preferences.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  ProviderContainer container() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('上下滑动可独立保存，异常值和短长滑重叠时保持安全默认值', () async {
    final c = container();
    final preferences = c.read(swipeDistancesProvider.notifier);
    await preferences.save(const SwipeDistances(vertical: 52));
    final restored = await container().read(swipeDistancesProvider.future);
    expect(restored.horizontal, isNull);
    expect(restored.vertical, 52);
    await expectLater(
        preferences
            .save(const SwipeDistances(horizontal: (short: 72, long: 92))),
        throwsArgumentError);
    for (final invalid in [
      ['24', '72', '92'],
      ['NaN'],
      ['-20'],
      ['28', 'bad']
    ]) {
      SharedPreferences.setMockInitialValues(
          {'transactionGesture.distances': invalid});
      expect((await container().read(swipeDistancesProvider.future)).automatic,
          isTrue);
    }
  });

  for (final locale in [
    const Locale('zh'),
    const Locale('zh', 'TW'),
    const Locale('en')
  ]) {
    testWidgets('$locale 小屏滑动距离同步到试滑行，重启保留，恢复默认不改变动作', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      final c = container();
      await c.read(transactionGesturePreferencesProvider.notifier).setAction(
          TransactionGesture.shortSwipeLeft, TransactionGestureAction.edit);
      await t.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: beeTheme(),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () =>
                            showTransactionGestureSettings(context),
                        child: const Text('Open')))),
          )));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      Finder knob(String name) => find.descendant(
          of: find.byKey(ValueKey('swipe-distance-$name')),
          matching: find.byType(Slider));
      Future<void> slide(String name, double direction) async {
        final item = knob(name);
        await t.ensureVisible(item);
        await t.pumpAndSettle();
        await t.drag(item, Offset(200 * direction, 0));
        await t.pumpAndSettle();
      }

      await slide('long', 1);
      await slide('short', 1);
      await slide('vertical', 1);
      expect(t.widget<Slider>(knob('vertical')).label, isNull);
      expect(find.text('72 dp'), findsOneWidget);
      final sample = find.byKey(const ValueKey('journal-gesture-sample'));
      await t.ensureVisible(sample);
      await t.pumpAndSettle();
      final row = t.widget<BeeTransactionRow>(sample);
      expect(row.shortSwipeDistance, 80);
      expect(row.longSwipeDistance, 220);
      final restarted = container();
      final saved = await restarted.read(swipeDistancesProvider.future);
      expect(saved.horizontal, (short: 80.0, long: 220.0));
      expect(restarted.read(verticalSwipeDistanceProvider), 72);
      await slide('long', -1);
      expect(c.read(swipeDistancesProvider).requireValue.horizontal?.long, 112);
      final l = AppLocalizations.of(t.element(sample));
      final reset = find.text(l.swipeDistancesReset);
      await t.ensureVisible(reset);
      await t.pumpAndSettle();
      await t.tap(reset);
      await t.pumpAndSettle();
      final resetContainer = container();
      expect(
          (await resetContainer.read(swipeDistancesProvider.future)).automatic,
          isTrue);
      final actions = await resetContainer
          .read(transactionGesturePreferencesProvider.future);
      expect(actions[TransactionGesture.shortSwipeLeft],
          TransactionGestureAction.edit);
      expect(t.takeException(), isNull);
    });
  }
}
