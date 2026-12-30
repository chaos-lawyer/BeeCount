import 'dart:async';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/db.dart' as db;
import '../../../data/repositories/local/local_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/home_transaction_preview.dart';
import '../../../providers/database_providers.dart';
import '../../../providers/recording_preferences.dart';
import '../../../providers/theme_providers.dart';
import '../../../services/billing/post_processor.dart';
import '../../../utils/category_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_money.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';
import '../../shared/selectors/account_selector.dart';
import 'settlement_defaults.dart';

typedef PendingReimbursement = ({TransactionRowData row, int remainingMinor});

String reimbursementOriginTitle(BuildContext context, TransactionRowData row) {
  final category = CategoryUtils.getDisplayName(row.category?.name, context,
      kind: row.t.type);
  final note = row.t.note?.trim();
  return note == null || note.isEmpty ? category : '$category · $note';
}

String formatPendingAmount(int cents, String currency, bool hidden) => hidden
    ? '•••'
    : '${getDistinctCurrencySymbol(currency)}${formatMoneyCompact(cents / 100, trimZeros: false)}';

/// The user's selected originals stay frozen while editing. A successful
/// receipt returns true, stale selections return false and back returns null.
class ReimbursementBatchEntry extends ConsumerStatefulWidget {
  const ReimbursementBatchEntry(
      {super.key, required this.ledger, required this.pending});

  final db.Ledger ledger;
  final List<PendingReimbursement> pending;

  @override
  ConsumerState<ReimbursementBatchEntry> createState() =>
      _ReimbursementBatchEntryState();
}

class _ReimbursementBatchEntryState
    extends ConsumerState<ReimbursementBatchEntry> {
  late final _inputs = List.filled(widget.pending.length, '');
  int _amount(int index) => settlementInputMinor(
      _inputs[index], widget.pending[index].remainingMinor);
  late final _currency =
      (widget.pending.first.row.t.currencyCode ?? widget.ledger.currency)
          .toUpperCase();
  DateTime _date = DateTime.now();
  db.Account? _account;
  int? _selectedId;
  int? _restoredId;
  bool _saving = false;
  bool _accountTouched = false;
  late final Future<ReimbursementAccountPreference> _preference;

  @override
  void initState() {
    super.initState();
    final ledger = widget.ledger;
    final currency = _currency;
    _preference = ref
        .read(reimbursementUserProvider.future)
        .then((user) => ReimbursementAccountPreference(ledger, currency, user));
    unawaited(_restoreAccount());
  }

  Future<void> _restoreAccount() async {
    final repo = ref.read(repositoryProvider);
    if (repo is! LocalRepository) return;
    final preference = await _preference;
    if (!mounted || _accountTouched) return;
    final account = await preference.read(repo);
    if (!mounted ||
        _accountTouched ||
        account == null ||
        !identical(repo, ref.read(repositoryProvider)) ||
        preference.user != ref.read(reimbursementUserProvider).asData?.value) {
      return;
    }
    setState(() {
      _account = account;
      _selectedId = account.id;
      _restoredId = account.id;
    });
  }

  Future<void> _selectAccount(int? id) async {
    _accountTouched = true;
    setState(() {
      _selectedId = id;
      _account = null;
    });
    final repo = ref.read(repositoryProvider);
    if (id == null || repo is! LocalRepository) return;
    final account = await repo.db
        .findAccountBySyntheticId(id, ledgerSyncId: widget.ledger.syncId);
    if (!mounted || id != _selectedId) return;
    setState(() => _account = account);
  }

  Future<void> _pickDate() async {
    final day = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200));
    if (!mounted || day == null) return;
    setState(
        () => _date = day.copyWith(hour: _date.hour, minute: _date.minute));
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (!mounted || time == null) return;
    setState(() => _date = _date.copyWith(
        hour: time.hour,
        minute: time.minute,
        second: 0,
        millisecond: 0,
        microsecond: 0));
  }

  Future<void> _confirm() async {
    final account = _account;
    final repo = ref.read(repositoryProvider);
    if (_saving || account == null || repo is! LocalRepository) return;
    final l = AppLocalizations.of(context);
    final entries = <ReimbursementAllocation>[
      for (final (index, entry) in widget.pending.indexed)
        (
          original: entry.row.t,
          remainingMinor: entry.remainingMinor,
          amountMinor: _amount(index)
        )
    ];
    setState(() => _saving = true);
    try {
      final available =
          await ref.read(reimbursementBatchesAvailableProvider.future);
      final preference = await _preference;
      if (!mounted) return;
      if (!available) {
        showBeeToast(context, l.reimbursementBatchUnavailable,
            tone: BeeTone.error);
        return;
      }
      if (!identical(repo, ref.read(repositoryProvider)) ||
          preference.user !=
              ref.read(reimbursementUserProvider).asData?.value) {
        throw ReimbursementBatchIssue.stale;
      }
      await repo.recordReimbursementBatch(
          ledger: widget.ledger,
          account: account,
          happenedAt: _date,
          allocations: entries);
      await preference.remember(account);
    } on ReimbursementBatchIssue catch (issue) {
      if (!mounted) return;
      final stale = issue == ReimbursementBatchIssue.stale;
      showBeeToast(
          context, stale ? l.transactionMoveChanged : l.v4AmountInvalid,
          tone: BeeTone.error);
      if (stale) Navigator.pop(context, false);
      return;
    } catch (_) {
      if (mounted) showBeeToast(context, l.commonFailed, tone: BeeTone.error);
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    unawaited(PostProcessor.run(ref, ledgerId: widget.ledger.id));
    Navigator.pop(context, true);
  }

  Widget _receipt(int index, bool hidden) {
    final entry = widget.pending[index];
    final l = AppLocalizations.of(context);
    final minor = _amount(index);
    final extra = minor - entry.remainingMinor;
    return Material(
      color: BeeCardTheme.of(context).surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(reimbursementOriginTitle(context, entry.row),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                  DateFormat.yMd(Localizations.localeOf(context).toString())
                      .format(entry.row.t.happenedAt.toLocal()),
                  style: Theme.of(context).textTheme.bodySmall),
              Text(
                  '${l.reimbursementOutstanding} ${formatPendingAmount(entry.remainingMinor, _currency, hidden)}',
                  style: Theme.of(context).textTheme.bodySmall),
              if (extra > 0)
                Text(
                    '${l.recordingExcessReceived} ${formatPendingAmount(extra, _currency, hidden)}',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Theme.of(context).colorScheme.error)),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 124,
            child: TextFormField(
              key: ValueKey('batch-amount-${entry.row.t.id}'),
              initialValue: _inputs[index],
              obscureText: hidden,
              textAlign: TextAlign.end,
              enabled: !_saving,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (value) => setState(() => _inputs[index] = value),
              decoration: settlementDecoration(
                context,
                label: l.reimbursementBatchAmount,
                suggestion: entry.remainingMinor,
                hidden: hidden,
              ).copyWith(
                isDense: true,
                errorText: minor > 0 ? null : l.v4AmountInvalid,
                errorMaxLines: 2,
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(AppLocalizations l) {
    final theme = Theme.of(context).textTheme;
    final style = TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface);
    return Material(
      color: BeeCardTheme.of(context).surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${l.reimbursementBatchAccount} · $_currency',
              style: theme.titleSmall),
          const SizedBox(height: 6),
          AccountSelector(
            ledgerId: widget.ledger.id,
            filterCurrency: _currency,
            selectedAccountId: _selectedId,
            leadingAccountId: _restoredId,
            onAccountSelected: _selectAccount,
          ),
          const SizedBox(height: 8),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(l.reimbursementBatchTime, style: theme.titleSmall),
            TextButton(
                style: style,
                onPressed: _pickDate,
                child: Text(
                    DateFormat.yMd(Localizations.localeOf(context).toString())
                        .format(_date))),
            TextButton(
                style: style,
                onPressed: _pickTime,
                child: Text(TimeOfDay.fromDateTime(_date).format(context))),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hidden = ref.watch(hideAmountsProvider);
    final l = AppLocalizations.of(context);
    final amounts = List.generate(_inputs.length, _amount);
    final valid = !amounts.contains(0);
    final total = amounts.fold<int>(0, (sum, value) => sum + value);
    return PopScope(
      canPop: !_saving,
      child: V4PageScaffold(
        body: Column(children: [
          BeePageHeader(
              title: l.reimbursementBatchEntry,
              subtitle: widget.ledger.name,
              leading: const BackButton(),
              actions: [
                BeeIconButton(
                  label: hidden ? l.v4AmountsShow : l.v4AmountsHide,
                  icon: BeeLineIcon(hidden ? 'EyeOff' : 'Eye'),
                  onPressed: () =>
                      ref.read(hideAmountsProvider.notifier).state = !hidden,
                )
              ]),
          Expanded(
            child: AbsorbPointer(
              absorbing: _saving,
              child: ListView.separated(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                itemCount: widget.pending.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, index) =>
                    index == 0 ? _header(l) : _receipt(index - 1, hidden),
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      '${l.reimbursementBatchTitle(amounts.length)} · ${l.budgetReserveTotal} ${valid ? formatPendingAmount(total, _currency, hidden) : "—"}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  BeeButton(
                    key: const ValueKey('batch-confirm'),
                    loading: _saving,
                    label: l.reimbursementBatchConfirm,
                    onPressed: _account == null || !valid ? null : _confirm,
                  ),
                ]),
          ),
        ]),
      ),
    );
  }
}
