import 'dart:async';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/repositories/local/local_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/financial_amounts.dart';
import '../../../models/home_transaction_preview.dart';
import '../../../models/reimbursement_batch.dart';
import '../../../providers/budget_providers.dart';
import '../../../providers/database_providers.dart';
import '../../../providers/reimbursement_provider.dart';
import '../../../providers/statistics_providers.dart';
import '../../../providers/theme_providers.dart';
import '../../../providers/ui_state_providers.dart';
import '../../../services/billing/post_processor.dart';
import '../../../services/system/logger_service.dart';
import '../../../utils/category_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_money.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';
import '../../shared/transactions/bindings/transaction_tile.dart';
import '../../shared/transactions/transaction_list_item.dart';
import '../transaction_detail_page.dart';
import 'reimbursement_batch_entry.dart';

/// Always open the list first so the full set of receipts is visible before editing.
class ReimbursementBatchTile extends ConsumerWidget {
  const ReimbursementBatchTile({
    super.key,
    required this.batch,
    this.baseCurrency,
    this.accountName,
    this.ledgerName,
    this.fullDate = false,
    this.alwaysShowCurrency = false,
    this.allowDelete = false,
    this.horizontalInset,
    this.hide,
    this.beforeOpen,
    this.onReturned,
  });

  final ReimbursementBatch batch;
  final String? baseCurrency, accountName, ledgerName;
  final bool fullDate, alwaysShowCurrency, allowDelete;
  final bool? hide;
  final double? horizontalInset;
  final VoidCallback? beforeOpen, onReturned;

  Future<void> _deleteBatch(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final ledgerId = batch.receipts.first.ledgerId;
    final repo = ref.read(repositoryProvider);
    final ledger = await repo.getLedgerById(ledgerId);
    if (!context.mounted || ledger == null || !canRecordInLedger(ledger)) {
      return;
    }
    final confirmed = await showBeeConfirm(
      context,
      title: l.commonDelete,
      message: l.reimbursementBatchTitle(batch.receipts.length),
      confirmLabel: l.commonDelete,
      cancelLabel: l.commonCancel,
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    beforeOpen?.call();
    try {
      Future<void> removeAll() async {
        final latestLedger = await repo.getLedgerById(ledgerId);
        if (latestLedger == null || !canRecordInLedger(latestLedger)) {
          throw StateError('Ledger is no longer writable');
        }
        for (final tx in batch.receipts) {
          final current = await repo.getTransactionById(tx.id);
          if (current != null) {
            await repo.deleteTransaction(tx.id);
          }
        }
      }

      if (repo is LocalRepository) {
        await repo.db.transaction(removeAll);
      } else {
        await removeAll();
      }
      ref.invalidate(countsForLedgerProvider(ledgerId));
      ref.invalidate(reimbursementActivityProvider(ledgerId));
      ref.read(budgetRefreshProvider.notifier).state++;
      unawaited(PostProcessor.run(ref,
          ledgerId: ledgerId, tags: true, attachments: true));
      if (context.mounted) onReturned?.call();
    } catch (error, stack) {
      logger.error('ReimbursementBatchTile', '删除合并报销到账失败', error, stack);
      if (context.mounted) {
        showBeeToast(context, l.ledgersDeleteFailed, tone: BeeTone.error);
      }
    }
  }

  Future<void> _showBatchActions(
      BuildContext context, WidgetRef ref, Offset anchor) async {
    final l = AppLocalizations.of(context);
    final ledgerId = batch.receipts.first.ledgerId;
    final ledger = await ref.read(repositoryProvider).getLedgerById(ledgerId);
    if (!context.mounted) return;
    final canWrite = ledger != null && canRecordInLedger(ledger);
    final action = await showBeeContextMenu<String>(
      context,
      anchor: anchor,
      items: [
        BeeMenuAction(
          value: 'detail',
          label: l.v4TransactionDetailTitle,
          icon: const BeeLineIcon('FileText', size: 18),
        ),
        if (canWrite)
          BeeMenuAction(
            value: 'delete',
            label: l.commonDelete,
            danger: true,
            icon: Icon(Icons.delete_outline,
                size: 18, color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
    if (!context.mounted || action == null) return;
    if (action == 'detail') {
      beforeOpen?.call();
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ReimbursementBatchPage(batch: batch),
      ));
      if (context.mounted) onReturned?.call();
    } else if (action == 'delete') {
      await _deleteBatch(context, ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tx = batch.receipts.first;
    final singleAccount = batch.receipts.every((r) =>
        r.accountId == tx.accountId &&
        r.accountSyncIdOverride == tx.accountSyncIdOverride);
    return TransactionListItem(
      key: ValueKey('reimbursement-group-${tx.id}'),
      reimbursementTransaction: tx,
      reimbursementCount: batch.receipts.length,
      title: '',
      amount: batch.totalMinor / 100,
      icon: Icons.receipt_long_outlined,
      isExpense: false,
      currencyCode: tx.currencyCode,
      baseCurrencyCode: baseCurrency,
      alwaysShowCurrency: alwaysShowCurrency,
      nativeAmount: batch.nativeAmount,
      accountName: singleAccount ? accountName : null,
      ledgerName: ledgerName,
      happenedAt: tx.happenedAt,
      showFullDate: fullDate,
      horizontalInset: horizontalInset,
      hide: hide,
      onDeleteRequested: allowDelete ? () => _deleteBatch(context, ref) : null,
      onLongPressStart: allowDelete
          ? (details) =>
              _showBatchActions(context, ref, details.globalPosition)
          : null,
      onTap: () async {
        beforeOpen?.call();
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ReimbursementBatchPage(batch: batch),
        ));
        if (context.mounted) onReturned?.call();
      },
    );
  }
}

/// A live, ledger-scoped view. Edits, deletions and sync flow through the same
/// stream as the reimbursement center. Never issue an original lookup per row.
class ReimbursementBatchPage extends ConsumerWidget {
  const ReimbursementBatchPage({super.key, required this.batch});
  final ReimbursementBatch batch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final hidden = ref.watch(hideAmountsProvider);
    final accounts =
        ref.watch(accountFeatureEnabledProvider).valueOrNull ?? true;
    final ledgerId = batch.receipts.first.ledgerId;
    final ledger = ref
        .watch(ledgersStreamProvider)
        .valueOrNull
        ?.where((entry) => entry.id == ledgerId)
        .firstOrNull;
    final provider = reimbursementActivityProvider(ledgerId);
    final state = ref.watch(provider);
    final activity = state.valueOrNull;
    final selected = <TransactionRowData>[
      for (final original in batch.receipts)
        if (activity?.receiptsById[original.id] case final row?
            when row.t.syncId == original.syncId)
          row,
    ];
    // A filtered list can contain only part of a batch. Expand from the live
    // ledger, but never combine selections that have since split into groups.
    final candidate =
        selected.isEmpty ? null : activity?.batches[selected.first.t.id];
    final liveBatch = candidate != null &&
            selected.every((row) => activity!.batches[row.t.id] == candidate)
        ? candidate
        : null;
    final rows = liveBatch == null
        ? selected
        : [for (final tx in liveBatch.receipts) activity!.receiptsById[tx.id]!];
    final total =
        rows.fold<int>(0, (sum, row) => sum + (row.t.amount * 100).round());
    final currency =
        batch.receipts.first.currencyCode ?? ledger?.currency ?? 'CNY';
    final date = DateFormat('yyyy-MM-dd');
    final surface = BeeCardTheme.of(context).surface;

    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
        leading: const BackButton(),
        title: l.reimbursementBatchList,
        actions: [
          if (liveBatch != null && ledger != null && canRecordInLedger(ledger))
            TextButton(
              key: const ValueKey('edit-reimbursement-batch'),
              onPressed: () => editReimbursementBatch(context,
                  ledger: ledger, activity: activity!, batch: liveBatch),
              child: Text(l.reimbursementBatchEdit),
            ),
          BeeIconButton(
              label: hidden ? l.v4AmountsShow : l.v4AmountsHide,
              icon: BeeLineIcon(hidden ? 'EyeOff' : 'Eye'),
              onPressed: () =>
                  ref.read(hideAmountsProvider.notifier).state = !hidden),
        ],
      ),
      Expanded(
          child: activity == null
              ? Center(
                  child: state.hasError
                      ? TextButton(
                          onPressed: () => ref.invalidate(provider),
                          child: Text(l.v4RecordingRetry))
                      : const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2)))
              : rows.isEmpty
                  ? BeeEmptyState(title: l.reimbursementNoResults)
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 17, vertical: 8),
                      itemCount: rows.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: BeeSurface(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(l.reimbursementBatchTitle(rows.length)),
                                  const SizedBox(height: 4),
                                  Text(
                                      hidden
                                          ? '••••'
                                          : '${getDistinctCurrencySymbol(currency)}${formatMoneyCompact(total / 100, trimZeros: false)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: reimbursementReceiptColor(
                                                  context))),
                                ])),
                          );
                        }
                        final row = rows[i - 1];
                        final details = FinancialDetails.fromStorage(
                            row.t.financialDetailsJson);
                        final origin =
                            activity.origins[details.originalTransactionId];
                        final category = origin == null
                            ? null
                            : CategoryUtils.getDisplayName(
                                origin.category?.name, context,
                                kind: 'expense');
                        return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                                color: surface,
                                borderRadius: BorderRadius.circular(18),
                                clipBehavior: Clip.antiAlias,
                                child: Column(children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: TransactionTileBinding(
                                        key: ValueKey('receipt-${row.t.id}'),
                                        row: row,
                                        tags: const [],
                                        attachmentCount: 0,
                                        fullDate: true,
                                        accountsEnabled: accounts,
                                        allowManagement: ledger != null &&
                                            canRecordInLedger(ledger),
                                        baseCurrency: ledger?.currency,
                                        onReturned: () {}),
                                  ),
                                  const Divider(
                                      height: 1, indent: 16, endIndent: 16),
                                  ListTile(
                                    key: ValueKey('origin-${row.t.id}'),
                                    dense: true,
                                    title: Text(
                                        origin == null
                                            ? l.settlementMissingOrigin
                                            : '${l.settlementOriginal} · $category',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    subtitle: origin == null
                                        ? null
                                        : Text(
                                            [
                                              date.format(origin.t.happenedAt
                                                  .toLocal()),
                                              if (origin.t.note?.isNotEmpty ==
                                                  true)
                                                origin.t.note!
                                            ].join(' · '),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis),
                                    trailing: origin == null
                                        ? null
                                        : const Icon(Icons.chevron_right),
                                    onTap: origin == null
                                        ? null
                                        : () => Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    TransactionDetailPage(
                                                        transactionId:
                                                            origin.t.id,
                                                        ledgerId: ledgerId))),
                                  )
                                ])));
                      })),
    ]));
  }
}
