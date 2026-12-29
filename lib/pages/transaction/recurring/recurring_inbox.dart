import 'dart:async';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../cloud/recurring/cloud_recurring_rules.dart';
import '../../../data/db.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers.dart';
import '../../../providers/security_providers.dart';
import '../../../services/billing/post_processor.dart';
import '../../../services/data/recurring_occurrence.dart';
import '../../../styles/tokens.dart' show BeeTokens;
import '../../../utils/category_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_money.dart';
import '../../../utils/shared_ledger_picker_filter.dart';

/// Home shows one actionable item. The same controls are available for every
/// pending occurrence in the rule list, including other local ledgers.
class RecurringInbox extends ConsumerStatefulWidget {
  const RecurringInbox.local(this.rules, {super.key})
      : book = null,
        homeLedger = null,
        onOpen = null;
  const RecurringInbox.cloud(this.book, {super.key})
      : rules = const [],
        homeLedger = null,
        onOpen = null;
  const RecurringInbox.home(
      {super.key,
      required this.homeLedger,
      required this.onOpen,
      this.rules = const [],
      this.book});
  final List<RecurringTransaction> rules;
  final CloudRuleBook? book;
  final int? homeLedger;
  final VoidCallback? onOpen;

  @override
  ConsumerState<RecurringInbox> createState() => _RecurringInboxState();
}

class _RecurringInboxState extends ConsumerState<RecurringInbox> {
  bool _busy = false;
  bool get _home => widget.homeLedger != null;
  bool _current(RecurringOccurrence item) =>
      mounted &&
      !ref.read(isAppLockedProvider) &&
      !ref.read(showPrivacyScreenProvider) &&
      (!_home ||
          (item.ledgerId == ref.read(currentLedgerIdProvider) &&
              !ref.read(hideAmountsProvider))) &&
      (item.book == null || widget.book?.scope == item.book?.scope);

  Future<void> _resolve(RecurringOccurrence item, String action, String name,
      String currency) async {
    if (_busy || !_current(item)) return;
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    final book = item.book;
    try {
      double? amount;
      if (action == 'confirm_occurrence') {
        amount = await showDialog<double>(
            context: context,
            builder: (_) => _PaymentDialog(
                name:
                    '$name · ${DateFormat.yMd(l.localeName).format(item.date)}',
                amount: item.amount,
                currency: currency));
        if (amount == null) return;
      } else if (action == 'skip_occurrence' &&
          (item.mode != 'remind' || !item.isDue(DateTime.now()))) {
        if (await showBeeConfirm(context,
                title: l.recurringSkip,
                message: '$name\n${l.recurringSkipQuestion}',
                confirmLabel: l.recurringSkip,
                cancelLabel: l.commonCancel) !=
            true) {
          return;
        }
      }
      if (!_current(item)) return;
      final repo = ref.read(repositoryProvider);
      final ledger = await repo.getLedgerById(item.ledgerId);
      if (!_current(item) || ledger == null || !canRecordInLedger(ledger)) {
        return;
      }
      if (book != null) {
        if (book.offline ||
            (ledger.syncId ?? ledger.id.toString()) != book.ledgerKey) {
          return;
        }
        await book.change(item.cloudAction(action, amount: amount));
        if (!mounted) return;
        ref.invalidate(cloudRuleBookProvider(item.ledgerId));
        ref.invalidate(cachedCloudRuleBookProvider(item.ledgerId));
      } else {
        final applied = await repo.resolveRecurringOccurrence(
            rule: item.local!,
            scheduledDate: item.date,
            action: action,
            amount: amount);
        if (!applied) throw StateError('Occurrence changed');
      }
      if (mounted && action == 'confirm_occurrence') {
        unawaited(PostProcessor.run(ref, ledgerId: item.ledgerId));
      }
    } catch (_) {
      if (mounted) {
        if (book != null) ref.invalidate(cloudRuleBookProvider(item.ledgerId));
        showBeeToast(context, l.recurringActionFailed, tone: BeeTone.warning);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(isAppLockedProvider) ||
        ref.watch(showPrivacyScreenProvider)) {
      return const SizedBox.shrink();
    }
    final now = DateTime.now();
    final items = (widget.book != null
            ? RecurringOccurrence.forCloud(widget.book!)
            : RecurringOccurrence.forLocal(widget.rules, now))
        .where((i) =>
            (!_home || i.ledgerId == widget.homeLedger) && i.visible(now))
        .toList();
    if (items.isEmpty) return const SizedBox.shrink();
    int rank(RecurringOccurrence i) => i.posted
        ? 1
        : i.isDue(now)
            ? 0
            : 2;
    items.sort((a, b) {
      final order = rank(a).compareTo(rank(b));
      return order == 0 ? a.date.compareTo(b.date) : order;
    });
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final hidden = _home && ref.watch(hideAmountsProvider);
    final local = widget.book == null && !hidden;
    final accounts = {
      if (local)
        for (final a in ref.watch(allAccountsStreamProvider).valueOrNull ??
            const <Account>[])
          a.id: a
    };
    final categories = {
      if (local)
        for (final c
            in ref.watch(categoriesProvider).valueOrNull ?? const <Category>[])
          c.id: c
    };
    final ledgers = {
      if (local)
        for (final b
            in ref.watch(ledgersStreamProvider).valueOrNull ?? const <Ledger>[])
          b.id: b
    };
    Widget row(RecurringOccurrence item) {
      final rule = item.local;
      final category = categories[rule?.categoryId];
      final account = accounts[rule?.accountId];
      final ledger = ledgers[item.ledgerId];
      final name = item.cloud?.name ??
          (rule?.note?.trim().isNotEmpty == true
              ? rule!.note!
              : category != null
                  ? CategoryUtils.getDisplayName(category.name, context)
                  : switch (item.type) {
                      'income' => l.categoryIncome,
                      'transfer' => l.transferTitle,
                      _ => l.categoryExpense
                    });
      final currency = (item.posted ? rule?.postedNoticeCurrency : null) ??
          account?.currency ??
          item.currency ??
          ledger?.currency ??
          ref.watch(currentLedgerCurrencyProvider) ??
          'CNY';
      final due = item.isDue(now);
      final status = item.posted
          ? l.recurringPosted
          : !due
              ? l.recurringUpcoming
              : item.mode == 'confirm'
                  ? l.recurringAwaiting
                  : l.recurringDue;
      final color = switch (item.type) {
        'expense' => BeeTokens.expenseColor(context, ref),
        'income' => BeeTokens.incomeColor(context, ref),
        _ => colors.onSurface,
      };
      final showConfirm = !item.posted && due && item.mode == 'confirm';
      final dismiss = item.posted || (due && item.mode == 'remind');
      final amount =
          '${getDistinctCurrencySymbol(currency)}${formatMoneyCompact(item.amount, trimZeros: false)}';
      final date = DateFormat.yMd(l.localeName).format(item.date);
      final caption =
          [if (!_home && ledger != null) ledger.name, date, status].join(' · ');
      final blocked = !item.posted &&
          (rule?.accountId != null && (account == null || account.hidden) ||
              rule?.toAccountId != null &&
                  accounts[rule!.toAccountId]?.hidden != false);
      return Column(
          key: ValueKey(item.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                  child: Text(name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w500))),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(amount,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                          fontSize: 15,
                          color: color,
                          fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 3),
            Text(caption,
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
            if (widget.book?.offline == true)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(l.recurringOfflineAction,
                      style: TextStyle(
                          color: colors.onSurfaceVariant, fontSize: 12)))
            else
              Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!dismiss)
                      TextButton(
                          key: const ValueKey('recurring-skip'),
                          style: TextButton.styleFrom(
                              foregroundColor: colors.onSurfaceVariant),
                          onPressed: _busy
                              ? null
                              : () => _resolve(
                                  item, 'skip_occurrence', name, currency),
                          child: Text(l.recurringSkip)),
                    if (dismiss || showConfirm)
                      TextButton(
                          key: ValueKey(dismiss
                              ? 'recurring-dismiss'
                              : 'recurring-confirm'),
                          style: TextButton.styleFrom(
                              foregroundColor: colors.onPrimaryContainer,
                              backgroundColor: colors.primaryContainer,
                              minimumSize: const Size(48, 34)),
                          onPressed: _busy || (blocked && showConfirm)
                              ? null
                              : () => _resolve(
                                  item,
                                  item.posted
                                      ? 'dismiss_notice'
                                      : showConfirm
                                          ? 'confirm_occurrence'
                                          : 'skip_occurrence',
                                  name,
                                  currency),
                          child: Text(blocked && showConfirm
                              ? l.v4RecurringStatusBlocked
                              : showConfirm
                                  ? l.recurringPost
                                  : l.commonKnow)),
                  ]),
          ]);
    }

    return Padding(
        key: const ValueKey('recurring-inbox'),
        padding: _home
            ? const EdgeInsets.fromLTRB(16, 0, 16, 12)
            : const EdgeInsets.only(top: 12),
        child: BeeSurface(
            borderRadius: BorderRadius.circular(16),
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                      onTap: _busy ? null : widget.onOpen,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(children: [
                            Expanded(
                                child: Text(
                                    _home
                                        ? l.recurringTransactionTitle
                                        : l.recurringReview,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600))),
                            Text('${items.length}',
                                style:
                                    TextStyle(color: colors.onSurfaceVariant)),
                            if (_home)
                              const BeeLineIcon('ChevronRight', size: 16),
                          ]))),
                  if (!hidden)
                    for (final item
                        in items.take(_home ? 1 : items.length)) ...[
                      const BeeDivider(),
                      const SizedBox(height: 10),
                      row(item)
                    ],
                ])));
  }
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog(
      {required this.name, required this.currency, required this.amount});
  final String name, currency;
  final double amount;
  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late final _amount = TextEditingController(text: widget.amount.toString());
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final amount = double.tryParse(_amount.text.trim());
    return AlertDialog(
        title: Text(l.recurringPost),
        scrollable: true,
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.name),
              const SizedBox(height: 12),
              TextField(
                  key: const ValueKey('recurring-amount-once'),
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: l.recurringOnceAmount,
                      suffixText: widget.currency),
                  onChanged: (_) => setState(() {})),
              const SizedBox(height: 10),
              Text(l.recurringAmountHint,
                  style: Theme.of(context).textTheme.bodySmall),
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l.commonCancel)),
          FilledButton(
              onPressed: amount != null && amount.isFinite && amount > 0
                  ? () => Navigator.pop(context, amount)
                  : null,
              child: Text(l.recurringPost)),
        ]);
  }
}
