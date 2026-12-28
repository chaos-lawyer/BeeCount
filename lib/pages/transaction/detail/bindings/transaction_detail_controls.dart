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
import '../../../../models/financial_amounts.dart';
import '../../../../providers/recording_preferences.dart';
import '../../../../services/billing/post_processor.dart';
import '../../../../utils/shared_ledger_picker_filter.dart';
import '../../../shared/selectors/account_selector.dart';
import '../../../account/account_detail_page.dart';
import '../../../attachment/attachment_preview_page.dart';
import '../../../tag/tag_detail_page.dart';
import '../../category_detail_page.dart';
import '../../transaction_move.dart';
import '../../../../providers.dart';
import '../../../../utils/category_utils.dart';
import '../../../../utils/transaction_edit_utils.dart';
import '../../../../utils/format_money.dart';
import 'transaction_receipt_dialog.dart';
import '../../../shared/scaffold/widgets/page_scaffold.dart';
import '../../../shared/resources/bindings/recording_category_icon.dart';
import 'transaction_detail_data.dart';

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

  String? _debtLabel(AppLocalizations l, String? kind) => switch (kind) {
        'borrow' => l.recordingDebtBorrow,
        'lend' => l.recordingDebtLend,
        'repay' => l.recordingDebtRepay,
        'collect' => l.recordingDebtCollect,
        _ => null,
      };

  Future<void> _recordSettlement(
      LocalRepository repo, TransactionDetailData data, String kind) async {
    final l = AppLocalizations.of(context);
    final tx = data.row.t;
    final syncId = tx.syncId;
    if (syncId == null) return;
    final debtPayment = kind == 'repay' || kind == 'collect';
    final debtAccount = kind == 'repay' ? data.row.account : data.row.toAccount;
    if (debtPayment && debtAccount == null) throw StateError(l.accountNone);
    final principalRemaining = (tx.amount * 100).round() -
        data.debtPayments
            .fold<int>(0, (sum, row) => sum + (row.amount * 100).round());
    var input = '';
    int? accountId = debtPayment
        ? (kind == 'repay' ? data.row.toAccount : data.row.account)?.id
        : null;
    var date = DateTime.now();
    final draft =
        await showDialog<({int amount, int accountId, DateTime date})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final amount = RegExp(r'^\d+(?:[.,]\d{1,2})?$').hasMatch(input)
              ? (((double.tryParse(input.replaceAll(',', '.')) ?? 0) * 100)
                      .clamp(0, 999999999999))
                  .round()
              : 0;
          return AlertDialog(
            title: Text(_debtLabel(l, kind) ??
                (kind == 'refund'
                    ? l.recordingRefund
                    : l.recordingReimbursementReceipt)),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                    autofocus: true,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                        labelText: l.importFieldAmount,
                        suffixText: data.currency),
                    onChanged: (value) =>
                        setDialogState(() => input = value.trim()),
                  ),
                  const SizedBox(height: 12),
                  AccountSelector(
                    selectedAccountId: accountId,
                    ledgerId: tx.ledgerId,
                    filterCurrency: data.currency,
                    onAccountSelected: (id) =>
                        setDialogState(() => accountId = id),
                  ),
                  TextButton(
                    child: Text(DateFormat.yMd().format(date)),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2200),
                      );
                      if (picked != null && context.mounted) {
                        setDialogState(() => date = picked);
                      }
                    },
                  ),
                ]),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(l.commonCancel)),
              FilledButton(
                onPressed: amount == 0 ||
                        accountId == null ||
                        (debtPayment &&
                            (amount > principalRemaining ||
                                accountId == debtAccount?.id))
                    ? null
                    : () => Navigator.pop(dialogContext,
                        (amount: amount, accountId: accountId!, date: date)),
                child: Text(l.commonConfirm),
              ),
            ],
          );
        },
      ),
    );
    if (draft == null || !mounted) return;
    final id = draft.accountId;
    final shared = id < 0 && data.ledger.syncId != null
        ? await repo.db
            .findAccountBySyntheticId(id, ledgerSyncId: data.ledger.syncId)
        : null;
    if (!mounted) return;
    if (id < 0 && shared?.syncId == null) throw StateError(l.accountNone);
    final cash = (local: id > 0 ? id : null, override: shared?.syncId);
    final debt = (
      local: debtAccount != null && debtAccount.id > 0 ? debtAccount.id : null,
      override:
          debtAccount != null && debtAccount.id < 0 ? debtAccount.syncId : null,
    );
    final from = kind == 'collect' ? debt : cash;
    final to = kind == 'repay' ? debt : cash;
    await repo.addTransaction(
      ledgerId: tx.ledgerId,
      type: debtPayment ? 'transfer' : 'income',
      amount: draft.amount / 100,
      accountId: from.local,
      accountSyncIdOverride: from.override,
      toAccountId: debtPayment ? to.local : null,
      toAccountSyncIdOverride: debtPayment ? to.override : null,
      currencyCode: data.currency,
      happenedAt: draft.date,
      excludeFromStats: !debtPayment,
      excludeFromBudget: !debtPayment,
      financialDetailsJson: (debtPayment
              ? FinancialDetails(debtKind: kind, debtOriginId: syncId)
              : FinancialDetails(
                  settlementKind: kind, originalTransactionId: syncId))
          .toStorage(),
    );
    if (mounted) await PostProcessor.run(ref, ledgerId: tx.ledgerId);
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
            await _recordSettlement(repo, data, action);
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
        tx.type == 'expense' &&
        tx.amount > 0 &&
        tx.syncId != null;
    final received = data.settlementReceipts
        .fold<int>(0, (sum, receipt) => sum + (receipt.amount * 100).round());
    final settlement = settleAmount((tx.amount.abs() * 100).round(), received);
    final isTransfer = tx.type == 'transfer';
    final kind = tx.type == 'income'
        ? BeeTransactionKind.income
        : tx.type == 'expense'
            ? BeeTransactionKind.expense
            : BeeTransactionKind.transfer;
    final kindLabel = _debtLabel(l, financial.debtKind) ??
        (financial.settlementKind == 'refund'
            ? l.recordingRefund
            : financial.settlementKind == 'reimbursement_receipt'
                ? l.recordingReimbursementReceipt
                : tx.type == 'income'
                    ? l.exportTypeIncome
                    : tx.type == 'expense'
                        ? l.exportTypeExpense
                        : tx.type == 'transfer'
                            ? l.exportTypeTransfer
                            : tx.type);
    final categoryName = category == null
        ? l.v4DetailMissingCategory
        : CategoryUtils.getDisplayName(category.name, context, kind: tx.type);
    final parentName = data.parentCategory == null
        ? null
        : CategoryUtils.getDisplayName(data.parentCategory!.name, context,
            kind: tx.type);
    final title = tx.note?.isNotEmpty == true
        ? tx.note!
        : isTransfer
            ? l.transferTitle
            : financial.settlementKind == 'reimbursement_receipt'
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
                AccountTypeIcon(type: account.type, size: 20),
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
    final original = data.reimbursementOrigin;
    final items = <BeeDetailItem>[
      if (original != null)
        BeeDetailItem(
          label: l.reimbursementOrigin,
          value: receiptAmount((original.amount * 100).round()),
          onTap: _busy || widget.previewOnly
              ? null
              : () => _open(TransactionDetailControls(
                  transactionId: original.id, ledgerId: original.ledgerId)),
        ),
      if (tx.type == 'expense' && (financial.reimbursable || received > 0)) ...[
        BeeDetailItem(
            label: l.recordingTotalReceived, value: receiptAmount(received)),
        BeeDetailItem(
            label: l.recordingUnsettled,
            value: receiptAmount(settlement.remaining)),
        if (settlement.excess > 0)
          BeeDetailItem(
              label: l.recordingExcessReceived,
              value: receiptAmount(settlement.excess)),
        for (final receipt in data.settlementReceipts)
          BeeDetailItem(
              label: DateFormat.yMd().format(receipt.happenedAt.toLocal()),
              value: receiptAmount((receipt.amount * 100).round()),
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
          BeeDetailItem(
            label: financial.debtKind == 'borrow'
                ? l.recordingDebtRepay
                : l.recordingDebtCollect,
            value: const Icon(Icons.chevron_right),
            onTap: _busy
                ? null
                : () => _action(
                    financial.debtKind == 'borrow' ? 'repay' : 'collect'),
          ),
      ],
      if (canSettle)
        BeeDetailItem(
          label: l.recordingRefund,
          value: const Icon(Icons.chevron_right),
          onTap: _busy ? null : () => _action('refund'),
        ),
      if (canSettle && financial.reimbursable) ...[
        BeeDetailItem(
          label: l.recordingReimbursementReceipt,
          value: const Icon(Icons.chevron_right),
          onTap: _busy ? null : () => _action('reimbursement_receipt'),
        ),
        BeeDetailItem(
          label: financial.reimbursementClosed
              ? l.recordingReimbursementReopen
              : l.recordingReimbursementClose,
          value: const Icon(Icons.chevron_right),
          onTap: _busy
              ? null
              : () => _action(financial.reimbursementClosed
                  ? 'reopen_reimbursement'
                  : 'close_reimbursement'),
        ),
      ],
      if (!isTransfer)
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
          value: value(DateFormat('yyyy.MM.dd HH:mm:ss')
              .format(tx.happenedAt.toLocal()))),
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
        if (tx.excludeFromStats) l.txFlagExcludeFromStats,
        if (tx.excludeFromBudget) l.txFlagExcludeFromBudget
      ],
      copyLabel: l.transactionCopyAction,
      editLabel: l.commonEdit,
      receiptLabel: l.transactionReceiptAction,
      busy: _busy,
      onCopy: !widget.previewOnly &&
              data.canWrite &&
              financial.settlementKind == null &&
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
