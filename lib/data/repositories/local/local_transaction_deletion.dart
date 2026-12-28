import 'package:collection/collection.dart';
import 'package:drift/drift.dart' as d;
import 'package:flutter/foundation.dart' show mapEquals, setEquals;

import '../../../utils/shared_ledger_picker_filter.dart';
import '../../db.dart';
import 'local_repository.dart';
import 'local_transaction_rows.dart';

enum BatchDeletionIssue implements Exception { stale, blocked }

/// Immutable snapshot of the selected rows, including metadata that can
/// determine membership of a filtered search independently of the row itself.
class BatchSelection {
  BatchSelection({
    required this.ledger,
    required Iterable<Transaction> selected,
    required Map<int, List<Tag>> tags,
    required Map<int, int> attachments,
  }) : rows = Map.unmodifiable({for (final t in selected) t.id: t}) {
    tagIds = Map.unmodifiable({
      for (final id in rows.keys)
        id: Set<int>.unmodifiable((tags[id] ?? const <Tag>[]).map((t) => t.id)),
    });
    attachmentCounts = Map.unmodifiable({
      for (final id in rows.keys) id: attachments[id] ?? 0,
    });
  }

  final Ledger ledger;
  final Map<int, Transaction> rows;
  late final Map<int, Set<int>> tagIds;
  late final Map<int, int> attachmentCounts;

  /// Run inside the same SQLite transaction as any subsequent writes.
  Future<void> validate(LocalRepository repo) async {
    const stale = BatchDeletionIssue.stale;
    final current = await repo.getLedgerById(ledger.id);
    if (current == null ||
        current != ledger ||
        !canRecordInLedger(current) ||
        rows.isEmpty) {
      throw stale;
    }
    final db = repo.db;
    for (final ids in rows.keys.slices(400)) {
      final checked = await (db.select(db.transactions)
            ..where((t) => t.ledgerId.equals(ledger.id) & t.id.isIn(ids)))
          .get();
      if (checked.length != ids.length || checked.any((t) => rows[t.id] != t)) {
        throw stale;
      }
      final tags = await repo.getTagsForTransactions(ids);
      final counts = await repo.getAttachmentCountsForTransactions(ids);
      for (final id in ids) {
        final currentTags =
            (tags[id] ?? const <Tag>[]).map((t) => t.id).toSet();
        if (!setEquals(currentTags, tagIds[id]) ||
            (counts[id] ?? 0) != attachmentCounts[id]) {
          throw stale;
        }
      }
    }
  }
}

class BatchDeletionPreview {
  BatchDeletionPreview._(this.selection, this.blocked);
  final BatchSelection selection;
  // Keyed by the selected original, value indicates a linked refund.
  final Map<int, bool> blocked;
  List<Transaction> get eligible =>
      selection.rows.values.where((t) => !blocked.containsKey(t.id)).toList();
}

extension LocalTransactionDeletion on LocalRepository {
  Future<BatchDeletionPreview> previewBatchDeletion(BatchSelection selection) =>
      db.transaction(() => _checkBatchDeletion(selection));

  Future<BatchDeletionPreview> _checkBatchDeletion(
      BatchSelection selection) async {
    await selection.validate(this);
    // Scan linked payments once, including receipts outside the visible dates,
    // account and filters. Never depend on which row was selected first.
    final linked = await db.customSelect(r"""
      SELECT json_extract(financial_details_json, '$.original_transaction_id') AS original,
             json_extract(financial_details_json, '$.debt_origin_id') AS debt,
             json_extract(financial_details_json, '$.settlement_kind') AS kind
        FROM transactions WHERE ledger_id = ? AND financial_details_json IS NOT NULL
      """,
        variables: [d.Variable.withInt(selection.ledger.id)],
        readsFrom: {db.transactions}).get();
    final origins = <String, bool>{};
    for (final row in linked) {
      final original = row.readNullable<String>('original');
      final debt = row.readNullable<String>('debt');
      if (original != null) {
        origins[original] = origins[original] == true ||
            row.readNullable<String>('kind') == 'refund';
      }
      if (debt != null) origins[debt] ??= false;
    }
    return BatchDeletionPreview._(
        selection,
        Map.unmodifiable({
          for (final row in selection.rows.values)
            if (origins.containsKey(row.syncId)) row.id: origins[row.syncId]!,
        }));
  }

  Future<Set<String>> deleteReviewedBatch(BatchDeletionPreview reviewed,
          {bool onlyEligible = false}) =>
      db.transaction(() async {
        final current = await _checkBatchDeletion(reviewed.selection);
        if (!mapEquals(current.blocked, reviewed.blocked)) {
          throw BatchDeletionIssue.stale;
        }
        final rows = current.eligible;
        if (rows.isEmpty || (!onlyEligible && current.blocked.isNotEmpty)) {
          throw BatchDeletionIssue.blocked;
        }
        final files = await deleteReviewedTransactionRows(db, rows);
        await changeTracker?.recordTransactionDeletions(rows);
        return files;
      });
}
