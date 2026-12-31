import 'dart:convert';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/cloud/sync/entity_serializer.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/models/reimbursement_activity.dart';
import 'package:beecount/utils/shared_ledger_picker_filter.dart';
import 'package:beecount/models/reimbursement_batch.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/sync/_fakes/fake_beecount_cloud_provider.dart';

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

  Future<void> edit(
    ReimbursementActivity snapshot, {
    Account? target,
    DateTime? at,
    Map<String, int> amounts = const {},
    ReimbursementBatch? batch,
  }) {
    final group = batch ?? snapshot.batches.values.toSet().single;
    return repo.updateReimbursementBatch(
      ledger: ledger,
      batch: group,
      account: target,
      happenedAt: at,
      allocations: [
        for (final entry in snapshot.batchEntries(group).reversed)
          (
            original: entry.row.t,
            remainingMinor: entry.remainingMinor,
            amountMinor: amounts[entry.row.t.syncId] ??
                (entry.receipt.amount * 100).round()
          ),
      ],
    );
  }

  test(
      'batch edit retains transaction identities, relationships, flags and original expenses',
      () async {
    await refund();
    final id = await save(remaining: 1134, amount: 810);
    final wallet = (await repo.getAccount(await repo.createAccount(
        ledgerId: ledger.id, name: '钱包', syncId: 'wallet')))!;
    final receiptId = (await activity()).receipts.first.t.id;
    await (db.update(db.transactions)..where((t) => t.id.equals(receiptId)))
        .write(const TransactionsCompanion(
            note: Value('keep'), createdByUserId: Value('author')));
    await db.customStatement(
        "INSERT INTO tags(id, name, sync_id) VALUES(123,'project','project')");
    await db.customStatement(
        "INSERT INTO transaction_tags(transaction_id,tag_id) VALUES(?,123)",
        [receiptId]);
    await db.customStatement(
        "INSERT INTO transaction_attachments(transaction_id,file_name,sort_order,cloud_file_id) VALUES(?,'receipt.png',0,'cloud-file')",
        [receiptId]);
    final before = await activity();
    await db.delete(db.localChanges).go();
    final date = DateTime(2027, 1, 2, 8, 27, 10);
    await edit(before,
        target: wallet, at: date, amounts: {'first': 1234, 'second': 900});
    final after = await activity();
    expect(after.receipts, hasLength(2));
    expect(after.batches.values.toSet().single.batchId, id);
    expect(
        after.balances[first.id], (received: 1234, remaining: 0, closed: true));
    expect(after.balances[second.id],
        (received: 900, remaining: 335, closed: false));
    expect(await repo.getTransactionById(first.id), first);
    expect(await repo.getTransactionById(second.id), second);
    expect(await repo.getAccountBalance(account.id), closeTo(1.01, 1e-6));
    expect(await repo.getAccountBalance(wallet.id), closeTo(21.34, 1e-6));
    expect((await repo.monthlyTotals(ledgerId: ledger.id, month: date)).$1,
        closeTo(1, 1e-6));
    expect((await repo.monthlyTotals(ledgerId: ledger.id, month: now)).$1, 0);
    for (final row in before.receipts) {
      final current = after.receiptsById[row.t.id]!.t;
      expect(current.syncId, row.t.syncId);
      expect(current.financialDetailsJson, row.t.financialDetailsJson);
      expect(current.note, row.t.note);
      expect(current.createdByUserId, row.t.createdByUserId);
      expect(current.happenedAt, date);
      expect(current.accountId, wallet.id);
      expect(current.nativeAmount, current.amount);
      expect(current.excludeFromBudget && current.excludeFromStats, isTrue);
    }
    expect((await db.select(db.transactionTags).getSingle()).transactionId,
        receiptId);
    expect(
        (await db.select(db.transactionAttachments).getSingle()).transactionId,
        receiptId);
    final changes = await db.select(db.localChanges).get();
    expect(changes, hasLength(2));
    expect(changes.map((c) => c.operationId).toSet(), hasLength(2));
    expect(
        changes.every((c) =>
            c.action == 'update' &&
            c.ledgerId == ledger.id &&
            c.writeMicros != null),
        isTrue);
    await expectLater(
        edit(before, at: date), throwsA(ReimbursementBatchIssue.stale));
    await edit(after);
    expect(await db.select(db.localChanges).get(), changes);

    final cloud = FakeBeeCountCloudProvider();
    final engine = SyncEngine(
        db: db,
        repo: repo,
        provider: cloud,
        changeTracker: repo.changeTracker!);
    try {
      // The fixture seeded untracked account and tag rows; upload their
      // dictionary first so only this batch's two update operations remain.
      await engine.pushUserGlobalEntities();
      cloud.pushedBatches.clear();
      expect(await engine.push('${ledger.id}'), 2);
      final sent = cloud.pushedBatches.expand((batch) => batch);
      expect(sent.map((c) => c['entity_sync_id']),
          unorderedEquals(before.receipts.map((r) => r.t.syncId)));
      for (final change in sent) {
        expect(change['action'], 'upsert');
        expect(
            change['changed_fields'],
            unorderedEquals([
              'accountId',
              'accountName',
              'amount',
              'nativeAmount',
              'happenedAt'
            ]));
        final payload = change['payload'];
        expect(payload['financialDetails']['reimbursement_batch_id'], id);
        expect(payload['accountId'], 'wallet');
        expect(payload['happenedAt'], date.toUtc().toIso8601String());
        if (change['entity_sync_id'] ==
            before.receiptsById[receiptId]!.t.syncId) {
          expect(payload['note'], 'keep');
          expect(payload['tagIds'], ['project']);
          expect(payload['attachments'].single['cloudFileId'], 'cloud-file');
        }
      }
      expect(await engine.push('${ledger.id}'), 0);
    } finally {
      await engine.dispose();
    }
  });

  test(
      'amount-only edits retain manual closure, distinct times and original exchange rates',
      () async {
    first = await advance('foreign-1', currency: 'USD');
    second = await advance('foreign-2', currency: 'USD');
    final usd = (await repo.getAccount(await repo.createAccount(
        ledgerId: ledger.id, name: 'USD', currency: 'USD')))!;
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '7');
    await save(target: usd, amount: 800);
    await repo.setReimbursementClosed(first.id, true);
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '8');
    final other = (await activity()).receipts.first.t;
    await (db.update(db.transactions)..where((t) => t.id.equals(other.id)))
        .write(TransactionsCompanion(
            happenedAt: Value(now.add(const Duration(days: 1))),
            accountId: const Value(null)));
    final before = await activity();
    await db.delete(db.localChanges).go();
    await edit(before, amounts: {'foreign-1': 500});
    final after = await activity();
    expect(after.balances[first.id],
        (received: 500, remaining: 735, closed: true));
    for (final row in before.receipts) {
      final tx = after.receiptsById[row.t.id]!.t;
      expect(tx.accountId, row.t.accountId);
      expect(tx.happenedAt, row.t.happenedAt);
      expect(tx.nativeAmount, closeTo(tx.amount * 7, 1e-6));
    }
    final patch =
        jsonDecode((await db.select(db.localChanges).getSingle()).payloadJson!);
    expect(patch, {'amount': 5, 'nativeAmount': 35});
  });

  test(
      'a legacy group gains one durable ID and never merges into another same-second payment',
      () async {
    await save();
    await db.customStatement(r"""UPDATE transactions SET financial_details_json=
      json_set(json_remove(financial_details_json,'$.reimbursement_batch_id'),'$.extension','kept')
      WHERE type='income'""");
    final otherDate = now.add(const Duration(days: 1));
    for (final origin in ['third', 'fourth']) {
      await advance(origin);
      await repo.addTransaction(
          ledgerId: ledger.id,
          type: 'income',
          amount: 1,
          accountId: account.id,
          happenedAt: otherDate,
          financialDetailsJson: FinancialDetails(
                  settlementKind: 'reimbursement_receipt',
                  originalTransactionId: origin)
              .toStorage());
    }
    final before = await activity();
    final original = before.batches.values
        .firstWhere((b) => b.receipts.first.happenedAt == now);
    expect(original.batchId, isNull);
    await db.delete(db.localChanges).go();
    await edit(before, batch: original, at: otherDate);
    final after = await activity();
    expect(after.batches.values.toSet(), hasLength(2));
    final amended = after.batches[original.receipts.first.id]!;
    expect(amended.batchId, isNotEmpty);
    expect(amended.totalMinor, original.totalMinor);
    for (final change in await db.select(db.localChanges).get()) {
      final patch = jsonDecode(change.payloadJson!);
      expect(
          patch['financialDetails']['reimbursement_batch_id'], amended.batchId);
      expect(patch['financialDetails']['extension'], 'kept');
    }
  });

  test(
      'invalid amounts, hidden accounts, different currency, refunds and concurrent edits fail atomically',
      () async {
    await save();
    final usd = (await repo.getAccount(await repo.createAccount(
        ledgerId: ledger.id, name: 'USD', currency: 'USD')))!;
    final snapshot = await activity();
    await expectLater(edit(snapshot, amounts: {'second': 0}),
        throwsA(ReimbursementBatchIssue.invalidAmount));
    await expectLater(edit(snapshot, amounts: {'first': 1000000000000}),
        throwsA(ReimbursementBatchIssue.invalidAmount));
    await expectLater(
        edit(snapshot, target: usd), throwsA(ReimbursementBatchIssue.stale));
    await repo.setAccountHidden(account.id, true);
    await expectLater(edit(snapshot, target: account),
        throwsA(ReimbursementBatchIssue.stale));
    await refund();
    await expectLater(edit(snapshot, amounts: {'second': 2}),
        throwsA(ReimbursementBatchIssue.stale));
    final next = await activity();
    await db.customStatement(
        "UPDATE transactions SET note='other-device' WHERE id=?",
        [next.receipts.first.t.id]);
    await db.delete(db.localChanges).go();
    await expectLater(
        edit(next, at: DateTime(2027)), throwsA(ReimbursementBatchIssue.stale));
    expect((await activity()).receipts.map((r) => r.t.happenedAt),
        everyElement(now));
    expect(await db.select(db.localChanges).get(), isEmpty);
  });

  for (final currency in ['CNY', 'USD']) {
    test(
        'a late receipt in $currency invalidates an entire draft, even across currencies',
        () async {
      final batchId = await save();
      final snapshot = await activity();
      await advance('late', currency: currency);
      await repo.addTransaction(
          ledgerId: ledger.id,
          type: 'income',
          currencyCode: currency,
          amount: 1,
          accountId: account.id,
          happenedAt: DateTime(2027),
          financialDetailsJson: FinancialDetails(
                  settlementKind: 'reimbursement_receipt',
                  originalTransactionId: 'late',
                  reimbursementBatchId: batchId)
              .toStorage());
      await db.delete(db.localChanges).go();
      await expectLater(edit(snapshot, at: DateTime(2028)),
          throwsA(ReimbursementBatchIssue.stale));
      expect(await db.select(db.localChanges).get(), isEmpty);
      expect((await activity()).receipts, hasLength(3));
    });
  }

  test('local mode persists an account edit with no cloud journal', () async {
    repo.changeTracker = null;
    final id = await save();
    final snapshot = await activity();
    final wallet = (await repo.getAccount(
        await repo.createAccount(ledgerId: ledger.id, name: '钱包')))!;
    await edit(snapshot, target: wallet);
    final amended = await activity();
    expect(amended.batches.values.toSet().single.batchId, id);
    expect(amended.receipts.map((r) => r.t.accountId), everyElement(wallet.id));
    expect(await repo.getAccountBalance(account.id), 0);
    expect(await repo.getAccountBalance(wallet.id), closeTo(24.85, 1e-6));
    expect(await db.select(db.localChanges).get(), isEmpty);
  });

  test('an outbox error on receipt two rolls back every edit', () async {
    await save();
    final snapshot = await activity();
    await db.delete(db.localChanges).go();
    await db.customStatement(
        "CREATE TRIGGER reject_edit BEFORE INSERT ON local_changes "
        "WHEN NEW.entity_type='transaction' AND EXISTS(SELECT 1 FROM local_changes) "
        "BEGIN SELECT RAISE(ABORT,'outbox rejected'); END");
    await expectLater(edit(snapshot, at: DateTime(2027)), throwsA(anything));
    expect((await activity()).receipts, snapshot.receipts);
    expect(await db.select(db.localChanges).get(), isEmpty);
  });

  test(
      'edit checks current ledger role and maps shared accounts into sync overrides',
      () async {
    await save();
    final snapshot = await activity();
    await db.customStatement("UPDATE ledgers SET is_shared=1,my_role='viewer'");
    await expectLater(edit(snapshot, at: DateTime(2027)),
        throwsA(ReimbursementBatchIssue.stale));
    await db.customStatement("UPDATE ledgers SET my_role='editor'");
    await expectLater(edit(snapshot, target: account),
        throwsA(ReimbursementBatchIssue.stale));
    await db.customStatement(
        "INSERT INTO shared_ledger_accounts(ledger_sync_id, sync_id, name, account_type, currency, updated_at) VALUES(?, 'owner-card','收款卡','cash','CNY',1)",
        [ledger.syncId]);
    final shared = await db.findAccountBySyntheticId(
        syntheticIdForSyncId('owner-card'),
        ledgerSyncId: ledger.syncId);
    await db.delete(db.localChanges).go();
    await edit(snapshot, target: shared!);
    final values = await activity();
    expect(
        values.receipts.every((r) =>
            r.t.accountId == null && r.t.accountSyncIdOverride == 'owner-card'),
        isTrue);
    expect(
        (await db.select(db.localChanges).get())
            .map((r) => jsonDecode(r.payloadJson!)),
        everyElement({'accountId': 'owner-card', 'accountName': '收款卡'}));
  });
}
