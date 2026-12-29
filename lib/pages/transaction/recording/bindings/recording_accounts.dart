import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/db.dart';
import '../../../../data/repositories/local/local_repository.dart';
import '../../../../providers.dart';
import '../../../../utils/account_type_utils.dart';
import '../../../../utils/shared_ledger_picker_filter.dart';
import 'transfer_inline_accounts.dart';

typedef RecordingAccountQuery = ({
  int ledgerId,
  String kind,
  int categoryId,
  String? categorySyncId,
  Object draft,
});

/// Use insertion order so a transaction entered for yesterday is still the
/// last one entered. Snapshot per draft, without reading balances or notes.
final recordingCategoryAccountProvider = FutureProvider.autoDispose
    .family<int?, RecordingAccountQuery>((ref, query) async {
  final repo = ref.watch(repositoryProvider);
  if (repo is! LocalRepository ||
      (query.kind != 'expense' && query.kind != 'income')) {
    return null;
  }
  final shared = query.categoryId < 0;
  if (shared && (query.categorySyncId ?? '').isEmpty) return null;
  final (accounts, ledger) = await (
    ref.watch(transferInlineAccountsProvider((
      ledgerId: query.ledgerId,
      fromPin: null,
      toPin: null,
    )).future),
    ref.watch(ledgerByIdProvider(query.ledgerId).future)
  ).wait;
  if (ledger == null ||
      !canRecordInLedger(ledger) ||
      (ledger.isShared && ledger.myRole != 'owner') != shared) {
    return null;
  }
  final db = repo.db;
  final t = db.transactions;
  final last = await (db.selectOnly(t)
        ..addColumns([t.accountId, t.accountSyncIdOverride, t.currencyCode])
        ..where(t.ledgerId.equals(query.ledgerId) &
            t.type.equals(query.kind) &
            (shared
                ? t.categorySyncIdOverride.equals(query.categorySyncId!)
                : t.categoryId.equals(query.categoryId) &
                    t.categorySyncIdOverride.isNull()))
        ..orderBy([OrderingTerm.desc(t.id)])
        ..limit(1))
      .getSingleOrNull();
  if (last == null) return null;
  final currency = ledger.currency.toUpperCase();
  if ((last.read(t.currencyCode) ?? currency).toUpperCase() != currency) {
    return null;
  }
  final id = last.read(t.accountId);
  final syncId = last.read(t.accountSyncIdOverride);
  if (shared ? (syncId ?? '').isEmpty : (id == null || syncId != null)) {
    return null;
  }
  for (final account in accounts) {
    if (!account.hidden &&
        account.currency.toUpperCase() == currency &&
        (shared
            ? account.id < 0 && account.syncId == syncId
            : account.id == id)) {
      return account.id;
    }
  }
  return null;
});

/// Keep a stable order during a run of swipes. The picker may pin a recently
/// chosen account to the top when it opens, but a swipe must stay reversible.
List<Account> recordingSwipeAccounts(List<Account> accounts, String currency) {
  final groups = <AccountGroup, List<Account>>{};
  for (final account in accounts) {
    if (account.hidden ||
        account.currency.toUpperCase() != currency.toUpperCase()) {
      continue;
    }
    (groups[getAccountGroup(account.type)] ??= []).add(account);
  }
  return [for (final group in AccountGroup.values) ...?groups[group]];
}
