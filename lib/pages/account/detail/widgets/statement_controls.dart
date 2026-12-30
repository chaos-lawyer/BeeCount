import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../data/credit_statement_store.dart';
import '../../../../data/db.dart' show Account;
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../utils/credit_card_statement.dart';

/// The bank total and the user's paid status never create a payment.
class StatementControls extends ConsumerWidget {
  const StatementControls({
    super.key,
    required this.account,
    required this.statement,
    required this.money,
    required this.hidden,
  });

  final Account account;
  final CreditCardStatement? statement;
  final String Function(double) money;
  final bool hidden;

  Future<CreditStatementAdjustment?> _editAmount(
      BuildContext context, String date, CreditStatementAdjustment current) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final textStyle = TextButton.styleFrom(foregroundColor: colors.onSurface);
    final form = GlobalKey<FormState>();
    final amount = current.amountMinor;
    final estimate = statement?.estimatedDue ??
        (account.initialBalance < 0 ? -account.initialBalance : 0.0);
    int? next;
    return showDialog<CreditStatementAdjustment>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(l.creditStatementActual),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$date · ${l.creditStatementEstimate} ${money(estimate)}'),
                const SizedBox(height: 8),
                Text(l.creditStatementAmountHelp),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('credit-statement-amount'),
                  autofocus: true,
                  initialValue: amount == null
                      ? null
                      : '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, "0")}',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      prefixText: '${account.currency} ',
                      hintText: estimate.toStringAsFixed(2),
                      errorMaxLines: 3),
                  validator: (value) {
                    next = CreditStatementStore.parseMinor(value);
                    return next == null ? l.creditStatementInvalidAmount : null;
                  },
                ),
                const SizedBox(height: 12),
                Text(l.creditStatementAdjustmentScope,
                    style: Theme.of(dialog).textTheme.bodySmall),
                if (current.confirmedPaid) Text(l.creditStatementConfirmedPaid),
              ],
            ),
          ),
        ),
        actions: [
          if (amount != null)
            TextButton(
              style: textStyle,
              onPressed: () => Navigator.pop(dialog,
                  (amountMinor: null, confirmedPaid: current.confirmedPaid)),
              child: Text(l.creditStatementResetActual),
            ),
          TextButton(
              style: textStyle,
              onPressed: () => Navigator.pop(dialog),
              child: Text(l.commonCancel)),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialog,
                    (amountMinor: next, confirmedPaid: current.confirmedPaid));
              }
            },
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
  }

  Future<void> _change(BuildContext context, WidgetRef ref,
      {required bool payment}) async {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final current = statement?.adjustment ?? noStatementAdjustment;
    final clock = ref.read(creditCardStatementClockProvider);
    final rule =
        statement?.rule ?? await CreditCardBillingRuleStore.load(account.id);
    DateTime statementDate() => resolveLatestCreditBillingCycle(
            billingDay: account.billingDay!, rule: rule, now: clock())
        .statementDate;
    final date = statement?.cycle.statementDate ?? statementDate();
    try {
      final store = await CreditStatementStore.open();
      if (!context.mounted || ref.read(hideAmountsProvider)) return;
      final dateLabel = DateFormat.yMd(l.localeName).format(date);
      final CreditStatementAdjustment? next;
      if (!payment) {
        next = await _editAmount(context, dateLabel, current);
      } else {
        if (!current.confirmedPaid) {
          final ok = await showDialog<bool>(
              context: context,
              builder: (dialog) => AlertDialog(
                    backgroundColor: colors.surface,
                    title: Text(l.creditStatementConfirmPaid),
                    content: SingleChildScrollView(
                      child: Text(
                          '${account.name} · $dateLabel\n\n${l.creditStatementPaidHelp}\n\n${l.creditStatementAdjustmentScope}'),
                    ),
                    actions: [
                      TextButton(
                          style: TextButton.styleFrom(
                              foregroundColor: colors.onSurface),
                          onPressed: () => Navigator.pop(dialog),
                          child: Text(l.commonCancel)),
                      FilledButton(
                          onPressed: () => Navigator.pop(dialog, true),
                          child: Text(l.creditStatementConfirmPaid)),
                    ],
                  ));
          if (ok != true) return;
        }
        next = (
          amountMinor: current.amountMinor,
          confirmedPaid: !current.confirmedPaid
        );
      }
      if (next == null || next == current || !context.mounted) return;
      final provider = creditCardStatementProvider(account.id);
      if (ref.read(hideAmountsProvider) ||
          date != statementDate() ||
          !identical(ref.read(provider).valueOrNull, statement) ||
          rule != await CreditCardBillingRuleStore.load(account.id) ||
          !await store.save(account, date, rule,
              expected: current, next: next)) {
        throw StateError('Statement changed');
      }
      if (!context.mounted) return;
      ref.invalidate(provider);
      ref.invalidate(allCreditCardStatementsProvider);
      ref.read(statsRefreshProvider.notifier).state++;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.commonError)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final style = TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface);
    final confirmed = statement?.confirmedPaid ?? false;
    final actual = statement?.hasActualAmount ?? false;
    final canConfirm =
        statement == null ? account.initialBalance < 0 : !statement!.isPaidOff;
    return Wrap(
      alignment: WrapAlignment.spaceEvenly,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          style: style,
          key: const ValueKey('credit-statement-edit'),
          onPressed:
              hidden ? null : () => _change(context, ref, payment: false),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(
              actual ? l.creditStatementActual : l.creditStatementEditActual),
        ),
        if (confirmed || canConfirm)
          TextButton.icon(
            style: style,
            key: const ValueKey('credit-statement-confirm'),
            onPressed:
                hidden ? null : () => _change(context, ref, payment: true),
            icon: Icon(confirmed ? Icons.undo : Icons.check_circle_outline,
                size: 18),
            label: Text(confirmed
                ? l.creditStatementUndoPaid
                : l.creditStatementConfirmPaid),
          ),
      ],
    );
  }
}
