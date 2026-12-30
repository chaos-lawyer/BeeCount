import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db.dart' show Transaction;
import '../../../models/financial_amounts.dart';
import '../../../models/reporting_postings.dart';
import '../../../providers/reimbursement_provider.dart';
import '../../main/home/widgets/day_section_header.dart';
import '../../transaction/search/bindings/transaction_search.dart';
import 'transaction_day_card_row.dart';

typedef DetailDayTotal = ({
  double expense,
  double income,
  double advances,
  double receipts,
});

/// Settle in the transaction currency, then apply this page's conversion.
/// Categories already have full history. Paged accounts and filtered tags
/// share the same ledger indexes as their transaction rows.
Map<DateTime, DetailDayTotal> detailDayTotals(
  WidgetRef ref,
  Iterable<Transaction> source, {
  double Function(Transaction tx, double amount)? project,
  ReportingPostings? postings,
  bool alreadyNet = false,
  bool includeExcluded = false,
}) {
  final totals = <DateTime, DetailDayTotal>{};
  final incomplete = <DateTime>{};
  final indexes = <int, ReportingPostings?>{};
  final refunds = <int, Map<String, int>?>{};
  for (final tx in source) {
    if (tx.type != 'expense' && tx.type != 'income') continue;
    final day = DateUtils.dateOnly(tx.happenedAt.toLocal());
    final expense = tx.type == 'expense';
    final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
    var amount = !includeExcluded && tx.excludeFromStats ? 0.0 : tx.amount;
    var advance = 0.0, receipt = 0.0;
    if (!alreadyNet) {
      if (postings != null ||
          details.reimbursable ||
          details.settlementKind != null) {
        final index = postings ??
            indexes.putIfAbsent(
                tx.ledgerId,
                () => ref
                    .watch(reimbursementActivityProvider(tx.ledgerId))
                    .valueOrNull
                    ?.postings);
        if (index == null) {
          incomplete.add(day);
          continue;
        }
        amount = index.amount(includeExcluded && tx.excludeFromStats
                ? tx.copyWith(excludeFromStats: false)
                : tx) ??
            0;
        advance = index.pendingReimbursement(tx);
        receipt = index.reimbursementReceipt(tx);
      } else if (expense && amount > 0 && tx.syncId != null) {
        // Plain expenses only need the existing lightweight refund index.
        final all = refunds.putIfAbsent(tx.ledgerId,
            () => ref.watch(refundTotalsProvider(tx.ledgerId)).valueOrNull);
        if (all == null) {
          incomplete.add(day);
          continue;
        }
        final refunded = all[tx.syncId] ?? 0;
        if (refunded > 0) {
          amount =
              settleAmount((amount * 100).round(), refunded).remaining / 100;
        }
      }
    }
    double display(double value) =>
        value == 0 ? 0 : project?.call(tx, value) ?? value;
    final previous = totals[day];
    totals[day] = (
      expense: (previous?.expense ?? 0) + (expense ? display(amount) : 0),
      income: (previous?.income ?? 0) + (expense ? 0 : display(amount)),
      advances: (previous?.advances ?? 0) + display(advance),
      receipts: (previous?.receipts ?? 0) + display(receipt),
    );
  }
  // Never display a partial sum while the ledger indexes are loading.
  totals.removeWhere((day, _) => incomplete.contains(day));
  return totals;
}

/// Aggregate before merging receipts or folding a preview.
class ResourceTransactionDays {
  ResourceTransactionDays({
    required WidgetRef ref,
    required this.rows,
    required List<SearchTransaction> source,
    required double Function(Transaction tx, double amount) project,
    ReportingPostings? postings,
    bool alreadyNet = false,
    bool includeExcluded = false,
    required this.expenseLabel,
    required this.onRecord,
    required this.hideTotals,
    this.byDay = true,
  }) {
    _totals = !byDay || hideTotals
        ? const {}
        : detailDayTotals(ref, source.map((row) => row.t),
            project: project,
            postings: postings,
            alreadyNet: alreadyNet,
            includeExcluded: includeExcluded);
  }

  final List<SearchTransaction> rows;
  final String expenseLabel;
  final ValueChanged<DateTime> onRecord;
  final bool byDay, hideTotals;
  late final Map<DateTime, DetailDayTotal> _totals;

  Widget buildRow(int index, {required Widget child}) {
    final day = DateUtils.dateOnly(rows[index].t.happenedAt.toLocal());
    bool sameDay(int i) =>
        DateUtils.isSameDay(day, rows[i].t.happenedAt.toLocal());
    // Global amount sorting may interleave dates. Keep that ranking intact.
    final first = index == 0 || (byDay && !sameDay(index - 1));
    final last = index == rows.length - 1 || (byDay && !sameDay(index + 1));
    final total = _totals[day];
    return TransactionDayCardRow(
      first: first,
      last: last,
      separated: first && index > 0,
      child: Column(children: [
        if (byDay && first) ...[
          DaySectionHeader(
            dateText: day.toIso8601String().split('T').first,
            prominent: true,
            flatSurface: true,
            expenseLabel: expenseLabel,
            expense: total?.expense ?? 0,
            income: total?.income ?? 0,
            advances: total?.advances ?? 0,
            receipts: total?.receipts ?? 0,
            hide: hideTotals,
            onQuickAdd: onRecord,
          ),
          const Divider(height: 1, thickness: .6),
        ],
        child,
        if (!last) const Divider(height: 1, thickness: .6, indent: 48),
      ]),
    );
  }
}
