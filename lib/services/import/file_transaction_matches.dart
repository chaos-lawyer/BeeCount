part of '../data_import_service.dart';

typedef _FileDetails = ({
  DateTime day,
  String type,
  double amount,
  String currency,
  int? category,
  int? account,
  int? destination,
  String note,
  String relations,
});

// Tag order is not significant. Preserve attachment names and multiplicity,
// even when a name contains punctuation used as a separator in the file.
String _relations(Iterable<String>? tags, Iterable<String>? files) =>
    jsonEncode([
      (tags ?? const <String>[]).toSet().toList()..sort(),
      (files ?? const <String>[]).toList()..sort(),
    ]);

/// Each recorded transaction can account for at most one file row. If the
/// file includes a previously imported row and an otherwise identical new
/// purchase, pair the unchanged row first so the new one keeps its own time.
/// The number of matches depends only on the day and details.
Future<Set<int>> _recordedFileRows(
    BaseRepository repo, int ledgerId, List<ImportTransaction> transactions,
    {required String ledgerBase,
    required Map<int, String> accountCurrencyById,
    required Map<String, int> accountNameToId,
    required Map<String, int> categoryCache}) async {
  final candidates = <_FileDetails, List<int>>{};
  final days = <DateTime>{};
  for (final (index, tx) in transactions.indexed) {
    if (tx.syncId != null) continue;
    final transfer = tx.type == 'transfer';
    final from = transfer ? tx.fromAccountName : tx.accountName;
    final to = transfer ? tx.toAccountName : null;
    final account = accountNameToId[from];
    final destination = accountNameToId[to];
    final category = transfer
        ? null
        : tx.categoryId ??
            categoryCache['${tx.categoryKind}|${tx.categoryName}'];
    // An unresolved reference is not equivalent to a deliberately empty one.
    if ((from != null && account == null) ||
        (to != null && destination == null) ||
        (!transfer && tx.categoryName != null && category == null)) {
      continue;
    }
    final day = localTransactionDay(tx.happenedAt).start;
    days.add(day);
    final key = (
      day: day,
      type: tx.type,
      amount: tx.amount,
      currency: (tx.currencyCode ?? accountCurrencyById[account] ?? ledgerBase)
          .toUpperCase(),
      category: category,
      account: account,
      destination: destination,
      note: tx.note?.trim() ?? '',
      relations:
          _relations(tx.tagNames, tx.attachments?.map((a) => a.fileName)),
    );
    (candidates[key] ??= []).add(index);
  }
  if (days.isEmpty) return const {};

  final recorded = await repo.getTransactionsByLedgerInRange(
      ledgerId: ledgerId,
      start: days.min,
      end: localTransactionDay(days.max).endExclusive);
  final booked = <_FileDetails, List<int>>{};
  // The file has no shared override IDs, recurring origins or settlement
  // metadata. Their absence must not collapse distinct bookkeeping entries.
  final regular = recorded.where((t) =>
      days.contains(localTransactionDay(t.happenedAt).start) &&
      t.categorySyncIdOverride == null &&
      t.accountSyncIdOverride == null &&
      t.toAccountSyncIdOverride == null &&
      t.tagSyncIdsOverride == null &&
      t.recurringId == null &&
      t.financialDetailsJson == null &&
      !t.excludeFromStats &&
      !t.excludeFromBudget);
  for (final batch in regular.slices(400)) {
    final ids = batch.map((t) => t.id).toList();
    final tags = await repo.getTagsForTransactions(ids);
    final files = await repo.getAttachmentsForTransactions(ids);
    for (final t in batch) {
      final key = (
        day: localTransactionDay(t.happenedAt).start,
        type: t.type,
        amount: t.amount,
        currency:
            (t.currencyCode ?? accountCurrencyById[t.accountId] ?? ledgerBase)
                .toUpperCase(),
        category: t.categoryId,
        account: t.accountId,
        destination: t.toAccountId,
        note: t.note?.trim() ?? '',
        relations: _relations(tags[t.id]?.map((tag) => tag.name),
            files[t.id]?.map((file) => file.fileName)),
      );
      if (candidates.containsKey(key)) {
        (booked[key] ??= []).add(t.happenedAt.difference(key.day).inSeconds);
      }
    }
  }
  final matched = <int>{};
  for (final entry in booked.entries) {
    final rows = candidates[entry.key]!;
    if (entry.value.length >= rows.length) {
      matched.addAll(rows);
    } else {
      _pairSameDayRows(transactions, entry.key.day, rows, entry.value, matched);
    }
  }
  return matched;
}

/// Use the clock only to decide which surplus rows to keep. Date-only rows
/// are stored at midnight, so they have no reliable proximity information.
void _pairSameDayRows(List<ImportTransaction> transactions, DateTime day,
    List<int> rows, List<int> bookedSeconds, Set<int> matched) {
  final timed = SplayTreeMap<int, List<int>>();
  for (final index in rows) {
    final second = transactions[index].happenedAt.difference(day).inSeconds;
    if (second > 0) (timed[second] ??= []).add(index);
  }

  var remaining = bookedSeconds.length;
  void pair(int second) {
    final indices = timed[second]!;
    matched.add(indices.removeLast());
    if (indices.isEmpty) timed.remove(second);
    remaining--;
  }

  // Reserve all exact matches before taking the nearest unused row. This
  // also protects successful rows when retrying a partially imported file.
  final unmatched = <int>[];
  for (final second in bookedSeconds) {
    if (timed.containsKey(second)) {
      pair(second);
    } else if (second > 0) {
      unmatched.add(second);
    }
  }
  for (final second in unmatched) {
    if (timed.isEmpty) break;
    final before = timed.lastKeyBefore(second);
    final after = timed.firstKeyAfter(second);
    pair(before != null && (after == null || second - before <= after - second)
        ? before
        : after!);
  }
  matched.addAll(rows.where((i) => !matched.contains(i)).take(remaining));
}
