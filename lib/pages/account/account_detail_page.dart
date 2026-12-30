import 'dart:async';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/db.dart' as db;
import '../../l10n/app_localizations.dart';
import '../../models/financial_amounts.dart';
import '../../models/reimbursement_batch.dart';
import '../../providers/reimbursement_provider.dart';
import 'account_deletion_page.dart';
import 'detail/bindings/account_detail.dart';
import 'detail/controllers/account_detail_controller.dart';
import 'detail/widgets/account_detail_sections.dart';
import 'detail/widgets/account_reconcile_sheet.dart';
import '../shared/resources/widgets/detail_period_controls.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import '../main/home/widgets/day_section_header.dart';
import '../shared/transactions/bindings/transaction_tile.dart';
import '../shared/transactions/transaction_day_card_row.dart';
import '../../providers.dart';
import '../../services/billing/post_processor.dart';
import '../../utils/account_type_utils.dart';
import '../../utils/currencies.dart';
import '../../utils/format_money.dart';
import '../../utils/shared_ledger_picker_filter.dart' show canRecordInLedger;
import '../transaction/transaction_editor_page.dart';
import 'account_edit_page.dart';

export 'detail/bindings/account_detail.dart'
    show
        AccountTransactionsPaginationState,
        AccountTransactionsPaginationNotifier,
        accountTransactionsPaginatedProvider,
        accountCategoryStatsProvider;

part 'detail/bindings/account_detail_actions.dart';

class AccountDetailPage extends ConsumerStatefulWidget {
  const AccountDetailPage({
    super.key,
    required this.account,
    this.initialStats,
    this.initialExpandStatement = false,
  });
  final db.Account account;
  final ({double balance, double income, double expense})? initialStats;
  final bool initialExpandStatement;
  @override
  ConsumerState<AccountDetailPage> createState() => _AccountDetailPageState();
}

class _AccountDetailPageState extends ConsumerState<AccountDetailPage>
    with _AccountDetailActions {
  final _scroll = ScrollController();
  @override
  late final AccountDetailController c;
  @override
  int? _point;
  @override
  void initState() {
    super.initState();
    c = AccountDetailController(
        repository: ref.read(repositoryProvider), account: widget.account);
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 200) {
        unawaited(c.loadMore());
      }
    });
    unawaited(c.refresh());
  }

  @override
  void dispose() {
    _scroll.dispose();
    c.dispose();
    super.dispose();
  }

  ReimbursementRows<db.Transaction> _visibleRows(WidgetRef ref) {
    // Paging is by transaction. Complete a payment crossing the page boundary
    // from the shared live receipt index, without advancing the raw offset.
    if (!c.hasMore || c.rows.isEmpty) {
      return ReimbursementRows(c.rows, (tx) => tx);
    }
    final txs = <int, db.Transaction>{};
    final books = <int>{};
    for (final tx in c.rows) {
      if (tx.type == 'income' &&
          FinancialDetails.fromStorage(tx.financialDetailsJson)
                  .settlementKind ==
              'reimbursement_receipt') {
        txs[tx.id] = tx;
        books.add(tx.ledgerId);
      }
    }
    final query = c.query.toLowerCase();
    for (final book in books) {
      final receipts = ref.watch(reimbursementActivityProvider(book)
          .select((activity) => activity.valueOrNull?.receipts));
      if (receipts == null) continue;
      final ledger = c.ledgers.where((l) => l.id == book).firstOrNull;
      for (final row in receipts) {
        final tx = row.t;
        if (tx.accountId != c.account.id ||
            c.start != null && tx.happenedAt.isBefore(c.start!) ||
            c.endExclusive != null &&
                !tx.happenedAt.isBefore(c.endExclusive!)) {
          continue;
        }
        if (query.isNotEmpty &&
            ![tx.note, row.category?.name, ledger?.name]
                .any((v) => v?.toLowerCase().contains(query) == true)) {
          continue;
        }
        txs[tx.id] = tx;
      }
    }
    return ReimbursementRows(c.rows, (tx) => tx,
        index: ReimbursementBatch.index(txs.values));
  }

  // Use the same original-currency amounts and inclusion rules as the
  // account cashflow card. Count individual receipts before merging their rows.
  Map<DateTime, ({double income, double expense})> _dailyTotals() {
    final totals = <DateTime, ({double income, double expense})>{};
    for (final tx in c.rows) {
      if (tx.excludeFromStats ||
          tx.accountId != c.account.id ||
          tx.type == 'transfer') {
        continue;
      }
      final day = DateUtils.dateOnly(tx.happenedAt.toLocal());
      final previous = totals[day] ?? (income: 0.0, expense: 0.0);
      totals[day] = (
        income: previous.income + (tx.type == 'income' ? tx.amount : 0),
        expense: previous.expense + (tx.type == 'expense' ? tx.amount : 0),
      );
    }
    // Without the next page we cannot know whether its first row belongs
    // to the same day. Never label a partial sum as a daily total.
    if (c.hasMore && c.rows.isNotEmpty) {
      totals.remove(DateUtils.dateOnly(c.rows.last.happenedAt.toLocal()));
    }
    return totals;
  }

  // Paint the same card on the first route frame. Only the live controller
  // can provide ledger usage, period totals or actions that depend on them.
  AccountDetailSummary _summary({Widget? actions}) => AccountDetailSummary(
        account: c.account,
        stats: AsyncData(c.hasLoaded ? c.stats : widget.initialStats!),
        onRetry: _refresh,
        ledgerCount: c.hasLoaded ? c.usage.length : null,
        onLedgers: c.hasLoaded ? () => _perform(_ledgers) : null,
        onInfo: c.hasLoaded ? () => _perform(_info) : null,
        onEditCreditRule: c.hasLoaded && c.account.id >= 0
            ? () => _perform(_edit)
            : null,
        initialExpandStatement: widget.initialExpandStatement,
        actions: actions,
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    ref.listen(statsRefreshProvider, (_, __) => unawaited(c.refresh()));
    ref.listen(syncGenerationProvider, (_, __) => unawaited(c.refresh()));
    final refs = ref.watch(accountDetailReferencesProvider);
    return AnimatedBuilder(
        animation: c,
        builder: (context, _) => Consumer(builder: (context, ref, _) {
              final grouped = _visibleRows(ref);
              final rows = grouped.rows;
              // A global amount ranking can interleave days.
              final byDay = !c.sort.startsWith('amount');
              final hidden = ref.watch(hideAmountsProvider);
              final totals = byDay && !hidden ? _dailyTotals() : null;
              final metadata = ref.watch(
                  accountRowMetadataProvider(rows.map((t) => t.id).join(',')));

              final valuationStyle =
                  isValuationStyleAccountType(c.account.type);
              final leftActionLabel = switch (c.account.type) {
                'credit_card' => l.creditCardQuickRepay,
                'loan' => l.accountReconcileActionRepay,
                'receivable' => l.accountReconcileActionCollect,
                _ => l.transferTitle,
              };
              String money(double v) => hidden
                  ? '••••'
                  : '${getDistinctCurrencySymbol(c.account.currency)}${formatMoneyCompact(v, trimZeros: false)}';
              String signedMoney(double v) => hidden
                  ? '••••'
                  : formatReconcileAmount(v, c.account.currency,
                      includePlus: true);
              String noticeAmount(double v) => hidden
                  ? '••••'
                  : (c.account.type == 'loan' && v <= 0
                      ? money(v.abs())
                      : money(v));
              final legacyNotice = c.legacyNotice;
              return V4PageScaffold(
                  body: Column(children: [
                BeePageHeader(
                    title: l.v4AccountDetailTitle,
                    leading: const BackButton(),
                    actions: [
                      BeeIconButton(
                          label: l.commonMore,
                          icon: const BeeLineIcon('Ellipsis'),
                          onPressed: () => _perform(_menu))
                    ]),
                Expanded(
                    child: c.error != null && !c.hasLoaded
                        ? Center(
                            child: BeeStatus(
                                label: l.commonError,
                                tone: BeeTone.error,
                                action: BeeButton(
                                    label: l.v4RecordingRetry,
                                    onPressed: _refresh)))
                        : !c.hasLoaded && widget.initialStats == null
                            ? const Center(child: CircularProgressIndicator())
                            : ListView.builder(
                                key: const ValueKey('account-detail-content'),
                                controller: _scroll,
                                padding:
                                    const EdgeInsets.fromLTRB(17, 4, 17, 28),
                                itemCount: c.hasLoaded ? rows.length + 2 : 1,
                                itemBuilder: (context, index) {
                                  if (index == 0) {
                                    if (!c.hasLoaded) {
                                      return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [_summary()]);
                                    }
                                    return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (legacyNotice != null &&
                                              c.account.id >= 0) ...[
                                            LegacyValuationNoticeBanner(
                                              title: l
                                                  .accountLegacyFlowBannerTitle(
                                                legacyNotice.legacyTxCount,
                                                signedMoney(legacyNotice
                                                    .legacyFlowDelta),
                                              ),
                                              body:
                                                  l.accountLegacyFlowBannerBody,
                                              keepOldLabel:
                                                  l.accountLegacyFlowKeepOld(
                                                noticeAmount(legacyNotice
                                                    .preUpgradeInitialBalance),
                                              ),
                                              recalcLabel:
                                                  l.accountLegacyFlowRecalc(
                                                noticeAmount(c.stats.balance),
                                              ),
                                              onKeepOld: () => _perform(() =>
                                                  _resolveLegacyNotice(
                                                      keepOld: true)),
                                              onRecalc: () => _perform(() =>
                                                  _resolveLegacyNotice(
                                                      keepOld: false)),
                                            ),
                                            const SizedBox(height: 10),
                                          ],
                                          _summary(
                                              actions: Row(children: [
                                                Expanded(
                                                    child: BeeButton(
                                                        label: leftActionLabel,
                                                        kind: BeeButtonKind
                                                            .secondary,
                                                        icon: const BeeLineIcon(
                                                            'ArrowLeftRight'),
                                                        onPressed: c.account
                                                                    .hidden ||
                                                                c.account.id < 0
                                                            ? null
                                                            : () => _perform(
                                                                _transfer))),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                    child: valuationStyle
                                                        ? BeeButton(
                                                            label: accountReconcileActionLabel(
                                                                l,
                                                                c.account.type),
                                                            icon: const BeeLineIcon(
                                                                'PencilLine'),
                                                            onPressed: c.account
                                                                        .id <
                                                                    0
                                                                ? null
                                                                : () => _perform(
                                                                    _reconcile))
                                                        : BeeButton(
                                                            label: l
                                                                .widgetQuickAddLabel,
                                                            icon:
                                                                const BeeLineIcon(
                                                                    'Plus'),
                                                            onPressed: c.account
                                                                        .hidden ||
                                                                    c.account.id <
                                                                        0
                                                                ? null
                                                                : () => _perform(
                                                                    _record)))
                                              ])),
                                          if (c.account.type == 'loan' &&
                                              c.stats.balance > 0.0001) ...[
                                            const SizedBox(height: 10),
                                            LoanOverpaymentNoticeBanner(
                                              message: l
                                                  .accountReconcileLoanOverpayNotice(
                                                money(c.stats.balance),
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          BeeCompactTabs<String>(
                                              items: detailPeriodItems(context),
                                              value: c.period,
                                              trackHeight: 32,
                                              tapHeight: 44,
                                              onChanged: (v) {
                                                setState(() => _point = null);
                                                unawaited(c.choosePeriod(v));
                                              }),
                                          BeeDateRangeBar(
                                              label: detailRangeLabel(
                                                  context, c.period, c.anchor),
                                              onChoose: _period,
                                              previousLabel: c.period == 'all'
                                                  ? null
                                                  : MaterialLocalizations.of(context)
                                                      .previousMonthTooltip,
                                              nextLabel: c.period == 'all'
                                                  ? null
                                                  : MaterialLocalizations.of(context)
                                                      .nextMonthTooltip,
                                              onPrevious: () => c.choosePeriod(
                                                  c.period,
                                                  date: c.period == 'year'
                                                      ? DateTime(
                                                          c.anchor.year - 1,
                                                          c.anchor.month)
                                                      : DateTime(c.anchor.year,
                                                          c.anchor.month - 1)),
                                              onNext: () => c.choosePeriod(c.period,
                                                  date: c.period == 'year'
                                                      ? DateTime(
                                                          c.anchor.year + 1, c.anchor.month)
                                                      : DateTime(c.anchor.year, c.anchor.month + 1))),
                                          BeeAccountCashflowCard(
                                              title: l.v4AccountCashflow,
                                              hidden: hidden,
                                              incomeIsRed: ref.watch(
                                                  incomeExpenseColorSchemeProvider),
                                              currency: c.account.currency,
                                              incomeLabel: l.homeIncome,
                                              income: money(c.totals.income),
                                              expenseLabel: l.homeExpense,
                                              expense: money(c.totals.expense),
                                              netLabel: l.v4AccountNetIncome,
                                              net: money(c.totals.income -
                                                  c.totals.expense),
                                              detailLabel:
                                                  l.accountCategoryBreakdown,
                                              onDetail: _distribution,
                                              note: l
                                                  .v4AccountStatsExcludeTransfers,
                                              onNote: _info),
                                          const SizedBox(height: 12),
                                          BeeBalanceHistoryCard(
                                              title: l.accountBalanceTrend,
                                              currency: c.account.currency,
                                              values: hidden
                                                  ? const []
                                                  : c.history
                                                      .map((p) => p.balance)
                                                      .toList(),
                                              axisLabels: c.history.isEmpty
                                                  ? []
                                                  : [
                                                      MaterialLocalizations.of(
                                                              context)
                                                          .formatShortDate(c
                                                              .history
                                                              .first
                                                              .date),
                                                      '',
                                                      MaterialLocalizations.of(
                                                              context)
                                                          .formatShortDate(c
                                                              .history
                                                              .last
                                                              .date)
                                                    ],
                                              selectedLabel: c.history.isEmpty
                                                  ? ''
                                                  : money(c
                                                      .history[(_point ??
                                                              c.history.length -
                                                                  1)
                                                          .clamp(
                                                              0,
                                                              c.history.length -
                                                                  1)]
                                                      .balance),
                                              emptyLabel: hidden
                                                  ? '••••'
                                                  : l.v4AccountNoTrend,
                                              selectedIndex: _point,
                                              onSelected: (i) =>
                                                  setState(() => _point = i)),
                                          const SizedBox(height: 12),
                                          BeeAccountTransactionTools(
                                              title:
                                                  l.accountTransactionHistory,
                                              searchLabel: l.searchTitle,
                                              filterLabel: l.accountAllFlows,
                                              query: c.query,
                                              sortLabel:
                                                  '${l.categoryDetailSortTitle} · ${switch (c.sort) {
                                                'timeAsc' =>
                                                  l.categoryDetailSortTimeAsc,
                                                'amountAsc' =>
                                                  l.categoryDetailSortAmountAsc,
                                                'amountDesc' =>
                                                  l.categoryDetailSortAmountDesc,
                                                _ =>
                                                  l.categoryDetailSortTimeDesc,
                                              }}',
                                              flowLabel: c.flow == null
                                                  ? null
                                                  : c.flow == 'income'
                                                      ? l.accountInflows
                                                      : l.accountOutflows,
                                              onSearch: _search,
                                              onFilter: _filter,
                                              onClearQuery: () => c.filter(
                                                  direction: c.flow,
                                                  text: '',
                                                  order: c.sort),
                                              onClearFlow: () => c.filter(
                                                  direction: null,
                                                  text: c.query,
                                                  order: c.sort)),
                                        ]);
                                  }
                                  if (index == rows.length + 1) {
                                    return Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: c.error != null
                                            ? BeeStatus(
                                                label: l.commonError,
                                                tone: BeeTone.error,
                                                action: BeeButton(
                                                    label: l.v4RecordingRetry,
                                                    onPressed: _refresh))
                                            : c.loadingMore
                                                ? const Center(
                                                    child:
                                                        CircularProgressIndicator())
                                                : rows.isEmpty
                                                    ? BeeEmptyState(
                                                        title: l
                                                            .accountNoTransactions)
                                                    : c.hasMore
                                                        ? TextButton(
                                                            onPressed:
                                                                c.loadMore,
                                                            child: Text(
                                                                l.commonMore))
                                                        : Text(
                                                            l.accountNoMoreData,
                                                            textAlign: TextAlign
                                                                .center));
                                  }
                                  final t = rows[index - 1],
                                      resources = refs.valueOrNull;
                                  final ledger = resources?.ledgers[t.ledgerId];
                                  final direction =
                                      t.accountId == c.account.id &&
                                              t.toAccountId != c.account.id
                                          ? -1
                                          : t.toAccountId == c.account.id &&
                                                  t.accountId != c.account.id
                                              ? 1
                                              : 0;
                                  final day = DateUtils.dateOnly(
                                      t.happenedAt.toLocal());
                                  bool sameDay(int i) => DateUtils.isSameDay(
                                      day, rows[i].happenedAt.toLocal());
                                  final first = index == 1 ||
                                      (byDay && !sameDay(index - 2));
                                  final last = index == rows.length ||
                                      (byDay && !sameDay(index));
                                  final total = totals?[day];
                                  return TransactionDayCardRow(
                                      first: first,
                                      last: last,
                                      separated: first && index > 1,
                                      child: Column(children: [
                                        if (byDay && first) ...[
                                          DaySectionHeader(
                                            dateText: day
                                                .toIso8601String()
                                                .split('T')
                                                .first,
                                            prominent: true,
                                            flatSurface: true,
                                            expenseLabel: l.homeExpense,
                                            income: total?.income ?? 0,
                                            expense: total?.expense ?? 0,
                                            hide: hidden,
                                            allowQuickAdd: !c.account.hidden &&
                                                c.account.id >= 0,
                                            onQuickAdd: (date) => _perform(
                                                () => _record(date: date)),
                                          ),
                                          const Divider(
                                              height: 1, thickness: .6),
                                        ],
                                        TransactionTileBinding(
                                            key: ValueKey(
                                                'account-transaction-${t.id}'),
                                            receiptBatch: grouped.batches[t.id],
                                            row: (
                                              t: t,
                                              category:
                                                  resources?.categoryFor(t),
                                              account: resources
                                                  ?.accounts[t.accountId],
                                              toAccount: resources
                                                  ?.accounts[t.toAccountId]
                                            ),
                                            tags: metadata
                                                    .valueOrNull?.tags[t.id] ??
                                                const [],
                                            attachmentCount: metadata
                                                    .valueOrNull
                                                    ?.attachments[t.id] ??
                                                0,
                                            fullDate: !byDay,
                                            allLedgers: true,
                                            allowManagement: ledger != null &&
                                                canRecordInLedger(ledger),
                                            ledgerName: ledger?.name,
                                            baseCurrency: ledger?.currency,
                                            transferDirection: direction,
                                            onReturned: _refresh),
                                        if (!last)
                                          const Divider(
                                              height: 1,
                                              thickness: .6,
                                              indent: 48)
                                      ]));
                                }))
              ]));
            }));
  }
}
