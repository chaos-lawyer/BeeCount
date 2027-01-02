part of 'local_repository.dart';

/// The proposed receipt amount, in cents. For edits, remainingMinor excludes
/// the existing receipt being replaced, but includes every other settlement.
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
    String? note,
  }) {
    final selected = List<ReimbursementAllocation>.unmodifiable(allocations);
    final cleanNote = note?.trim();
    final effectiveNote =
        cleanNote == null || cleanNote.isEmpty ? null : cleanNote;
    return db.transaction(() async {
      final current = await _checkReimbursementTarget(ledger, account);
      final editor = current.isShared && current.myRole != 'owner';
      final currency = account.currency.toUpperCase();
      final base = current.currency.toUpperCase();
      await _checkReimbursementAllocations(current, currency, selected);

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
            note: d.Value(effectiveNote),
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

  /// Edit the same rows even when a batch straddles a date or account filter.
  /// Omitted account and time keep each receipt's individual original value.
  Future<void> updateReimbursementBatch({
    required Ledger ledger,
    required ReimbursementBatch batch,
    required List<ReimbursementAllocation> allocations,
    Account? account,
    DateTime? happenedAt,
    String? note,
    bool updateNote = false,
  }) {
    final selected = List<ReimbursementAllocation>.unmodifiable(allocations);
    final cleanNote = note?.trim();
    final effectiveNote =
        cleanNote == null || cleanNote.isEmpty ? null : cleanNote;
    return db.transaction(() async {
      const stale = ReimbursementBatchIssue.stale;
      final current = await _checkReimbursementTarget(ledger, account);
      final receipts = batch.receipts;
      final first = receipts.first;
      final currency = (first.currencyCode ?? current.currency).toUpperCase();
      if (first.ledgerId != ledger.id ||
          selected.length != receipts.length ||
          account != null && account.currency.toUpperCase() != currency) {
        throw stale;
      }

      // A page or search may contain just part of the operation. Rebuild
      // membership with the same explicit and legacy rules as the list.
      final id = batch.batchId;
      const batchKey = d.CustomExpression<String>(
          r"trim(json_extract(financial_details_json, '$.reimbursement_batch_id'))");
      final rows = await (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledger.id) &
                const d.CustomExpression<bool>(
                    r"type = 'income' AND json_extract(financial_details_json, '$.settlement_kind') = 'reimbursement_receipt'") &
                (id == null
                    ? t.happenedAt.equals(first.happenedAt)
                    : batchKey.equals(id))))
          .get();
      // Lists split totals by currency. A malformed explicit batch spanning
      // currencies must never be silently saved as just the visible subset.
      if (id != null && rows.length != receipts.length) throw stale;
      final group = ReimbursementBatch.index(rows)[first.id];
      if (group == null ||
          group.receipts.length != receipts.length ||
          !group.receipts.toSet().containsAll(receipts)) {
        throw stale;
      }

      final expected = await _checkReimbursementAllocations(
          current, currency, selected,
          replacing: receipts.map((tx) => tx.id).toSet());
      final editor = current.isShared && current.myRole != 'owner';
      final accountId = editor ? null : account?.id;
      final override = editor ? account?.syncId : null;
      // Drift stores DateTime in seconds. Mirror that precision in patches.
      final date = happenedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              happenedAt.millisecondsSinceEpoch ~/ 1000 * 1000);
      final changes = <Transaction, TransactionsCompanion>{};
      final patches = <Transaction, Map<String, dynamic>>{};
      final seen = <String>{};
      for (final tx in receipts) {
        final origin = FinancialDetails.fromStorage(tx.financialDetailsJson)
            .originalTransactionId;
        final entry = expected.remove(origin);
        if (entry == null ||
            (tx.syncId?.isEmpty ?? true) ||
            !seen.add(tx.syncId!) ||
            tx.amount <= 0) {
          throw stale;
        }
        final changedAccount = account != null &&
            (accountId != tx.accountId || override != tx.accountSyncIdOverride);
        final changedDate = date != null && date != tx.happenedAt;
        final changedAmount = entry.amountMinor != (tx.amount * 100).round();
        final changedNote = updateNote && effectiveNote != tx.note;
        if (!changedAmount &&
            !changedAccount &&
            !changedDate &&
            !changedNote) {
          continue;
        }

        // Keep the original conversion rate, including historical overrides.
        final amount = entry.amountMinor / 100;
        final native = tx.nativeAmount;
        final converted = native == null ? null : native / tx.amount * amount;
        changes[tx] = TransactionsCompanion(
          accountId:
              changedAccount ? d.Value(accountId) : const d.Value.absent(),
          accountSyncIdOverride:
              changedAccount ? d.Value(override) : const d.Value.absent(),
          happenedAt: changedDate ? d.Value(date) : const d.Value.absent(),
          amount: changedAmount ? d.Value(amount) : const d.Value.absent(),
          nativeAmount: changedAmount && converted != null
              ? d.Value(converted)
              : const d.Value.absent(),
          note: changedNote ? d.Value(effectiveNote) : const d.Value.absent(),
        );
        patches[tx] = {
          if (changedAccount) ...{
            'accountId': account.syncId,
            'accountName': account.name,
          },
          if (changedDate) 'happenedAt': date.toUtc().toIso8601String(),
          if (changedAmount) 'amount': amount,
          if (changedAmount && converted != null) 'nativeAmount': converted,
          if (changedNote) 'note': effectiveNote,
        };
      }
      if (changes.isEmpty) return;
      if (id == null) {
        // Legacy groups only had account and timestamp as their identity.
        // Give all members one durable ID before changing either field.
        final newId = LocalRepository._uuid.v4();
        for (final tx in receipts) {
          final details = jsonDecode(tx.financialDetailsJson!)
              as Map<String, dynamic>
            ..['reimbursement_batch_id'] = newId;
          changes[tx] = (changes[tx] ?? const TransactionsCompanion())
              .copyWith(financialDetailsJson: d.Value(jsonEncode(details)));
          (patches[tx] ??= {})['financialDetails'] = details;
        }
      }
      await db.batch((writes) {
        for (final entry in changes.entries) {
          writes.update(db.transactions, entry.value,
              where: (t) => t.id.equals(entry.key.id));
        }
      });
      await changeTracker?.recordReimbursementEdits(patches);
    });
  }

  Future<Ledger> _checkReimbursementTarget(
      Ledger ledger, Account? account) async {
    const stale = ReimbursementBatchIssue.stale;
    final current = await getLedgerById(ledger.id);
    if (current == null ||
        current.syncId != ledger.syncId ||
        current.currency != ledger.currency ||
        !canRecordInLedger(current)) {
      throw stale;
    }
    final editor = current.isShared && current.myRole != 'owner';
    if (editor && (current.syncId?.isEmpty ?? true)) throw stale;
    if (account != null &&
        (editor != (account.id < 0) ||
            account.hidden ||
            editor && account.excludeFromTotal ||
            (account.syncId?.isEmpty ?? true) ||
            await db.findAccountBySyntheticId(account.id,
                    ledgerSyncId: current.syncId) !=
                account)) {
      throw stale;
    }
    return current;
  }

  Future<Map<String, ReimbursementAllocation>> _checkReimbursementAllocations(
    Ledger ledger,
    String currency,
    List<ReimbursementAllocation> selected, {
    Set<int> replacing = const {},
  }) async {
    const stale = ReimbursementBatchIssue.stale;
    if (selected.length < 2) throw stale;
    final expected = <String, ReimbursementAllocation>{};
    for (final entry in selected) {
      final tx = entry.original;
      final id = tx.syncId;
      final info = FinancialDetails.fromStorage(tx.financialDetailsJson);
      if (tx.ledgerId != ledger.id ||
          tx.type != 'expense' ||
          !info.reimbursable ||
          replacing.isEmpty && info.reimbursementClosed ||
          (tx.currencyCode ?? ledger.currency).toUpperCase() != currency ||
          id == null ||
          id.isEmpty ||
          expected.containsKey(id) ||
          replacing.isEmpty && entry.remainingMinor <= 0) {
        throw stale;
      }
      if (entry.amountMinor <= 0 || entry.amountMinor > 999999999999) {
        throw ReimbursementBatchIssue.invalidAmount;
      }
      expected[id] = entry;
    }

    // Separate indexed lookups keep the settlement query on
    // idx_transactions_settlement_origin for both small and large batches.
    for (final ids in expected.keys.slices(400)) {
      final originals = await (db.select(db.transactions)
            ..where((t) => t.ledgerId.equals(ledger.id) & t.syncId.isIn(ids)))
          .get();
      if (originals.length != ids.length) throw stale;
      final received = <String, int>{};
      final credits =
          await getSettlementReceiptsForOrigins(ledger.id, ids.toSet());
      for (final tx in credits) {
        if (tx.type != 'income' || replacing.contains(tx.id)) continue;
        final detail = FinancialDetails.fromStorage(tx.financialDetailsJson);
        final key = detail.originalTransactionId;
        if (key != null && detail.settlementKind != null) {
          received[key] =
              (received[key] ?? 0) + (tx.amount.abs() * 100).round();
        }
      }
      final seen = <String>{};
      for (final tx in originals) {
        final entry = expected[tx.syncId];
        if (entry == null ||
            !seen.add(tx.syncId!) ||
            tx != entry.original ||
            settleAmount((tx.amount.abs() * 100).round(),
                        received[tx.syncId] ?? 0)
                    .remaining !=
                entry.remainingMinor) {
          throw stale;
        }
      }
    }
    return expected;
  }
}
