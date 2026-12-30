import 'dart:async';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/db.dart' as db;
import '../../data/repositories/account_deletion.dart';
import '../../l10n/app_localizations.dart';
import '../../models/financial_amounts.dart';
import '../../providers.dart';
import '../../styles/tokens.dart';
import '../../providers/budget_providers.dart';
import '../../providers/credit_card_reminder_providers.dart';
import '../../services/attachment_service.dart';
import '../../services/billing/post_processor.dart';
import '../../services/system/logger_service.dart';
import '../../utils/account_type_utils.dart';
import '../../utils/currencies.dart';
import '../../utils/format_money.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';

typedef _Decisions = Map<int, AccountDeletionDecision>;

/// Both the account detail and edit routes use this review. A null route result
/// always cancels the whole operation, including any batch choices.
Future<bool> reviewAccountDeletion(
    BuildContext context, WidgetRef ref, db.Account account) async {
  final repo = ref.read(repositoryProvider);
  final l = AppLocalizations.of(context);
  final Set<String> files;
  final Set<int> ledgers;
  try {
    final preview = await repo.previewAccountDeletion(account.id);
    if (!context.mounted) return false;
    if (preview.source.syncId != account.syncId) {
      throw AccountDeletionIssue.stale;
    }
    if (preview.readOnly) throw AccountDeletionIssue.readOnly;
    final _Decisions? decisions;
    if (preview.transactions.isEmpty) {
      if (!await _confirm(context, preview, const {})) return false;
      decisions = const {};
    } else {
      decisions = await Navigator.of(context).push<_Decisions>(
          MaterialPageRoute(
              builder: (_) => _AccountDeletionPage(preview: preview)));
    }
    if (!context.mounted || decisions == null) return false;
    if (!identical(repo, ref.read(repositoryProvider))) {
      throw AccountDeletionIssue.stale;
    }
    ledgers = {
      for (final tx in preview.transactions) tx.ledgerId,
      if (preview.transactions.isEmpty) ref.read(currentLedgerIdProvider),
    };
    files = await repo.deleteReviewedAccount(preview, decisions);
  } on AccountDeletionIssue catch (issue) {
    if (context.mounted) {
      final message = switch (issue) {
        AccountDeletionIssue.stale => l.accountDeleteStale,
        AccountDeletionIssue.incomplete => l.accountDeleteHint,
        AccountDeletionIssue.readOnly => l.accountDeleteReadOnly,
        AccountDeletionIssue.linkedPayment => l.accountDeletePayment,
      };
      showBeeToast(context, message, tone: BeeTone.error);
    }
    return false;
  } catch (_) {
    logger.warning('AccountDeletion', 'Could not commit account deletion');
    if (context.mounted) {
      showBeeToast(context, l.ledgersDeleteFailed, tone: BeeTone.error);
    }
    return false;
  }
  // The SQLite commit has succeeded. A refresh or preferences failure should
  // never suggest retrying an operation that already completed.
  if (!context.mounted) return true;
  try {
    ref.read(statsRefreshProvider.notifier).state++;
    ref.read(budgetRefreshProvider.notifier).state++;
    ref.read(tagListRefreshProvider.notifier).state++;
    if (files.isNotEmpty) {
      ref.read(attachmentListRefreshProvider.notifier).state++;
      unawaited(
          _cleanupAttachments(ref.read(attachmentServiceProvider), files));
    }
    for (final ledgerId in ledgers) {
      unawaited(PostProcessor.sync(ref, ledgerId: ledgerId).catchError((_) {
        logger.warning('AccountDeletion', 'Could not schedule ledger sync');
      }));
    }
    await CreditCardBillingRuleStore.clear(account.id);
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('cc_reminder_enabled_${account.id}') == true) {
      unawaited(CreditCardReminderService.cancelReminder(account.id));
    }
    await prefs.remove('cc_reminder_enabled_${account.id}');
    await prefs.remove('cc_reminder_days_${account.id}');
    if (!context.mounted) return true;
    final setter = ref.read(defaultAccountSetterProvider);
    if (await ref.read(defaultIncomeAccountIdProvider.future) == account.id) {
      await setter.setDefaultIncomeAccountId(null);
      if (context.mounted) ref.invalidate(defaultIncomeAccountIdProvider);
    }
    if (context.mounted &&
        await ref.read(defaultExpenseAccountIdProvider.future) == account.id) {
      await setter.setDefaultExpenseAccountId(null);
      if (context.mounted) ref.invalidate(defaultExpenseAccountIdProvider);
    }
  } catch (_) {
    logger.warning(
        'AccountDeletion', 'Could not refresh after account deletion');
  }
  return true;
}

Future<void> _cleanupAttachments(
    AttachmentService service, Set<String> files) async {
  try {
    await service.deletePhysicalFilesIfUnreferenced(files);
  } catch (_) {
    logger.warning('AccountDeletion', 'Could not clean up unreferenced files');
  }
}

Future<bool> _confirm(BuildContext context, AccountDeletionPreview preview,
    _Decisions decisions) {
  final l = AppLocalizations.of(context);
  final count = decisions.values.where((d) => d.deletes).length;
  return showBeeConfirm(context,
      title: l.accountDeleteWarningTitle,
      message: [
        decisions.isEmpty
            ? '${preview.source.name}\n${l.accountDeleteConfirm}'
            : l.accountDeleteSummary(
                preview.source.name, decisions.length - count, count),
        if (preview.recurring.isNotEmpty)
          l.accountDeleteRecurring(preview.recurring.length),
      ].join('\n'),
      confirmLabel: l.commonDelete,
      cancelLabel: l.commonCancel,
      danger: true);
}

class _AccountDeletionPage extends ConsumerStatefulWidget {
  const _AccountDeletionPage({required this.preview});
  final AccountDeletionPreview preview;

  @override
  ConsumerState<_AccountDeletionPage> createState() =>
      _AccountDeletionPageState();
}

class _AccountDeletionPageState extends ConsumerState<_AccountDeletionPage> {
  AccountDeletionPreview get preview => widget.preview;
  final _Decisions choices = {};
  final date = DateFormat('yyyy-MM-dd HH:mm');

  // Bulk assignment never changes an explicit choice. Ineligible transfers
  // stay pending and still require their own decision.
  Future<void> _pick([db.Transaction? row]) async {
    final l = AppLocalizations.of(context);
    final pending =
        preview.transactions.where((t) => !choices.containsKey(t.id));
    final targets = preview.accounts.values.where((account) => row == null
        ? pending.any((tx) => preview.canMove(tx, account))
        : preview.canMove(row, account));
    final choice = await showBeeSheet<AccountDeletionDecision>(context,
        title: row == null ? l.accountDeleteBulkMove : l.accountDeletePick,
        child: Builder(
            builder: (sheet) => SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (row == null) BeeSectionLabel(l.accountDeleteBulkHint),
                  if (targets.isEmpty) BeeSectionLabel(l.accountDeleteNoTarget),
                  for (final account in targets)
                    BeeMenuRow(
                        key: ValueKey('move-to-${account.id}'),
                        leading: AccountTypeIcon.forAccount(account, size: 26),
                        title: l.accountDeleteMove(account.name),
                        subtitle: account.currency,
                        selected: choices[row?.id]?.destinationId == account.id,
                        onTap: () => Navigator.pop(
                            sheet, AccountDeletionDecision.move(account.id))),
                  if (row != null)
                    BeeMenuRow(
                        key: const ValueKey('delete-with-account'),
                        leading: const Icon(Icons.delete_outline),
                        title: l.accountDeleteWith,
                        danger: true,
                        selected: choices[row.id]?.deletes == true,
                        onTap: () => Navigator.pop(
                            sheet, const AccountDeletionDecision.delete())),
                ]))));
    if (!mounted || choice == null) return;
    setState(() {
      if (row != null) {
        choices[row.id] = choice;
      } else {
        final target = preview.accounts[choice.destinationId]!;
        for (final tx in pending) {
          if (preview.canMove(tx, target)) choices[tx.id] = choice;
        }
      }
    });
  }

  Future<void> _submit() async {
    if (await _confirm(context, preview, choices) && mounted) {
      Navigator.pop(context, choices);
    }
  }

  Widget _row(
      db.Transaction tx, bool hidden, Color expenseColor, Color incomeColor) {
    final l = AppLocalizations.of(context);
    final choice = choices[tx.id];
    final target = preview.accounts[choice?.destinationId];
    final payment = preview.needsPaymentReversal(tx, choices);
    final detail = FinancialDetails.fromStorage(tx.financialDetailsJson);
    final amountColor = hidden
        ? null
        : BeeTokens.settlementColor(context,
                refund: detail.settlementKind == 'refund',
                receipt: detail.settlementKind == 'reimbursement_receipt',
                advance: tx.type == 'expense' && detail.reimbursable,
                closed: detail.reimbursementClosed) ??
            switch (tx.type) {
              'income' => incomeColor,
              'expense' => expenseColor,
              _ => null,
            };
    final kind = switch (detail.settlementKind ?? detail.debtKind ?? tx.type) {
      'borrow' => l.recordingDebtBorrow,
      'lend' => l.recordingDebtLend,
      'repay' => l.recordingDebtRepay,
      'collect' => l.recordingDebtCollect,
      'refund' => l.recordingRefund,
      'reimbursement_receipt' => l.recordingReimbursementReceipt,
      'transfer' => detail.repaymentFor(
              toCreditCard: preview.accounts[tx.toAccountId]?.type == 'credit_card')
          ? l.repaymentLabel
          : l.transferTitle,
      'income' => l.homeIncome,
      _ => l.homeExpense,
    };
    final category = preview.categories[tx.categoryId];
    final amount = hidden
        ? '••••'
        : '${getDistinctCurrencySymbol(tx.currencyCode ?? preview.source.currency)}${formatMoneyCompact(tx.amount, trimZeros: false)}';
    final lines = [
      '${date.format(tx.happenedAt.toLocal())} · ${preview.ledgers[tx.ledgerId]!.name}',
      if (tx.type == 'transfer')
        '${preview.accounts[tx.accountId]?.name ?? '—'} → ${preview.accounts[tx.toAccountId]?.name ?? '—'}',
      if (tx.note?.trim().isNotEmpty ?? false) tx.note!.trim(),
    ];
    final scheme = Theme.of(context).colorScheme;
    return BeeSurface(
        padding: EdgeInsets.zero,
        child: InkWell(
            key: ValueKey('resolve-transaction-${tx.id}'),
            borderRadius: BorderRadius.circular(22),
            onTap: () => _pick(tx),
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text(
                                category == null ? kind : '$kind · $category',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600))),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(amount,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                    color: amountColor,
                                    fontWeight: FontWeight.w600))),
                      ]),
                      const SizedBox(height: 5),
                      Text(lines.join('\n'),
                          style: TextStyle(
                              fontSize: 12, color: scheme.onSurfaceVariant)),
                      if (payment)
                        Text(l.accountDeletePayment,
                            style:
                                TextStyle(fontSize: 12, color: scheme.error)),
                      const SizedBox(height: 9),
                      Row(children: [
                        if (target != null) ...[
                          AccountTypeIcon.forAccount(target, size: 20),
                          const SizedBox(width: 7),
                        ],
                        Expanded(
                            child: Text(
                                choice == null
                                    ? l.accountDeletePick
                                    : target == null
                                        ? l.accountDeleteWith
                                        : l.accountDeleteMove(target.name),
                                style: TextStyle(
                                    fontSize: 13,
                                    color: choice?.deletes == true
                                        ? scheme.error
                                        : scheme.onSurface))),
                        const Icon(Icons.expand_more, size: 20),
                      ]),
                    ]))));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hidden = ref.watch(hideAmountsProvider);
    final incomeColor = BeeTokens.incomeColor(context, ref);
    final expenseColor = BeeTokens.expenseColor(context, ref);
    final count = preview.transactions.length;
    final pending = count - choices.length;
    final ready = pending == 0 &&
        !preview.transactions
            .any((tx) => preview.needsPaymentReversal(tx, choices));
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: l.accountDeleteReview,
          subtitle: preview.source.name,
          leading: const BackButton()),
      Expanded(
          child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              itemCount: count + 1,
              itemBuilder: (context, index) => index == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                          Text(l.accountDeleteHint),
                          if (pending > 0)
                            Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: BeeButton(
                                    key: const ValueKey('move-unresolved'),
                                    compact: true,
                                    kind: BeeButtonKind.secondary,
                                    onPressed: _pick,
                                    label: l.accountDeleteBulkMove)),
                        ])
                  : _row(preview.transactions[index - 1], hidden, expenseColor,
                      incomeColor),
              separatorBuilder: (_, __) => const SizedBox(height: 8))),
      SafeArea(
          top: false,
          minimum: const EdgeInsets.all(14),
          child: Column(children: [
            Text(l.accountDeletePending(pending, count)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                  child: BeeButton(
                      label: l.commonCancel,
                      kind: BeeButtonKind.secondary,
                      onPressed: () => Navigator.pop(context))),
              const SizedBox(width: 10),
              Expanded(
                  child: BeeButton(
                      key: const ValueKey('resolve-confirm'),
                      label: l.commonNext,
                      onPressed: ready ? _submit : null)),
            ]),
          ])),
    ]));
  }
}
