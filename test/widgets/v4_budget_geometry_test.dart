import 'dart:convert';
import 'dart:io';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('预算超限第一帧展示真实进度，颜色单独过渡', (t) async {
    Future<void> draw(double value, BeeBudgetTone tone) => t.pumpWidget(
        MaterialApp(
            theme: beeTheme(),
            home: Scaffold(
                body: BeeBudgetProgress(
                    progress: value, tone: tone, label: '测试预算'))));
    LinearProgressIndicator bar() =>
        t.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    await draw(.5, BeeBudgetTone.normal);
    final normal = bar().color;
    await draw(1.2, BeeBudgetTone.exceeded);
    expect(bar().value, 1);
    await t.pump(const Duration(milliseconds: 60));
    final middle = bar().color;
    expect(middle, isNot(normal));
    await t.pumpAndSettle();
    expect(bar().color, isNot(middle));
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final editable in [true, false]) {
      testWidgets('预算 $platform 进度与分类行几何，editable=$editable', (t) async {
        final f = jsonDecode(File('test/fixtures/v4-budget-geometry.json')
            .readAsStringSync()) as Map<String, dynamic>;
        t.view.physicalSize = const Size(398, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(MaterialApp(
            theme: beeTheme().copyWith(platform: platform),
            home: Scaffold(
                body: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 17),
                    child: Column(children: [
                      BeeBudgetOverview(
                          title: '本月预算',
                          amount: '¥5000.00',
                          totalLabel: '总预算',
                          usedLabel: '已用',
                          used: '¥3286.50',
                          remainingLabel: '剩余',
                          remaining: '¥1713.50',
                          daysLabel: '剩余11天',
                          dailyLabel: '日均可用 ¥156',
                          editLabel: '编辑',
                          progressLabel: '66%',
                          progress: .6573,
                          negativeRemaining: false,
                          tone: BeeBudgetTone.normal,
                          onEdit: editable ? () {} : null),
                      const BeeBudgetCategoryRow(
                          name: '餐饮',
                          amounts: '¥1200 / ¥1500',
                          percent: '80%',
                          progress: .8,
                          tone: BeeBudgetTone.warning,
                          icon: BeeLineIcon('Utensils', size: 20))
                    ])))));
        await t.pumpAndSettle();
        final overview = find.byType(BeeBudgetOverview),
            ring = find.byKey(const ValueKey('budget-usage-ring')),
            row = find.byType(BeeBudgetCategoryRow);
        expect(t.getSize(overview).width, f['overviewWidth']);
        if (platform == TargetPlatform.android) {
          final bar = find.byKey(const ValueKey('budget-usage-bar'));
          expect(ring, findsNothing);
          expect(t.getRect(find.text('¥1713.50')).bottom,
              lessThan(t.getRect(bar).top));
          expect(
              t
                  .widget<LinearProgressIndicator>(find.descendant(
                      of: bar, matching: find.byType(LinearProgressIndicator)))
                  .value,
              .6573);
        } else {
          expect(t.getSize(ring), const Size(128, 128));
          expect(t.getRect(find.text('¥1713.50')).left,
              greaterThan(t.getRect(ring).right));
          expect(
              find.descendant(
                  of: overview, matching: find.byType(LinearProgressIndicator)),
              findsNothing);
          expect(
              t
                  .widget<CircularProgressIndicator>(
                      find.byType(CircularProgressIndicator))
                  .value,
              .6573);
        }
        expect(t.getSize(row).height, f['categoryRowHeight']);
        expect(t.takeException(), isNull);
      });
    }
  }
}
