import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const stepper = ValueKey('stepper');
  const content = ValueKey('value');
  final target = find.byKey(stepper);
  final value = find.byKey(content);
  late ValueNotifier<int> selected;
  late List<int> steps;
  late int taps;

  Future<void> open(WidgetTester tester,
      {bool reduced = false, double threshold = 24}) async {
    taps = 0;
    steps = [];
    selected = ValueNotifier(0);
    addTearDown(selected.dispose);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Center(
          child: ValueListenableBuilder<int>(
            valueListenable: selected,
            builder: (_, number, __) => BeeVerticalStepper(
              key: stepper,
              value: number,
              threshold: threshold,
              hint: '切换',
              onStep: (step) {
                steps.add(step);
                if (number + step >= 0) selected.value += step;
              },
              child: GestureDetector(
                onTap: () => taps++,
                child: SizedBox(
                  key: content,
                  width: 100,
                  height: 48,
                  child: Text('$number'),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }

  double offset(WidgetTester t) =>
      t.getCenter(value).dy - t.getCenter(target).dy;

  testWidgets('拖动跟手、回拉换向，松手只切一次，新值从反方向进场', (t) async {
    await open(t);
    final rect = t.getRect(target);
    final finger = await t.startGesture(rect.center);
    await finger.moveBy(const Offset(0, -30));
    await t.pump();
    final first = offset(t);
    expect(first, lessThan(0));
    await finger.moveBy(const Offset(0, -45));
    await t.pump();
    expect(offset(t), inExclusiveRange(-16, first));
    final at75 = offset(t);
    await finger.moveBy(const Offset(0, -100));
    await t.pump();
    expect(offset(t), lessThan(at75 - 3));
    expect(t.getRect(target), rect);
    expect(steps, isEmpty);
    await finger.up();
    await t.pump();
    expect(steps, [1]);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    final entry = offset(t);
    expect(entry, greaterThan(0));
    await t.pump(const Duration(milliseconds: 40));
    expect(offset(t), inExclusiveRange(0, entry));
    // Reverse before the first transition settles.
    final reverse = await t.startGesture(rect.center);
    await reverse.moveBy(const Offset(0, -26));
    await reverse.moveBy(const Offset(0, 90));
    await t.pump();
    expect(offset(t), greaterThan(0));
    await reverse.up();
    await t.pump();
    expect(offset(t), lessThan(0));
    expect(steps, [1, -1]);
    await t.pumpAndSettle();
    expect(t.getRect(value), rect);
    expect(taps, 0);
  });

  testWidgets('边界、短滑、系统取消都原路复位；外部换值不播放旧动画', (t) async {
    await open(t);
    for (final (dy, cancel) in [(65.0, false), (-21.0, false), (-65.0, true)]) {
      final finger = await t.startGesture(t.getCenter(target));
      await finger.moveBy(Offset(0, dy));
      await t.pump();
      expect(offset(t).sign, dy.sign);
      if (cancel) {
        await finger.cancel();
      } else {
        await finger.up();
      }
      await t.pump();
      expect(offset(t).sign, dy.sign);
      await t.pumpAndSettle();
      expect(offset(t), 0);
      expect(selected.value, 0);
    }
    expect(steps, [-1]);
    selected.value = 8;
    await t.pump();
    expect(offset(t), 0);
    await t.tap(target);
    expect(taps, 1);
  });

  testWidgets('自定义距离以松手时的净位移判断，超过后回拉仍能取消', (t) async {
    await open(t, threshold: 64);
    for (final dy in [63.0, 64.0]) {
      final finger = await t.startGesture(t.getCenter(target));
      await finger.moveBy(const Offset(0, -124));
      await t.pump();
      expect(offset(t), lessThan(-8));
      await finger.moveBy(Offset(0, 124 - dy));
      await t.pump();
      expect(steps, isEmpty);
      await finger.up();
      await t.pumpAndSettle();
      expect(steps, dy == 64 ? [1] : isEmpty);
    }
  });

  testWidgets('减少动态效果保留松手切换，不平移、不淡出', (t) async {
    await open(t, reduced: true);
    final finger = await t.startGesture(t.getCenter(target));
    await finger.moveBy(const Offset(0, -65));
    await t.pump();
    expect(offset(t), 0);
    expect(steps, isEmpty);
    await finger.up();
    await t.pump();
    expect(steps, [1]);
    expect(offset(t), 0);
    expect(
        t
            .widget<Opacity>(
                find.descendant(of: target, matching: find.byType(Opacity)))
            .opacity,
        1);
    expect(t.hasRunningAnimations, isFalse);
  });
}
