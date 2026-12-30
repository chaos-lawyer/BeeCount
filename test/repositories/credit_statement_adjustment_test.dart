import 'dart:convert';

import 'package:beecount/data/credit_statement_store.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/pages/main/home/bindings/credit_card_reminders.dart';
import 'package:beecount/providers/credit_card_reminder_providers.dart';
import 'package:beecount/utils/credit_card_statement.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late Account card;
  late SharedPreferences prefs;
  const rule = CreditBillingDayRule.nextCycle;
  final date = DateTime(2026, 12, 5);
  final now = DateTime(2026, 12, 20, 8);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'日常','CNY')");
    final id = await repo.createAccount(
        ledgerId: 1,
        name: '主卡',
        type: 'credit_card',
        billingDay: 5,
        paymentDueDay: 23,
        initialBalance: -500);
    card = (await repo.getAccount(id))!;
  });
  tearDown(() => db.close());

  test('金额允许零，用整数分解析并拒绝超界或无效输入', () {
    expect(CreditStatementStore.parseMinor('0'), 0);
    expect(CreditStatementStore.parseMinor('0.29'), 29);
    expect(CreditStatementStore.parseMinor(' 25,2 '), 2520);
    expect(CreditStatementStore.parseMinor('90071992547409.91'),
        CreditStatementStore.maxMinor);
    for (final invalid in [
      null,
      '',
      '-1',
      '1.001',
      'NaN',
      '2e2',
      '90071992547409.92'
    ]) {
      expect(CreditStatementStore.parseMinor(invalid), isNull);
    }
  });

  test('本期金额按归属抵扣，确认及撤销仅改变待还和提醒，不改流水、账面余额或后续账单', () async {
    final bank = await repo.createAccount(ledgerId: 1, name: '银行');
    await repo.addTransaction(
        ledgerId: 1,
        type: 'transfer',
        amount: 150,
        accountId: bank,
        toAccountId: card.id,
        happenedAt: DateTime(2026, 12, 10));
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: 40,
        accountId: card.id,
        happenedAt: DateTime(2026, 12, 12));
    final before = (await repo.getCreditCardStatement(card.id, now: now))!;
    expect(before.skipReminder, isTrue);
    await prefs.setInt(before.payments.first.key, 1200);
    await prefs.setInt(before.payments.last.key, 10000);
    final changes = (await db.select(db.localChanges).get()).length;
    final store = await CreditStatementStore.open();
    const actual = (amountMinor: 31227, confirmedPaid: false);
    const paid = (amountMinor: 31227, confirmedPaid: true);
    expect(
        await store.save(card, date, rule,
            expected: noStatementAdjustment, next: actual),
        isTrue);

    Future<CreditCardStatement> load(DateTime time) async =>
        (await LocalRepository(db)
            .getAllCreditCardStatements(now: time))[card.id]!;
    CreditCardNotice? reminder(CreditCardStatement stmt, DateTime time) =>
        creditCardNotice(
            card: card, statement: stmt, today: time, daysBefore: 3);
    DateTime notification(CreditCardStatement stmt) =>
        CreditCardReminderService.nextReminderDate(
            statement: stmt, now: now, paymentDueDay: 23, daysBefore: 3);

    final current = await load(now);
    expect(current.estimatedDue, 500);
    expect(current.statementDue, 312.27);
    expect(current.paidAfterStatement, 112);
    expect(current.remainingDue, 200.27);
    expect(reminder(current, now)?.amount, 200.27);
    expect(notification(current), DateTime(2026, 12, 20, 10));

    final jan = DateTime(2027, 1, 6);
    final following = await load(jan);
    expect(following.adjustment, noStatementAdjustment);
    expect(following.statementDue, 310);
    expect(reminder(following, jan)?.amount, 200.27);
    expect(
        (await repo.getCreditCardStatement(card.id,
                now: now, rule: CreditBillingDayRule.currentCycle))!
            .adjustment,
        noStatementAdjustment);
    expect(await store.save(card, date, rule, expected: actual, next: paid),
        isTrue);
    final settled = (await repo.getCreditCardStatement(card.id, now: now))!;
    expect(settled.confirmedPaid, isTrue);
    expect(settled.statementDue, 312.27);
    expect(settled.paidAfterStatement, 112);
    expect(settled.remainingDue, 0);
    expect(reminder(settled, now), isNull);
    expect(notification(settled), DateTime(2027, 1, 20, 10));
    final next = await load(jan);
    expect(next.statementDue, 310);
    expect(next.remainingDue, 310);
    expect(reminder(next, jan), isNull);
    expect(reminder(next, DateTime(2027, 1, 20))?.amount, 310);
    expect(
        await store.save(card, date, rule,
            expected: actual, next: noStatementAdjustment),
        isFalse);
    expect(await store.save(card, date, rule, expected: paid, next: actual),
        isTrue);
    expect((await load(now)).remainingDue, 200.27);
    expect(
        await store.save(card, date, rule,
            expected: actual, next: noStatementAdjustment),
        isTrue);
    expect((await load(now)).remainingDue, 388);
    expect(await repo.getAccountBalance(card.id), -310);
    expect((await db.select(db.transactions).get()).length, 2);
    expect((await db.select(db.localChanges).get()).length, changes);
  });

  test('没有流水也可单独确认或填零，撤销恢复无流水状态', () async {
    final store = await CreditStatementStore.open();
    const paid = (amountMinor: null, confirmedPaid: true);
    const zero = (amountMinor: 0, confirmedPaid: false);
    expect(
        await store.save(card, date, rule,
            expected: noStatementAdjustment, next: paid),
        isTrue);
    final settled = (await repo.getCreditCardStatement(card.id, now: now))!;
    expect(settled.hasStatement, isTrue);
    expect(settled.hasHistory, isFalse);
    expect(settled.estimatedDue, 500);
    expect(settled.statementDue, 500);
    expect(settled.remainingDue, 0);
    expect(settled.paidAfterStatement, 0);
    expect(
        await store.save(card, date, rule, expected: paid, next: zero), isTrue);
    final actual = (await repo.getAllCreditCardStatements(now: now))[card.id]!;
    expect(actual.statementDue, 0);
    expect(actual.confirmedPaid, isFalse);
    expect(actual.isPaidOff, isTrue);
    expect(
        await store.save(card, date, rule,
            expected: zero, next: noStatementAdjustment),
        isTrue);
    expect(await repo.getCreditCardStatement(card.id, now: now), isNull);
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  test('缓存中的用户、账户稳定 ID 和币种隔离，切换用户后旧页面不能写入', () async {
    final config = CloudServiceConfig(
        type: CloudBackendType.beecountCloud,
        name: 'test',
        beecountCloudBaseUrl: 'https://example.invalid',
        beecountCloudApiPrefix: '/api/v1');
    await prefs.setString('cloud_active_type', 'beecount_cloud');
    await prefs.setString(
        'cloud_beecount_cloud_cfg', jsonEncode(config.toJson()));
    final auth = BeeCountCloudAuthService(
        baseUrl: 'https://example.invalid', apiPrefix: '/api/v1');
    final key = auth.sessionStorageKey;
    auth.dispose();
    await prefs.setString(key, jsonEncode({'userId': 'A'}));
    final store = await CreditStatementStore.open();
    const actual = (amountMinor: 777, confirmedPaid: false);
    expect(
        await store.save(card, date, rule,
            expected: noStatementAdjustment, next: actual),
        isTrue);
    expect(store.read(card.copyWith(id: 99), date, rule), actual);
    expect(store.read(card.copyWith(syncId: const Value('other')), date, rule),
        noStatementAdjustment);
    expect(store.read(card.copyWith(currency: 'USD'), date, rule),
        noStatementAdjustment);
    await prefs.setString(key, jsonEncode({'userId': 'B'}));
    expect(
        await store.save(card, date, rule,
            expected: actual, next: noStatementAdjustment),
        isFalse);
    expect(await repo.getCreditCardStatement(card.id, now: now), isNull);
    await prefs.remove(key);
    expect(await repo.getCreditCardStatement(card.id, now: now), isNull);
    await prefs.setString(key, jsonEncode({'userId': 'A'}));
    expect((await repo.getCreditCardStatement(card.id, now: now))!.adjustment,
        actual);
  });
}
