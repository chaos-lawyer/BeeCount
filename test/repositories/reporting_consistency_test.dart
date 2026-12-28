import 'package:beecount/data/repositories/local/net_worth_change.dart';
import 'package:beecount/models/reimbursement_activity.dart';
import 'package:beecount/pages/transaction/category_detail/bindings/category_detail.dart';
import 'package:beecount/services/currency/rate_math.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/data/repositories/local/financial_reporting_sql.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/models/reporting_postings.dart';
import 'package:beecount/pages/main/analytics/bindings/analytics_data.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late int book, bank, card;
  final day = DateTime(2026, 12, 25, 12);
  final after = DateTime(2027, 1, 1);
  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'test','CNY')");
    book = await repo.createCategory(
        name: '图书', kind: 'expense', icon: 'menu_book');
    bank = await repo.createAccount(
        ledgerId: 1, name: '储蓄卡', type: 'bank_card', initialBalance: 1000);
    card = await repo.createAccount(
        ledgerId: 1,
        name: '信用卡',
        type: 'credit_card',
        initialBalance: 0,
        billingDay: 15,
        paymentDueDay: 5);
  });
  tearDown(() async => await db.close());

  Future<int> buy({bool excluded = false, FinancialDetails? details}) =>
      repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          syncId: 'buy',
          amount: 100,
          accountId: card,
          categoryId: book,
          happenedAt: day,
          excludeFromStats: excluded,
          financialDetailsJson: details?.toStorage());
  Future<int> refund(DateTime when, {double amount = 30}) =>
      repo.addTransaction(
          ledgerId: 1,
          type: 'income',
          amount: amount,
          accountId: card,
          happenedAt: when,
          excludeFromStats: true,
          excludeFromBudget: true,
          financialDetailsJson: const FinancialDetails(
                  settlementKind: 'refund', originalTransactionId: 'buy')
              .toStorage());
  Future<int> transfer({bool excluded = false}) => repo.addTransaction(
      ledgerId: 1,
      type: 'transfer',
      amount: 100,
      accountId: bank,
      toAccountId: card,
      happenedAt: day.add(const Duration(hours: 3)),
      excludeFromStats: excluded,
      financialDetailsJson: const FinancialDetails(fee: 200).toStorage());

  Future<void> verify(double expected, {int count = 1}) async {
    expect(await repo.monthlyTotals(ledgerId: 1, month: day), (0.0, expected));
    final calendar = await repo.getDailyTotalsByMonth(ledgerId: 1, month: day);
    expect(calendar['2026-12-25'], (0.0, expected));
    final preview = await repo.getHomeTransactionPreview(ledgerId: 1);
    expect(preview.reportedDayTotals['2026-12-25'],
        (income: 0.0, expense: expected));
    final tx = preview.rows.map((r) => r.t);
    final index = ReportingPostings(tx);
    expect(
        tx
            .where((t) => t.type != 'income')
            .fold<double>(0, (n, t) => n + index.net(t)),
        expected);
    for (final scope in ['month', 'year']) {
      final info = await loadAnalyticsData(repo,
          ledgerId: 1,
          scope: scope,
          type: 'expense',
          selMonth: day,
          startDay: 1,
          clock: after);
      expect(info.count, count);
      expect(info.empty, count == 0);
      expect(info.total, expected);
      expect(info.values.fold<double>(0, (n, v) => n + v), expected);
    }
  }

  test(
      '100 − 30 + 2 agrees on all expense surfaces, transfer principal stays out',
      () async {
    await buy();
    await refund(day.add(const Duration(hours: 1)));
    await transfer();
    await verify(72, count: 2);
    final tx = (await repo.getHomeTransactionPreview(ledgerId: 1))
        .rows
        .map((row) => row.t);
    final report = SpendingReport(tx, DateTime(2026, 12), after);
    expect(report.expense, 72);
    expect(report.spending.map((row) => row.value),
        unorderedEquals([100, -30, 2]));
    expect(report.movement, -72);
    expect(report.transfers, 100);
    final fees = SpendingReport(tx, DateTime(2026, 12), after, feesOnly: true);
    expect(fees.spending.single.transaction.type, 'transfer');
    expect(fees.expense, 2);
    final categories = await repo.totalsByCategoryWithHierarchy(
        ledgerId: 1, type: 'expense', start: DateTime(2026, 12), end: after);
    expect({for (final c in categories) c.id: c.total},
        {book: 70.0, transferFeeCategoryId: 2.0});
  });
  test('foreign amount without a snapshot remains visible outside CNY totals',
      () async {
    final id = await buy();
    await db.customStatement(
        "UPDATE transactions SET native_amount = NULL, currency_code = 'USD' WHERE id = ?",
        [id]);
    expect(await repo.monthlyTotals(ledgerId: 1, month: day), (0.0, 0.0));
    final preview = await repo.getHomeTransactionPreview(ledgerId: 1);
    expect(preview.reportedDayTotals['2026-12-25']!.expense, 0);
    expect(preview.rows.single.t.amount, 100);
    expect(await repo.countUnconvertedForeignTx(1), 1);
    final report = SpendingReport(
        preview.rows.map((r) => r.t), DateTime(2026, 12), after,
        base: 'CNY');
    expect(report.expense, 0);
    expect(report.pending.single.id, id);
    expect(
        await repo.totalsByCategoryWithHierarchy(
            ledgerId: 1,
            type: 'expense',
            start: DateTime(2026, 12),
            end: after),
        isEmpty);
    await db.customStatement(
        'UPDATE transactions SET native_amount = 720 WHERE id = ?', [id]);
    await verify(720);
  });

  test('a receipt after period end reduces source at its historical rate',
      () async {
    final id = await buy();
    await db.customStatement(
        'UPDATE transactions SET native_amount = 700 WHERE id = ?', [id]);
    await refund(after);
    await verify(490);
    final rows = await repo.transactionsWithCategoryAll(ledgerId: 1).first;
    final activity = ReimbursementActivity(rows);
    expect(activity.subsequentRefunds(DateTime(2026, 12), after), 1);
    final report =
        SpendingReport(rows.map((row) => row.t), DateTime(2026, 12), after);
    expect(report.expense, 490);
    expect(report.movement, -700);
    expect(report.spending.last.subsequent, true);
    expect(report.spending.last.value, -210);
    expect(await repo.monthlyTotals(ledgerId: 1, month: after), (0.0, 0.0));
  });
  test('excess is income when received and zero is distinct from no spending',
      () async {
    await buy();
    await refund(after, amount: 110);
    await verify(0);
    expect(await repo.monthlyTotals(ledgerId: 1, month: after), (10.0, 0.0));
  });
  test('excluded fees and pending reimbursements remain only in cash flow',
      () async {
    await buy(details: const FinancialDetails(reimbursable: true));
    await transfer(excluded: true);
    await verify(0, count: 0);
  });

  test('category drill-down uses the allocated net and counts one bank posting',
      () async {
    final second = await repo.createCategory(name: 'other', kind: 'expense');
    final firstSync = (await repo.getCategoryById(book))!.syncId!;
    final secondSync = (await repo.getCategoryById(second))!.syncId!;
    await buy(
        details: FinancialDetails(splits: [
      ExpenseSplit(firstSync, 'book', 7000),
      ExpenseSplit(secondSync, 'other', 3000),
    ], refundCategoryId: firstSync));
    await refund(after);
    await transfer();
    final controller = CategoryDetailController(
        repository: repo,
        categoryId: second,
        ledgerId: 1,
        initialStart: DateTime(2026, 12),
        initialEnd: after,
        fromAnalytics: true);

    await controller.start();
    for (var i = 0; controller.loading && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(controller.error, isNull);
    expect(controller.count, 1);
    expect(controller.amount, 30);
    expect(controller.share, closeTo(30 / 72, 1e-8));
    expect(controller.rows.single.t.amount, 100);
    controller.dispose();
  });

  test(
      'net worth change reconciles transfer charges, historical and fallback FX, and adjustments',
      () async {
    final usd = await repo.createAccount(
        ledgerId: 1, name: 'USD', type: 'cash', currency: 'USD');
    final adjustment = await repo.createCategory(name: '平账', kind: 'income');
    await transfer();
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        accountId: bank,
        categoryId: adjustment,
        amount: 20,
        happenedAt: day);
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        accountId: usd,
        currencyCode: 'USD',
        amount: 10,
        nativeAmount: 68,
        happenedAt: day);
    await db.customStatement(
        "INSERT INTO transactions(ledger_id,type,account_id,amount,currency_code,happened_at) VALUES (1,'income',?,5,'USD',?)",
        [usd, day.millisecondsSinceEpoch ~/ 1000]);
    final details = await repo.describeNetWorthChange(
        start: DateTime(2026, 12),
        end: after,
        base: 'CNY',
        rates: {
          'USD': const EffectiveRate(
              rate: '7', manual: false, rateDate: '2026-12-28')
        });
    expect(details.transfers, -2);
    expect(details.adjustments, 20);
    expect(details.flows, 103);
    expect(details.fx, 2);
    expect(details.total, 123);
    expect(details.used['USD']!.rateDate, '2026-12-28');
    expect(details.fallback, contains('USD'));
  });
}
