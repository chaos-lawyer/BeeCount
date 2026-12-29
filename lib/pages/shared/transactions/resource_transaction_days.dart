import 'package:flutter/material.dart';

import '../../main/home/widgets/day_section_header.dart';
import '../../transaction/search/bindings/transaction_search.dart';
import 'transaction_day_card_row.dart';

/// Category and tag lists share the home layout, but each page supplies the
/// amounts from its own summary. Aggregate before merging receipts or folding
/// a preview, so expanding the list never changes a day's total.
class ResourceTransactionDays {
  ResourceTransactionDays({
    required this.rows,
    required List<SearchTransaction> source,
    required double Function(SearchTransaction) amountOf,
    required this.expenseLabel,
    required this.onRecord,
    required this.hideTotals,
    this.byDay = true,
  }) {
    if (!byDay || hideTotals) return;
    for (final row in source) {
      final type = row.t.type;
      if (type != 'expense' && type != 'income') continue;
      final day = DateUtils.dateOnly(row.t.happenedAt.toLocal());
      final old = _totals[day] ?? (expense: 0.0, income: 0.0);
      final amount = amountOf(row);
      _totals[day] = (
        expense: old.expense + (type == 'expense' ? amount : 0),
        income: old.income + (type == 'income' ? amount : 0),
      );
    }
  }

  final List<SearchTransaction> rows;
  final String expenseLabel;
  final ValueChanged<DateTime> onRecord;
  final bool byDay, hideTotals;
  final _totals = <DateTime, ({double expense, double income})>{};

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
