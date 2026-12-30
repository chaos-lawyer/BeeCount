import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../utils/credit_card_statement.dart';
import '../../../transaction/transaction_detail_page.dart';

class StatementAllocations extends ConsumerWidget {
  const StatementAllocations(
      {super.key,
      required this.statement,
      required this.money,
      required this.hidden});
  final CreditCardStatement statement;
  final String Function(double) money;
  final bool hidden;

  Future<void> _edit(
      BuildContext context, WidgetRef ref, StatementPayment payment) async {
    final l = AppLocalizations.of(context), form = GlobalKey<FormState>();
    final maximum = payment.maximumMinor;
    int? result;
    final action = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
                title: Text(l.creditStatementApplyAmount),
                content: SingleChildScrollView(
                    child: Form(
                        key: form,
                        child: TextFormField(
                            autofocus: true,
                            initialValue:
                                (payment.appliedMinor / 100).toStringAsFixed(2),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                                helperText: '0 – ${money(maximum / 100)}'),
                            validator: (value) {
                              final normalized =
                                  (value ?? '').trim().replaceAll(',', '.');
                              final amount = double.tryParse(normalized);
                              if (!RegExp(r'^\d+(\.\d{1,2})?$')
                                      .hasMatch(normalized) ||
                                  amount == null ||
                                  !amount.isFinite ||
                                  amount > maximum / 100) {
                                return '0 – ${money(maximum / 100)}';
                              }
                              result = (amount * 100).round();
                              return null;
                            }))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, 'reset'),
                      child: Text(l.rateResetToAuto)),
                  TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: Text(l.commonCancel)),
                  TextButton(
                      onPressed: () {
                        if (form.currentState!.validate()) {
                          Navigator.pop(dialog, 'save');
                        }
                      },
                      child: Text(l.commonSave)),
                ]));
    if (action == null || !context.mounted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ok = action == 'reset'
          ? await prefs.remove(payment.key)
          : await prefs.setInt(payment.key, result!);
      if (!ok) throw StateError('statement attribution');
      if (!context.mounted) return;
      ref.invalidate(creditCardStatementProvider(statement.accountId));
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
    final date = DateFormat.yMd(l.localeName);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Text(
              '${statement.hasActualAmount ? l.creditStatementActual : l.creditStatementIssued} ${money(statement.statementDue)} · ${l.creditStatementPaidSince} ${money(statement.paidAfterStatement)}')),
      if (statement.payments.isNotEmpty)
        ExpansionTile(
          key: PageStorageKey(
              (statement.accountId, statement.cycle.statementDate)),
          title: Text(l.creditStatementAllocation),
          children: [
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(l.creditStatementAllocationHelp,
                    style: Theme.of(context).textTheme.bodySmall)),
            for (final payment in statement.payments)
              ListTile(
                title: Text(
                    '${payment.entry.isRepayment ? l.repaymentLabel : l.homeIncome} ${money(payment.entry.amount)} · ${date.format(payment.entry.happenedAt)}'),
                subtitle: Text(
                    '${l.creditStatementApplyAmount} ${money(payment.appliedMinor / 100)}'),
                trailing: IconButton(
                    tooltip: l.creditStatementRuleModify,
                    onPressed:
                        hidden ? null : () => _edit(context, ref, payment),
                    icon: const Icon(Icons.edit_outlined)),
                onTap: payment.entry.id == null
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => TransactionDetailPage(
                            transactionId: payment.entry.id!,
                            ledgerId: payment.entry.ledgerId))),
              ),
          ],
        ),
    ]);
  }
}
