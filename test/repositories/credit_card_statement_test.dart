import 'package:beecount/pages/main/home/bindings/credit_card_reminders.dart';
import 'package:beecount/providers/credit_card_reminder_providers.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/utils/credit_card_statement.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
      "INSERT INTO ledgers(id,name,currency,is_shared,my_role) VALUES"
      "(1,'日常生活','CNY',0,'owner'),"
      "(2,'旅行','CNY',0,'owner'),"
      "(3,'他人共享','CNY',1,'editor'),"
      "(4,'我发起的共享','CNY',1,'owner')",
    );
  });

  tearDown(() async => db.close());

  test('普通转入只改变余额，不触发已还提醒、账单归属或自动抵扣', () async {
    final card = await repo.createAccount(
        ledgerId: 1, name: '花呗', type: 'credit_card',
        billingDay: 5, paymentDueDay: 23, initialBalance: -500);
    final bank = await repo.createAccount(
        ledgerId: 1, name: '银行卡', type: 'bank_card', initialBalance: 1000);
    Future<int> transfer(DateTime day, double amount, FinancialDetails details) =>
        repo.addTransaction(
            ledgerId: 1, type: 'transfer', accountId: bank, toAccountId: card,
            amount: amount, happenedAt: day, financialDetailsJson: details.toStorage());
    const ordinary = FinancialDetails(isRepayment: false);
    const marked = FinancialDetails(isRepayment: true, fee: 100, discount: 20);
    final now = DateTime(2026, 12, 20);
    await transfer(DateTime(2026, 10, 31), 20, ordinary);
    await transfer(DateTime(2026, 11, 20), 30, ordinary);
    await transfer(DateTime(2026, 12, 10), 40, ordinary);
    await transfer(DateTime(2026, 12, 12), 10,
        const FinancialDetails(debtKind: 'repay'));
    final first = (await repo.getCreditCardStatement(card, now: now))!;
    expect(first.openingBalance, -480);
    expect(first.repayment, 0);
    expect(first.remainingDue, 480);
    expect(first.payments, isEmpty);
    expect(first.lastRepaymentAt, isNull);
    expect(first.hasRepaymentSinceStatement, isFalse);
    expect(await repo.getAccountBalance(card), -400);
    expect(await repo.getAccountBalance(bank), 900);
    await transfer(DateTime(2026, 12, 2), 50, marked);
    final id = await transfer(DateTime(2026, 12, 11), 100, marked);
    final batch = (await repo.getAllCreditCardStatements(now: now))[card]!;
    expect(batch.repayment, 50);
    expect(batch.statementDue, 430);
    expect(batch.payments.single.entry.id, id);
    expect(batch.paidAfterStatement, 100);
    expect(batch.remainingDue, 330);
    expect(batch.lastRepaymentAt, DateTime(2026, 12, 11));
    expect(batch.hasRepaymentSinceStatement, isTrue);
    expect(await repo.getAccountBalance(card), -250);
    expect(await repo.getAccountBalance(bank), closeTo(748.40, 0.001));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(batch.payments.single.key, 5000);
    await repo.updateTransaction(id: id, type: 'transfer', amount: 100,
        happenedAt: DateTime(2026, 12, 11), writeFinancialDetails: true,
        financialDetailsJson: marked.copyWith(isRepayment: false).toStorage());
    final unmarked = (await repo.getCreditCardStatement(card, now: now))!;
    expect(unmarked.payments, isEmpty);
    expect(unmarked.remainingDue, 430);
    expect(unmarked.hasRepaymentSinceStatement, isFalse);
    expect(await repo.getAccountBalance(card), -250);
  });

  test('转出扣手续费，转入仅计本金，退款手动归属，逾期不滚动到下期', () async {
    final card = await repo.createAccount(
        ledgerId: 1,
        name: 'A',
        type: 'credit_card',
        billingDay: 5,
        paymentDueDay: 23);
    final card2 = await repo.createAccount(
        ledgerId: 1,
        name: 'B',
        type: 'credit_card',
        billingDay: 5,
        paymentDueDay: 23,
        initialBalance: -1000);
    await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 100,
        accountId: card,
        toAccountId: card2,
        happenedAt: DateTime(2026, 11, 30),
        financialDetailsJson:
            const FinancialDetails(fee: 200, discount: 50).toStorage());
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: 50,
        accountId: card,
        happenedAt: DateTime(2026, 12, 12));
    final now = DateTime(2026, 12, 25);
    final batch = await repo.getAllCreditCardStatements(now: now);
    expect(batch[card]!.statementDue, 101.5);
    expect(batch[card]!.remainingDue, 101.5);
    expect(batch[card]!.cycle.daysUntilDue, -2);
    expect(batch[card2]!.repayment, 100);
    expect(batch[card2]!.statementDue, 900);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(batch[card]!.payments.single.key, 5000);
    final revised = (await repo.getCreditCardStatement(card, now: now))!;
    expect(revised.statementDue, 101.5);
    expect(revised.remainingDue, 51.5);
    expect(
        (await repo.getAllCreditCardStatements(now: now))[card]!.remainingDue,
        51.5);
    await db.customStatement(
        "UPDATE transactions SET amount=60 WHERE type='income'");
    expect((await repo.getCreditCardStatement(card, now: now))!.remainingDue,
        101.5);
  });
  test('还款提醒按实际月末夹紧，提前天数按日历跨月', () {
    expect(
        CreditCardReminderService.nextReminderDate(
            paymentDueDay: 31, daysBefore: 2, now: DateTime(2026, 2, 1)),
        DateTime(2026, 2, 26, 10));
    expect(
        CreditCardReminderService.nextReminderDate(
            paymentDueDay: 1, daysBefore: 3, now: DateTime(2026, 12, 10)),
        DateTime(2026, 12, 29, 10));
  });

  test('到期日当天上午十点提醒，错过后按下一期实际日期调度', () {
    DateTime next(int due, DateTime now) =>
        CreditCardReminderService.nextReminderDate(
            paymentDueDay: due, daysBefore: 0, now: now);
    expect(next(31, DateTime(2028, 2, 29, 9, 59)), DateTime(2028, 2, 29, 10));
    expect(next(31, DateTime(2028, 2, 29, 10)), DateTime(2028, 3, 31, 10));
    expect(next(28, DateTime(2026, 12, 28, 11)), DateTime(2027, 1, 28, 10));
  });

  test('本期提醒开始前不把初始欠款或上期结转推算为逾期，进入提醒期后使用本期金额', () async {
    final today = DateTime(2027, 1, 2);
    for (final example in [
      (billing: 8, due: 3, lead: 0, opening: 125.15, total: 206.75),
      (billing: 22, due: 10, lead: 3, opening: 384.42, total: 501.27),
    ]) {
      final id = await repo.createAccount(
          ledgerId: 1,
          name: '跨月卡${example.billing}',
          type: 'credit_card',
          billingDay: example.billing,
          paymentDueDay: example.due,
          initialBalance: -example.opening);
      final card = (await repo.getAccount(id))!
          .copyWith(createdAt: Value(DateTime(2026, 10, 1)));
      Future<CreditCardNotice?> notice(DateTime now) async => creditCardNotice(
          card: card,
          today: now,
          daysBefore: example.lead,
          statement: await repo.getCreditCardStatement(id, now: now));

      // 无流水时，初始欠款只能在本期提醒窗口内使用。
      final firstDay = DateTime(2027, 1, example.due - example.lead);
      expect(await notice(today), isNull);
      expect((await notice(firstDay))?.amount, example.opening);

      await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          accountId: id,
          amount: example.total - example.opening,
          happenedAt: DateTime(2026, 12, 1));
      final statement =
          (await repo.getAllCreditCardStatements(now: today))[id]!;
      expect(
          statement.cycle.statementDate, DateTime(2026, 12, example.billing));
      expect(statement.previousUnpaid, isNull);
      expect(statement.carryoverDebt - statement.refund, example.opening);
      expect(statement.remainingDue, closeTo(example.total, .001));
      expect(await notice(today), isNull);
      expect(await notice(DateTime(2027, 1, firstDay.day - 1)), isNull);

      final due = DateTime(2027, 1, example.due);
      for (final day in [firstDay, DateTime(2027, 1, example.due + 1)]) {
        final reminder = await notice(day);
        expect(reminder?.due, due);
        expect(reminder?.amount, closeTo(example.total, .001));
      }
    }
  });

  test('跨年提醒只认本卡已经发生的转入，新账期不沿用上期估算逾期', () async {
    final id = await repo.createAccount(
        ledgerId: 1,
        name: '跨年卡',
        type: 'credit_card',
        billingDay: 25,
        paymentDueDay: 1);
    final card =
        (await repo.getAccount(id))!.copyWith(createdAt: const Value(null));
    final bank = await repo.createAccount(ledgerId: 1, name: '付款账户');
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 120,
        accountId: id,
        happenedAt: DateTime(2026, 12, 10));
    Future<CreditCardNotice?> notice(DateTime now, {int lead = 0}) async =>
        creditCardNotice(
            card: card,
            today: now,
            daysBefore: lead,
            statement: await repo.getCreditCardStatement(id, now: now));
    expect(await notice(DateTime(2026, 12, 28), lead: 3), isNull);
    expect((await notice(DateTime(2026, 12, 29), lead: 3))?.due,
        DateTime(2027, 1, 1));
    expect(await notice(DateTime(2026, 12, 31)), isNull);
    expect((await notice(DateTime(2027, 1, 1)))?.amount, 120);
    expect((await notice(DateTime(2027, 1, 24)))?.due, DateTime(2027, 1, 1));
    expect(await notice(DateTime(2027, 1, 25)), isNull);
    await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 1,
        accountId: id,
        toAccountId: bank,
        happenedAt: DateTime(2026, 12, 26));
    await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 1,
        accountId: id,
        toAccountId: id,
        happenedAt: DateTime(2026, 12, 27));
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: 5,
        accountId: id,
        happenedAt: DateTime(2026, 12, 28));
    await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 1,
        accountId: bank,
        toAccountId: id,
        happenedAt: DateTime(2027, 1, 3));
    expect((await notice(DateTime(2027, 1, 2)))?.amount, 120);
    expect(await notice(DateTime(2027, 1, 3)), isNull);
    expect(await notice(DateTime(2027, 1, 25)), isNull);
    expect((await notice(DateTime(2027, 2, 1)))?.due, DateTime(2027, 2, 1));
  });

  group('账期边界与纯函数计算', () {
    test('默认口径（账单日当天计入下期）与切换口径（计入本期）边界精确切分', () {
      final now = DateTime(2026, 12, 6, 10, 0);
      final nextCycle = resolveLatestCreditBillingCycle(
        billingDay: 5,
        paymentDueDay: 23,
        rule: CreditBillingDayRule.nextCycle,
        now: now,
      );
      expect(nextCycle.start, DateTime(2026, 11, 5));
      expect(nextCycle.endExclusive, DateTime(2026, 12, 5));
      expect(nextCycle.displayEndDate, DateTime(2026, 12, 4));
      expect(nextCycle.statementDate, DateTime(2026, 12, 5));
      expect(nextCycle.dueDate, DateTime(2026, 12, 23));
      expect(nextCycle.daysUntilDue, 17);

      final currentCycle = resolveLatestCreditBillingCycle(
        billingDay: 5,
        paymentDueDay: 23,
        rule: CreditBillingDayRule.currentCycle,
        now: now,
      );
      expect(currentCycle.start, DateTime(2026, 11, 6));
      expect(currentCycle.endExclusive, DateTime(2026, 12, 6));
      expect(currentCycle.displayEndDate, DateTime(2026, 12, 5));
      expect(currentCycle.statementDate, DateTime(2026, 12, 5));
      expect(currentCycle.daysUntilDue, 17);
    });

    test('小月/闰年 29/30/31 日自动夹紧，跨年周期与跨月还款日计算正确', () {
      // 非闰年 2 月：billingDay=31 在 3/2 查上期（2/28）
      final febNonLeap = resolveLatestCreditBillingCycle(
        billingDay: 31,
        paymentDueDay: 20,
        rule: CreditBillingDayRule.nextCycle,
        now: DateTime(2026, 3, 2),
      );
      expect(febNonLeap.start, DateTime(2026, 1, 31));
      expect(febNonLeap.endExclusive, DateTime(2026, 2, 28));
      expect(febNonLeap.daysUntilDue, 18);

      // 闰年 2 月：2024-02-29
      final febLeap = resolveLatestCreditBillingCycle(
        billingDay: 31,
        paymentDueDay: 2,
        rule: CreditBillingDayRule.nextCycle,
        now: DateTime(2024, 2, 29),
      );
      expect(febLeap.start, DateTime(2024, 1, 31));
      expect(febLeap.endExclusive, DateTime(2024, 2, 29));
      expect(febLeap.dueDate, DateTime(2024, 3, 2));
      expect(febLeap.daysUntilDue, 2);

      // 跨年周期 12/26 – 01/25 且账单日 > 还款日（26 > 13）
      final crossYear = resolveLatestCreditBillingCycle(
        billingDay: 26,
        paymentDueDay: 13,
        rule: CreditBillingDayRule.nextCycle,
        now: DateTime(2027, 1, 27),
      );
      expect(crossYear.start, DateTime(2026, 12, 26));
      expect(crossYear.endExclusive, DateTime(2027, 1, 26));
      expect(crossYear.displayEndDate, DateTime(2027, 1, 25));
      expect(crossYear.dueDate, DateTime(2027, 2, 13));
      expect(crossYear.daysUntilDue, 17);
    });
  });

  group('SQLite 聚合查询与边界场景', () {
    test('设计稿合成数据精确验算：默认口径 ¥3,253.50，切换当期 ¥4,720.00，单卡与批量一致', () async {
      final bank = await repo.createAccount(
        ledgerId: 1,
        name: '招商储蓄卡',
        type: 'bank_card',
        initialBalance: 50000,
      );
      final card = await repo.createAccount(
        ledgerId: 1,
        name: '招行 Visa 白金',
        type: 'credit_card',
        initialBalance: 0,
        creditLimit: 20000,
        billingDay: 5,
        paymentDueDay: 23,
      );

      // 上期结转：10/20 消费 520（严格早于 11/05 00:00）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 520.00,
        accountId: card,
        happenedAt: DateTime(2026, 10, 20, 12, 0),
      );
      // 本期普通消费：4,620.00（11/15）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 4620.00,
        accountId: card,
        happenedAt: DateTime(2026, 11, 15, 18, 30),
      );
      // 本期取现/转出：500.00（11/28，计入消费并单独标注）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 500.00,
        accountId: card,
        toAccountId: bank,
        happenedAt: DateTime(2026, 11, 28, 9, 15),
      );
      // 本期退款：86.50（11/25）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: 86.50,
        accountId: card,
        happenedAt: DateTime(2026, 11, 25, 14, 0),
      );
      // 周期内还款：2,300.00（11/20）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 2300.00,
        accountId: bank,
        toAccountId: card,
        happenedAt: DateTime(2026, 11, 20, 10, 0),
      );
      // 账单日 12/05 当天消费：1,466.50
      await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 1466.50,
        accountId: card,
        happenedAt: DateTime(2026, 12, 5, 19, 20),
      );

      final now = DateTime(2026, 12, 6, 9, 0);
      expect(await repo.getAccountBalance(card), closeTo(-4720.00, 1e-6));

      // 默认口径：账单日当天计入下期
      final sNext = (await repo.getCreditCardStatement(
        card,
        rule: CreditBillingDayRule.nextCycle,
        now: now,
      ))!;
      expect(sNext.carryoverDebt, closeTo(520.00, 1e-6));
      expect(sNext.normalExpense, closeTo(4620.00, 1e-6));
      expect(sNext.cashOutExpense, closeTo(500.00, 1e-6));
      expect(sNext.cycleExpense, closeTo(5120.00, 1e-6));
      expect(sNext.hasCashOut, isTrue);
      expect(sNext.refund, closeTo(86.50, 1e-6));
      expect(sNext.repayment, closeTo(2300.00, 1e-6));
      expect(sNext.statementDue, closeTo(3253.50, 1e-6));
      expect(sNext.unbilledExpense, closeTo(1466.50, 1e-6));
      expect(sNext.cycle.daysUntilDue, 17);

      // 批量查询与单卡 SQL 完全一致
      final batchNext = await repo.getAllCreditCardStatements(
        rules: {card: CreditBillingDayRule.nextCycle},
        now: now,
      );
      final bNext = batchNext[card]!;
      expect(bNext.statementDue, closeTo(sNext.statementDue, 1e-6));
      expect(bNext.cashOutExpense, closeTo(sNext.cashOutExpense, 1e-6));
      expect(bNext.unbilledExpense, closeTo(sNext.unbilledExpense, 1e-6));

      // 切换口径：账单日当天计入本期
      final sCurrent = (await repo.getCreditCardStatement(
        card,
        rule: CreditBillingDayRule.currentCycle,
        now: now,
      ))!;
      expect(sCurrent.carryoverDebt, closeTo(520.00, 1e-6));
      expect(sCurrent.cycleExpense, closeTo(6586.50, 1e-6));
      expect(sCurrent.cashOutExpense, closeTo(500.00, 1e-6));
      expect(sCurrent.statementDue, closeTo(4720.00, 1e-6));
      expect(sCurrent.unbilledExpense, closeTo(0.0, 1e-6));

      final batchCurrent = await repo.getAllCreditCardStatements(
        rules: {card: CreditBillingDayRule.currentCycle},
        now: now,
      );
      expect(batchCurrent[card]!.statementDue, closeTo(4720.00, 1e-6));
    });

    test('未设账单日或新卡无历史流水均返回 null 回退总欠款', () async {
      final noBillingDay = await repo.createAccount(
        ledgerId: 1,
        name: '无账单日卡',
        type: 'credit_card',
        initialBalance: -800,
      );
      await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 100,
        accountId: noBillingDay,
        happenedAt: DateTime(2026, 11, 20),
      );
      final newCard = await repo.createAccount(
        ledgerId: 1,
        name: '新卡无流水',
        type: 'credit_card',
        initialBalance: -500,
        billingDay: 5,
        paymentDueDay: 23,
      );

      final now = DateTime(2026, 12, 6);
      expect(
        await repo.getCreditCardStatement(noBillingDay, now: now),
        isNull,
      );
      expect(await repo.getCreditCardStatement(newCard, now: now), isNull);
      expect(await repo.getAllCreditCardStatements(now: now), isEmpty);
    });

    test('已还清/期初溢缴款、账单日后还款不冲减、同卡自转忽略、多账本与 excludeFromStats 口径', () async {
      final bank = await repo.createAccount(
        ledgerId: 1,
        name: '储蓄卡',
        type: 'bank_card',
        initialBalance: 10000,
      );
      final card = await repo.createAccount(
        ledgerId: 1,
        name: '边界测试卡',
        type: 'credit_card',
        initialBalance: 200.0, // 期初溢缴款 200
        billingDay: 5,
        paymentDueDay: 23,
      );

      // 周期内消费 1000（跨旅行个人账本 2，且 excludeFromStats = true，仍计入账单）
      await repo.addTransaction(
        ledgerId: 2,
        type: 'expense',
        amount: 1000.0,
        accountId: card,
        excludeFromStats: true,
        happenedAt: DateTime(2026, 11, 10),
      );
      // 自己 Owner 的共享账本 4 消费 100（计入）
      await repo.addTransaction(
        ledgerId: 4,
        type: 'expense',
        amount: 100.0,
        accountId: card,
        happenedAt: DateTime(2026, 11, 11),
      );
      // 加入的他人共享账本 3 消费 999（必须排除）
      await repo.addTransaction(
        ledgerId: 3,
        type: 'expense',
        amount: 999.0,
        accountId: card,
        happenedAt: DateTime(2026, 11, 12),
      );
      // 同卡自转 300（必须忽略）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 300.0,
        accountId: card,
        toAccountId: card,
        happenedAt: DateTime(2026, 11, 13),
      );
      // 账单日后 12/06 还款 500（归下期，不冲减已出账本期应还）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 500.0,
        accountId: bank,
        toAccountId: card,
        happenedAt: DateTime(2026, 12, 6, 8, 0),
      );
      // 未来日期 12/20 消费 888（不计入本期也不污染未出账）
      await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 888.0,
        accountId: card,
        happenedAt: DateTime(2026, 12, 20),
      );

      final now = DateTime(2026, 12, 6, 12, 0);
      final stmt = (await repo.getCreditCardStatement(card, now: now))!;
      expect(stmt.openingOverpayment, closeTo(200.0, 1e-6));
      expect(stmt.carryoverDebt, 0.0);
      expect(stmt.cycleExpense, closeTo(1100.0, 1e-6));
      expect(stmt.cashOutExpense, 0.0);
      expect(stmt.repayment, 0.0);
      // -200 (期初溢缴) + 1100 (本期消费) = 900
      expect(stmt.statementDue, closeTo(900.0, 1e-6));
      expect(stmt.paidAfterStatement, 500);
      expect(stmt.remainingDue, 400);
      final due = stmt.cycle.dueDate!;
      // 仍欠 400，但已记过还款，本期不再打扰。
      expect(stmt.hasRepaymentSinceStatement, isTrue);
      expect(
          CreditCardReminderService.nextReminderDate(
              paymentDueDay: due.day, daysBefore: 3, now: now, statement: stmt),
          DateTime(due.year, due.month + 1, due.day - 3, 10));
      final list = (await repo.getAllCreditCardStatements(now: now))[card]!;
      expect(list.remainingDue, 400);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(stmt.payments.single.key, 30000);
      expect((await repo.getCreditCardStatement(card, now: now))!.remainingDue,
          600);
      expect(
          (await repo.getAllCreditCardStatements(now: now))[card]!.remainingDue,
          600);
      expect(stmt.unbilledExpense, 0.0);

      // 周期内再还 1000 -> 超额还清，本期应还钳制为 0
      await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 1000.0,
        accountId: bank,
        toAccountId: card,
        happenedAt: DateTime(2026, 11, 25),
      );
      final paid = (await repo.getCreditCardStatement(card, now: now))!;
      expect(paid.statementDue, 0.0);
      expect(paid.isPaidOff, isTrue);
      expect(
          CreditCardReminderService.nextReminderDate(
              paymentDueDay: due.day, daysBefore: 3, now: now, statement: paid),
          DateTime(due.year, due.month + 1, due.day - 3, 10));

      final batchPaid = await repo.getAllCreditCardStatements(now: now);
      expect(batchPaid[card]!.statementDue, 0.0);
      expect(batchPaid[card]!.isPaidOff, isTrue);
    });
  });
}
