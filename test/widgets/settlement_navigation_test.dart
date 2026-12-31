import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/pages/account/account_detail_page.dart';
import 'package:beecount/pages/main/home/bindings/transaction_list.dart';
import 'package:beecount/pages/shared/transactions/bindings/transaction_tile.dart';
import 'package:beecount/pages/transaction/detail/bindings/transaction_detail_controls.dart';
import 'package:beecount/pages/transaction/detail/bindings/transaction_detail_data.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_batch_page.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_page.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/utils/month_range.dart';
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

  Future<int> receive(String origin, String id, double amount,
          {bool isRefund = false, int ledgerId = 1, double? converted}) =>
      repo.addTransaction(
          ledgerId: ledgerId,
          type: 'income',
          accountId: ledgerId == 1 ? bank : null,
          currencyCode: converted == null ? null : 'USD',
          nativeAmount: converted,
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
      {bool clipped = false,
      bool center = false,
      Account? account,
      DateRange? period,
      Widget? list}) async {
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
                      body: list ??
                          TransactionList(
                            ledgerId: 1,
                            hideAmounts: false,
                            transactionsWithDetails: preview.rows,
                            sourceReady: !clipped,
                            visiblePeriod: period,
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

  testWidgets('从单条到账详情打开整批编辑，返回时保留原账单入口', (t) async {
    await open(t,
        list: TransactionDetailControls(
            transactionId: firstReceipt, ledgerId: 1));
    await waitFor(t, find.text('批量修改'));
    await t.tap(find.text('批量修改'));
    await waitFor(t, find.text('修改报销到账'));
    expect(find.textContaining('合计 ¥449.50'), findsOneWidget);
    expect(find.textContaining('不含本笔时待收'), findsNWidgets(3));
    await t.tap(find.byType(BackButton));
    await waitFor(t, find.text('原垫付账单'));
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
    expect(
        t
            .widget<BeeTransactionRow>(find.widgetWithText(
                BeeTransactionRow, '已全额退款',
                skipOffstage: false))
            .amount,
        '0.00');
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

  testWidgets('原单跨月累计退款，报销到账仅抵待收，未退款垫付保持原额', (t) async {
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 100,
        happenedAt: DateTime(2026, 11, 30),
        syncId: 'trip-expense',
        financialDetailsJson:
            const FinancialDetails(reimbursable: true).toStorage());
    await receive('trip-expense', 'trip-return-a', 20.50, isRefund: true);
    await receive('trip-expense', 'trip-return-b', 5.75, isRefund: true);
    await receive('trip-expense', 'trip-receipt', 11.25);
    await open(t, period: periodForLabel(2026, 11, 1));
    final adjusted = find.byWidgetPredicate(
        (w) => w is BeeTransactionRow && w.statusLabels.contains('待收 62.50'),
        skipOffstage: false);
    await waitFor(t, adjusted);
    final row = t.widget<BeeTransactionRow>(adjusted);
    expect(row.amount, '73.75');
    expect(row.statusLabels, ['部分到账', '待收 62.50']);
    expect(
        t
            .widgetList<BeeTransactionRow>(
                find.byType(BeeTransactionRow, skipOffstage: false))
            .map((row) => row.amount),
        unorderedEquals(['73.75', '35.70', '288.00', '125.80']));
    await close(t);
  });

  testWidgets('截断预览只显示原单，跨页读取本账本退款并响应增删，超退不显示负数', (t) async {
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 10,
        happenedAt: arrival.add(const Duration(days: 1)),
        syncId: 'preview');
    await receive('preview', 'local-return', 2.50, isRefund: true);
    await receive('preview', 'another-ledger', 5, isRefund: true, ledgerId: 2);
    await open(t, clipped: true);
    final partial = find.text('−7.50', findRichText: true, skipOffstage: false);
    await waitFor(t, partial);
    expect(find.byType(BeeTransactionRow, skipOffstage: false), findsOneWidget);
    final over = await receive('preview', 'over', 8, isRefund: true);
    await waitFor(t, find.text('已全额退款', skipOffstage: false));
    expect(
        t
            .widget<BeeTransactionRow>(
                find.byType(BeeTransactionRow, skipOffstage: false))
            .amount,
        '0.00');
    await (db.delete(db.transactions)..where((tx) => tx.id.equals(over))).go();
    await waitFor(t, partial);
    await close(t);
  });

  testWidgets('只读搜索结果按原币累计退款并沿用原单汇率，不重复扣优惠，隐私同时遮盖两种金额和已退额', (t) async {
    final id = await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 12,
        currencyCode: 'USD',
        nativeAmount: 85.20,
        happenedAt: DateTime(2026, 11, 3),
        syncId: 'foreign',
        excludeFromStats: true,
        financialDetailsJson:
            const FinancialDetails(discount: 200).toStorage());
    await receive('foreign', 'a', 1.50, isRefund: true, converted: 10.70);
    await receive('foreign', 'b', 4.50, isRefund: true, converted: 32.50);
    final before = (await repo.getTransactionById(id))!;
    await open(t,
        list: TransactionTileBinding(
            row: (t: before, category: null, account: null, toAccount: null),
            tags: const [],
            attachmentCount: 0,
            allowManagement: false,
            baseCurrency: 'CNY',
            onReturned: () {}));
    await waitFor(t, find.text('≈ ¥42.60'));
    expect(find.text(r'−US$6.00', findRichText: true), findsOneWidget);
    final row = find.byType(BeeTransactionRow);
    expect(t.widget<BeeTransactionRow>(row).statusLabels,
        unorderedEquals(['已退 6.00', '不计收支']));
    final container = ProviderScope.containerOf(t.element(row), listen: false);
    container.read(hideAmountsProvider.notifier).state = true;
    await t.pumpAndSettle();
    expect(find.text('••••', findRichText: true), findsNWidgets(2));
    expect(find.textContaining('6.00', findRichText: true), findsNothing);
    expect(find.textContaining('42.60', findRichText: true), findsNothing);
    expect(t.widget<BeeTransactionRow>(row).statusLabels, contains('已退款'));
    expect(await repo.getTransactionById(id), before);
    await close(t);
  });

  testWidgets('外币退款仅在折算净额时舍入到分，恰好半分进位，保留原快照精度', (t) async {
    for (final snapshot in [72.35, 72.349]) {
      final id = 'usd-$snapshot';
      await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: 10,
          currencyCode: 'USD',
          nativeAmount: snapshot,
          happenedAt: DateTime(2026, 10, 31),
          syncId: id);
      await receive(id, 'return-$id', 1, isRefund: true, converted: 7.25);
    }
    await open(t, period: periodForLabel(2026, 10, 1));
    final rows = find.byType(BeeTransactionRow, skipOffstage: false);
    await waitFor(t, rows);
    final items = t.widgetList<BeeTransactionRow>(rows);
    expect(items.map((row) => row.amount), [r'−US$9.00', r'−US$9.00']);
    expect(items.map((row) => row.converted),
        unorderedEquals(['≈ ¥65.12', '≈ ¥65.11']));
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
