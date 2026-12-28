import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_ui/src/motion/selection_track.dart';
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget page(Widget child, {bool reduced = false, bool rtl = false}) =>
      MaterialApp(
          theme: beeTheme(),
          home: Scaffold(
              body: MediaQuery(
                  data: MediaQueryData(disableAnimations: reduced),
                  child: Directionality(
                      textDirection:
                          rtl ? TextDirection.rtl : TextDirection.ltr,
                      child: SizedBox(width: 240, child: child)))));

  for (final reduced in [false, true]) {
    testWidgets('滚轮点按和方向键单次提交，减动 $reduced', (tester) async {
      final selected = <int>[];
      await tester.pumpWidget(page(StatefulBuilder(builder: (context, update) {
        return BeeWheel<int>(
            values: const [1, 2, 3],
            value: selected.lastOrNull ?? 1,
            label: (i) => 'Item $i',
            onChanged: (i) => update(() => selected.add(i)));
      }), reduced: reduced));
      await tester.tap(find.text('Item 2'));
      await tester.pumpAndSettle();
      expect(selected, [2]);
      Focus.of(tester.element(find.byType(CupertinoPicker))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(selected, [2, 3]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(selected, [2, 3]);
    });
  }

  testWidgets('分段指示器读取实际 RTL 子项位置并跟随可中断进度', (tester) async {
    final position = AnimationController(vsync: tester);
    addTearDown(position.dispose);
    await tester.pumpWidget(page(
        BeeSegmented<int>(
            items: const [BeeSegment(0, 'A'), BeeSegment(1, 'B')],
            value: 0,
            position: position,
            onChanged: (_) {}),
        rtl: true));
    final track = tester.renderObject<RenderBox>(find.byType(SelectionTrack));
    void expectAt(double x) {
      expect(
          track,
          paints
            ..rrect(
                rrect: RRect.fromRectAndRadius(
                    Rect.fromLTWH(x, 0, 116, track.size.height),
                    const Radius.circular(9))));
    }

    expectAt(116);
    position.value = .5;
    await tester.pump();
    expectAt(58);
    position.value = 0;
    await tester.pump();
    expectAt(116);
  });

  testWidgets('减动直接到选中项，空值可选，禁用项不可点击', (tester) async {
    final changes = <int?>[];
    await tester.pumpWidget(page(
        StatefulBuilder(
            builder: (context, update) => BeeCompactTabs<int?>(
                value: changes.isEmpty ? 1 : changes.last,
                items: const [
                  BeeSegment(null, 'All'),
                  BeeSegment(1, 'A'),
                  BeeSegment(2, 'B', enabled: false)
                ],
                onChanged: (i) => update(() => changes.add(i)))),
        reduced: true));
    await tester.tap(find.text('B'));
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(changes, [null]);
    final track = tester.renderObject<RenderBox>(find.byType(SelectionTrack));
    expect(track.size.height, 40);
    expect(
        track,
        paints
          ..rrect(hasMaskFilter: true)
          ..rrect(
              rrect: RRect.fromRectAndRadius(
                  const Rect.fromLTWH(2, 6.5, 76, 27),
                  const Radius.circular(9))));
  });

  testWidgets('不等宽长标签可滚动，换行下划线只在两行间淡换', (tester) async {
    const items = [
      BeeSegment(1, 'Alphabet'),
      BeeSegment(2, 'Income'),
      BeeSegment(3, 'Transactions')
    ];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(page(BeeSegmented<int>(
        items: items, value: 1, scrollController: scroll, onChanged: (_) {})));
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('Transactions').hitTestable(), findsOneWidget);
    Widget underline(int value) => page(
        BeeUnderlineTabs<int>(items: items, value: value, onChanged: (_) {}));
    await tester.pumpWidget(underline(1));
    await tester.pumpWidget(underline(3));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(find.text('Transactions')).dy,
        greaterThan(tester.getTopLeft(find.text('Alphabet')).dy));
    expect(
        tester.renderObject(find.byType(SelectionTrack)),
        paints
          ..rrect()
          ..rrect());
    await tester.pumpAndSettle();
  });
}
