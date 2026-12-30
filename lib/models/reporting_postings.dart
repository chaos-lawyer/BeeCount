import '../data/db.dart';
import 'financial_amounts.dart';

/// In-memory equivalent of financial_reporting_sql for already hydrated lists.
/// Index links *before* filtering by period: a later refund changes the source
/// expense at its original exchange rate. Only the excess uses the receipt rate.
class ReportingPostings {
  final _receipts = <(int, String), List<Transaction>>{};
  final _received = <(int, String), int>{};
  final _excess = <int, int>{};

  static bool missingRate(Transaction tx, String base) =>
      tx.nativeAmount == null &&
      (tx.currencyCode?.isNotEmpty ?? false) &&
      tx.currencyCode!.toUpperCase() != base.toUpperCase();

  ReportingPostings(Iterable<Transaction> transactions) {
    for (final tx in transactions) {
      if (tx.type != 'income' || tx.financialDetailsJson == null) continue;
      final id = FinancialDetails.fromStorage(tx.financialDetailsJson)
          .originalTransactionId;
      if (id == null) continue;
      (_receipts[(tx.ledgerId, id)] ??= []).add(tx);
    }
    if (_receipts.isEmpty) return;
    final available = <(int, String), int>{};
    for (final tx in transactions) {
      if (tx.type != 'expense' || tx.syncId == null) continue;
      final key = (tx.ledgerId, tx.syncId!);
      if (_receipts.containsKey(key)) {
        available[key] = (tx.amount * 100).round();
      }
    }
    for (final entry in _receipts.entries) {
      entry.value.sort((a, b) {
        final order = a.happenedAt.compareTo(b.happenedAt);
        return order != 0 ? order : (a.syncId ?? '').compareTo(b.syncId ?? '');
      });
      var remaining = available[entry.key] ?? 0;
      for (final tx in entry.value) {
        final settled = settleAmount(remaining, (tx.amount * 100).round());
        _received[entry.key] = (_received[entry.key] ?? 0) + settled.applied;
        _excess[tx.id] = settled.excess;
        remaining = settled.remaining;
      }
    }
  }

  List<Transaction> receipts(Transaction tx) =>
      _receipts[(tx.ledgerId, tx.syncId)] ?? const [];

  int excess(Transaction tx) => _excess[tx.id] ?? 0;

  double _unsettled(Transaction tx) {
    final applied = _received[(tx.ledgerId, tx.syncId)] ?? 0;
    if (applied == 0) return tx.amount;
    return ((tx.amount * 100).round() - applied) / 100;
  }

  /// Outstanding principal on the advance date, in the original currency.
  /// Excluding a payment from income/expense does not cancel the receivable.
  double pendingReimbursement(Transaction tx) {
    if (tx.type != 'expense') return 0;
    final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
    return details.reimbursable && !details.reimbursementClosed
        ? _unsettled(tx)
        : 0;
  }

  /// Only the applied part belongs here. Excess is already ordinary income.
  double reimbursementReceipt(Transaction tx) {
    if (tx.type != 'income' ||
        FinancialDetails.fromStorage(tx.financialDetailsJson).settlementKind !=
            'reimbursement_receipt') {
      return 0;
    }
    return ((tx.amount * 100).round() - excess(tx)) / 100;
  }

  /// Returns the original-currency amount contributing to the report.
  /// null means that the row is out of scope. Zero is a fully settled cost.
  double? amount(Transaction tx) {
    if (_excess.containsKey(tx.id)) {
      final over = excess(tx);
      return over > 0 ? over / 100 : null;
    }
    if (tx.excludeFromStats) return null;
    if (tx.type == 'income') return tx.amount;
    final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
    if (tx.type == 'transfer') {
      return details.fee > 0 ? details.fee / 100 : null;
    }
    if (details.reimbursable && !details.reimbursementClosed) return null;
    return _unsettled(tx);
  }

  static double native(Transaction tx, double amount) =>
      tx.nativeAmount == null || tx.amount == 0
          ? amount
          : amount == tx.amount
              ? tx.nativeAmount!
              : amount * (tx.nativeAmount! / tx.amount);

  double net(Transaction tx) => native(tx, amount(tx) ?? 0);
}

enum PostingKind {
  paid,
  fee,
  refund,
  reimbursement,
  income,
  transfer,
  discount,
  advance
}

/// One auditable line. In spending view a receipt is attached to the original
/// payment and uses its rate. Cash view always uses the actual posting date.
typedef ReportLine = ({
  Transaction transaction,
  PostingKind kind,
  double value,
  bool subsequent,
});

class SpendingReport {
  SpendingReport(Iterable<Transaction> rows, DateTime start, DateTime end,
      {String? base,
      bool income = false,
      bool feesOnly = false,
      bool uncategorized = false}) {
    final index = ReportingPostings(rows);
    void add(
        List<ReportLine> list, Transaction tx, PostingKind kind, double amount,
        {bool subsequent = false}) {
      list.add(
          (transaction: tx, kind: kind, value: amount, subsequent: subsequent));
    }

    for (final tx in rows) {
      if (tx.happenedAt.isBefore(start) || !tx.happenedAt.isBefore(end)) {
        continue;
      }
      if (base != null && ReportingPostings.missingRate(tx, base)) {
        pending.add(tx);
        continue;
      }
      final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
      final gross = tx.nativeAmount ?? tx.amount;
      if (tx.type == 'transfer') {
        if (uncategorized) continue;
        final fee = ReportingPostings.native(tx, details.fee / 100);
        if (!feesOnly) {
          add(cash, tx, PostingKind.transfer, gross);
          if (details.discount > 0) {
            add(cash, tx, PostingKind.discount,
                ReportingPostings.native(tx, details.discount / 100));
          }
        }
        if (fee > 0 && (!feesOnly || !tx.excludeFromStats)) {
          add(cash, tx, PostingKind.fee, -fee);
          if (!income && !tx.excludeFromStats) {
            add(spending, tx, PostingKind.fee, fee);
          }
        }
        continue;
      }
      if (feesOnly ||
          (uncategorized &&
              (tx.categoryId != null ||
                  tx.categorySyncIdOverride != null ||
                  details.splits.isNotEmpty))) {
        continue;
      }
      if (tx.type == 'income') {
        if (income && index.amount(tx) != null) {
          add(spending, tx, PostingKind.income, index.net(tx));
        }
        add(
            cash,
            tx,
            switch (details.settlementKind) {
              'refund' => PostingKind.refund,
              'reimbursement_receipt' => PostingKind.reimbursement,
              _ => PostingKind.income,
            },
            gross);
        continue;
      }
      if (tx.type != 'expense') continue;
      final kind =
          details.reimbursable ? PostingKind.advance : PostingKind.paid;
      add(cash, tx, kind, -gross);
      if (income || index.amount(tx) == null) continue;
      add(spending, tx, kind, gross);
      for (final receipt in index.receipts(tx)) {
        final applied = (receipt.amount * 100).round() - index.excess(receipt);
        if (applied <= 0) continue;
        final reimbursement =
            FinancialDetails.fromStorage(receipt.financialDetailsJson)
                    .settlementKind ==
                'reimbursement_receipt';
        add(
            spending,
            receipt,
            reimbursement ? PostingKind.reimbursement : PostingKind.refund,
            -ReportingPostings.native(tx, applied / 100),
            subsequent: !receipt.happenedAt.isBefore(end));
      }
    }
  }

  final pending = <Transaction>[];
  final spending = <ReportLine>[];
  final cash = <ReportLine>[];
  double get expense => spending.fold<double>(0, (v, row) => v + row.value);
  double get movement => cash
      .where((r) => r.kind != PostingKind.transfer)
      .fold<double>(0, (v, row) => v + row.value);
  double get transfers => cash
      .where((r) => r.kind == PostingKind.transfer)
      .fold<double>(0, (v, row) => v + row.value);
}
