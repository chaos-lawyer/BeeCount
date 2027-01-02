import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../data/db.dart';
import '../../../../data/repositories/local/local_repository.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/financial_amounts.dart';
import '../../../../providers/theme_providers.dart';
import '../../../../utils/account_type_utils.dart';
import '../../../../utils/format_money.dart';
import '../../../../utils/transfer_label.dart';
import '../../../../providers/database_providers.dart';
import '../../../../providers/recording_preferences.dart';
import '../../../../services/billing/post_processor.dart';
import '../../../../utils/shared_ledger_picker_filter.dart';
import '../../reimbursement/settlement_defaults.dart';
import 'transaction_detail_data.dart';

bool supportsExpenseSettlement(Transaction? transaction) =>
    transaction != null &&
    transaction.type == 'expense' &&
    transaction.amount > 0 &&
    transaction.syncId != null;

Future<void> showTransactionRefund(
    BuildContext context, WidgetRef ref, Transaction transaction) async {
  if (!supportsExpenseSettlement(transaction) ||
      !await ref.read(recordingFinancialDetailsAvailableProvider.future) ||
      !context.mounted) {
    return;
  }
  final repo = ref.read(repositoryProvider);
  if (repo is! LocalRepository) return;
  final data = await loadTransactionDetail(repo,
      TransactionDetailRequest(transaction.id, ledgerId: transaction.ledgerId));
  if (!context.mounted ||
      data == null ||
      !data.canWrite ||
      data.row.t.syncId != transaction.syncId ||
      !supportsExpenseSettlement(data.row.t)) {
    return;
  }
  await recordTransactionSettlement(context, ref, repo, data, 'refund');
}

Future<void> recordTransactionSettlement(BuildContext context, WidgetRef ref,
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
  final refund = kind == 'refund';
  final reimbursement = kind == 'reimbursement_receipt';
  final remaining = debtPayment
      ? 0
      : settlementSuggestion(tx, data.settlementReceipts, refund: refund);
  final preference = reimbursement
      ? ReimbursementAccountPreference(data.ledger, data.currency,
          await ref.read(reimbursementUserProvider.future))
      : null;
  final initial = refund
      ? await refundAccount(repo, tx, data.ledger, data.currency)
      : await preference?.read(repo);
  if (!context.mounted) return;
  final hidden = ref.read(hideAmountsProvider);
  var input = '';
  var note = '';
  Account? selectedAccount = debtPayment
      ? (kind == 'repay' ? data.row.toAccount : data.row.account)
      : initial;
  int? accountId = selectedAccount?.id;
  var date = DateTime.now();
  final draft = await showDialog<
      ({int amount, int accountId, DateTime date, String note})>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        final amount = debtPayment
            ? _debtAmount(input.trim())
            : settlementInputMinor(input, remaining);
        final hasTime = date.hour != 0 || date.minute != 0;
        final locale = Localizations.localeOf(context).toString();
        final dateLabel = hasTime
            ? '${DateFormat.yMd(locale).format(date)} ${DateFormat.Hm(locale).format(date)}'
            : DateFormat.yMd(locale).format(date);
        return AlertDialog(
          title: Text(transactionDebtLabel(l, kind) ??
              (refund ? l.recordingRefund : l.recordingReimbursementReceipt)),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (refund) ...[
                      Text(
                          '${l.settlementRefundable} ${hidden ? "•••" : formatMoneyCompact(remaining / 100, trimZeros: false)} ${data.currency}'),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      autofocus: true,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      obscureText: hidden && !debtPayment,
                      decoration: settlementDecoration(context,
                              label: l.importFieldAmount,
                              suggestion: remaining,
                              hidden: hidden)
                          .copyWith(suffixText: data.currency),
                      onChanged: (value) => setDialogState(() => input = value),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: RecordingAccountControl(
                          key: const ValueKey('settlement-account'),
                          pill: true,
                          label: selectedAccount?.name ?? l.accountNone,
                          icon: selectedAccount == null
                              ? null
                              : AccountTypeIcon.forAccount(selectedAccount!,
                                  size: 18),
                          onTap: () async {
                            final res = await pickSettlementAccount(
                              context,
                              ledgerId: tx.ledgerId,
                              currency: data.currency,
                              selectedAccountId: accountId,
                              leadingAccountId: initial?.id,
                            );
                            if (!res.picked || !context.mounted) return;
                            final pickedId = res.id;
                            final pickedAccount = pickedId == null
                                ? null
                                : await repo.db.findAccountBySyntheticId(
                                    pickedId,
                                    ledgerSyncId: data.ledger.syncId);
                            if (!context.mounted) return;
                            setDialogState(() {
                              accountId = pickedId;
                              selectedAccount = pickedAccount;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        key: const ValueKey('settlement-datetime'),
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text(dateLabel),
                        onPressed: () async {
                          final picked = await pickSettlementDateTime(
                            context,
                            initial: date,
                            hadTime: hasTime,
                          );
                          if (picked != null && context.mounted) {
                            setDialogState(() => date = picked);
                          }
                        },
                      ),
                    ]),
                    const SizedBox(height: 10),
                    TextField(
                      key: const ValueKey('settlement-note'),
                      maxLength: 200,
                      decoration: InputDecoration(
                        labelText: l.importFieldNote,
                        hintText: l.commonNoteHint,
                        counterText: '',
                        isDense: true,
                      ),
                      onChanged: (value) => note = value,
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
                  : () => Navigator.pop(dialogContext, (
                        amount: amount,
                        accountId: accountId!,
                        date: date,
                        note: note.trim(),
                      )),
              child: Text(l.commonConfirm),
            ),
          ],
        );
      },
    ),
  );
  if (draft == null || !context.mounted) return;
  // Separate receipts can share the same second and account. Keep a distinct
  // identity even when a reimbursement currently contains just one advance.
  final batchId = reimbursement &&
          await ref.read(reimbursementBatchesAvailableProvider.future)
      ? const Uuid().v4()
      : null;
  if (!context.mounted) return;
  if (!identical(repo, ref.read(repositoryProvider)) ||
      (preference != null &&
          preference.user !=
              ref.read(reimbursementUserProvider).asData?.value)) {
    throw StateError(l.transactionMoveChanged);
  }
  final id = draft.accountId;
  if (id < 0 && (data.ledger.syncId?.isEmpty ?? true)) {
    throw StateError(l.accountNone);
  }
  final debt = (
    local: debtAccount != null && debtAccount.id > 0 ? debtAccount.id : null,
    override:
        debtAccount != null && debtAccount.id < 0 ? debtAccount.syncId : null,
  );
  Future<Account?> save() async {
    if (!debtPayment) {
      final original = await repo.getTransactionById(tx.id);
      final ledger = await repo.getLedgerById(tx.ledgerId);
      if (original != tx ||
          ledger == null ||
          ledger.syncId != data.ledger.syncId ||
          ledger.currency != data.ledger.currency ||
          ledger.myRole != data.ledger.myRole ||
          ledger.isShared != data.ledger.isShared ||
          !canRecordInLedger(ledger)) {
        throw StateError(l.transactionMoveChanged);
      }
      // A second receipt or edit during the dialog must not turn an
      // untouched suggestion into an accidental overpayment.
      if (input.isEmpty) {
        final receipts = await repo.getSettlementReceipts(tx);
        if (settlementSuggestion(tx, receipts, refund: refund) !=
            draft.amount) {
          throw StateError(l.transactionMoveChanged);
        }
      }
    }
    final account = !debtPayment || id < 0
        ? await repo.db
            .findAccountBySyntheticId(id, ledgerSyncId: data.ledger.syncId)
        : null;
    if ((id < 0 && account?.syncId == null) ||
        (!debtPayment &&
            (account == null ||
                !settlementAccountAvailable(
                    account, data.ledger, data.currency) ||
                (id == initial?.id && account.syncId != initial?.syncId)))) {
      throw StateError(l.accountNone);
    }
    final cash =
        (local: id > 0 ? id : null, override: id < 0 ? account?.syncId : null);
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
      note: draft.note.isEmpty ? null : draft.note,
      excludeFromStats: !debtPayment,
      excludeFromBudget: !debtPayment,
      financialDetailsJson: (debtPayment
              ? FinancialDetails(debtKind: kind, debtOriginId: syncId)
              : FinancialDetails(
                  settlementKind: kind,
                  originalTransactionId: syncId,
                  reimbursementBatchId: batchId))
          .toStorage(),
    );
    return account;
  }

  final account = debtPayment ? await save() : await repo.db.transaction(save);
  if (account != null) await preference?.remember(account);
  if (context.mounted) await PostProcessor.run(ref, ledgerId: tx.ledgerId);
}

int _debtAmount(String input) =>
    RegExp(r'^\d+(?:[.,]\d{1,2})?$').hasMatch(input)
        ? (((double.tryParse(input.replaceAll(',', '.')) ?? 0) * 100)
                .clamp(0, 999999999999))
            .round()
        : 0;
