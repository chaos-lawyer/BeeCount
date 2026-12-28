import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/entity_serializer.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/models/reimbursement_activity.dart';
import 'package:beecount/utils/shared_ledger_picker_filter.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late Ledger ledger;
  late Account account;
  late Transaction first, second;
  final now = DateTime(2026, 12, 18, 12, 15);

  Future<Transaction> advance(String id, {String currency = 'CNY'}) async {
    final localId = await repo.addTransaction(
        ledgerId: ledger.id,
        type: 'expense',
        amount: 12.35,
        syncId: id,
        currencyCode: currency,
        nativeAmount: 12.35,
        happenedAt: DateTime(2026, 10, 11),
        financialDetailsJson:
            const FinancialDetails(reimbursable: true).toStorage());
    return (await repo.getTransactionById(localId))!;
  }

  Future<void> refund() => repo.addTransaction(
      ledgerId: ledger.id,
      type: 'income',
      amount: 1.01,
      accountId: account.id,
      happenedAt: now.subtract(const Duration(days: 1)),
      financialDetailsJson: FinancialDetails(
              settlementKind: 'refund', originalTransactionId: first.syncId)
          .toStorage());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db, changeTracker: ChangeTracker(db));
    ledger = (await repo.getLedgerById(await repo.createLedger(name: '出差')))!;
    account = (await repo.getAccount(await repo.createAccount(
        ledgerId: ledger.id, name: '工资卡', syncId: 'bank')))!;
    first = await advance('first');
    second = await advance('second');
    await db.delete(db.localChanges).go();
  });
  tearDown(() => db.close());

  Future<String> save(
          {int remaining = 1235,
          int amount = 1235,
          Account? target,
          Transaction? next}) =>
      repo.recordReimbursementBatch(
          ledger: ledger,
          account: target ?? account,
          happenedAt: now,
          allocations: [
            (original: first, remainingMinor: remaining, amountMinor: amount),
            (original: next ?? second, remainingMinor: 1235, amountMinor: 1250),
          ]);

  Future<ReimbursementActivity> activity() async => ReimbursementActivity(
      await repo.watchReimbursementTransactions(ledger.id).first);

  test(
      'partial and excess receipts share one batch with distinct original links and sync entries',
      () async {
    await refund();
    await db.delete(db.localChanges).go();
    final id = await save(remaining: 1134, amount: 810);
    final values = await activity();
    final rows = values.receipts.map((row) => row.t);
    expect(rows, hasLength(2));
    expect(values.batches.values.toSet().single.totalMinor, 2060);
    expect(values.balances[first.id],
        (received: 810, remaining: 324, closed: false));
    expect(values.balances[second.id],
        (received: 1250, remaining: 0, closed: true));
    expect(await repo.getTransactionById(first.id), first);
    expect(await repo.getTransactionById(second.id), second);
    final byOrigin = <String, double>{};
    for (final row in rows) {
      final details =
          EntitySerializer.serializeTransaction(row)['financialDetails'] as Map;
      expect(details['reimbursement_batch_id'], id);
      expect(details['settlement_kind'], 'reimbursement_receipt');
      byOrigin[details['original_transaction_id'] as String] = row.amount;
      expect(row.accountId, account.id);
      expect(row.happenedAt, now);
      expect(row.currencyCode, 'CNY');
      expect(row.nativeAmount, row.amount);
      expect(row.excludeFromBudget && row.excludeFromStats, isTrue);
    }
    expect(byOrigin, {'first': 8.10, 'second': 12.50});
    final changes = await db.select(db.localChanges).get();
    expect(changes.map((r) => r.entitySyncId),
        unorderedEquals(rows.map((r) => r.syncId)));
    expect(
        changes.every((c) => c.action == 'create' && c.ledgerId == ledger.id),
        isTrue);
    await expectLater(save(remaining: 1134, amount: 810),
        throwsA(ReimbursementBatchIssue.stale));
    expect((await activity()).receipts, hasLength(2));
  });

  test(
      'a changed balance or removal of a selected original rejects the whole draft',
      () async {
    await refund();
    await expectLater(save(), throwsA(ReimbursementBatchIssue.stale));
    await repo.deleteTransaction(second.id);
    await expectLater(
        save(remaining: 1134), throwsA(ReimbursementBatchIssue.stale));
    expect((await activity()).receipts, isEmpty);
  });

  test(
      'reject duplicate, closed, wrong currency, stale account and invalid amount',
      () async {
    await expectLater(
        save(next: first), throwsA(ReimbursementBatchIssue.stale));
    await expectLater(
        save(amount: 0), throwsA(ReimbursementBatchIssue.invalidAmount));
    final foreign = await advance('different', currency: 'USD');
    await expectLater(
        save(next: foreign), throwsA(ReimbursementBatchIssue.stale));
    await repo.setReimbursementClosed(second.id, true);
    await expectLater(save(), throwsA(ReimbursementBatchIssue.stale));
    await repo.setReimbursementClosed(second.id, false);
    await repo.setAccountHidden(account.id, true);
    await expectLater(save(), throwsA(ReimbursementBatchIssue.stale));
    expect((await activity()).receipts, isEmpty);
  });

  test(
      'same-second batches stay distinct, same-currency account uses the ledger conversion rate',
      () async {
    final id = await save();
    final foreign = (await repo.getAccount(await repo.createAccount(
        ledgerId: ledger.id, name: '外币卡', currency: 'USD')))!;
    first = await advance('third', currency: 'USD');
    second = await advance('fourth', currency: 'USD');
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '7');
    final other = await save(target: foreign);
    expect(other, isNot(id));
    final values = await activity();
    expect(values.batches.values.toSet(), hasLength(2));
    expect(
        values.receipts
            .where((r) => r.t.currencyCode == 'USD')
            .every((r) => r.t.nativeAmount == r.t.amount * 7),
        isTrue);
  });

  test('outbox failure rolls back every receipt', () async {
    await db.customStatement(
        "CREATE TRIGGER reject_receipt BEFORE INSERT ON local_changes "
        "WHEN NEW.entity_type='transaction' BEGIN SELECT RAISE(ABORT,'outbox rejected'); END");
    await expectLater(save(), throwsA(anything));
    expect((await activity()).receipts, isEmpty);
    expect(await db.select(db.localChanges).get(), isEmpty);
  });

  test('viewer cannot save, editor must use a shared ledger account', () async {
    await db.customStatement("UPDATE ledgers SET is_shared=1,my_role='viewer'");
    await expectLater(save(), throwsA(ReimbursementBatchIssue.stale));
    await db.customStatement("UPDATE ledgers SET my_role='editor'");
    await expectLater(save(), throwsA(ReimbursementBatchIssue.stale));
    await db.customStatement(
        "INSERT INTO shared_ledger_accounts(ledger_sync_id, sync_id, name, account_type, currency, updated_at) VALUES(?, 'owner-card','收款卡','cash','CNY',1)",
        [ledger.syncId]);
    final shared = await db.findAccountBySyntheticId(
        syntheticIdForSyncId('owner-card'),
        ledgerSyncId: ledger.syncId);
    await save(target: shared!);
    final values = await activity();
    expect(
        values.receipts.every((r) =>
            r.t.accountId == null && r.t.accountSyncIdOverride == 'owner-card'),
        isTrue);
  });
}
