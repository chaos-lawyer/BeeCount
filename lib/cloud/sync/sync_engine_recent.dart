part of 'sync_engine.dart';

const _recentLimit = 100;

/// The ordinary journal is always authoritative. A separate transaction makes
/// new bills visible between the first page and the rest of a long replay.
extension _RecentPull on SyncEngine {
  Future<void> _applyRecentBills(
    BeeCountCloudPullResult page, {
    required bool restoring,
    required String scope,
  }) async {
    final recent = page.recentChanges;
    if (recent.isEmpty || recent.length > 500 || scope.isEmpty) return;

    final cache = activePullCache!;
    final dictionaries = <BeeCountCloudSyncChange>[];
    final bills = <BeeCountCloudSyncChange>[];
    final seen = <(String, String)>{};
    for (final ch in recent) {
      final id = ch.entitySyncId;
      final payload = ch.payload;
      if (ch.action != 'upsert' ||
          ch.changeId <= page.serverCursor ||
          id.isEmpty ||
          payload == null ||
          !seen.add((ch.entityType, id))) {
        return;
      }
      if (ch.entityType == 'transaction') {
        // An edit to an existing row, especially a ledger move, needs the
        // original sequence. Only bring forward new, registered-ledger rows.
        if (cache.ledgerId(ch.ledgerId) == null ||
            cache.transaction(id) != null) {
          continue;
        }
        final time = payload['happenedAt'];
        if (time is! String ||
            _remoteTime(time) == null ||
            payload['amount'] is! num ||
            !const {'income', 'expense', 'transfer'}
                .contains(payload['type'])) {
          return;
        }
        bills.add(ch);
      } else {
        if (ch.ledgerId != '__user_global__') return;
        final known = switch (ch.entityType) {
          'account' => cache.accountId(id),
          'category' => cache.categoryId(id),
          'tag' => cache.tagId(id),
          _ => -1,
        };
        if (known == null) dictionaries.add(ch);
      }
    }
    if (bills.isEmpty || bills.length > _recentLimit) return;

    final previousIcons = pendingCustomIconJobs.toSet();
    var inserted = 0;
    try {
      await _applyWithAttachmentCleanup((files) async {
        _requireReceiptScope(scope);
        final receipts = <LocalChangesCompanion>[];
        for (final ch in [..._orderPullChanges(dictionaries), ...bills]) {
          final applied =
              await _applyOneWithBusyRetry(ch, files, restoring: restoring);
          if (!applied) continue;
          final id = ch.entitySyncId;
          final localId = switch (ch.entityType) {
            'account' => cache.accountId(id),
            'category' => cache.categoryId(id),
            'tag' => cache.tagId(id),
            _ => cache.transaction(id)?.id,
          };
          if (localId == null) {
            throw const FormatException('Missing priority row');
          }
          final isBill = ch.entityType == 'transaction';
          if (isBill) inserted++;
          // A local-only receipt, never an upload. It survives process death
          // and prevents older journal entries overwriting this revision.
          receipts.add(LocalChangesCompanion.insert(
            ledgerId: isBill ? cache.ledgerId(ch.ledgerId)! : 0,
            entityId: localId,
            entityType: ch.entityType,
            entitySyncId: id,
            action: ChangeTracker.recentPullAction,
            receiptScope: d.Value(scope),
            confirmedChangeId: d.Value(ch.changeId),
            pushedAt: d.Value(DateTime.now()),
          ));
        }
        _requireReceiptScope(scope);
        await db.batch((batch) => batch.insertAll(db.localChanges, receipts));
      });
    } catch (error) {
      // A preview is optional. Discard rolled-back IDs and let the canonical
      // page report any real data error at its own cursor.
      pendingCustomIconJobs.removeWhere((job) => !previousIcons.contains(job));
      final clean = LookupCache();
      await clean.prime(db);
      activePullCache = clean;
      logger.warning('SyncEngine', '近期流水预取回滚，继续顺序同步 ${error.runtimeType}');
      return;
    }
    if (inserted > 0) _emit(RecentTransactionsApplied(inserted));
  }

  Future<void> _clearRecentReceipts(String scope, int cursor) async {
    if (scope.isEmpty) return;
    await (db.delete(db.localChanges)
          ..where((c) =>
              c.action.equals(ChangeTracker.recentPullAction) &
              c.receiptScope.equals(scope) &
              c.confirmedChangeId.isSmallerOrEqualValue(cursor)))
        .go();
  }
}
