import 'dart:async';

import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/db.dart' as db;
import '../../../data/repositories/local/local_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/home_transaction_preview.dart';
import '../../../models/reimbursement_activity.dart';
import '../../../models/reimbursement_batch.dart';
import '../../../providers/database_providers.dart';
import '../../../providers/recording_preferences.dart';
import '../../../providers/theme_providers.dart';
import '../../../services/billing/post_processor.dart';
import '../../../utils/account_type_utils.dart';
import '../../../utils/category_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_money.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';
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

Future<bool> editReimbursementBatch(
  BuildContext context, {
  required db.Ledger ledger,
  required ReimbursementActivity activity,
  required ReimbursementBatch batch,
}) async {
  final l = AppLocalizations.of(context);
  final entries = activity.batchEntries(batch);
  if (entries.isEmpty) {
    showBeeToast(context, l.transactionMoveChanged, tone: BeeTone.error);
    return false;
  }
  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
    builder: (_) => ReimbursementBatchEntry.edit(
        ledger: ledger, batch: batch, entries: entries),
  ));
  if (context.mounted && saved == true) {
    showBeeToast(context, l.commonSaved, tone: BeeTone.success);
  }
  return saved == true;
}

/// The user's selected originals stay frozen while editing. A successful
/// receipt returns true, stale selections return false and back returns null.
class ReimbursementBatchEntry extends ConsumerStatefulWidget {
  const ReimbursementBatchEntry(
      {super.key, required this.ledger, required this.pending})
      : originalBatch = null;

  ReimbursementBatchEntry.edit({
    super.key,
    required this.ledger,
    required ReimbursementBatch batch,
    required List<ReimbursementEditEntry> entries,
  })  : originalBatch = batch,
        pending = [
          for (final entry in entries)
            (row: entry.row, remainingMinor: entry.remainingMinor)
        ];

  final ReimbursementBatch? originalBatch;

  final db.Ledger ledger;
  final List<PendingReimbursement> pending;

  @override
  ConsumerState<ReimbursementBatchEntry> createState() =>
      _ReimbursementBatchEntryState();
}

class _ReimbursementBatchEntryState
    extends ConsumerState<ReimbursementBatchEntry> {
  bool get _editing => widget.originalBatch != null;
  late final _initialAmounts = [
    for (final receipt
        in widget.originalBatch?.receipts ?? const <db.Transaction>[])
      (receipt.amount * 100).round()
  ];
  late final _inputs = _editing
      ? [
          for (final amount in _initialAmounts)
            (amount / 100).toStringAsFixed(2)
        ]
      : List.filled(widget.pending.length, '');
  int _amount(int index) => settlementInputMinor(
      _inputs[index], _editing ? 0 : widget.pending[index].remainingMinor);
  late final _currency =
      (widget.pending.first.row.t.currencyCode ?? widget.ledger.currency)
          .toUpperCase();
  DateTime _date = DateTime.now();
  bool _mixedTimes = false;
  bool _keepTimes = false;
  bool get _timeChanged =>
      _editing &&
      !_keepTimes &&
      (_mixedTimes ||
          !_date.isAtSameMomentAs(
              widget.originalBatch!.receipts.first.happenedAt));
  bool get _accountChanged =>
      _editing && _selectedId != null && _selectedId != _restoredId;
  bool get _inferred => _editing && widget.originalBatch!.batchId == null;
  late final _noteController = TextEditingController();
  String _initialNote = '';
  bool _noteTouched = false;
  bool get _noteChanged =>
      _editing && _noteTouched && _noteController.text.trim() != _initialNote;
  db.Account? _account;
  int? _selectedId;
  int? _restoredId;
  bool _saving = false;
  bool _accountTouched = false;
  late final Future<ReimbursementAccountPreference> _preference;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final ledger = widget.ledger;
    final currency = _currency;
    _preference = ref
        .read(reimbursementUserProvider.future)
        .then((user) => ReimbursementAccountPreference(ledger, currency, user));
    final batch = widget.originalBatch;
    if (batch == null) {
      unawaited(_restoreAccount());
      return;
    }
    // An edit must never inherit the last account picked for a new receipt.
    final first = batch.receipts.first;
    _date = first.happenedAt.toLocal();
    _mixedTimes =
        batch.receipts.any((r) => !r.happenedAt.isAtSameMomentAs(_date));
    _keepTimes = _mixedTimes;
    final sharedNote = first.note?.trim() ?? '';
    if (batch.receipts.every((r) => (r.note?.trim() ?? '') == sharedNote)) {
      _initialNote = sharedNote;
      _noteController.text = sharedNote;
    }
    if (batch.receipts.every((r) =>
        r.accountId == first.accountId &&
        r.accountSyncIdOverride == first.accountSyncIdOverride)) {
      final shared = first.accountSyncIdOverride;
      _restoredId = shared != null && shared.isNotEmpty
          ? syntheticIdForSyncId(shared)
          : first.accountId;
      _selectedId = _restoredId;
      if (_restoredId != null) {
        unawaited(_loadAccount(_restoredId!));
      }
    }
  }

  Future<void> _loadAccount(int id) async {
    final repo = ref.read(repositoryProvider);
    if (repo is! LocalRepository) return;
    final account = await repo.db
        .findAccountBySyntheticId(id, ledgerSyncId: widget.ledger.syncId);
    if (!mounted || id != _selectedId) return;
    setState(() => _account = account);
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
      _selectedId = _editing && id == null ? _restoredId : id;
      _account = null;
    });
    final repo = ref.read(repositoryProvider);
    if (id == null || repo is! LocalRepository) return;
    final account = await repo.db
        .findAccountBySyntheticId(id, ledgerSyncId: widget.ledger.syncId);
    if (!mounted || id != _selectedId) return;
    setState(() => _account = account);
  }

  Future<void> _pickAccount() async {
    final res = await pickSettlementAccount(
      context,
      ledgerId: widget.ledger.id,
      currency: _currency,
      selectedAccountId: _selectedId,
      leadingAccountId: _restoredId,
      pinnedAccountId: _editing ? _restoredId : null,
    );
    if (!res.picked || !mounted) return;
    await _selectAccount(res.id);
  }

  Future<void> _pickDateTime() async {
    final picked = await pickSettlementDateTime(
      context,
      initial: _date,
      hadTime: _keepTimes || _date.hour != 0 || _date.minute != 0,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _date = picked;
      _keepTimes = false;
    });
  }

  Future<void> _confirm() async {
    final account = _account;
    final repo = ref.read(repositoryProvider);
    if (_saving ||
        (!_editing || _accountChanged) && account == null ||
        repo is! LocalRepository) {
      return;
    }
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
      final batch = widget.originalBatch;
      final note = _noteController.text.trim();
      if (batch != null) {
        await repo.updateReimbursementBatch(
            ledger: widget.ledger,
            batch: batch,
            account: _accountChanged ? account : null,
            happenedAt: _timeChanged ? _date : null,
            note: note,
            updateNote: _noteChanged,
            allocations: entries);
      } else {
        await repo.recordReimbursementBatch(
            ledger: widget.ledger,
            account: account!,
            happenedAt: _date,
            note: note.isEmpty ? null : note,
            allocations: entries);
        await preference.remember(account);
      }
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
                  '${_editing ? l.reimbursementBatchDue : l.reimbursementOutstanding} ${formatPendingAmount(entry.remainingMinor, _currency, hidden)}',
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
                suggestion: _editing ? 0 : entry.remainingMinor,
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
    final locale = Localizations.localeOf(context).toString();
    final hasTime = _date.hour != 0 || _date.minute != 0;
    final dateTimeLabel = hasTime
        ? '${DateFormat.yMd(locale).format(_date)} ${DateFormat.Hm(locale).format(_date)}'
        : DateFormat.yMd(locale).format(_date);
    return Material(
      color: BeeCardTheme.of(context).surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_inferred)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(l.reimbursementBatchInferred, style: theme.bodySmall),
            ),
          Text('${l.reimbursementBatchAccount} · $_currency',
              style: theme.titleSmall),
          const SizedBox(height: 8),
          RecordingAccountControl(
            key: const ValueKey('batch-account'),
            pill: true,
            label: _account?.name ??
                (_editing && _selectedId == null
                    ? l.reimbursementBatchKeepAccounts
                    : l.accountNone),
            icon: _account == null
                ? null
                : AccountTypeIcon.forAccount(_account!, size: 18),
            onTap: _pickAccount,
          ),
          const SizedBox(height: 10),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(l.reimbursementBatchTime, style: theme.titleSmall),
            if (_keepTimes) ...[
              Text(' · ${l.reimbursementBatchKeepTimes}',
                  style: theme.bodySmall),
              TextButton(
                  key: const ValueKey('batch-date'),
                  onPressed: _pickDateTime,
                  child: Text(l.commonEdit)),
            ] else ...[
              TextButton.icon(
                  key: const ValueKey('batch-date'),
                  style: style,
                  icon: const Icon(Icons.schedule, size: 16),
                  onPressed: _pickDateTime,
                  label: Text(dateTimeLabel)),
              if (_mixedTimes)
                TextButton(
                    onPressed: () => setState(() => _keepTimes = true),
                    child: Text(l.reimbursementBatchKeepTimes)),
            ],
          ]),
          const SizedBox(height: 6),
          TextField(
            key: const ValueKey('batch-note'),
            controller: _noteController,
            enabled: !_saving,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: l.importFieldNote,
              hintText: l.commonNoteHint,
              counterText: '',
              isDense: true,
            ),
            onChanged: (_) => setState(() => _noteTouched = true),
          ),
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
    final canSave = valid &&
        (_editing
            ? (!_accountChanged || _account != null) &&
                (_accountChanged ||
                    _timeChanged ||
                    _noteChanged ||
                    amounts.asMap().entries.any(
                        (entry) => entry.value != _initialAmounts[entry.key]))
            : _account != null);
    final total = amounts.fold<int>(0, (sum, value) => sum + value);
    return PopScope(
      canPop: !_saving,
      child: V4PageScaffold(
        body: Column(children: [
          BeePageHeader(
              title: _editing
                  ? l.reimbursementBatchEditTitle
                  : l.reimbursementBatchEntry,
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
                    label:
                        _editing ? l.commonSave : l.reimbursementBatchConfirm,
                    onPressed: canSave ? _confirm : null,
                  ),
                ]),
          ),
        ]),
      ),
    );
  }
}
