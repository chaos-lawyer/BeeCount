import '../data/db.dart';
import 'financial_amounts.dart';

/// Cash flow, edits and sync operate on the individual income transactions
/// linked to their original expenses.
class ReimbursementBatch {
  ReimbursementBatch._(List<Transaction> rows)
      : receipts = List.unmodifiable(rows),
        totalMinor = rows.fold(0, (sum, t) => sum + (t.amount * 100).round()),
        nativeAmount = rows.any((row) => row.nativeAmount == null)
            ? null
            : rows.fold<int>(
                    0, (sum, t) => sum + (t.nativeAmount! * 100).round()) /
                100;

  final List<Transaction> receipts;
  final int totalMinor;
  final double? nativeAmount;

  String? get batchId {
    final id = FinancialDetails.fromStorage(receipts.first.financialDetailsJson)
        .reimbursementBatchId
        ?.trim();
    return id == null || id.isEmpty ? null : id;
  }

  /// Only older entries lack an operation ID. Match those conservatively at
  /// SQLite's timestamp resolution, never merely by day or merchant name.
  static Map<int, ReimbursementBatch> index(Iterable<Transaction> source) {
    final candidates =
        <(int, String?, String?, Object?, int?), List<Transaction>>{};
    for (final tx in source) {
      if (tx.type != 'income' || tx.financialDetailsJson == null) continue;
      final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
      if (details.settlementKind != 'reimbursement_receipt' ||
          (details.originalTransactionId?.trim().isEmpty ?? true)) {
        continue;
      }
      final batch = details.reimbursementBatchId?.trim();
      final legacy = batch == null || batch.isEmpty;
      final account = tx.accountSyncIdOverride ?? tx.accountId;
      if (legacy && (account == null || account == '')) continue;
      final key = (
        tx.ledgerId,
        tx.currencyCode?.toUpperCase(),
        legacy ? null : batch,
        legacy ? account : null,
        legacy ? tx.happenedAt.millisecondsSinceEpoch ~/ 1000 : null
      );
      (candidates[key] ??= []).add(tx);
    }
    final result = <int, ReimbursementBatch>{};
    for (final entry in candidates.entries) {
      final members = entry.value;
      if (members.length < 2) continue;
      if (entry.key.$3 == null) {
        final origins = members
            .map((t) => FinancialDetails.fromStorage(t.financialDetailsJson)
                .originalTransactionId)
            .toSet();
        if (origins.length != members.length) continue;
      }
      final group = ReimbursementBatch._(members);
      for (final tx in members) {
        result[tx.id] = group;
      }
    }
    return result;
  }
}

/// Preserve list order and the identity of each underlying row. A completed
/// index can cover more rows than the current page, e.g. a clipped preview.
class ReimbursementRows<T> {
  ReimbursementRows(List<T> source, Transaction Function(T) transaction,
      {Map<int, ReimbursementBatch>? index})
      : batches = index ?? ReimbursementBatch.index(source.map(transaction)) {
    final seen = <ReimbursementBatch>{};
    rows = batches.isEmpty
        ? source
        : source.where((row) {
            final batch = batches[transaction(row).id];
            return batch == null || seen.add(batch);
          }).toList(growable: false);
  }

  final Map<int, ReimbursementBatch> batches;
  late final List<T> rows;
}
