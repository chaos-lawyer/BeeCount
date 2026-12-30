import '../../../../models/reimbursement_batch.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/db.dart' as db;
import '../../../../l10n/app_localizations.dart';
import '../../../../styles/tokens.dart';
import '../../../../providers.dart';
import '../../../../utils/category_utils.dart';
import '../../../../utils/currencies.dart';
import '../../../../utils/format_money.dart';
import '../../../shared/resources/bindings/recording_category_icon.dart';
import '../bindings/tag_detail.dart';
import '../../../shared/currency/bindings/detail_currency_notice.dart';
import '../../../shared/transactions/bindings/transaction_tile.dart';
import '../../../shared/transactions/resource_transaction_days.dart';

class TagDetailSections extends ConsumerWidget {
  const TagDetailSections(
      {super.key,
      required this.tag,
      required this.stats,
      required this.data,
      required this.allLedgers,
      required this.onCategory,
      required this.onRecord,
      required this.onReturned,
      required this.onRetry});
  final db.Tag tag;
  final AsyncValue<TagDetailStats> stats;
  final AsyncValue<TagDetailRows> data;
  final bool allLedgers;
  final ValueChanged<db.Category> onCategory;
  final void Function([DateTime? date]) onRecord;
  final VoidCallback onReturned, onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context),
        book = ref.watch(currentLedgerProvider).valueOrNull;
    final hide = ref.watch(hideAmountsProvider);
    final accounts =
        ref.watch(accountFeatureEnabledProvider).valueOrNull ?? true;
    final resource = data.valueOrNull, allRows = resource?.rows ?? [];
    final grouped = ReimbursementRows(allRows, (row) => row.t);
    final rows = grouped.rows;
    final totals = stats.valueOrNull;
    final color =
        tagDetailColor(tag.color, Theme.of(context).colorScheme.primary);
    final projection = resource?.currency;
    final complete =
        projection?.complete == true && !data.isLoading && !stats.isLoading;
    final expenseColor =
        hide || !complete ? null : BeeTokens.expenseColor(context, ref);
    final symbol = getDistinctCurrencySymbol(
        projection?.targetCurrency ?? book?.currency ?? '—');
    String number(double value) => hide
        ? '••••'
        : complete
            ? formatMoneyCompact(value, trimZeros: false)
            : '—';
    String money(double value) => hide
        ? '••••'
        : complete
            ? '$symbol${number(value)}'
            : '—';
    final categories = {
      for (final row in allRows)
        if (row.category != null) row.category!.id: row.category!
    };
    final breakdownCategories = <int, db.Category>{};
    final breakdown = <int, ({double amount, int count})>{};
    for (final row in allRows) {
      final category = row.category;
      if (category == null ||
          row.t.type != 'expense' ||
          row.t.excludeFromStats) {
        continue;
      }
      final parent =
          category.level == 2 ? resource?.categories[category.parentId] : null;
      final group = parent ?? category;
      final id = group.id, old = breakdown[group.id];
      breakdownCategories[id] = group;
      breakdown[id] = (
        amount: (old?.amount ?? 0) + (projection?.amounts[row.t.id] ?? 0),
        count: (old?.count ?? 0) + 1
      );
    }
    final sorted = breakdown.keys.toList()
      ..sort((a, b) => breakdown[b]!.amount.compareTo(breakdown[a]!.amount));
    final expense =
        breakdown.values.fold(0.0, (sum, part) => sum + part.amount);
    final days = ResourceTransactionDays(
      ref: ref,
      rows: rows,
      source: allRows,
      project: (tx, amount) {
        final gross = projection?.amounts[tx.id] ?? 0;
        return tx.amount == 0 || amount == tx.amount
            ? gross
            : gross * amount / tx.amount;
      },
      expenseLabel: l.homeExpense,
      hideTotals: hide || !complete,
      onRecord: onRecord,
    );
    final header =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BeeResourceHero(
          title: tag.name,
          titleWidget: Align(
              alignment: Alignment.centerLeft,
              child: BeeTag(
                  tag: BeeTagData('${tag.id}', tag.name, color),
                  compact: true)),
          caption: allLedgers ? l.syncHealthGroupAll : book?.name ?? '',
          icon: BeeLineIcon('Tag', color: color),
          amountLabel: l.tagDetailTotalExpense,
          amountColor: totals == null ? null : expenseColor,
          amount: totals == null ? '—' : number(totals.expense),
          prefix: hide || totals == null || !complete ? '' : symbol,
          metrics: [
            BeeResourceMetric(
                label: l.tagDetailTotalIncome,
                color: hide || !complete || totals == null
                    ? null
                    : BeeTokens.incomeColor(context, ref),
                value: totals == null ? '—' : money(totals.income)),
            BeeResourceMetric(
                label: l.v4TagCategories,
                value: resource == null ? '—' : '${categories.length}'),
            BeeResourceMetric(
                label: l.tagDetailTotalCount,
                value:
                    totals == null ? '—' : l.tagTransactionCount(totals.count))
          ]),
      if (projection != null &&
          (allLedgers || !complete || projection.hasForeignSources))
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: detailCurrencyNotice(context, projection)),
      if (stats.hasError || data.hasError)
        BeeStatus(
            label: l.commonError,
            tone: BeeTone.error,
            action: BeeButton(label: l.v4RecordingRetry, onPressed: onRetry)),
      if (sorted.isNotEmpty) ...[
        const SizedBox(height: 12),
        BeeSurface(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Text(l.v4TagDistribution,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              BeeResourceBreakdown(
                  amountColor: expenseColor,
                  items: [
                    for (final id in sorted)
                      BeeResourceBreakdownItem(
                          id: '$id',
                          label: CategoryUtils.getDisplayName(
                              breakdownCategories[id]!.name, context,
                              kind: breakdownCategories[id]!.kind),
                          amount: money(breakdown[id]!.amount),
                          detail: l.tagTransactionCount(breakdown[id]!.count),
                          fraction: hide || !complete || expense == 0
                              ? 0
                              : breakdown[id]!.amount / expense,
                          icon: RecordingCategoryIcon(
                              category: breakdownCategories[id]!, size: 18))
                  ],
                  onSelected: (id) =>
                      onCategory(breakdownCategories[int.parse(id)]!))
            ])),
      ],
      const SizedBox(height: 12),
      BeeTransactionStreamHeader(
          title: l.tagDetailTransactionList,
          count: totals == null ? '—' : l.tagTransactionCount(totals.count),
          actions: const []),
      if (data.isLoading && resource == null)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator())),
      if (!(data.isLoading && resource == null) &&
          !data.hasError &&
          rows.isEmpty)
        BeeEmptyState(
            title: l.tagDetailNoTransactions,
            message: l.tagDetailNoTransactionsHint),
    ]);
    return ListView.builder(
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
        itemCount: rows.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) return header;
          if (index == rows.length + 1) {
            return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: BeeButton(
                    label: l.v4TagRecord,
                    icon: const BeeLineIcon('Plus', size: 18),
                    onPressed: onRecord));
          }
          final i = index - 1, row = rows[i];
          return days.buildRow(i,
              child: TransactionTileBinding(
                  key: ValueKey('tag-transaction-${row.t.id}'),
                  row: row,
                  receiptBatch: grouped.batches[row.t.id],
                  tags: resource!.tags[row.t.id] ?? const [],
                  attachmentCount: resource.attachments[row.t.id] ?? 0,
                  accountsEnabled: accounts,
                  allLedgers: allLedgers,
                  ledgerName: allLedgers
                      ? resource.ledgers[row.t.ledgerId]?.name
                      : null,
                  baseCurrency: resource.ledgers[row.t.ledgerId]?.currency,
                  canDelete: true,
                  onReturned: onReturned));
        });
  }
}
