import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../data/repositories/base_repository.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/home_transaction_preview.dart';
import '../../../../models/reporting_postings.dart';
import '../../../../models/financial_amounts.dart';
import '../../../../providers/reimbursement_provider.dart';
import '../../../../providers.dart';
import '../../../../styles/tokens.dart';
import '../../../../utils/format_money.dart';
import '../../../transaction/transaction_detail_page.dart';

typedef _Query = ({
  int ledger,
  DateTime start,
  DateTime end,
  bool income,
  bool feesOnly,
  bool uncategorized
});

final _reportProvider = StreamProvider.autoDispose.family((ref, _Query query) =>
    _watchReport(ref.watch(repositoryProvider), query,
        ref.watch(currentLedgerCurrencyProvider)));

Stream<({SpendingReport report, Map<int, TransactionRowData> sources})>
    _watchReport(BaseRepository repository, _Query query, String base) =>
        repository
            .transactionsWithCategoryAll(ledgerId: query.ledger)
            .map((rows) => (
                  report: SpendingReport(
                      rows.map((r) => r.t), query.start, query.end,
                      base: base,
                      income: query.income,
                      feesOnly: query.feesOnly,
                      uncategorized: query.uncategorized),
                  sources: <int, TransactionRowData>{
                    for (final row in rows) row.t.id: row
                  },
                ));

void openSpendingReport(
    BuildContext context, int ledger, DateTime start, DateTime end,
    {bool income = false,
    bool feesOnly = false,
    bool uncategorized = false,
    bool cash = false}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _Breakdown(query: (
            income: income,
            ledger: ledger,
            start: start,
            end: end,
            feesOnly: feesOnly,
            uncategorized: uncategorized
          ), initialCash: cash)));
}

class _Breakdown extends ConsumerStatefulWidget {
  const _Breakdown({required this.query, required this.initialCash});
  final _Query query;
  final bool initialCash;
  @override
  ConsumerState<_Breakdown> createState() => _BreakdownState();
}

class _BreakdownState extends ConsumerState<_Breakdown> {
  late bool cash = widget.initialCash;
  @override
  Widget build(BuildContext context) {
    final q = widget.query,
        l = AppLocalizations.of(context),
        hidden = ref.watch(hideAmountsProvider),
        base = ref.watch(currentLedgerCurrencyProvider);
    final income = BeeTokens.incomeColor(context, ref);
    final expense = BeeTokens.expenseColor(context, ref);
    final date = DateFormat.yMd(l.localeName);
    String money(double v) => hidden
        ? '••••'
        : formatDisplayAmount(v.abs(),
            signed: false, showCurrency: true, currencyCode: base);
    String signed(double v) =>
        hidden ? '••••' : '${v < 0 ? '−' : '+'}${money(v)}';
    final end = DateTime(q.end.year, q.end.month, q.end.day - 1);
    return Scaffold(
        appBar: AppBar(
            title: Text(q.feesOnly
                ? l.reportTransferFee
                : q.uncategorized
                    ? l.commonUncategorized
                    : cash
                        ? l.reportCashFlow
                        : q.income
                            ? l.homeIncome
                            : l.reportNetExpense)),
        body: SafeArea(
            child: ref.watch(_reportProvider(q)).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => Center(
                    child: TextButton(
                        onPressed: () => ref.invalidate(_reportProvider(q)),
                        child:
                            Text('${l.commonError} · ${l.v4RecordingRetry}'))),
                data: (data) {
                  final report = data.report,
                      lines = cash ? report.cash : report.spending;
                  final balances = !hidden &&
                          lines.any((line) => line.kind == PostingKind.advance)
                      ? ref
                          .watch(reimbursementActivityProvider(q.ledger))
                          .valueOrNull
                          ?.balances
                      : null;
                  // An expense is positive in net spending and negative in cash
                  // flow. Its posting kind, not its sign, determines the color.
                  Color? lineColor(ReportLine line) {
                    if (hidden) return null;
                    return switch (line.kind) {
                      PostingKind.paid || PostingKind.fee => expense,
                      PostingKind.income => income,
                      PostingKind.refund =>
                        BeeTokens.settlementColor(context, refund: true),
                      PostingKind.reimbursement =>
                        BeeTokens.settlementColor(context, receipt: true),
                      PostingKind.advance => BeeTokens.settlementColor(context,
                          advance: true,
                          closed: balances?[line.transaction.id]?.closed ??
                              FinancialDetails.fromStorage(
                                      line.transaction.financialDetailsJson)
                                  .reimbursementClosed),
                      PostingKind.transfer ||
                      PostingKind.discount =>
                        Theme.of(context).colorScheme.onSurfaceVariant,
                    };
                  }

                  final later = report.spending
                      .where(
                          (e) => e.subsequent && e.kind == PostingKind.refund)
                      .length;
                  return Column(children: [
                    Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(children: [
                          Text('${date.format(q.start)} – ${date.format(end)}'),
                          const SizedBox(height: 8),
                          SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                    value: false,
                                    label: Text(q.income
                                        ? l.homeIncome
                                        : l.reportNetExpense)),
                                ButtonSegment(
                                    value: true, label: Text(l.reportCashFlow)),
                              ],
                              selected: {cash},
                              onSelectionChanged: (values) =>
                                  setState(() => cash = values.single)),
                          const SizedBox(height: 8),
                          Text(
                              cash
                                  ? signed(report.movement)
                                  : money(report.expense),
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                      color: cash || hidden
                                          ? null
                                          : q.income
                                              ? income
                                              : expense)),
                          if (report.pending.isNotEmpty)
                            Text(
                                '${l.unconvertedBadge} · ${l.tagTransactionCount(report.pending.length)}'),
                          if (cash && report.transfers > 0)
                            Text(
                                '${l.transferTitle} ↔ ${money(report.transfers)}'),
                          if (!cash && later > 0)
                            Text(
                                '${l.reportSubsequentRefunds} · ${l.tagTransactionCount(later)}'),
                        ])),
                    const Divider(height: 1),
                    Expanded(
                        child: lines.isEmpty
                            ? Center(child: Text(l.v4InsightsNoData))
                            : ListView.builder(
                                key: PageStorageKey(cash),
                                itemCount: lines.length,
                                itemBuilder: (context, i) {
                                  final line = lines[i],
                                      tx = line.transaction,
                                      row = data.sources[tx.id]!;
                                  final kind = switch (line.kind) {
                                    PostingKind.paid => l.homeExpense,
                                    PostingKind.fee => l.reportTransferFee,
                                    PostingKind.refund => line.subsequent
                                        ? l.reportSubsequentRefunds
                                        : l.recordingRefund,
                                    PostingKind.reimbursement =>
                                      l.recordingReimbursementReceipt,
                                    PostingKind.income => l.homeIncome,
                                    PostingKind.transfer => l.transferTitle,
                                    PostingKind.discount => l.recordingDiscount,
                                    PostingKind.advance =>
                                      l.reimbursementAdvance,
                                  };
                                  final title = [
                                    kind,
                                    if (tx.note?.isNotEmpty == true)
                                      tx.note!
                                    else if (row.category != null)
                                      row.category!.name
                                  ];
                                  return ListTile(
                                      title: Text(title.join(' · '),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      subtitle: Text([
                                        date.format(tx.happenedAt.toLocal()),
                                        if (row.account != null)
                                          row.account!.name,
                                        if (row.toAccount != null)
                                          '→ ${row.toAccount!.name}'
                                      ].join(' ')),
                                      trailing: Text(
                                          line.kind == PostingKind.transfer
                                              ? '↔ ${money(line.value)}'
                                              : signed(line.value),
                                          style: TextStyle(
                                              color: lineColor(line),
                                              fontWeight: FontWeight.w600)),
                                      onTap: () => Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  TransactionDetailPage(
                                                      transactionId: tx.id,
                                                      ledgerId: tx.ledgerId))));
                                })),
                  ]);
                })));
  }
}
