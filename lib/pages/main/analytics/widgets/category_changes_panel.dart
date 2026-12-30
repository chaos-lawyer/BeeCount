import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/category_rollup.dart';
import '../../../../data/repositories/local/financial_reporting_sql.dart'
    show transferFeeCategoryId;
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../styles/tokens.dart';
import '../../../../utils/category_utils.dart';
import '../../../../utils/format_money.dart';
import '../../../../utils/month_range.dart';
import '../../../transaction/category_detail_page.dart';
import '../bindings/analytics_data.dart';
import '../bindings/category_changes.dart';
import 'spending_breakdown.dart';

typedef _Comparison = ({String type, String scope, AnalyticsResult data});

final _changes =
    FutureProvider.autoDispose.family((ref, _Comparison request) async {
  final repo = ref.watch(repositoryProvider),
      ledger = ref.watch(currentLedgerIdProvider);
  final ranges = comparisonPeriods(
      request.scope,
      (start: request.data.start, end: request.data.end),
      ref.watch(currentMonthStartDayProvider));
  final balance = request.type == 'balance';
  final types = balance ? ['expense', 'income'] : [request.type];
  Future<Map<String, List<CategoryRollup>>> load(DateRange range,
      {bool reuse = false}) async {
    final rows = await Future.wait(types.map((type) async {
      if (reuse &&
          request.scope != 'all' &&
          (type == request.type || balance && type == 'expense')) {
        return request.data.categories;
      }
      return repo.categoryRollups(
          ledgerId: ledger, type: type, start: range.start, end: range.end);
    }));
    return Map.fromIterables(types, rows);
  }

  final (previous, current) =
      await (load(ranges.previous), load(ranges.current, reuse: true)).wait;
  final changes = previous.values.every((list) => list.isEmpty)
      ? <CategoryChange>[]
      : largestCategoryChanges(previous, current, balance: balance);
  return (ranges: ranges, changes: changes);
});

class CategoryChangesPanel extends ConsumerWidget {
  const CategoryChangesPanel(
      {super.key, required this.type, required this.scope, required this.data});
  final String type, scope;
  final AnalyticsResult data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context),
        hide = ref.watch(hideAmountsProvider);
    final income = BeeTokens.incomeColor(context, ref);
    final expense = BeeTokens.expenseColor(context, ref);
    Color? categoryColor(CategoryChange row) => hide
        ? null
        : row.type == 'income'
            ? income
            : expense;
    final ledger = ref.watch(currentLedgerIdProvider),
        base = ref.watch(currentLedgerCurrencyProvider);
    final provider = _changes((type: type, scope: scope, data: data));
    String amount(double value, {bool signed = false}) => hide
        ? '••••'
        : formatDisplayAmount(value,
            showCurrency: true, currencyCode: base, signed: signed);
    String label(DateRange r) => formatCustomRangeLabel(
        r.start, DateTime(r.end.year, r.end.month, r.end.day - 1));
    String name(CategoryChange row) => row.id == transferFeeCategoryId
        ? l.reportTransferFee
        : row.id == null
            ? l.commonUncategorized
            : CategoryUtils.getDisplayName(row.name, context);
    void show(CategoryChange row, DateRange range) {
      if (row.id == null || row.id == transferFeeCategoryId) {
        openSpendingReport(context, ledger, range.start, range.end,
            feesOnly: row.id == transferFeeCategoryId,
            uncategorized: row.id == null,
            income: row.type == 'income');
        return;
      }
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => CategoryDetailPage(
              categoryId: row.id!,
              categoryName: name(row),
              fromAnalytics: true,
              startDate: range.start,
              endDate: range.end,
              periodLabel: label(range))));
    }

    return ref.watch(provider).when(
        loading: () => const SizedBox.shrink(),
        error: (_, __) => TextButton(
            onPressed: () => ref.invalidate(provider),
            child: Text('${l.commonError} · ${l.v4RecordingRetry}')),
        data: (result) {
          if (result.changes.isEmpty) return const SizedBox.shrink();
          final ranges = result.ranges;
          return BeeSurface(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                Text('${l.categoryTitle} · ${l.v4TrendChange}',
                    style: Theme.of(context).textTheme.titleSmall),
                Text('${label(ranges.previous)} → ${label(ranges.current)}',
                    style: Theme.of(context).textTheme.bodySmall),
                for (final row in result.changes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(type == 'balance'
                        ? '${row.type == "income" ? l.homeIncome : l.reportNetExpense} · ${name(row)}'
                        : name(row)),
                    subtitle: Text(
                        '${amount(row.previous)} → ${amount(row.current)}',
                        style: TextStyle(color: categoryColor(row))),
                    trailing: Text(amount(row.contribution, signed: true),
                        style: TextStyle(
                            color:
                                type == 'balance' ? null : categoryColor(row),
                            fontWeight: FontWeight.w600)),
                    onTap: () async {
                      final selected = await showBeeSheet<DateRange>(context,
                          title: name(row),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            for (final period in [
                              (ranges.current, row.current),
                              (ranges.previous, row.previous)
                            ])
                              ListTile(
                                  title: Text(label(period.$1)),
                                  subtitle: Text(amount(period.$2),
                                      style:
                                          TextStyle(color: categoryColor(row))),
                                  onTap: () =>
                                      Navigator.pop(context, period.$1)),
                          ]));
                      if (context.mounted && selected != null) {
                        show(row, selected);
                      }
                    },
                  )
              ]));
        });
  }
}
