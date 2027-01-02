import 'dart:convert';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/db.dart';
import '../../../data/repositories/local/local_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/financial_amounts.dart';
import '../../../providers/account_groups_provider.dart';
import '../../../providers/sync_providers.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../shared/selectors/account_selector.dart';
import '../recording/bindings/recording_input_sheets.dart';

/// Refunds apply only against prior refunds. Reimbursement covers the
/// outstanding advance after both refunds and earlier receipts.
int settlementSuggestion(Transaction original, List<Transaction> receipts,
    {required bool refund}) {
  final details = FinancialDetails.fromStorage(original.financialDetailsJson);
  if (!refund && details.reimbursementClosed) return 0;
  final received = receipts.where((row) {
    if (row.type != 'income') return false;
    final kind =
        FinancialDetails.fromStorage(row.financialDetailsJson).settlementKind;
    return kind == 'refund' || (!refund && kind == 'reimbursement_receipt');
  }).fold<int>(0, (sum, row) => sum + (row.amount.abs() * 100).round());
  return settleAmount((original.amount * 100).round(), received).remaining;
}

/// Only a genuinely empty field accepts the suggested amount. In particular,
/// a typed zero, a decimal separator alone or excess precision is invalid.
int settlementInputMinor(String input, int suggestion) {
  if (input.isEmpty) {
    return suggestion > 0 && suggestion <= 999999999999 ? suggestion : 0;
  }
  final match =
      RegExp(r'^(\d{1,10})(?:[.,](\d{1,2}))?$').firstMatch(input.trim());
  if (match == null) return 0;
  return int.parse(match[1]!) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
}

InputDecoration settlementDecoration(BuildContext context,
    {required String label, required int suggestion, required bool hidden}) {
  final hasDefault = settlementInputMinor('', suggestion) > 0;
  return InputDecoration(
    labelText: label,
    floatingLabelBehavior:
        hasDefault ? FloatingLabelBehavior.always : FloatingLabelBehavior.auto,
    hintText: !hasDefault
        ? null
        : hidden
            ? '•••'
            : (suggestion / 100).toStringAsFixed(2),
    hintStyle: TextStyle(color: Theme.of(context).hintColor),
  );
}

/// The account-group session key already identifies the server and user.
/// Never cross over to local preferences when a Cloud session isn't ready.
final reimbursementUserProvider = FutureProvider<String?>((ref) async {
  try {
    final config = await ref.watch(activeCloudConfigProvider.future);
    if (config.type == CloudBackendType.local) return 'local';
    if (config.type != CloudBackendType.beecountCloud) return null;
    return ref.watch(accountGroupSessionProvider)?.key;
  } catch (_) {
    return null;
  }
});

bool settlementAccountAvailable(
    Account account, Ledger ledger, String currency) {
  final editor = ledger.isShared && ledger.myRole != 'owner';
  return canRecordInLedger(ledger) &&
      account.currency.toUpperCase() == currency.toUpperCase() &&
      !account.hidden &&
      (editor
          ? account.id < 0 &&
              (ledger.syncId?.isNotEmpty ?? false) &&
              !account.excludeFromTotal
          : account.id > 0);
}

Future<Account?> refundAccount(LocalRepository repo, Transaction tx,
    Ledger ledger, String currency) async {
  final shared = ledger.isShared && ledger.myRole != 'owner';
  final override = tx.accountSyncIdOverride;
  if (shared &&
      ((ledger.syncId?.isEmpty ?? true) || (override?.isEmpty ?? true))) {
    return null;
  }
  final id = shared ? syntheticIdForSyncId(override!) : tx.accountId;
  if (id == null || (!shared && id <= 0)) return null;
  final account =
      await repo.db.findAccountBySyntheticId(id, ledgerSyncId: ledger.syncId);
  if (account == null ||
      (shared && account.syncId != override) ||
      !settlementAccountAvailable(account, ledger, currency)) {
    return null;
  }
  return account;
}

/// Store only a stable reference on this device. Keep single and batch
/// reimbursements in the same scope, independent of the refund account.
class ReimbursementAccountPreference {
  ReimbursementAccountPreference(this.ledger, this.currency, this.user);
  final Ledger ledger;
  final String currency;
  final String? user;

  String get _key {
    final id = ledger.syncId;
    final scope = [
      user,
      id == null || id.isEmpty ? ledger.id : id,
      currency.toUpperCase()
    ];
    return 'reimbursement.account.v1.${jsonEncode(scope)}';
  }

  Future<Account?> read(LocalRepository repo) async {
    if (user == null) return null;
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved == null || saved.isEmpty) return null;
      final editor = ledger.isShared && ledger.myRole != 'owner';
      if (editor && (ledger.syncId?.isEmpty ?? true)) return null;
      final account = editor
          ? await repo.db.findAccountBySyntheticId(syntheticIdForSyncId(saved),
              ledgerSyncId: ledger.syncId)
          : await (repo.db.select(repo.db.accounts)
                ..where((a) => a.syncId.equals(saved)))
              .getSingleOrNull();
      if (account == null ||
          account.syncId != saved ||
          !settlementAccountAvailable(account, ledger, currency)) {
        return null;
      }
      return account;
    } catch (_) {
      return null;
    }
  }

  Future<void> remember(Account account) async {
    if (user == null ||
        !settlementAccountAvailable(account, ledger, currency)) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = account.syncId;
      if (id == null || id.isEmpty) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, id);
      }
    } catch (_) {
      // Losing this optional preference must not turn a posted receipt into
      // an apparent failure that could prompt a second payment.
    }
  }
}

/// Shared recording-style date & time picker for refunds and reimbursements.
Future<DateTime?> pickSettlementDateTime(
  BuildContext context, {
  required DateTime initial,
  bool hadTime = true,
}) {
  final l = AppLocalizations.of(context);
  final now = DateTime.now();
  return showRecordingDateTimeSheet(
    context,
    original: initial,
    now: now,
    hadTime: hadTime,
    firstDate: DateTime(1900),
    lastDate: DateTime(2200),
    relativeDateLabel: (date, today) => switch (date) {
      _ when DateUtils.isSameDay(date, today) => l.calendarToday,
      _ when DateUtils.isSameDay(date, DateUtils.addDaysToDate(today, 1)) =>
        l.v4RecurringPreviewTomorrow,
      _ when DateUtils.isSameDay(date, DateUtils.addDaysToDate(today, -1)) =>
        l.commonYesterday,
      _ when DateUtils.isSameDay(date, DateUtils.addDaysToDate(today, -2)) =>
        l.recordingDayBeforeYesterday,
      _ => DateFormat.MMMd(l.localeName).format(date),
    },
  );
}

/// Shared recording-style grouped account picker sheet for refunds and
/// reimbursements (matches the bookkeeping page's Android grid / grouped sheet).
Future<({bool picked, int? id})> pickSettlementAccount(
  BuildContext context, {
  required int ledgerId,
  required String currency,
  int? selectedAccountId,
  int? leadingAccountId,
  int? pinnedAccountId,
}) async {
  const unsetSentinel = -999999999;
  final l = AppLocalizations.of(context);
  final result = await showBeeSheet<int>(
    context,
    title: l.accountSelectTitle,
    child: AccountSelector(
      ledgerId: ledgerId,
      filterCurrency: currency,
      selectedAccountId: selectedAccountId,
      leadingAccountId: leadingAccountId,
      pinnedAccountId: pinnedAccountId,
      expandedPicker: true,
      onAccountSelected: (id) =>
          Navigator.pop<int>(context, id ?? unsetSentinel),
    ),
  );
  if (result == null) return (picked: false, id: selectedAccountId);
  return (picked: true, id: result == unsetSentinel ? null : result);
}
