import 'package:collection/collection.dart';

import '../../db.dart';

/// Used only after the caller has checked every row in its write transaction.
/// Physical files must remain intact until the commit succeeds.
Future<Set<String>> deleteReviewedTransactionRows(
    BeeDatabase db, List<Transaction> deleted) async {
    final files = <String>{};
    for (final group in deleted.slices(400)) {
      final ids = group.map((t) => t.id);
      final syncIds = group.map((t) => t.syncId).whereType<String>();
      final names = await (db.selectOnly(db.transactionAttachments)
            ..addColumns([db.transactionAttachments.fileName])
            ..where(db.transactionAttachments.transactionId.isIn(ids)))
          .get();
      files.addAll(
          names.map((row) => row.read(db.transactionAttachments.fileName)!));
      await (db.delete(db.transactionAttachments)
            ..where((a) => a.transactionId.isIn(ids)))
          .go();
      await (db.delete(db.transactionTags)
            ..where((t) => t.transactionId.isIn(ids)))
          .go();
      if (syncIds.isNotEmpty) {
        await (db.delete(db.transactionTagOverrides)
              ..where((t) => t.transactionSyncId.isIn(syncIds)))
            .go();
      }
      final count = await (db.delete(db.transactions)..where((t) => t.id.isIn(ids))).go();
      if (count != group.length) throw StateError('Deletion count did not match reviewed rows');
    }
    return files;
}
