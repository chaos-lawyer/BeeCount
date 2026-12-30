import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final row = find.byKey(const ValueKey('transaction-swipe'));
  final calls = <String>[];
  setUp(calls.clear);

  Future<void> open(WidgetTester t,
      {double width = 320,
      double? short,
      double? long,
      bool shortOnly = false,
      bool longOnly = false}) async {
    BeeTransactionSwipeAction action(String label, {bool delete = false}) => (
          icon: delete ? 'Trash2' : 'Pencil',
          label: label,
          destructive: delete,
          onPressed: () async => calls.add(label),
        );
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: BeeTransactionRow(
              title: '午餐',
              amount: '20.00',
              icon: const Icon(Icons.restaurant),
              onCategoryTap: null,
              onTap: () => calls.add('点击'),
              shortSwipeDistance: short,
              longSwipeDistance: long,
              shortSwipeLeft: longOnly ? null : action('编辑账单'),
              swipeLeft: shortOnly ? null : action('删除', delete: true),
              shortSwipeRight: longOnly ? null : action('详情'),
              swipeRight: shortOnly ? null : action('退款'),
            ),
          ),
        ),
      ),
    ));
  }

  Color previewColor(WidgetTester t, String label) =>
      t.widget<Text>(find.text(label)).style!.color!;

  Future<void> swipe(WidgetTester t, double dx) async {
    final start = t.getCenter(row) - Offset(dx / 2, 0);
    final gesture = await t.startGesture(start);
    await gesture.moveBy(Offset(dx, 0));
    await gesture.up();
    await t.pumpAndSettle();
  }

  testWidgets('默认值按行宽自适应，分界按落指起算，保留触摸判定前的位移', (t) async {
    for (final (width, distance) in [
      (240.0, 84.0),
      (300.0, 102.0),
      (480.0, 132.0)
    ]) {
      final defaults = BeeTransactionRow.defaultSwipeDistances(width);
      expect(defaults.long, closeTo(distance, .001));
      expect(defaults.short, closeTo(distance * .42, .001));
      await open(t, width: width);
      await swipe(t, defaults.short.floorToDouble());
      await swipe(t, defaults.short.ceilToDouble());
      await swipe(t, distance - 1);
      await swipe(t, distance);
      expect(calls, ['详情', '详情', '退款']);
      calls.clear();
    }
  });

  testWidgets('两端可选距离均按实际像素判定，临界处左右滑互不串用', (t) async {
    for (final (short, long) in [(32.0, 88.0), (80.0, 220.0)]) {
      await open(t, short: short, long: long);
      await swipe(t, -short + 1);
      await swipe(t, -short);
      await swipe(t, long - 1);
      await swipe(t, -long);
      await swipe(t, long);
      expect(calls, ['编辑账单', '详情', '删除', '退款']);
      calls.clear();
    }
  });

  testWidgets('预览跟随露出区域居中，长滑越过阈值后仍跟手，到边缘减速，反拉可取消', (t) async {
    await open(t, short: 32, long: 110);
    final bounds = t.getRect(row);
    final initial = t.getCenter(find.text('午餐')).dx;
    final start = bounds.centerRight - const Offset(8, 0);
    final gesture = await t.startGesture(start);

    Future<double> move(double distance) async {
      await gesture.moveTo(start - Offset(distance, 0));
      await t.pump();
      final travel = initial - t.getCenter(find.text('午餐')).dx;
      final preview = find.byKey(ValueKey(distance < 110
          ? 'transaction-swipe-Pencil'
          : 'transaction-swipe-delete'));
      for (final child in [find.byType(BeeLineIcon), find.byType(Text)]) {
        final rect = t.getRect(find.descendant(of: preview, matching: child));
        expect(rect.center.dx, closeTo(bounds.right - travel / 2, .01));
        expect(rect.width, lessThanOrEqualTo(travel));
      }
      return travel;
    }

    for (final distance in [32.0, 110.0, 180.0, 240.0]) {
      expect(await move(distance), distance);
    }
    final nearEdge = await move(280);
    expect(nearEdge, inExclusiveRange(240, 280));
    expect(await move(304), inExclusiveRange(nearEdge, 304));
    expect(await move(28), 28);
    await gesture.up();
    await t.pumpAndSettle();
    expect(calls, isEmpty);
    expect(t.getCenter(find.text('午餐')).dx, initial);
  });

  testWidgets('单独配置短滑或长滑时，另一档松手无操作，反拉回短滑可触发', (t) async {
    await open(t, shortOnly: true);
    await swipe(t, -180);
    expect(calls, isEmpty);
    final drag = await t.startGesture(t.getCenter(row));
    await drag.moveBy(const Offset(-130, 0));
    await t.pump();
    final unavailable = previewColor(t, '编辑账单');
    await drag.moveBy(const Offset(60, 0));
    await t.pump();
    expect(previewColor(t, '编辑账单'), isNot(unavailable));
    await drag.up();
    await t.pumpAndSettle();
    expect(calls, ['编辑账单']);
    await open(t, longOnly: true);
    await swipe(t, 80);
    await swipe(t, 140);
    expect(calls, ['编辑账单', '退款']);
  });

  testWidgets('仅长滑删除时达到阈值才点亮，回拉恢复预览，松手回程锁定颜色', (t) async {
    await open(t, longOnly: true, long: 130);
    final drag = await t.startGesture(t.getCenter(row));
    await drag.moveBy(const Offset(-129, 0));
    await t.pump();
    final idle = previewColor(t, '删除');
    expect(idle, Theme.of(t.element(row)).colorScheme.onSurfaceVariant);
    await drag.moveBy(const Offset(-1, 0));
    await t.pump();
    final armed = previewColor(t, '删除');
    expect(armed, isNot(idle));
    await drag.moveBy(const Offset(1, 0));
    await t.pump();
    expect(previewColor(t, '删除'), idle);
    await drag.moveBy(const Offset(-1, 0));
    await drag.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(previewColor(t, '删除'), armed);
    expect(calls, isEmpty);
    await t.pumpAndSettle();
    expect(calls, ['删除']);
  });

  testWidgets('窄行按可用宽度压缩过长的自定义距离，视觉阻尼不改变触发值', (t) async {
    await open(t, width: 200, short: 80, long: 220);
    await swipe(t, -175);
    await swipe(t, -176);
    expect(calls, ['编辑账单', '删除']);
  });
}
