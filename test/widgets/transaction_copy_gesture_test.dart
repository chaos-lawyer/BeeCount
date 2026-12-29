import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/shared/transactions/transaction_list_item.dart';
import 'package:flutter/material.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('紧凑核对模式保持时间、账户、金额和状态按列对齐', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 390,
                child: Column(
                  children: [
                    for (final i in [1, 2])
                      BeeTransactionRow(
                          compact: true,
                          title: 'Transaction $i',
                          amount: i == 1 ? '−72.00' : '−140.00',
                          accountName: i == 1 ? 'Card' : 'Another card',
                          statusLabels: [i == 1 ? 'Paid' : 'Pending'],
                          happenedAt: DateTime(2026, 12, 28, 12, i),
                          icon: const Icon(Icons.wallet),
                          onCategoryTap: null,
                          onTap: null),
                  ],
                )))));
    final reviews = find.byKey(const ValueKey('transaction-review'));
    expect(reviews, findsNWidgets(2));
    for (final field in [
      'timestamp',
      'title',
      'amount',
      'account',
      'status-0'
    ]) {
      final all = find.byKey(ValueKey('transaction-$field'));
      final a = tester.getRect(all.first), b = tester.getRect(all.last);
      if (field != 'amount' && field != 'account') {
        expect(a.left, b.left);
      } else {
        expect(a.right, b.right);
      }
    }
    final amount =
        tester.getRect(find.byKey(const ValueKey('transaction-amount')).first);
    final account = tester.getRect(find.text('Card'));
    expect(account.right, closeTo(amount.right, .1));
    expect(account.top, greaterThanOrEqualTo(amount.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('账单按下首帧反馈，松开、拖动、取消及导航返回后不残留', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: nav,
      home: Scaffold(
          body: ListView(children: [
        BeeTransactionRow(
          title: 'Lunch',
          amount: '−42.00',
          icon: const Icon(Icons.restaurant),
          onCategoryTap: null,
          onTap: () => nav.currentState!.push(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Details')))),
        ),
        const SizedBox(height: 900),
      ])),
    ));
    final title = find.byKey(const ValueKey('transaction-title'));
    final press =
        find.byKey(const ValueKey('transaction-press'), skipOffstage: false);
    Color? fill() =>
        (t.widget<DecoratedBox>(press).decoration as BoxDecoration).color;
    Future<TestGesture> down() async {
      final gesture = await t.startGesture(t.getCenter(title));
      await t.pump(const Duration(milliseconds: 16));
      expect(fill(), isNot(Colors.transparent));
      return gesture;
    }

    expect(fill(), Colors.transparent);
    await (await down()).cancel();
    await t.pump();
    expect(fill(), Colors.transparent);
    final drag = await down();
    await drag.moveBy(const Offset(0, -30));
    await t.pump();
    expect(fill(), Colors.transparent);
    await drag.up();
    await t.pumpAndSettle();
    expect(find.text('Details'), findsNothing);
    await (await down()).up();
    await t.pump();
    expect(fill(), Colors.transparent);
    await t.pumpAndSettle();
    expect(find.text('Details'), findsOneWidget);
    nav.currentState!.pop();
    await t.pump();
    expect(fill(), Colors.transparent);
    await t.pumpAndSettle();
    expect(fill(), Colors.transparent);
  });

  for (final selection in [false, true]) {
    testWidgets(
        'row preserves tap and selection gestures (selection=$selection)',
        (tester) async {
      var taps = 0;
      var selections = 0;
      Offset? longPress;
      await tester.pumpWidget(ProviderScope(
          child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
            body: TransactionListItem(
          icon: Icons.restaurant,
          title: 'Source transaction',
          amount: 12,
          isExpense: true,
          hide: false,
          isSelectionMode: selection,
          onTap: () => taps++,
          onSelectionChanged: () => selections++,
          onLongPressStart: (details) => longPress = details.globalPosition,
        )),
      )));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Source transaction'));
      await tester.pumpAndSettle();
      expect(taps, selection ? 0 : 1);
      expect(selections, selection ? 1 : 0);
      await tester.longPress(find.text('Source transaction'));
      await tester.pumpAndSettle();
      expect(longPress == null, selection);
    });
  }
}
