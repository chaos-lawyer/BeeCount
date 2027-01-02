import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/db.dart' show Ledger;
import '../../../l10n/app_localizations.dart';
import '../../../models/financial_amounts.dart';
import '../../../models/home_transaction_preview.dart';
import '../../../models/reimbursement_activity.dart';
import '../../../models/reimbursement_batch.dart';
import '../../../providers/database_providers.dart';
import '../../../providers/recording_preferences.dart';
import '../../../providers/reimbursement_provider.dart';
import '../../../providers/theme_providers.dart';
import '../../../providers/ui_state_providers.dart';
import '../../../styles/tokens.dart';
import '../../../utils/category_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_money.dart';
import '../../../utils/month_range.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../shared/resources/category_icon_adapter.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';
import '../../shared/transactions/transaction_list_item.dart';
import '../transaction_detail_page.dart';
import 'reimbursement_batch_entry.dart';
import 'reimbursement_batch_page.dart';
import 'reimbursement_tracking.dart';

String _summaryAmounts(
    Map<String, double> amounts, String currency, bool hidden) {
  if (hidden) return '•••';
  String format(String code, double amount) =>
      '${getDistinctCurrencySymbol(code)}${formatMoneyCompact(amount, trimZeros: false)}';
  return amounts.isEmpty
      ? format(currency, 0)
      : amounts.entries
          .map((entry) => format(entry.key, entry.value))
          .join(' · ');
}

class HomeReimbursementEntry extends ConsumerWidget {
  const HomeReimbursementEntry({super.key, required this.ledgerId});

  final int ledgerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    if (ledger == null || ledger.id != ledgerId) return const SizedBox.shrink();
    final activity =
        ref.watch(reimbursementActivityProvider(ledgerId)).valueOrNull;
    if (activity == null ||
        (activity.advances.isEmpty && activity.receipts.isEmpty)) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final month = ref.watch(selectedMonthProvider);
    final hidden = ref.watch(hideAmountsProvider);
    final currency = ledger.currency;
    final period =
        periodForLabel(month.year, month.month, ledger.monthStartDay);
    final outstanding = activity.outstanding(currency);
    final received =
        activity.receivedBetween(period.start, period.end, currency);

    final empty = outstanding.values.every((v) => v == 0) &&
        received.values.every((v) => v == 0);
    // Android keeps the full history in the home menu, including after settlement.
    final android = Theme.of(context).platform == TargetPlatform.android;
    if (android && empty) return const SizedBox.shrink();
    return Padding(
      padding: android
          ? const EdgeInsets.fromLTRB(16, 0, 16, 12)
          : const EdgeInsets.fromLTRB(17, 0, 17, 8),
      child: Material(
        color: BeeCardTheme.of(context).surface,
        borderRadius: BorderRadius.circular(android ? 16 : 18),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: const ValueKey('home-reimbursement-entry'),
          iconColor: BeeTokens.textSecondary(context),
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text(l.recordingReimbursement),
          dense: empty,
          subtitle: empty
              ? null
              : Text(
                  '${l.reimbursementOutstanding} ${_summaryAmounts(outstanding, currency, hidden)}\n'
                  '${l.reimbursementMonthReceived} ${_summaryAmounts(received, currency, hidden)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ReimbursementPage(ledgerId: ledgerId))),
        ),
      ),
    );
  }
}

enum _ReimbursementTab { pending, closed, receipts }

class ReimbursementPage extends ConsumerStatefulWidget {
  const ReimbursementPage({super.key, required this.ledgerId});

  final int ledgerId;

  @override
  ConsumerState<ReimbursementPage> createState() => _ReimbursementPageState();
}

class _ReimbursementPageState extends ConsumerState<ReimbursementPage> {
  _ReimbursementTab _tab = _ReimbursementTab.pending;
  String _query = '';
  FollowUpFilter _filter = FollowUpFilter.all;
  String? _project;
  final _selection = <int, PendingReimbursement>{};
  bool _selecting = false;

  void _stopSelection() {
    _selection.clear();
    _selecting = false;
  }

  void _select(TransactionRowData row, ReimbursementActivity values) {
    final id = row.t.id;
    _selection[id] = (row: row, remainingMinor: values.balances[id]!.remaining);
  }

  Future<void> _start() async {
    final available =
        await ref.read(reimbursementBatchesAvailableProvider.future);
    if (!mounted || _tab != _ReimbursementTab.pending) return;
    if (!available) {
      showBeeToast(
          context, AppLocalizations.of(context).reimbursementBatchUnavailable,
          tone: BeeTone.error);
      return;
    }
    setState(() => _selecting = true);
  }

  Future<void> _review(Ledger ledger) async {
    final pending = _selection.values.toList();
    final done = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                ReimbursementBatchEntry(ledger: ledger, pending: pending)));
    if (!mounted || done == null) return;
    setState(() {
      _stopSelection();
      if (done) {
        _tab = _ReimbursementTab.receipts;
        _query = '';
      }
    });
  }

  Widget _selectableRow(TransactionRowData row, ReimbursementActivity values,
      String currency, bool enabled, bool hidden) {
    final l = AppLocalizations.of(context);
    final tx = row.t;
    final date = DateFormat.yMd(Localizations.localeOf(context).toString())
        .format(tx.happenedAt.toLocal());
    final pending = formatPendingAmount(
        values.balances[tx.id]!.remaining, tx.currencyCode ?? currency, hidden);
    return CheckboxListTile(
      key: ValueKey('batch-select-${tx.id}'),
      value: _selection.containsKey(tx.id),
      onChanged: !enabled
          ? null
          : (selected) => setState(() {
                if (selected == true) {
                  _select(row, values);
                } else {
                  _selection.remove(tx.id);
                }
              }),
      title: Text(reimbursementOriginTitle(context, row),
          maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text('$date · ${l.reimbursementOutstanding} $pending'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final activityProvider = reimbursementActivityProvider(widget.ledgerId);
    final activity = ref.watch(activityProvider);
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    final currency = ledger?.id == widget.ledgerId ? ledger!.currency : 'CNY';
    final hidden = ref.watch(hideAmountsProvider);
    final surface = BeeCardTheme.of(context).surface;
    final values = activity.valueOrNull;
    final monthFormat =
        DateFormat.yMMMM(Localizations.localeOf(context).toString());
    final now = DateTime.now();
    final followUps =
        ref.watch(reimbursementFollowUps(widget.ledgerId)).valueOrNull;
    ReimbursementFollowUp entry(TransactionRowData row) =>
        followUps?[row.t.id] ?? const ReimbursementFollowUp();
    final projects = <String, ({int count, int missing})>{};
    final pendingTab = _tab == _ReimbursementTab.pending;
    final raw = switch (_tab) {
      _ReimbursementTab.receipts => values?.receipts,
      _ReimbursementTab.pending || _ReimbursementTab.closed => values?.advances
          .where((row) =>
              values.balances[row.t.id]!.closed ==
              (_tab == _ReimbursementTab.closed)),
    };
    final rows = raw?.toList();
    if (pendingTab && rows != null && values != null) {
      // Stable grouping keeps the repository's newest-first order within each bucket.
      final overdue = <TransactionRowData>[], regular = <TransactionRowData>[];
      for (final row in rows) {
        final item = entry(row);
        final prior = projects[item.project] ?? (count: 0, missing: 0);
        projects[item.project] = (
          count: prior.count + 1,
          missing: prior.missing + (item.missing ? 1 : 0)
        );
        if (_project != null && _project != item.project) continue;
        if (!item.matches(_filter, values.balances[row.t.id]!.received, now)) {
          continue;
        }
        (item.overdue(now) ? overdue : regular).add(row);
      }
      rows
        ..clear()
        ..addAll(overdue)
        ..addAll(regular);
    }
    final items = <({DateTime? month, TransactionRowData? row})>[];
    final shown = <ReimbursementBatch>{};
    final dateFormat =
        DateFormat.yMd(Localizations.localeOf(context).toString());
    final canBatch = _tab == _ReimbursementTab.pending &&
        ledger != null &&
        ledger.id == widget.ledgerId &&
        canRecordInLedger(ledger);
    final selecting = canBatch && _selecting;
    final eligible = <TransactionRowData>[];
    final selectedCurrency = _selection.isEmpty
        ? null
        : (_selection.values.first.row.t.currencyCode ?? currency)
            .toUpperCase();
    String rowCurrency(TransactionRowData row) =>
        (row.t.currencyCode ?? currency).toUpperCase();
    final pendingByCurrency = <String, int>{};
    if (canBatch && rows != null) {
      for (final row in rows) {
        if (row.t.syncId?.isNotEmpty ?? false) {
          pendingByCurrency.update(rowCurrency(row), (n) => n + 1,
              ifAbsent: () => 1);
        }
      }
    }
    bool canSelect(TransactionRowData row) =>
        (row.t.syncId?.isNotEmpty ?? false) &&
        (pendingByCurrency[rowCurrency(row)] ?? 0) >= 2 &&
        (selectedCurrency == null || rowCurrency(row) == selectedCurrency);

    bool matches(TransactionRowData row) {
      final category = CategoryUtils.getDisplayName(row.category?.name, context,
          kind: row.t.type);
      return [
        row.t.note ?? '',
        row.account?.name ?? '',
        entry(row).project,
        entry(row).party,
        category,
        dateFormat.format(row.t.happenedAt.toLocal()),
        if (!hidden) row.t.amount.toStringAsFixed(2),
      ].any((term) => term.toLowerCase().contains(_query));
    }

    DateTime? previousMonth;
    for (final row in rows ?? const <TransactionRowData>[]) {
      final happenedAt = row.t.happenedAt.toLocal();
      final batch =
          _tab == _ReimbursementTab.receipts ? values?.batches[row.t.id] : null;
      if (_query.isNotEmpty && !matches(row)) {
        final original = _tab == _ReimbursementTab.receipts
            ? values?.origins[
                FinancialDetails.fromStorage(row.t.financialDetailsJson)
                    .originalTransactionId]
            : null;
        final matchesTotal = batch != null &&
            !hidden &&
            (batch.totalMinor / 100).toStringAsFixed(2).contains(_query);
        if (!matchesTotal && (original == null || !matches(original))) continue;
      }
      if (batch != null && !shown.add(batch)) continue;
      if (selecting && canSelect(row)) eligible.add(row);
      final month = DateTime(happenedAt.year, happenedAt.month);
      if (month != previousMonth) {
        items.add((month: month, row: null));
        previousMonth = month;
      }
      items.add((month: null, row: row));
    }

    final hasBatch = pendingByCurrency.values.any((count) => count >= 2);
    final actionStyle = TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface);
    final allSelected = eligible.isNotEmpty &&
        eligible.every((row) => _selection.containsKey(row.t.id));
    final canSelectAll = eligible.isNotEmpty &&
        (selectedCurrency != null ||
            eligible.map(rowCurrency).toSet().length == 1);

    final page = V4PageScaffold(
      body: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: selecting
                  ? CloseButton(onPressed: () => setState(_stopSelection))
                  : const BackButton(),
              title: Text(
                  selecting
                      ? l.reimbursementBatchEntry
                      : l.recordingReimbursement,
                  style: Theme.of(context).textTheme.titleLarge),
              trailing: selecting
                  ? TextButton(
                      style: actionStyle,
                      onPressed: !canSelectAll || values == null
                          ? null
                          : () => setState(() {
                                for (final row in eligible) {
                                  if (allSelected) {
                                    _selection.remove(row.t.id);
                                  } else {
                                    _select(row, values);
                                  }
                                }
                              }),
                      child: Text(allSelected
                          ? l.searchDeselectAll
                          : l.searchSelectAll),
                    )
                  : hasBatch
                      ? TextButton(
                          key: const ValueKey('batch-reimburse'),
                          style: TextButton.styleFrom(
                            foregroundColor:
                                Theme.of(context).colorScheme.onPrimaryContainer,
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textStyle: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w500),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _start,
                          child: Text(l.reimbursementBatchEntry),
                        )
                      : null,
            ),
            if (selecting)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Text(l.reimbursementBatchHint),
              )
            else if (values != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  tileColor: surface,
                  title: Text(l.reimbursementOutstanding),
                  subtitle: Text(
                    _summaryAmounts(
                        values.outstanding(currency), currency, hidden),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ),
            if (!selecting)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final (tab, label) in [
                        (_ReimbursementTab.pending, l.reimbursementPending),
                        (_ReimbursementTab.closed, l.reimbursementClosed),
                        (_ReimbursementTab.receipts, l.reimbursementReceipts),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _tab == tab,
                          onSelected: (_) => setState(() {
                            if (tab != _tab) _query = '';
                            _tab = tab;
                          }),
                        ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: TextField(
                key: ValueKey(_tab),
                autocorrect: false,
                onChanged: (query) =>
                    setState(() => _query = query.trim().toLowerCase()),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: !selecting && pendingTab && followUps != null
                      ? FollowUpActions(
                          project: _project,
                          filter: _filter,
                          projects: projects,
                          onChange: (filter, project) => setState(() {
                            _filter = filter;
                            _project = project;
                          }),
                        )
                      : null,
                  hintText: l.commonSearch,
                ),
              ),
            ),
            if (pendingTab &&
                !selecting &&
                (_filter != FollowUpFilter.all || _project != null))
              Wrap(spacing: 8, children: [
                if (_filter != FollowUpFilter.all)
                  InputChip(
                      label: Text(_filter.title(l)),
                      onDeleted: () =>
                          setState(() => _filter = FollowUpFilter.all)),
                if (_project != null)
                  InputChip(
                      label: Text(
                          _project!.isEmpty
                              ? l.reimbursementNoProject
                              : _project!,
                          overflow: TextOverflow.ellipsis),
                      onDeleted: () => setState(() => _project = null)),
              ]),
            Expanded(
              child: values == null
                  ? Center(
                      child: activity.hasError
                          ? TextButton(
                              onPressed: () => ref.invalidate(activityProvider),
                              child: Text(l.v4RecordingRetry))
                          : const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2)))
                  : items.isEmpty
                      ? Center(child: Text(l.reimbursementNoResults))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final month = item.month;
                            final row = item.row;
                            final batch =
                                row == null ? null : values.batches[row.t.id];
                            final endsGroup = index + 1 == items.length ||
                                items[index + 1].month != null;
                            return Padding(
                              padding:
                                  EdgeInsets.only(bottom: endsGroup ? 12 : 0),
                              child: Material(
                                color: surface,
                                borderRadius: BorderRadius.vertical(
                                  top: month == null
                                      ? Radius.zero
                                      : const Radius.circular(18),
                                  bottom: endsGroup
                                      ? const Radius.circular(18)
                                      : Radius.zero,
                                ),
                                child: row == null
                                    ? Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            16, 12, 16, 4),
                                        child: Text(monthFormat.format(month!)),
                                      )
                                    : batch != null
                                        ? ReimbursementBatchTile(
                                            batch: batch,
                                            accountName: row.account?.name,
                                            baseCurrency: currency,
                                            fullDate: true)
                                        : selecting
                                            ? _selectableRow(
                                                row,
                                                values,
                                                currency,
                                                canSelect(row),
                                                hidden)
                                            : _ReimbursementRow(
                                                row: row,
                                                currency: currency,
                                                tracking: pendingTab
                                                    ? (followUps?[row.t.id])
                                                    : null,
                                                onFollowUp: pendingTab &&
                                                        ledger != null &&
                                                        ledger.id ==
                                                            widget.ledgerId &&
                                                        row.t.syncId
                                                                ?.isNotEmpty ==
                                                            true &&
                                                        followUps?[row.t.id] !=
                                                            null
                                                    ? () => followUp(
                                                        context,
                                                        ref,
                                                        ledger,
                                                        row.t,
                                                        entry(row))
                                                    : null),
                              ),
                            );
                          },
                        ),
            ),
            if (selecting)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Expanded(child: Text(l.v4SearchSelected(_selection.length))),
                  BeeButton(
                    key: const ValueKey('batch-next'),
                    label: l.commonNext,
                    onPressed:
                        _selection.length < 2 ? null : () => _review(ledger),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && selecting) setState(_stopSelection);
      },
      child: page,
    );
  }
}

class _ReimbursementRow extends StatelessWidget {
  const _ReimbursementRow(
      {required this.row,
      required this.currency,
      this.tracking,
      this.onFollowUp});

  final ReimbursementFollowUp? tracking;
  final VoidCallback? onFollowUp;

  final TransactionRowData row;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final transaction = row.t;
    final categoryName = CategoryUtils.getDisplayName(
        row.category?.name, context,
        kind: transaction.type);
    final body = TransactionListItem(
      reimbursementTransaction: transaction,
      icon: getCategoryIconData(
          category: row.category, categoryName: categoryName),
      category: row.category,
      categoryName: categoryName,
      title: transaction.note ?? '',
      amount: transaction.amount,
      currencyCode: transaction.currencyCode,
      baseCurrencyCode: currency,
      nativeAmount: transaction.nativeAmount,
      isExpense: transaction.type == 'expense',
      accountName: row.account?.name,
      happenedAt: transaction.happenedAt,
      showFullDate: true,
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TransactionDetailPage(
            transactionId: transaction.id, ledgerId: transaction.ledgerId),
      )),
    );
    final item = tracking;
    if (item == null) return body;
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final overdue = item.overdue(now);
    final text = [
      if (item.project.isNotEmpty) item.project,
      if (item.party.isNotEmpty) item.party,
      if (overdue) l.reimbursementOverdue,
      item.submitted == null
          ? l.reimbursementUnsubmitted
          : l.reimbursementSubmitted,
      '${l.reimbursementWaiting} ${item.waiting(now, transaction.happenedAt)}',
      if (item.expected != null)
        '${l.reimbursementExpectedDate} ${DateFormat.yMd().format(item.expected!)}',
      if (item.missing) l.searchMissingAttachment,
    ].join(' · ');
    return Column(children: [
      body,
      InkWell(
          onTap: onFollowUp,
          child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 3, 12, 9),
              child: Row(children: [
                Expanded(
                    child: Text(text,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: overdue
                                ? Theme.of(context).colorScheme.error
                                : null))),
                if (onFollowUp != null)
                  Tooltip(
                      message: l.reimbursementTrack,
                      child:
                          const Icon(Icons.edit_calendar_outlined, size: 20)),
              ]))),
    ]);
  }
}
