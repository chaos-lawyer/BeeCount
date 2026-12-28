import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('扇形菜单忽略重叠期，展开途中只命中当前可见图标', () {
    const origin = Offset(190, 760);
    for (var i = 0; i < 3; i++) {
      Offset point(double p) =>
          BeeQuickAddFan.centerFor(origin, i, progress: p);
      expect(BeeQuickAddFan.hitTest(origin, point(.35), .35), isNull);
      expect(BeeQuickAddFan.hitTest(origin, point(.6), .6), i);
      expect(BeeQuickAddFan.hitTest(origin, point(1), .6), isNull);
      expect(BeeQuickAddFan.hitTest(origin, point(1), 1), i);
    }
  });

  testWidgets('被新页面盖住的轻提示不会在返回后重播', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    showBeeToastOnOverlay(nav.currentState!.overlay!, '已保存');
    await t.pumpAndSettle();
    expect(find.byType(BeeToast), findsOneWidget);
    nav.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 3));
    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.byType(BeeToast), findsNothing);
  });

  for (final reduce in [false, true]) {
    testWidgets('长滑回程锁定删除，短滑与取消各自独立，减动 $reduce', (t) async {
      final calls = <String>[];
      await t.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: BeeTransactionRow(
                  title: '午餐',
                  amount: '20.00',
                  icon: const Icon(Icons.restaurant),
                  onCategoryTap: null,
                  onTap: () {},
                  shortSwipeLeft: (
                    icon: 'Pencil',
                    label: '编辑',
                    destructive: false,
                    onPressed: () async => calls.add('编辑'),
                  ),
                  swipeLeft: (
                    icon: 'Trash2',
                    label: '删除',
                    destructive: true,
                    onPressed: () async => calls.add('删除'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      final row = find.byKey(const ValueKey('transaction-swipe'));
      final start = t.getCenter(row);
      Future<TestGesture> swipe(double distance) async {
        final gesture = await t.startGesture(start);
        await gesture.moveBy(const Offset(-24, 0));
        await gesture.moveBy(Offset(-distance, 0));
        await t.pump();
        return gesture;
      }

      final long = await swipe(140);
      expect(find.text('删除'), findsOneWidget);
      await long.up();
      await t.pump();
      if (!reduce) {
        await t.pump(const Duration(milliseconds: 50));
        expect(calls, isEmpty);
        expect(find.text('删除'), findsOneWidget);
        expect(find.text('编辑'), findsNothing);
        await t.pump(const Duration(milliseconds: 71));
      }
      expect(calls, ['删除']);
      await t.pumpAndSettle();
      await (await swipe(60)).up();
      await t.pumpAndSettle();
      expect(calls, ['删除', '编辑']);
      await (await swipe(140)).cancel();
      await t.pumpAndSettle();
      expect(calls, ['删除', '编辑']);
    });

    testWidgets('轻提示从可读开始计时，保留提示时长，减动 $reduce', (t) async {
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQueryData(disableAnimations: reduce), child: child!),
          navigatorKey: nav,
          home: const Scaffold()));
      showBeeToastOnOverlay(nav.currentState!.overlay!, '已保存',
          duration: const Duration(milliseconds: 500));
      await t.pump();
      double alpha() => t
          .widget<FadeTransition>(find
              .ancestor(
                  of: find.byType(BeeToast),
                  matching: find.byType(FadeTransition))
              .first)
          .opacity
          .value;
      if (!reduce) {
        await t.pump();
        await t.pump(const Duration(milliseconds: 50));
        expect(alpha(), inExclusiveRange(0, 1));
        await t.pump(const Duration(milliseconds: 51));
      }
      expect(alpha(), 1);
      await t.pump(const Duration(milliseconds: 499));
      expect(alpha(), 1);
      await t.pump(const Duration(milliseconds: 1));
      if (!reduce) {
        await t.pump(const Duration(milliseconds: 40));
        expect(alpha(), inExclusiveRange(0, 1));
        await t.pump(const Duration(milliseconds: 41));
      }
      await t.pump();
      expect(find.byType(BeeToast), findsNothing);
    });
  }
}
