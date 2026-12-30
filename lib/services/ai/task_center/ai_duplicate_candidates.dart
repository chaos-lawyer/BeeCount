import 'package:drift/drift.dart';

import '../../../ai/core/bill_info.dart';
import '../../../data/db.dart';
import '../../../data/repositories/base_repository.dart';
import '../../../data/repositories/local/local_transaction_repository.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import 'ai_task_models.dart';

typedef AiDuplicateCandidate = ({
  Transaction? booked,
  AiRecognitionDraft? pending
});

/// One local snapshot per recognition pass. Confirmation and attachment
/// rechecks create a fresh instance so an earlier choice cannot go stale.
class AiDuplicateCandidates {
  AiDuplicateCandidates(this._db, this._repo, this._ledgerId);
  final BeeDatabase _db;
  final BaseRepository _repo;
  final int _ledgerId;
  late final _baseCurrency = _repo
      .getLedgerById(_ledgerId)
      .then((ledger) => ledger?.currency ?? 'CNY');
  final _days = <DateTime, Future<List<Transaction>>>{};

  Future<List<Transaction>> _booked(DateTime instant) {
    final day = localTransactionDay(instant);
    return _days.putIfAbsent(
        day.start,
        () => _repo.getTransactionsByLedgerInRange(
            ledgerId: _ledgerId, start: day.start, end: day.endExclusive));
  }

  /// Avoid a second account/category resolution on the common straight-through
  /// path. Matching amounts here only trigger the full check below.
  Future<bool> needsReviewCheck(List<BillInfo> bills) async {
    final earlier = <DateTime, List<double>>{};
    for (final bill in bills) {
      final amount = bill.amount?.abs();
      if (amount == null || amount == 0) continue;
      final at = bill.time;
      if (at == null) return true;
      final amounts =
          earlier.putIfAbsent(localTransactionDay(at).start, () => []);
      if (amounts.any((v) => (v - amount).abs() < 0.005) ||
          (await _booked(at)).any((t) => (t.amount - amount).abs() < 0.005)) {
        return true;
      }
      amounts.add(amount);
    }
    return false;
  }

  static int? _account(int? id, String? override) =>
      id ??
      (override == null || override.isEmpty
          ? null
          : syntheticIdForSyncId(override));

  static Transaction? bestBooked(
          AiRecognitionDraft draft, Iterable<Transaction> candidates) =>
      _best(
          draft,
          candidates,
          (t) => (
                at: t.happenedAt,
                note: t.note,
                from: _account(t.accountId, t.accountSyncIdOverride),
                to: _account(t.toAccountId, t.toAccountSyncIdOverride),
              ),
          (a, b) => a.id.compareTo(b.id));

  static AiRecognitionDraft? bestPending(
          AiRecognitionDraft draft, Iterable<AiRecognitionDraft> candidates) =>
      _best(
          draft,
          candidates,
          (t) => (
                at: t.happenedAt,
                note: t.note,
                from: t.accountId,
                to: t.toAccountId
              ), (a, b) {
        final index = a.sortIndex.compareTo(b.sortIndex);
        return index != 0 ? index : a.id.compareTo(b.id);
      });

  /// Among eligible same-day candidates, compare merchant and account first.
  /// Clock distance only breaks a tie. A distant time never rules out a match.
  static T? _best<T extends Object>(
      AiRecognitionDraft draft,
      Iterable<T> candidates,
      ({DateTime at, String? note, int? from, int? to}) Function(T) fields,
      int Function(T, T) stableOrder) {
    String merchant(String? value) =>
        (value ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final name = merchant(draft.note);
    T? best;
    var bestScore = -1;
    var nearest = Duration.zero;
    for (final candidate in candidates) {
      final v = fields(candidate);
      final score = (name.isNotEmpty && merchant(v.note) == name ? 3 : 0) +
          (v.from != null && draft.accountId == v.from ? 1 : 0) +
          (v.to != null && draft.toAccountId == v.to ? 1 : 0);
      final distance = v.at.difference(draft.happenedAt).abs();
      if (best == null ||
          score > bestScore ||
          (score == bestScore &&
              (distance < nearest ||
                  (distance == nearest && stableOrder(candidate, best) < 0)))) {
        best = candidate;
        bestScore = score;
        nearest = distance;
      }
    }
    return best;
  }

  Future<AiDuplicateCandidate?> find(
    AiRecognitionDraft d, {
    List<AiRecognitionDraft>? earlier,
  }) async {
    final base = await _baseCurrency;
    String code(String? value) =>
        (value?.isNotEmpty == true ? value! : base).toUpperCase();
    bool matches(double value, String? unit, int? from, int? to) =>
        (value - d.amount).abs() < 0.005 &&
        code(unit) == code(d.currencyCode) &&
        (d.accountId == null || from == null || from == d.accountId) &&
        (d.toAccountId == null || to == null || to == d.toAccountId);
    final booked = await _booked(d.happenedAt);
    final best = bestBooked(
        d,
        booked.where((t) =>
            t.type == d.type &&
            matches(
                t.amount,
                t.currencyCode,
                _account(t.accountId, t.accountSyncIdOverride),
                _account(t.toAccountId, t.toAccountSyncIdOverride))));
    if (best != null) return (booked: best, pending: null);
    if (d.sortIndex == 0) return null;
    final previous = earlier ??
        await (_db.select(_db.aiRecognitionDrafts)
              ..where((t) =>
                  t.taskId.equals(d.taskId) &
                  t.sortIndex.isSmallerThanValue(d.sortIndex) &
                  t.status.equals(AiDraftStatus.pending) &
                  t.ledgerId.equals(d.ledgerId) &
                  t.type.equals(d.type) &
                  t.happenedAt.onTransactionDay(d.happenedAt)))
            .get();
    final day = localTransactionDay(d.happenedAt).start;
    final pending = bestPending(
        d,
        previous.where((row) =>
            row.type == d.type &&
            row.ledgerId == d.ledgerId &&
            localTransactionDay(row.happenedAt).start == day &&
            matches(
                row.amount, row.currencyCode, row.accountId, row.toAccountId)));
    if (pending != null) return (booked: null, pending: pending);
    return null;
  }
}
