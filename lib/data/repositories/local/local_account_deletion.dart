import 'package:collection/collection.dart';
import 'package:drift/drift.dart' as d;
import 'package:flutter/foundation.dart' show listEquals;

import '../../../cloud/sync/change_tracker.dart';
import '../../db.dart';
import '../account_deletion.dart';

/// Both methods run inside LocalRepository's SQLite transaction. No network
/// work or physical attachment cleanup may run before that transaction commits.
class LocalAccountDeletion {
  LocalAccountDeletion(this.db);
  final BeeDatabase db;

  Future<AccountDeletionPreview> preview(int id) async {
    final accounts = await (db.select(db.accounts)
          ..orderBy([
            (a) => d.OrderingTerm.asc(a.sortOrder),
            (a) => d.OrderingTerm.asc(a.name),
          ]))
        .get();
    final byId = {for (final a in accounts) a.id: a};
    final source = byId[id];
    if (source == null) throw AccountDeletionIssue.stale;
    final transactions = await (db.select(db.transactions)
          ..where((t) => t.accountId.equals(id) | t.toAccountId.equals(id))
          ..orderBy([
            (t) => d.OrderingTerm.desc(t.happenedAt),
            (t) => d.OrderingTerm.desc(t.id),
          ]))
        .get();
    final ledgers = await db.select(db.ledgers).get();
    final categories = await (db.selectOnly(db.categories)
          ..addColumns([db.categories.id, db.categories.name]))
        .get();
    final recurring = await (db.select(db.recurringTransactions)
          ..where((r) =>
              r.cloudHandoffKey.isNull() &
              (r.accountId.equals(id) | r.toAccountId.equals(id)))
          ..orderBy([(r) => d.OrderingTerm.asc(r.id)]))
        .get();
    final payments = <int, Set<int>>{};
    if (transactions.isNotEmpty) {
      // Find dependent payments even when they use another account, without
      // querying all receipts separately for every expense. Drive the join
      // from payments: the reverse plan can rescan an entire ledger per row.
      final rows = await db.customSelect(r"""
        SELECT origin.id AS origin_id, child.id AS child_id
        FROM transactions AS child
        CROSS JOIN transactions AS origin INDEXED BY idx_transactions_sync_id
        ON origin.ledger_id = child.ledger_id
          AND origin.sync_id IN (
            json_extract(child.financial_details_json, '$.original_transaction_id'),
            json_extract(child.financial_details_json, '$.debt_origin_id'))
        WHERE child.financial_details_json IS NOT NULL
          AND (origin.account_id = ?1 OR origin.to_account_id = ?1)
      """,
          variables: [d.Variable.withInt(id)],
          readsFrom: {db.transactions}).get();
      for (final row in rows) {
        (payments[row.read<int>('origin_id')] ??= {})
            .add(row.read<int>('child_id'));
      }
    }
    return AccountDeletionPreview(
      source: source,
      transactions: List.unmodifiable(transactions),
      accounts: Map.unmodifiable(byId),
      ledgers: {for (final ledger in ledgers) ledger.id: ledger},
      categories: {
        for (final entry in categories)
          entry.read(db.categories.id)!: entry.read(db.categories.name)!,
      },
      payments: payments,
      recurring: List.unmodifiable(recurring),
    );
  }

  Future<Set<String>> apply(
      AccountDeletionPreview reviewed,
      Map<int, AccountDeletionDecision> decisions,
      ChangeTracker? tracker) async {
    final sourceId = reviewed.source.id;
    final current = await preview(sourceId);
    if (current.source != reviewed.source ||
        !listEquals(current.transactions, reviewed.transactions) ||
        !listEquals(current.recurring, reviewed.recurring) ||
        !const DeepCollectionEquality()
            .equals(current.payments, reviewed.payments) ||
        decisions.values.any((choice) =>
            current.accounts[choice.destinationId] !=
            reviewed.accounts[choice.destinationId])) {
      throw AccountDeletionIssue.stale;
    }
    current.validate(decisions);
    // Sync payment removals before their original expense/debt. The server
    // protects original transactions while any receipt is still attached.
    final rows = [
      for (final tx in current.transactions)
        if (!current.payments.containsKey(tx.id)) tx,
      for (final tx in current.transactions)
        if (current.payments.containsKey(tx.id)) tx,
    ];
    final deleted = <Transaction>[];
    final targets = <int, Account>{};
    await db.batch((batch) {
      for (final tx in rows) {
        final choice = decisions[tx.id]!;
        if (choice.deletes) {
          deleted.add(tx);
          continue;
        }
        final target = current.accounts[choice.destinationId]!;
        targets[tx.id] = target;
        batch.update(
            db.transactions,
            TransactionsCompanion(
                accountId: tx.accountId == sourceId
                    ? d.Value(target.id)
                    : const d.Value.absent(),
                toAccountId: tx.toAccountId == sourceId
                    ? d.Value(target.id)
                    : const d.Value.absent()),
            where: (t) => t.id.equals(tx.id));
      }
    });
    final files = <String>{};
    for (final group in deleted.slices(400)) {
      final ids = group.map((t) => t.id);
      final syncIds = group.map((t) => t.syncId).whereType<String>();
      final names = await (db.selectOnly(db.transactionAttachments)
            ..addColumns([db.transactionAttachments.fileName])
            ..where(db.transactionAttachments.transactionId.isIn(ids)))
          .get();
      files.addAll(
          names.map((row) => row.read(db.transactionAttachments.fileName)!));
      await (db.delete(db.transactionAttachments)
            ..where((a) => a.transactionId.isIn(ids)))
          .go();
      await (db.delete(db.transactionTags)
            ..where((t) => t.transactionId.isIn(ids)))
          .go();
      if (syncIds.isNotEmpty) {
        await (db.delete(db.transactionTagOverrides)
              ..where((t) => t.transactionSyncId.isIn(syncIds)))
            .go();
      }
      await (db.delete(db.transactions)..where((t) => t.id.isIn(ids))).go();
    }
    // Preserve local templates for later editing. Never rewrite a cloud handoff.
    if (current.recurring.isNotEmpty) {
      await (db.update(db.recurringTransactions)
            ..where((t) =>
                t.cloudHandoffKey.isNull() & t.accountId.equals(sourceId)))
          .write(const RecurringTransactionsCompanion(
              enabled: d.Value(false), accountId: d.Value(null)));
      await (db.update(db.recurringTransactions)
            ..where((t) =>
                t.cloudHandoffKey.isNull() & t.toAccountId.equals(sourceId)))
          .write(const RecurringTransactionsCompanion(
              enabled: d.Value(false), toAccountId: d.Value(null)));
    }
    await tracker?.recordAccountDeletionTransactions(sourceId, rows, targets);
    return files;
  }
}
