import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/repositories/budget_repository.dart';
import '../../../../data/repositories/local/local_budget_repository.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../transaction/transaction_detail_page.dart';

Future<void> openBudgetPostings(
    BuildContext context,
    WidgetRef ref,
    CategoryBudgetUsage item,
    BudgetPeriodScope scope,
    String symbol,
    int daysRemaining) async {
  if (scope.ledgerId != ref.read(currentLedgerIdProvider)) return;
  final l = AppLocalizations.of(context);
  final query = LocalBudgetRepository(ref.read(databaseProvider))
      .categoryPostings(scope, item.categoryId);
  int day(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  final days = day(scope.period.end) - day(scope.period.start);
  final elapsed = days - daysRemaining + 1;
  final excess =
      elapsed <= 0 ? 0.0 : item.usage.used * days / elapsed - item.usage.budget;
  String money(double value) => '$symbol${value.toStringAsFixed(2)}';
  String date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
          child: FractionallySizedBox(
              heightFactor: .8,
              child: Column(children: [
                ListTile(
                    title: Text(
                        '${item.categoryName} · ${money(item.usage.used)}'),
                    subtitle: Text(
                        '${date(scope.period.start)} – ${date(scope.period.end.subtract(const Duration(seconds: 1)))}'),
                    trailing: const CloseButton()),
                if (excess > 0 && item.usage.rate >= .7 && daysRemaining > 1)
                  Text('${l.budgetProjectedExcess} ${money(excess)}',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(l.budgetUsageBasis,
                        style: Theme.of(context).textTheme.bodySmall)),
                Expanded(
                    child: FutureBuilder(
                        future: query,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Center(child: Text(l.commonError));
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                                child: LinearProgressIndicator());
                          }
                          final rows = snapshot.data!;
                          if (rows.isEmpty) {
                            return Center(child: Text(l.budgetNoPostings));
                          }
                          return ListView.builder(
                              itemCount: rows.length,
                              itemBuilder: (context, i) {
                                final row = rows[i];
                                return ListTile(
                                    title: Text(
                                        row.tx.note?.trim().isNotEmpty == true
                                            ? row.tx.note!
                                            : date(row.tx.happenedAt)),
                                    subtitle: Text([
                                      if (row.tx.note?.trim().isNotEmpty ==
                                          true)
                                        date(row.tx.happenedAt),
                                      if (row.excluded)
                                        l.txFlagExcludeFromBudget,
                                      if (row.refunded > .004)
                                        '${l.budgetReturned} ${money(row.refunded)}',
                                      if (!row.excluded) l.budgetUsed,
                                    ].join(' · ')),
                                    trailing: Text(money(row.net),
                                        style: row.excluded
                                            ? const TextStyle(
                                                decoration: TextDecoration
                                                    .lineThrough)
                                            : null),
                                    onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                            builder: (_) =>
                                                TransactionDetailPage(
                                                    transactionId: row.tx.id,
                                                    ledgerId:
                                                        row.tx.ledgerId))));
                              });
                        })),
              ]))));
}
