part of 'local_repository.dart';

/// Each amount is a new receipt, not a replacement of the historical amount.
typedef ReimbursementAllocation = ({
  Transaction original,
  int remainingMinor,
  int amountMinor,
});

enum ReimbursementBatchIssue implements Exception { stale, invalidAmount }

extension LocalReimbursementBatch on LocalRepository {
  /// Write the receipts and their individual outbox entries in a single commit.
  /// Reload all selected originals and credits before posting so a second tap,
  /// an intervening refund or an edit on another device can't be overlooked.
  Future<String> recordReimbursementBatch({
    required Ledger ledger,
    required Account account,
    required DateTime happenedAt,
    required List<ReimbursementAllocation> allocations,
  }) {
    final selected = List<ReimbursementAllocation>.unmodifiable(allocations);
    return db.transaction(() async {
      const stale = ReimbursementBatchIssue.stale;
      final current = await getLedgerById(ledger.id);
      if (current == null ||
          current.syncId != ledger.syncId ||
          current.currency != ledger.currency ||
          !canRecordInLedger(current) ||
          selected.length < 2) {
        throw stale;
      }
      final editor = current.isShared && current.myRole != 'owner';
      if (editor != (account.id < 0) ||
          editor && (current.syncId?.isEmpty ?? true) ||
          account.hidden ||
          editor && account.excludeFromTotal ||
          (account.syncId?.isEmpty ?? true) ||
          await db.findAccountBySyntheticId(account.id,
                  ledgerSyncId: current.syncId) !=
              account) {
        throw stale;
      }
      final currency = account.currency.toUpperCase();
      final base = current.currency.toUpperCase();
      final expected = <String, ReimbursementAllocation>{};
      for (final entry in selected) {
        final tx = entry.original;
        final id = tx.syncId;
        final info = FinancialDetails.fromStorage(tx.financialDetailsJson);
        if (tx.ledgerId != current.id ||
            tx.type != 'expense' ||
            !info.reimbursable ||
            info.reimbursementClosed ||
            (tx.currencyCode ?? base).toUpperCase() != currency ||
            id == null ||
            id.isEmpty ||
            expected.containsKey(id) ||
            entry.remainingMinor <= 0) {
          throw stale;
        }
        if (entry.amountMinor <= 0 || entry.amountMinor > 999999999999) {
          throw ReimbursementBatchIssue.invalidAmount;
        }
        expected[id] = entry;
      }

      final originals = <String, Transaction>{};
      final received = <String, int>{};
      const origin = d.CustomExpression<String>(
          r"json_extract(financial_details_json, '$.original_transaction_id')");
      for (final ids in expected.keys.slices(400)) {
        final rows = await (db.select(db.transactions)
              ..where((t) =>
                  t.ledgerId.equals(ledger.id) &
                  (t.syncId.isIn(ids) |
                      (t.type.equals('income') & origin.isIn(ids)))))
            .get();
        for (final tx in rows) {
          final id = tx.syncId;
          if (id != null && expected.containsKey(id)) {
            if (originals.containsKey(id)) throw stale;
            originals[id] = tx;
          } else {
            final detail =
                FinancialDetails.fromStorage(tx.financialDetailsJson);
            final key = detail.originalTransactionId;
            if (key != null && detail.settlementKind != null) {
              received[key] =
                  (received[key] ?? 0) + (tx.amount.abs() * 100).round();
            }
          }
        }
      }
      for (final item in expected.entries) {
        final tx = originals[item.key];
        if (tx == null ||
            tx != item.value.original ||
            (tx.amount * 100).round() - (received[item.key] ?? 0) !=
                item.value.remainingMinor) {
          throw stale;
        }
      }

      final batchId = LocalRepository._uuid.v4();
      final rates = currency == base
          ? const <String, EffectiveRate>{}
          : await _effectiveRatesFor(base);
      for (final entries in selected.slices(400)) {
        final receipts = <TransactionsCompanion>[];
        for (final entry in entries) {
          final amount = entry.amountMinor / 100;
          // Match addTransaction's local conversion and missing-rate repair.
          final native = computeNativeAmount(
              amount: amount,
              accountCurrency: currency,
              ledgerBase: base,
              rates: rates);
          receipts.add(TransactionsCompanion.insert(
            ledgerId: ledger.id,
            type: 'income',
            amount: amount,
            currencyCode: d.Value(currency),
            nativeAmount: d.Value(native ?? amount),
            happenedAt: d.Value(happenedAt),
            accountId: d.Value(editor ? null : account.id),
            accountSyncIdOverride: d.Value(editor ? account.syncId : null),
            excludeFromBudget: const d.Value(true),
            excludeFromStats: const d.Value(true),
            financialDetailsJson: d.Value(FinancialDetails(
              settlementKind: 'reimbursement_receipt',
              originalTransactionId: entry.original.syncId,
              reimbursementBatchId: batchId,
            ).toStorage()),
          ));
        }
        await insertTransactionsBatchWithRelations(transactions: receipts);
      }
      return batchId;
    });
  }
}
