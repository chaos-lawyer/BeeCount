import '../data/db.dart' show Transaction;
import 'financial_amounts.dart';
import 'home_transaction_preview.dart';
import 'reimbursement_batch.dart';
import 'reporting_postings.dart';

typedef ReimbursementBalance = ({
  int received,
  int remaining,
  bool closed,
});

typedef ReimbursementEditEntry = ({
  TransactionRowData row,
  Transaction receipt,
  int remainingMinor,
});

class ReimbursementActivity {
  ReimbursementActivity(this._rows) {
    final reimbursedByOrigin = <String, int>{};
    for (final row in _rows) {
      final details = FinancialDetails.fromStorage(row.t.financialDetailsJson);
      if (details.settlementKind == 'reimbursement_receipt') {
        receipts.add(row);
      }
      if (row.t.type == 'expense' && row.t.syncId != null) {
        origins[row.t.syncId!] = row;
      }
      final origin = details.originalTransactionId;
      if (origin != null && details.settlementKind == 'refund') {
        refunds.add((origin: origin, at: row.t.happenedAt));
      }
      if (origin != null && details.settlementKind == 'reimbursement_receipt') {
        reimbursedByOrigin.update(origin, (value) => value + _minor(row),
            ifAbsent: () => _minor(row));
      }
      if (origin != null && details.settlementKind != null) {
        _receivedByOrigin.update(origin, (value) => value + _minor(row),
            ifAbsent: () => _minor(row));
      }
      if (row.t.type == 'expense' && details.reimbursable) {
        advances.add(row);
      }
    }
    for (final row in advances) {
      final details = FinancialDetails.fromStorage(row.t.financialDetailsJson);
      final received = _receivedByOrigin[row.t.syncId] ?? 0;
      final remaining = settleAmount(_minor(row), received).remaining;
      balances[row.t.id] = (
        received: reimbursedByOrigin[row.t.syncId] ?? 0,
        remaining: remaining,
        closed: details.reimbursementClosed || remaining == 0,
      );
    }
  }

  // Filtered transaction lists need the original and all of its receipts,
  // even when they cross a page, account, tag or month boundary.
  final List<TransactionRowData> _rows;
  final _receivedByOrigin = <String, int>{};
  late final ReportingPostings postings =
      ReportingPostings(_rows.map((row) => row.t));

  final refunds = <({String origin, DateTime at})>[];

  int subsequentRefunds(DateTime start, DateTime end) {
    var count = 0;
    for (final refund in refunds) {
      if (refund.at.isBefore(end)) continue;
      final tx = origins[refund.origin]?.t;
      if (tx == null ||
          tx.excludeFromStats ||
          tx.happenedAt.isBefore(start) ||
          !tx.happenedAt.isBefore(end)) {
        continue;
      }
      final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
      if (!details.reimbursable || details.reimbursementClosed) count++;
    }
    return count;
  }

  final advances = <TransactionRowData>[];
  final receipts = <TransactionRowData>[];
  late final receiptsById = {for (final row in receipts) row.t.id: row};
  final balances = <int, ReimbursementBalance>{};
  final origins = <String, TransactionRowData>{};
  late final batches = ReimbursementBatch.index(receipts.map((row) => row.t));
  static int _minor(TransactionRowData row) =>
      (row.t.amount.abs() * 100).round();

  /// Recompute each suggestion without this receipt, including other batches
  /// and refunds even when the original is already settled or overpaid.
  List<ReimbursementEditEntry> batchEntries(ReimbursementBatch batch) {
    final current = batches[batch.receipts.first.id];
    if (current == null || current.receipts.length != batch.receipts.length) {
      return const [];
    }
    final entries = <ReimbursementEditEntry>[];
    final used = <String>{};
    for (final receipt in batch.receipts) {
      final origin = FinancialDetails.fromStorage(receipt.financialDetailsJson)
          .originalTransactionId;
      final row = origins[origin];
      if (origin == null ||
          !used.add(origin) ||
          row == null ||
          row.t.ledgerId != receipt.ledgerId ||
          !balances.containsKey(row.t.id) ||
          (receipt.syncId?.isEmpty ?? true) ||
          batches[receipt.id] != current ||
          receiptsById[receipt.id]?.t != receipt) {
        return const [];
      }
      final others =
          _receivedByOrigin[origin]! - (receipt.amount.abs() * 100).round();
      entries.add((
        row: row,
        receipt: receipt,
        remainingMinor: settleAmount(_minor(row), others).remaining,
      ));
    }
    return List.unmodifiable(entries);
  }

  static void _add(Map<String, double> totals, TransactionRowData row,
      double originalAmount, String ledgerCurrency) {
    final transaction = row.t;
    final currency = transaction.currencyCode ?? ledgerCurrency;
    final conversion = transaction.nativeAmount;
    final usesNative = conversion != null && transaction.amount != 0;
    final key = usesNative ? ledgerCurrency : currency;
    final amount = usesNative
        ? originalAmount * (conversion / transaction.amount).abs()
        : originalAmount;
    totals.update(key, (value) => value + amount, ifAbsent: () => amount);
  }

  Map<String, double> outstanding(String ledgerCurrency) {
    final totals = <String, double>{};
    for (final row in advances) {
      final balance = balances[row.t.id]!;
      if (!balance.closed) {
        _add(totals, row, balance.remaining / 100, ledgerCurrency);
      }
    }
    return totals;
  }

  Map<String, double> receivedBetween(
      DateTime start, DateTime end, String ledgerCurrency) {
    final totals = <String, double>{};
    for (final row in receipts) {
      if (!row.t.happenedAt.isBefore(start) && row.t.happenedAt.isBefore(end)) {
        _add(totals, row, row.t.amount, ledgerCurrency);
      }
    }
    return totals;
  }
}
