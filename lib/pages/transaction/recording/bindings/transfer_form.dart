import 'dart:io';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/db.dart';
import '../../../../providers.dart';
import '../../../../providers/transaction_gesture_preferences.dart';
import 'recording_accounts.dart';
import 'recording_save.dart';
import 'recording_category_section.dart';
import 'transfer_inline_accounts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../account/account_edit_page.dart';
import 'amount_editor_sheet.dart';
import '../../../../utils/account_type_utils.dart';
import '../../../shared/selectors/recording_account_choices.dart';

/// Account selection and the existing recording editor share one page. New
/// transfers require a same-currency pair, independent of the ledger currency.
class TransferForm extends ConsumerStatefulWidget {
  final bool initialExcludeFromStats, initialExcludeFromBudget;
  final String? initialCurrencyCode;
  final String? initialFinancialDetailsJson;
  final double? initialNativeAmount;
  final int? ledgerId;
  final Future<void> Function(int ledgerId)? onLedgerChanged;
  final VoidCallback onTransferComplete;
  final bool Function()? isCurrentMode;
  final Future<void> Function(int transactionId, double amount,
      int? fromAccountId, String? note, int ledgerId)? onTransferSaved;
  final ValueChanged<bool>? onSavingChanged;
  final int? initialFromAccountId, initialToAccountId, editingTransactionId;
  final double? initialAmount;
  final String? initialNote;
  final DateTime? initialDate;
  final List<int>? initialTagIds;
  final List<File>? initialPendingAttachments;
  final double systemKeyboardInset;
  final ({RecordingModeDraft draft, int? from, int? to})? carried;
  const TransferForm(
      {super.key,
      this.initialExcludeFromStats = false,
      this.initialExcludeFromBudget = false,
      this.initialCurrencyCode,
      this.initialFinancialDetailsJson,
      this.initialNativeAmount,
      this.ledgerId,
      this.onLedgerChanged,
      required this.onTransferComplete,
      this.isCurrentMode,
      this.onTransferSaved,
      this.onSavingChanged,
      this.initialFromAccountId,
      this.initialToAccountId,
      this.editingTransactionId,
      this.initialAmount,
      this.initialNote,
      this.initialDate,
      this.initialTagIds,
      this.initialPendingAttachments,
      this.systemKeyboardInset = 0,
      this.carried});
  @override
  ConsumerState<TransferForm> createState() => TransferFormState();
}

class TransferFormState extends ConsumerState<TransferForm> {
  int? _fromAccountId, _toAccountId, _retryTransactionId;
  String? _switchedCurrency;
  late final int _initialLedgerId;
  int get _ledgerId => widget.ledgerId ?? _initialLedgerId;
  late DateTime _initialDate;
  GlobalKey<AmountEditorSheetState> _editorKey =
      GlobalKey<AmountEditorSheetState>();
  bool _saving = false, _reset = false;
  bool get hasPendingSave => _retryTransactionId != null;
  AmountEditorSheetState? get amountEditor => _editorKey.currentState;

  // Revalidate both sides against the target ledger before exposing it. A
  // hidden account pinned to the original form must not leak into a new scope.
  bool retainEligibleAccounts(List<Account> accounts, {String? currency}) {
    final ids = {
      for (final account in accounts)
        if (currency == null || account.currency.toUpperCase() == currency)
          account.id,
    };
    final clearFrom = _fromAccountId != null && !ids.contains(_fromAccountId);
    final clearTo = _toAccountId != null && !ids.contains(_toAccountId);
    setState(() {
      // The target account lookup can briefly have no data. Keep the
      // transaction currency stable so this frame cannot erase a custom rate.
      _switchedCurrency = currency ?? amountEditor?.widget.fixedCurrencyCode;
      if (clearFrom) _fromAccountId = null;
      if (clearTo) _toAccountId = null;
    });
    return clearFrom || clearTo;
  }

  bool get _accountsChanged =>
      _fromAccountId != widget.initialFromAccountId ||
      _toAccountId != widget.initialToAccountId;
  ({RecordingModeDraft draft, int? from, int? to})? get modeDraft {
    final editor = _editorKey.currentState;
    if (editor == null) return widget.carried;
    if (!editor.hasContentToDiscard &&
        _fromAccountId == null &&
        _toAccountId == null) {
      return null;
    }
    return (draft: editor.modeDraft, from: _fromAccountId, to: _toAccountId);
  }

  bool get _originalPair =>
      !_reset &&
      widget.editingTransactionId != null &&
      _fromAccountId == widget.initialFromAccountId &&
      _toAccountId == widget.initialToAccountId;
  @override
  void initState() {
    super.initState();
    _initialLedgerId = ref.read(currentLedgerIdProvider);
    _initialDate = widget.initialDate ?? DateTime.now();
    final carried = widget.carried;
    _fromAccountId =
        carried == null ? widget.initialFromAccountId : carried.from;
    _toAccountId = carried == null ? widget.initialToAccountId : carried.to;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final currentBase = ref.watch(currentLedgerCurrencyProvider);
    final base = widget.ledgerId == null
        ? currentBase
        : amountEditor?.ledgerCurrency ?? currentBase;
    ref.watch(hideAmountsProvider);
    final query = (
      ledgerId: _ledgerId,
      fromPin: _reset ? null : widget.initialFromAccountId,
      toPin: _reset ? null : widget.initialToAccountId
    );
    final available = ref.watch(transferInlineAccountsProvider(query));
    // Keep the amount, note, attachments and keypad mounted through the
    // account lookup (including a retry). Only the account panel changes.
    final all = available.valueOrNull ?? const <Account>[];
    final loading = available.isLoading && !available.hasValue;
    final pins = {
      if (query.fromPin != null) query.fromPin!,
      if (query.toPin != null) query.toPin!
    };
    final accounts = all
        .where((account) => isTransferInlineAccountEligible(account,
            pinnedIds: pins, editing: widget.editingTransactionId != null))
        .toList();
    Account? account(int? id) {
      for (final item in accounts) {
        if (item.id == id) return item;
      }
      return null;
    }

    final from = account(_fromAccountId), to = account(_toAccountId);
    final validPair = !available.hasError &&
        from != null &&
        to != null &&
        from.id != to.id &&
        (from.currency.toUpperCase() == to.currency.toUpperCase() ||
            _originalPair);
    final currency = _originalPair
        ? (widget.initialCurrencyCode ?? from?.currency ?? base)
        : (from?.currency ??
            to?.currency ??
            _switchedCurrency ??
            widget.carried?.draft.currency ??
            // Don't briefly switch to the ledger currency and discard an
            // explicit rate while the pinned foreign accounts are loading.
            (!available.hasValue && !_reset
                ? widget.initialCurrencyCode
                : null) ??
            base);
    final canSwap = (from != null || to != null) &&
        (from == null ||
            to == null ||
            from.currency.toUpperCase() == to.currency.toUpperCase());
    // Keep a historical cross-currency pair intact until an explicit pick.
    final layout = ref.watch(recordingAccountLayoutProvider);
    final swipeDistance = ref.watch(verticalSwipeDistanceProvider);
    final swipeAccounts = useRecordingAccountGrid(context) &&
            !_saving &&
            !hasPendingSave &&
            !available.isLoading &&
            !(_originalPair && !canSwap)
        ? recordingSwipeAccounts(accounts, currency, layout)
        : const <Account>[];

    Widget wrapAccount(bool isFrom, Widget row) {
      final selected = isFrom ? _fromAccountId : _toAccountId;
      final other = isFrom ? _toAccountId : _fromAccountId;
      final choices = swipeAccounts.where((item) => item.id != other).toList();
      if (!useRecordingAccountGrid(context)) return row;
      return BeeVerticalStepper(
        value: selected,
        threshold: swipeDistance,
        enabled: choices.any((item) => item.id != selected),
        hint: l.recordingSwipeAccount,
        onStep: (step) {
          // Both rows can receive a swipe before the next frame. Ignore a
          // stale choice list after the other side has already changed.
          if (_saving ||
              hasPendingSave ||
              other != (isFrom ? _toAccountId : _fromAccountId) ||
              widget.isCurrentMode?.call() == false) {
            return;
          }
          final current = choices.indexWhere((item) => item.id == selected);
          final index = current == -1
              ? (step > 0 ? 0 : choices.length - 1)
              : (current + step) % choices.length;
          setState(() {
            if (isFrom) {
              _fromAccountId = choices[index].id;
            } else {
              _toAccountId = choices[index].id;
            }
          });
          HapticFeedback.selectionClick();
        },
        child: row,
      );
    }

    Future<void> select(bool isFrom) async {
      if (_saving) return;
      FocusManager.instance.primaryFocus?.unfocus();
      final candidates = isFrom
          ? accounts
          : accounts
              .where((item) =>
                  item.id != _fromAccountId &&
                  (from == null ||
                      item.currency.toUpperCase() ==
                          from.currency.toUpperCase() ||
                      (_originalPair && item.id == widget.initialToAccountId)))
              .toList();
      final localIds = candidates
          .where((item) => item.id >= 0)
          .map((item) => item.id)
          .toList();
      final balances = localIds.isEmpty
          ? const <int, double>{}
          : await ref
              .read(repositoryProvider)
              .getAccountBalancesBatch(accountIds: localIds);
      if (!mounted || !context.mounted) return;
      final hideAmounts = ref.read(hideAmountsProvider);
      final choices = recordingAccountChoices(
        context,
        recordingAccountGroups(layout, candidates),
        balances: balances,
        hideAmounts: hideAmounts,
        transfer: true,
      );

      final selected = await showBeeSheet<String>(context,
          title: isFrom ? l.transferFromAccount : l.transferToAccount,
          child: BeeAccountPicker(
              grid: useRecordingAccountGrid(context),
              currency: from?.currency ?? base,
              filterByCurrency: false,
              allowUnset: false,
              unsetLabel: l.transferSelectAccount,
              accounts: choices,
              selected: '${isFrom ? _fromAccountId : _toAccountId}',
              searchLabel: l.transferSelectAccount,
              emptyLabel: l.widgetNoAccounts,
              onSelected: (id) => Navigator.pop(context, id)));
      if (selected == null || !mounted) return;
      final id = int.parse(selected);
      setState(() {
        if (isFrom) {
          _fromAccountId = id;
          final newFrom = account(id), oldTo = account(_toAccountId);
          if (_toAccountId == id ||
              (!_originalPair &&
                  newFrom != null &&
                  oldTo != null &&
                  newFrom.currency.toUpperCase() !=
                      oldTo.currency.toUpperCase())) {
            _toAccountId = null;
          }
        } else {
          _toAccountId = id;
        }
      });
    }

    Future<void> addAccount() async {
      if (_saving) return;
      FocusManager.instance.primaryFocus?.unfocus();
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => AccountEditPage(ledgerId: _ledgerId)));
      if (mounted) ref.invalidate(transferInlineAccountsProvider(query));
    }

    final hasEligiblePair = validPair ||
        accounts.map((item) => item.currency.toUpperCase()).toSet().length <
            accounts.length;
    final addAccountButton = BeeButton(
        key: const ValueKey('transfer-add-account'),
        label: l.accountAddButton,
        kind: BeeButtonKind.secondary,
        compact: true,
        onPressed: addAccount);
    return AmountEditorSheet(
      key: _editorKey,
      cardLayout: true,
      systemKeyboardInset: widget.systemKeyboardInset,
      categorySection: loading
          ? const Padding(
              padding: EdgeInsets.all(24), child: RecordingDelayedProgress())
          : available.hasError
              ? Center(
                  child: TextButton(
                      onPressed: () =>
                          ref.invalidate(transferInlineAccountsProvider(query)),
                      child: Text(l.v4RecordingRetry)))
              : accounts.isEmpty
                  ? BeeMenuRow(
                      key: const ValueKey('transfer-empty-accounts'),
                      title: l.widgetNoAccounts,
                      leading: const BeeLineIcon('Wallet', size: 24),
                      trailing: addAccountButton)
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      BeeTransferAccountPair(
                          wrapAccount: wrapAccount,
                          fromLabel: l.transferFromAccount,
                          toLabel: l.transferToAccount,
                          fromName: from?.name ?? l.transferSelectAccount,
                          toName: to?.name ?? l.transferSelectAccount,
                          fromDetail: from?.hidden == true
                              ? l.accountHiddenTag
                              : from?.currency,
                          toDetail: to?.hidden == true
                              ? l.accountHiddenTag
                              : to?.currency,
                          fromIcon: from == null
                              ? null
                              : AccountTypeIcon.forAccount(from, size: 24),
                          toIcon: to == null
                              ? null
                              : AccountTypeIcon.forAccount(to, size: 24),
                          swapLabel: l.transferSwapAccounts,
                          onSwap: canSwap && !_saving
                              ? () => setState(() {
                                    final previousFrom = _fromAccountId;
                                    _fromAccountId = _toAccountId;
                                    _toAccountId = previousFrom;
                                  })
                              : null,
                          onFrom: () => select(true),
                          onTo: () => select(false)),
                      if (!hasEligiblePair)
                        Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                            child: addAccountButton),
                    ]),
      categoryName: l.transferTitle,
      canSubmit: validPair,
      blockedSubmitLabel: loading || available.hasError
          ? l.commonSave
          : l.transferSelectAccount,
      externalDraftChanged: _accountsChanged,
      carriedDraft: _reset ? null : widget.carried?.draft,
      initialDate: _initialDate,
      initialAmount: _reset ? null : widget.initialAmount,
      initialNote: _reset ? null : widget.initialNote,
      initialTagIds: _reset ? null : widget.initialTagIds,
      initialPendingAttachments:
          _reset ? null : widget.initialPendingAttachments,
      showAccountPicker: false,
      ledgerId: _ledgerId,
      onLedgerChanged: hasPendingSave ? null : widget.onLedgerChanged,
      editingTransactionId: widget.editingTransactionId,
      transactionKind: 'transfer',
      // Keep the chosen ID stable while the local account list refreshes.
      transferTarget: _toAccountId == null
          ? null
          : (
              id: _toAccountId!,
              toCreditCard: to == null ? null : to.type == 'credit_card'
            ),
      initialExcludeFromStats: widget.initialExcludeFromStats,
      initialExcludeFromBudget: widget.initialExcludeFromBudget,
      initialCurrencyCode: _reset ? null : widget.initialCurrencyCode,
      initialNativeAmount: _reset ? null : widget.initialNativeAmount,
      initialFinancialDetailsJson:
          _reset ? null : widget.initialFinancialDetailsJson,
      fixedCurrencyCode: currency,
      onSubmit: (result) async {
        // A swipe or swap may have changed the target before this frame
        // rebuilt the editor and reset its previous repayment choice.
        if (_saving ||
            !validPair ||
            from.id != _fromAccountId ||
            to.id != _toAccountId ||
            widget.isCurrentMode?.call() == false) {
          return;
        }
        final fromId = _fromAccountId!, toId = _toAccountId!;
        setState(() => _saving = true);
        widget.onSavingChanged?.call(true);
        try {
          int? createdTxId;
          await persistTransferDraft(ref,
              ledgerId: _ledgerId,
              fromAccountId: fromId,
              toAccountId: toId,
              result: result,
              editingId: widget.editingTransactionId ?? _retryTransactionId,
              onCreated: (id) {
            _retryTransactionId = id;
            createdTxId = id;
          }, pinnedAccountIds: pins);
          final savedId =
              widget.editingTransactionId ?? createdTxId ?? _retryTransactionId;
          if (savedId != null && widget.onTransferSaved != null) {
            await widget.onTransferSaved!(
              savedId,
              result.amount,
              fromId,
              result.note,
              _ledgerId,
            );
          }
          _retryTransactionId = null;
          recordingSaveFeedback();
          if (!mounted || !context.mounted) return;
          showBeeToast(
              context,
              widget.editingTransactionId == null
                  ? l.transferCreateSuccess
                  : l.transferUpdateSuccess,
              tone: BeeTone.success);
          widget.onTransferComplete();
          if (mounted &&
              widget.editingTransactionId == null &&
              ModalRoute.of(context)?.isCurrent != false) {
            setState(() {
              _reset = true;
              _switchedCurrency = null;
              _fromAccountId = null;
              _toAccountId = null;
              _initialDate = DateTime.now();
              _editorKey = GlobalKey<AmountEditorSheetState>();
            });
          }
        } finally {
          if (mounted) {
            setState(() => _saving = false);
            widget.onSavingChanged?.call(false);
          }
        }
      },
    );
  }
}
