import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/pages/account/account_detail_page.dart';
import 'package:beecount/pages/main/home/bindings/transaction_list.dart';
import 'package:beecount/pages/transaction/detail/bindings/transaction_detail_controls.dart';
import 'package:beecount/pages/transaction/detail/bindings/transaction_detail_data.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_batch_page.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_page.dart';
import 'package:beecount/providers.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late BeeDatabase db;
  late LocalRepository repo;
  late int original, firstReceipt, refund, purchase, bank;
  final arrival = DateTime(2026, 12, 22, 12, 30);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'工作账本','CNY'), (2,'个人账本','CNY')");
    final wallet = await repo.createAccount(ledgerId: 1, name: '日常钱包');
    bank = await repo.createAccount(ledgerId: 1, name: '工资卡');
    Future<int> expense(
        String id, String name, String note, double amount, DateTime date,
        {bool advance = true}) async {
      final category = await repo.createCategory(name: name, kind: 'expense');
      return repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: amount,
          note: note,
          happenedAt: date,
          categoryId: category,
          accountId: wallet,
          syncId: id,
          financialDetailsJson:
              FinancialDetails(reimbursable: advance).toStorage());
    }

    Future<int> receive(String origin, String id, double amount,
            {bool isRefund = false}) =>
        repo.addTransaction(
            ledgerId: 1,
            type: 'income',
            accountId: bank,
            amount: amount,
            happenedAt:
                isRefund ? arrival.subtract(const Duration(hours: 1)) : arrival,
            syncId: id,
            excludeFromStats: true,
            excludeFromBudget: true,
            financialDetailsJson: FinancialDetails(
              originalTransactionId: origin,
              settlementKind: isRefund ? 'refund' : 'reimbursement_receipt',
              reimbursementBatchId: isRefund ? null : 'trip',
            ).toStorage());
    original =
        await expense('train', '交通', '去程车票', 125.80, DateTime(2026, 11, 9));
    await expense('hotel', '住宿', '研讨会酒店', 288, DateTime(2026, 11, 10));
    await expense('food', '餐饮', '差旅午餐', 35.70, DateTime(2026, 11, 11));
    purchase = await expense(
        'book', '图书', '退回重复购买的书', 46.80, DateTime(2026, 12, 21),
        advance: false);
    refund = await receive('book', 'refund', 46.80, isRefund: true);
    await receive('food', 'food-receipt', 35.70);
    await receive('hotel', 'hotel-receipt', 288);
    firstReceipt = await receive('train', 'train-receipt', 125.80);
  });
  tearDown(() => db.close());

  Future<void> waitFor(WidgetTester t, Finder finder) async {
    for (var i = 0; i < 60; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 8)));
      await t.pump(const Duration(milliseconds: 40));
      if (finder.evaluate().isNotEmpty) break;
    }
    await t.pump(const Duration(milliseconds: 350));
    expect(finder, findsWidgets);
    expect(t.takeException(), isNull);
  }

  Future<void> open(WidgetTester t,
      {bool clipped = false, bool center = false, Account? account}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 820);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final preview = await repo.getHomeTransactionPreview(
        ledgerId: 1, limit: clipped ? 1 : 15);
    final ledger = (await repo.getLedgerById(1))!;
    await t.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          repositoryProvider.overrideWithValue(repo),
          currentLedgerIdProvider.overrideWith((_) => 1),
          currentLedgerProvider.overrideWith((_) => Stream.value(ledger)),
          accountFeatureEnabledProvider.overrideWith((_) async => true),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh'),
          theme: beeTheme().copyWith(platform: TargetPlatform.android),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: account != null
              ? AccountDetailPage(account: account)
              : center
                  ? const ReimbursementPage(ledgerId: 1)
                  : Scaffold(
                      body: TransactionList(
                      ledgerId: 1,
                      hideAmounts: false,
                      transactionsWithDetails: preview.rows,
                      sourceReady: !clipped,
                      previewDayTotals: preview.dayTotals,
                      previewReimbursementTotals:
                          preview.reimbursementDayTotals,
                    )),
        )));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 3));
  }

  testWidgets(
      'a clipped home preview still opens every receipt and its cross-month original',
      (t) async {
    await open(t, clipped: true);
    final group = find.text('报销到账（3 笔）', skipOffstage: false);
    await waitFor(t, group);
    expect(group, findsOneWidget);
    expect(
        t
            .widget<BeeTransactionRow>(
                find.byType(BeeTransactionRow, skipOffstage: false))
            .amount,
        '+449.50');
    await t.tap(group);
    await waitFor(t, find.textContaining('去程车票'));
    expect(find.byType(ReimbursementBatchPage), findsOneWidget);
    expect(find.byType(BeeTransactionRow), findsNWidgets(3));
    expect(find.text('¥449.50'), findsOneWidget);
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    expect(find.text('¥449.50'), findsNothing);
    expect(
        t
            .widgetList<BeeTransactionRow>(find.byType(BeeTransactionRow))
            .every((row) => row.hidden),
        isTrue);
    await t.tap(find.byTooltip('显示金额'));
    await t.pumpAndSettle();
    expect(find.text('¥449.50'), findsOneWidget);
    await t.tap(find.byKey(ValueKey('origin-$firstReceipt')));
    await waitFor(t, find.text('去程车票'));
    expect(
        t
            .widget<TransactionDetailControls>(
                find.byType(TransactionDetailControls))
            .transactionId,
        original);
    expect(find.text('2026.11.09'), findsOneWidget);
    await close(t);
  });

  testWidgets(
      'batch center and receipt detail both provide access to the original',
      (t) async {
    await open(t, center: true);
    final tab = find.widgetWithText(ChoiceChip, '到账记录');
    await waitFor(t, tab);
    await t.tap(tab);
    final group = find.text('报销到账（3 笔）');
    await waitFor(t, group);
    await t.tap(group);
    final receipt = find.byKey(ValueKey('receipt-$firstReceipt'));
    await waitFor(t, receipt);
    await t.tap(receipt);
    await waitFor(t, find.text('原垫付账单'));
    await t.tap(find.text('原垫付账单'));
    await waitFor(t, find.text('去程车票'));
    expect(
        t
            .widget<TransactionDetailControls>(
                find.byType(TransactionDetailControls))
            .transactionId,
        original);
    await close(t);
  });

  testWidgets(
      'refund has its actual amount and a two-way link to an ordinary expense',
      (t) async {
    await open(t);
    final title = find.text('退款 · 图书', skipOffstage: false);
    await waitFor(t, title);
    expect(find.text('已全额退款', skipOffstage: false), findsOneWidget);
    expect(
        t
            .widget<BeeTransactionRow>(find.widgetWithText(
                BeeTransactionRow, '退款 · 图书',
                skipOffstage: false))
            .amount,
        '+46.80');
    expect(find.text('报销到账（3 笔）', skipOffstage: false), findsOneWidget);
    await t.tap(title);
    await waitFor(t, find.text('原账单'));
    expect(find.text('退回重复购买的书'), findsOneWidget);
    await t.tap(find.text('原账单'));
    await waitFor(t, find.text('已全额退款'));
    expect(
        t
            .widget<TransactionDetailControls>(
                find.byType(TransactionDetailControls))
            .transactionId,
        purchase);
    final link = find.widgetWithText(InkWell, '退款记录').first;
    await t.tap(link);
    await waitFor(t, find.text('原账单'));
    expect(
        t
            .widget<TransactionDetailControls>(
                find.byType(TransactionDetailControls))
            .transactionId,
        refund);
    await close(t);
  });

  testWidgets(
      'account page of 50 rows shows the entire 51 receipt payment once',
      (t) async {
    final account = (await repo.getAccount(bank))!;
    final now = DateTime.now();
    await db.customStatement(
        'UPDATE transactions SET happened_at=? WHERE account_id=?',
        [now.millisecondsSinceEpoch ~/ 1000, bank]);
    for (var i = 0; i < 48; i++) {
      await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        accountId: bank,
        amount: 251.25,
        happenedAt: now,
        syncId: 'receipt-$i',
        excludeFromStats: true,
        excludeFromBudget: true,
        financialDetailsJson: FinancialDetails(
          originalTransactionId: 'original-$i',
          settlementKind: 'reimbursement_receipt',
          reimbursementBatchId: 'trip',
        ).toStorage(),
      );
    }
    await open(t, account: account);
    final group = find.text('报销到账（51 笔）', skipOffstage: false);
    await waitFor(t, group);
    expect(group, findsOneWidget);
    expect(
        t
            .widget<BeeTransactionRow>(find.widgetWithText(
                BeeTransactionRow, '报销到账（51 笔）',
                skipOffstage: false))
            .amount,
        contains('12,509.50'));
    await t.ensureVisible(group);
    await t.pumpAndSettle();
    await t.tap(group);
    await waitFor(t, find.text('¥12,509.50'));
    expect(find.byType(ReimbursementBatchPage), findsOneWidget);
    await close(t);
  });

  test('missing original cannot resolve a matching sync ID in another ledger',
      () async {
    await db.customStatement(
        'UPDATE transactions SET ledger_id=2 WHERE id=?', [purchase]);
    final data = await loadTransactionDetail(
        repo, TransactionDetailRequest(refund, ledgerId: 1));
    expect(data!.settlementOrigin, isNull);
  });
}
