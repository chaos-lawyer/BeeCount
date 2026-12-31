import 'dart:io';

import '../../../../utils/account_type_utils.dart';

import 'package:beecount_business_ui/transaction_detail.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../data/db.dart';
import '../../../../data/repositories/local/local_repository.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../styles/tokens.dart';
import '../../../../models/financial_amounts.dart';
import '../../../../providers/recording_preferences.dart';
import '../../../../providers/reimbursement_provider.dart';
import '../../../../services/billing/post_processor.dart';
import '../../../account/account_detail_page.dart';
import '../../../attachment/attachment_preview_page.dart';
import '../../../tag/tag_detail_page.dart';
import '../../category_detail_page.dart';
import '../../reimbursement/reimbursement_batch_entry.dart';
import '../../transaction_move.dart';
import '../../../../providers.dart';
import '../../../../utils/category_utils.dart';
import '../../../../utils/transaction_edit_utils.dart';
import '../../../../utils/format_money.dart';
import '../../../../utils/transfer_label.dart';
import 'transaction_receipt_dialog.dart';
import '../../../shared/scaffold/widgets/page_scaffold.dart';
import '../../../shared/resources/bindings/recording_category_icon.dart';
import 'transaction_detail_data.dart';
import 'transaction_settlement.dart';

class TransactionDetailControls extends ConsumerStatefulWidget {
  const TransactionDetailControls(
      {super.key,
      required this.transactionId,
      this.ledgerId,
      this.allLedgers = false,
      this.previewOnly = false});
  final int transactionId;
  final int? ledgerId;
  final bool allLedgers, previewOnly;
  @override
  ConsumerState<TransactionDetailControls> createState() =>
      _TransactionDetailControlsState();
}

class _TransactionDetailControlsState
    extends ConsumerState<TransactionDetailControls> {
  bool _busy = false;
  int? _movedLedgerId;
  String? _actionError;
  TransactionDetailRequest get request =>
      TransactionDetailRequest(widget.transactionId,
          ledgerId: _movedLedgerId ?? widget.ledgerId);
  void _refresh() => ref.invalidate(transactionDetailDataProvider(request));

  Future<void> _open(Widget page) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Navigator.push(
          context, MaterialPageRoute<void>(builder: (_) => page));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _refresh();
      }
    }
  }

  Future<void> _action(String action) async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      final data =
          await loadTransactionDetail(ref.read(repositoryProvider), request);
      if (!mounted) return;
      if (data == null) {
        _refresh();
        return;
      }
      if (action != 'receipt' && !data.canWrite) {
        throw StateError(l.commonFailed);
      }
      switch (action) {
        case 'edit':
          await TransactionEditUtils.editTransaction(
              context, ref, data.row.t, data.row.category);
        case 'copy':
          await TransactionEditUtils.copyTransaction(context, ref, data.row.t);
        case 'move':
          final target = await showTransactionMove(context, ref,
              sourceLedgerId: data.row.t.ledgerId,
              transactionIds: {data.row.t.id});
          if (mounted && target != null) _movedLedgerId = target;
        case 'receipt':
          await TransactionReceiptDialog.open(context, ref, data.row.t);
        case 'refund':
        case 'reimbursement_receipt':
        case 'repay':
        case 'collect':
          final repo = ref.read(repositoryProvider);
          if (repo is LocalRepository) {
            await recordTransactionSettlement(context, ref, repo, data, action);
          }
        case 'close_reimbursement':
        case 'reopen_reimbursement':
          final repo = ref.read(repositoryProvider);
          if (repo is LocalRepository) {
            await repo.setReimbursementClosed(
                data.row.t.id, action == 'close_reimbursement');
            if (mounted) {
              await PostProcessor.run(ref, ledgerId: data.ledger.id);
            }
          }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _actionError = error.toString());
        showBeeToast(context, '${l.commonError}: $error', tone: BeeTone.error);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        hidden = ref.watch(hideAmountsProvider);
    final data = ref.watch(transactionDetailDataProvider(request));
    if (widget.previewOnly) {
      return data.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              BeeStatus(label: '${l.commonError}: $error', tone: BeeTone.error),
          data: (value) => value == null
              ? BeeEmptyState(title: l.aiChatTransactionNotFound)
              : _content(context, value, hidden));
    }
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: l.v4TransactionDetailTitle,
          leading: const BackButton(),
          actions: [
            BeeIconButton(
                label: hidden ? l.v4AmountsShow : l.v4AmountsHide,
                icon: BeeLineIcon(hidden ? 'EyeOff' : 'Eye'),
                onPressed: () =>
                    ref.read(hideAmountsProvider.notifier).state = !hidden),
          ]),
      Expanded(
          child: data.when(
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => BeeEmptyState(
                  title: '${l.commonError}: $error',
                  action: BeeButton(
                      label: l.v4RecordingRetry, onPressed: _refresh)),
              data: (value) => value == null
                  ? BeeEmptyState(title: l.aiChatTransactionNotFound)
                  : BeePageBody(eager: true, children: [
                      _content(context, value, hidden),
                      if (_actionError != null)
                        BeeStatus(
                            label: '${l.commonError}: $_actionError',
                            tone: BeeTone.error),
                    ]))),
    ]));
  }

  Widget _content(
      BuildContext context, TransactionDetailData data, bool hidden) {
    final l = AppLocalizations.of(context),
        tx = data.row.t,
        category = data.row.category;
    final accountsEnabled =
        ref.watch(accountFeatureEnabledProvider).valueOrNull ?? true;
    final financial = FinancialDetails.fromStorage(tx.financialDetailsJson);
    final canSettle = data.canWrite &&
        !widget.previewOnly &&
        ref.watch(recordingFinancialDetailsAvailableProvider).valueOrNull ==
            true &&
        supportsExpenseSettlement(tx);
    final received = data.settlementReceipts
        .fold<int>(0, (sum, receipt) => sum + (receipt.amount * 100).round());
    final settlement = settleAmount((tx.amount.abs() * 100).round(), received);
    final isTransfer = tx.type == 'transfer';
    final kind = tx.type == 'income'
        ? BeeTransactionKind.income
        : tx.type == 'expense'
            ? BeeTransactionKind.expense
            : BeeTransactionKind.transfer;
    final kindLabel = isTransfer
        ? transferLabel(l, financial,
            toCreditCard: data.row.toAccount?.type == 'credit_card')
        : financial.settlementKind == 'refund'
            ? l.recordingRefund
            : financial.settlementKind == 'reimbursement_receipt'
                ? l.recordingReimbursementReceipt
                : tx.type == 'income'
                    ? l.exportTypeIncome
                    : tx.type == 'expense'
                        ? l.exportTypeExpense
                        : tx.type;
    final categoryName = category == null
        ? l.v4DetailMissingCategory
        : CategoryUtils.getDisplayName(category.name, context, kind: tx.type);
    final parentName = data.parentCategory == null
        ? null
        : CategoryUtils.getDisplayName(data.parentCategory!.name, context,
            kind: tx.type);
    final title = tx.note?.isNotEmpty == true
        ? tx.note!
        : isTransfer || financial.settlementKind != null
            ? kindLabel
            : categoryName;
    // Same sign convention as TransactionListItem, including negative refunds.
    final signedValue = tx.type == 'expense' ? -tx.amount : tx.amount;
    final sign = isTransfer || signedValue == 0
        ? ''
        : signedValue < 0
            ? '−'
            : '+';
    final amount =
        '$sign${formatMoneyCompact(signedValue.abs(), trimZeros: false)}';
    final scopeAll =
        widget.allLedgers || ref.watch(currentLedgerIdProvider) != tx.ledgerId;
    VoidCallback? categoryAction =
        widget.previewOnly || category == null || category.id <= 0 || isTransfer
            ? null
            : () => _open(CategoryDetailPage(
                categoryId: category.id,
                categoryName: categoryName,
                allLedgers: scopeAll));
    Widget value(String text) => Text(text,
        textAlign: TextAlign.right,
        style: const TextStyle(fontSize: 13, height: 1.5));
    BeeDetailItem accountItem(String label, Account? account) => BeeDetailItem(
        label: label,
        value: account == null
            ? value(l.accountNone)
            : Row(mainAxisSize: MainAxisSize.min, children: [
                AccountTypeIcon.forAccount(account, size: 20),
                const SizedBox(width: 6),
                Flexible(child: value(account.name)),
              ]),
        onTap:
            !widget.previewOnly && account != null && account.id > 0 && !_busy
                ? () => _open(AccountDetailPage(account: account))
                : null);
    Widget receiptAmount(int minor) => hidden
        ? value('•••')
        : value(formatMoneyCompact(minor / 100, trimZeros: false));
    final happenedAt = tx.happenedAt.toLocal();
    final hasTime = happenedAt.hour != 0 ||
        happenedAt.minute != 0 ||
        happenedAt.second != 0;
    final original = data.settlementOrigin;
    // A filtered list may show just one member of a larger batch.
    final activity = financial.settlementKind == 'reimbursement_receipt' &&
            data.canWrite &&
            !widget.previewOnly
        ? ref.watch(reimbursementActivityProvider(tx.ledgerId)).valueOrNull
        : null;
    final batch = activity?.batches[tx.id];
    final refunded = data.settlementReceipts
        .where((r) =>
            FinancialDetails.fromStorage(r.financialDetailsJson)
                .settlementKind ==
            'refund')
        .fold<int>(0, (sum, r) => sum + (r.amount * 100).round());
    Widget linkedAmount(Transaction row) =>
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (row.note?.trim().isNotEmpty == true)
            Text(row.note!, maxLines: 1, overflow: TextOverflow.ellipsis),
          value(
              '${DateFormat('yyyy.MM.dd').format(row.happenedAt.toLocal())} · '
              '${hidden ? '•••' : formatMoneyCompact(row.amount, trimZeros: false)}'),
        ]);
    String splitLabel(ExpenseSplit split) => CategoryUtils.getDisplayName(
        data.splitCategoryNames[split.categoryId] ?? split.categoryName,
        context,
        kind: 'expense');
    Widget allocationAmounts(Iterable<(String, int)> entries) =>
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (name, amount) in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text(name)),
                const SizedBox(width: 8),
                Flexible(
                    child: value(hidden
                        ? '•••'
                        : '${formatMoneyCompact(amount / 100, trimZeros: false)} ${data.currency}')),
              ]),
            ),
        ]);
    final refundTarget = financial.splits
        .where((part) => part.categoryId == financial.refundCategoryId)
        .firstOrNull;
    final items = <BeeDetailItem>[
      if (original != null)
        BeeDetailItem(
          label: financial.settlementKind == 'refund'
              ? l.settlementOriginal
              : l.reimbursementOrigin,
          value: linkedAmount(original),
          onTap: _busy || widget.previewOnly
              ? null
              : () => _open(TransactionDetailControls(
                  transactionId: original.id, ledgerId: original.ledgerId)),
        ),
      if (batch != null && activity!.receiptsById[tx.id]?.t.syncId == tx.syncId)
        BeeDetailItem(
          label: l.reimbursementBatchTitle(batch.receipts.length),
          value: Text(l.reimbursementBatchEdit),
          onTap: _busy
              ? null
              : () async {
                  final saved = await editReimbursementBatch(context,
                      ledger: data.ledger, activity: activity, batch: batch);
                  if (mounted && saved) _refresh();
                },
        ),
      if (financial.settlementKind != null && original == null)
        BeeDetailItem(
            label: l.settlementOriginal,
            value: value(l.settlementMissingOrigin)),
      if (tx.type == 'expense' &&
          (financial.reimbursable || data.settlementReceipts.isNotEmpty)) ...[
        BeeDetailItem(
            label: financial.reimbursable
                ? l.recordingTotalReceived
                : l.settlementRefunded,
            value: receiptAmount(received)),
        BeeDetailItem(
            label: financial.reimbursable && !financial.reimbursementClosed
                ? l.reimbursementOutstanding
                : l.settlementActualExpense,
            value: receiptAmount(settlement.remaining)),
        if (settlement.excess > 0)
          BeeDetailItem(
              label: l.recordingExcessReceived,
              value: receiptAmount(settlement.excess)),
        for (final receipt in data.settlementReceipts)
          BeeDetailItem(
              label: FinancialDetails.fromStorage(receipt.financialDetailsJson)
                          .settlementKind ==
                      'refund'
                  ? l.settlementRefundRecord
                  : l.settlementReimbursementRecord,
              value: linkedAmount(receipt),
              onTap: _busy || widget.previewOnly
                  ? null
                  : () => _open(TransactionDetailControls(
                      transactionId: receipt.id, ledgerId: tx.ledgerId))),
      ],
      if (financial.debtKind == 'borrow' || financial.debtKind == 'lend') ...[
        BeeDetailItem(
          label: l.recordingDebtRemaining,
          value: receiptAmount((tx.amount * 100).round() -
              data.debtPayments.fold<int>(
                  0, (sum, row) => sum + (row.amount * 100).round())),
        ),
        if (data.canWrite &&
            !widget.previewOnly &&
            ref.watch(recordingFinancialDetailsAvailableProvider).valueOrNull ==
                true)
          BeeDetailItem.action(
            label: financial.debtKind == 'borrow'
                ? l.recordingDebtRepay
                : l.recordingDebtCollect,
            onTap: _busy
                ? null
                : () => _action(
                    financial.debtKind == 'borrow' ? 'repay' : 'collect'),
          ),
      ],
      if (canSettle)
        BeeDetailItem.action(
          label: l.recordingRefund,
          onTap: _busy ? null : () => _action('refund'),
        ),
      if (canSettle && financial.reimbursable) ...[
        BeeDetailItem.action(
          label: l.recordingReimbursementReceipt,
          onTap: _busy ? null : () => _action('reimbursement_receipt'),
        ),
        if (!financial.reimbursementClosed &&
            settlement.remaining > 0 &&
            received > 0)
          BeeDetailItem.action(
            label: l.reimbursementPersonal,
            onTap: _busy
                ? null
                : () async {
                    final approved = await showDialog<bool>(
                      context: context,
                      builder: (dialog) => AlertDialog(
                        title: Text(l.reimbursementPersonal),
                        content: receiptAmount(settlement.remaining),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(dialog),
                              child: Text(l.commonCancel)),
                          FilledButton(
                              onPressed: () => Navigator.pop(dialog, true),
                              child: Text(l.commonConfirm)),
                        ],
                      ),
                    );
                    if (mounted && approved == true) {
                      await _action('close_reimbursement');
                    }
                  },
          ),
        BeeDetailItem.action(
          label: financial.reimbursementClosed
              ? l.recordingReimbursementReopen
              : l.recordingReimbursementClose,
          onTap: _busy
              ? null
              : () => _action(financial.reimbursementClosed
                  ? 'reopen_reimbursement'
                  : 'close_reimbursement'),
        ),
      ],
      if (financial.hasAllocations) ...[
        BeeDetailItem(
          label: l.allocationActual,
          value: receiptAmount((tx.amount.abs() * 100).round()),
        ),
        if (financial.splits.isNotEmpty) ...[
          BeeDetailItem(
            label: l.allocationSplit,
            value: allocationAmounts([
              for (final part in financial.splits)
                (splitLabel(part), part.amountMinor)
            ]),
          ),
          BeeDetailItem(
            label: l.allocationPriority,
            value: value(refundTarget == null
                ? l.allocationProportional
                : splitLabel(refundTarget)),
          ),
        ],
        if (financial.payer != null)
          BeeDetailItem(
              label: l.allocationPayer, value: value(financial.payer!)),
        if (financial.shares.isNotEmpty)
          BeeDetailItem(
            label: l.allocationShare,
            value: allocationAmounts([
              for (final share in financial.shares)
                (share.name, share.amountMinor),
            ]),
          ),
      ],
      if (!isTransfer && (category != null || financial.settlementKind == null))
        BeeDetailItem(
            label: l.importFieldCategory,
            value: value(
                '${parentName == null ? '' : '$parentName / '}$categoryName'),
            onTap: _busy ? null : categoryAction),
      if (accountsEnabled && !isTransfer)
        accountItem(l.importFieldAccount, data.row.account),
      if (accountsEnabled && isTransfer) ...[
        accountItem(l.transferFromAccount, data.row.account),
        accountItem(l.transferToAccount, data.row.toAccount)
      ],
      BeeDetailItem(
          label: l.transactionReceiptLedger, value: value(data.ledger.name)),
      BeeDetailItem(
          label: l.importFieldDate,
          value: value(
              DateFormat(hasTime ? 'yyyy.MM.dd HH:mm:ss' : 'yyyy.MM.dd')
                  .format(happenedAt))),
    ];
    final directory = data.attachments.isEmpty
        ? null
        : ref.watch(transactionDetailDirectoryProvider);
    final models = directory?.valueOrNull == null
        ? <BeeAttachment>[]
        : [
            for (final a in data.attachments)
              BeeAttachment(
                  id: '${a.id}',
                  image: FileImage(
                      File('${directory!.valueOrNull}/${a.fileName}')),
                  label: a.originalName ?? a.fileName,
                  info: a.fileSize == null ? '' : '${a.fileSize} B')
          ];
    final placeholder = directory?.when(
        data: (_) => null,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => BeeStatus(
            label: l.commonError,
            tone: BeeTone.error,
            action: BeeButton(
                label: l.v4RecordingRetry,
                onPressed: () =>
                    ref.invalidate(transactionDetailDirectoryProvider))));
    final tags = [
      for (final tag in data.tags)
        BeeTagData('${tag.id}', tag.name, _tagColor(tag.color, context))
    ];
    final historical = data.historicalAmount, rate = data.historicalRate;
    return BeeTransactionDetail(
      title: title,
      kindLabel: kindLabel,
      kind: kind,
      currency: data.currency,
      amount: amount,
      hidden: hidden,
      icon: isTransfer
          ? const BeeLineIcon('ArrowLeftRight', size: 26)
          : category == null
              ? const BeeLineIcon('Shapes', size: 26)
              : RecordingCategoryIcon(category: category, size: 26),
      incomeIsRed: ref.watch(incomeExpenseColorSchemeProvider),
      amountColor: BeeTokens.settlementColor(context,
          refund: financial.settlementKind == 'refund',
          receipt: financial.settlementKind == 'reimbursement_receipt',
          advance: tx.type == 'expense' && financial.reimbursable,
          closed: financial.reimbursementClosed || settlement.remaining == 0),
      onCategory: categoryAction,
      items: items,
      snapshotLabel: data.foreign ? l.v4TransactionDetailSnapshot : null,
      snapshotAmount: historical == null
          ? (data.foreign ? l.unconvertedBadge : null)
          : '≈ ${data.baseCurrency} ${formatMoneyCompact(historical, trimZeros: false)}',
      snapshotRateLabel: l.v4TransactionDetailSnapshotRate,
      snapshotRate: rate == null
          ? null
          : '1 ${data.currency} ≈ ${rate.toStringAsPrecision(6)} ${data.baseCurrency}',
      note: tx.note,
      noteLabel: l.exportCsvHeaderNote,
      tags: tags,
      tagsLabel: l.transactionReceiptTags,
      readOnlyTagIds: {
        for (final tag in data.tags)
          if (tag.id < 0 || widget.previewOnly) '${tag.id}'
      },
      onTag: (tag) {
        final id = int.parse(tag.id);
        if (id > 0) {
          _open(TagDetailPage(
              tagId: id, tagName: tag.label, allLedgers: scopeAll));
        }
      },
      attachments: models,
      attachmentPlaceholder: placeholder,
      attachmentLabel: l.exportCsvHeaderAttachments,
      attachmentCountLabel: l.attachmentCount(data.attachments.length),
      onAttachment: (index) => _open(AttachmentPreviewPage.fromTransaction(
          transactionId: tx.id, initialIndex: index, allowDelete: false)),
      statusLabels: [
        if (financial.reimbursable) l.recordingReimbursement,
        if (refunded > 0)
          refunded >= (tx.amount * 100).round()
              ? l.settlementFullyRefunded
              : hidden
                  ? l.tagDefaultRefunded
                  : '${l.settlementRefunded} ${formatMoneyCompact(refunded / 100, trimZeros: false)}',
        if (tx.excludeFromStats) l.txFlagExcludeFromStats,
        if (tx.excludeFromBudget) l.txFlagExcludeFromBudget
      ],
      copyLabel: l.transactionCopyAction,
      editLabel: l.commonEdit,
      receiptLabel: l.transactionReceiptAction,
      busy: _busy,
      onCopy: !widget.previewOnly &&
              data.canWrite &&
              !TransactionEditUtils.linksToOriginal(tx) &&
              ref.watch(currentLedgerIdProvider) == tx.ledgerId
          ? () => _action('copy')
          : null,
      onEdit:
          !widget.previewOnly && data.canWrite ? () => _action('edit') : null,
      onReceipt: widget.previewOnly ? null : () => _action('receipt'),
      moveLabel: !widget.previewOnly &&
              data.canWrite &&
              financial.settlementKind == null &&
              financial.debtOriginId == null &&
              data.debtPayments.isEmpty &&
              data.settlementReceipts.isEmpty &&
              isPrivateTransactionMoveLedger(data.ledger) &&
              ref.watch(transactionMoveAvailableProvider).valueOrNull == true
          ? l.transactionMoveAction
          : null,
      onMove: () => _action('move'),
    );
  }

  Color _tagColor(String? input, BuildContext context) {
    final raw = input?.replaceFirst('#', ''),
        parsed = raw == null
            ? null
            : int.tryParse(raw.length == 6 ? 'ff$raw' : raw, radix: 16);
    return parsed == null
        ? Theme.of(context).colorScheme.primary
        : Color(parsed);
  }
}
