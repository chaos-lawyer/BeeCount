part of 'sync_engine.dart';

/// Welcome writes deterministic defaults without a journal. A new device
/// must not turn those rows into newer edits to an established cloud library.
extension _CategorySeedUpload on SyncEngine {
  Future<void> _prepareDictionaryForUpload({bool fullPush = false}) async {
    final preparing = _preparingDictionary;
    if (preparing != null) return preparing;
    if (_pullInFlight != null) {
      if (fullPush ||
          await appCursor.read() == 0 ||
          await appCursor._readRestoreCursor() != null) {
        throw CloudStorageException(
            resolveAppLocalizations(null).cloudSyncRestorePending);
      }
      return;
    }
    if (_userGlobalLegacyBackfilled && _localOnlyCategorySeeds.isEmpty) return;
    final work = _stageDictionary(fullPush: fullPush);
    _preparingDictionary = work;
    try {
      await work;
    } finally {
      _preparingDictionary = null;
    }
  }

  Future<void> _stageDictionary({required bool fullPush}) async {
    final scope = _receiptScope;
    if (await appCursor._readRestoreCursor() != null) {
      throw CloudStorageException(
          resolveAppLocalizations(null).cloudSyncRestorePending);
    }
    if (_userGlobalLegacyBackfilled) {
      // An untouched local seed can later become a dependency of a new bill.
      // Empty syncs should not rescan the category or transaction tables.
      if (!fullPush) {
        final pending = await (db.select(db.localChanges)
              ..where((c) =>
                  c.pushedAt.isNull() &
                  c.entityType
                      .isIn(['transaction', 'category', 'budget', 'ledger']))
              ..limit(1))
            .getSingleOrNull();
        if (pending == null) return;
      }
    }

    var initializeDefaults = false;
    if (_remoteCategoryIds == null && await appCursor.read() == 0) {
      final categories = await db.select(db.categories).get();
      final tracked = await _trackedCategoryIds();
      final candidates = _defaultCandidates(categories, tracked);
      if (candidates.isNotEmpty) {
        // Direct user-global pushes can precede ledger discovery. A user with
        // no books may still have categories. Probe without advancing our
        // cursor, and fail closed on network errors, outside the SQLite lock.
        List<BeeCountCloudReadLedger>? books;
        if (_hasRemoteBooks == null) {
          books = await provider.readLedgers();
          _hasRemoteBooks = books.isNotEmpty;
        }
        if (_hasRemoteBooks == false) {
          final first = await provider.pullRestorePage(since: 0, limit: 1);
          initializeDefaults = first.changes.isEmpty &&
              !first.hasMore &&
              first.serverCursor == 0;
        }
        if (!initializeDefaults) {
          // A bill can reference an untouched seed that the server has
          // renamed. Until normal pull supplies its journal marker, identify
          // existing IDs without ever uploading their factory names.
          final unused =
              await _untouchedSeeds(categories, tracked, seedsOnly: false);
          if (unused.length < candidates.length) {
            books ??= await provider.readLedgers();
            if (books.isEmpty) {
              // Only user-global history is available, with no ledger through
              // which to read the category list.
              await pull('');
            } else {
              final rows =
                  await provider.readCategories(ledgerId: books.first.ledgerId);
              _requireReceiptScope(scope);
              _remoteCategoryIds = rows.map((row) => row.id).toSet();
            }
          }
        }
      }
    }
    _requireReceiptScope(scope);
    if (_pullInFlight != null || await appCursor._readRestoreCursor() != null) {
      throw CloudStorageException(
          resolveAppLocalizations(null).cloudSyncRestorePending);
    }
    await _registerUntrackedDictionary(
        legacyUpload: true,
        initializeDefaults: initializeDefaults,
        seedsOnly: _userGlobalLegacyBackfilled && !fullPush);
    _userGlobalLegacyBackfilled = true;
  }

  Future<Set<String>> _trackedCategoryIds() async {
    final changes = db.localChanges;
    final tracked = await (db.selectOnly(changes, distinct: true)
          ..addColumns([changes.entitySyncId])
          ..where(changes.entityType.equals('category')))
        .get();
    return {for (final row in tracked) row.read(changes.entitySyncId)!};
  }

  Map<int, String> _defaultCandidates(List<Category> all, Set<String> tracked) {
    final keys = {for (final row in all) row.id: row.syncId};
    return {
      for (final row in all)
        if (!tracked.contains(row.syncId) &&
            SeedService.isUnmodifiedDefault(row, keys[row.parentId]))
          row.id: row.syncId!,
    };
  }

  // Before this guard, legacy backfill wrote bare "upsert" records for every
  // seed. Never cancel a real create/update/delete, a patch, or a frozen
  // request awaiting its server receipt.
  Future<List<LocalChange>> _unfinishedSeedBackfill() async {
    final rows = await (db.select(db.localChanges)
          ..where((c) =>
              c.ledgerId.equals(0) &
              c.entityType.equals('category') &
              c.pushedAt.isNull()))
        .get();
    final edited = {
      for (final row in rows)
        if (row.action != 'upsert' ||
            row.payloadJson != null ||
            row.wireJson != null)
          row.entitySyncId
    };
    return rows.where((row) => !edited.contains(row.entitySyncId)).toList();
  }

  Future<void> _cancelUnusedSeedBackfill(
      List<LocalChange> pending, Set<String> skipped) async {
    final obsolete =
        pending.where((row) => skipped.contains(row.entitySyncId)).toList();
    if (obsolete.isEmpty) return;
    await (db.delete(db.localChanges)
          ..where((c) => c.id.isIn(obsolete.map((row) => row.id))))
        .go();
    for (final row in obsolete) {
      final remote = _deferred(row);
      if (remote?.action != 'upsert' || remote?.payload == null) continue;
      // Pull may already have deferred the server's personalized category
      // behind this automatic row. Apply it once the artificial blocker is gone.
      await _applyCategoryChange(remote!);
      skipped.remove(row.entitySyncId);
    }
  }

  Future<Set<String>> _untouchedSeeds(List<Category> all, Set<String> tracked,
      {required bool seedsOnly}) async {
    final candidates = _defaultCandidates(all, tracked);
    if (seedsOnly) {
      candidates
          .removeWhere((id, key) => !_localOnlyCategorySeeds.contains(key));
    }
    if (candidates.isEmpty) return {};
    // Query only outstanding postings after the first pass. Splits reference
    // stable IDs, unlike the primary category and local templates.
    final ids = await db.customSelect('''
      WITH bills AS (
        SELECT category_id, financial_details_json FROM transactions
        ${seedsOnly ? "WHERE id IN (SELECT entity_id FROM local_changes WHERE pushed_at IS NULL AND entity_type='transaction')" : ''}
      )
      SELECT DISTINCT category_id AS id FROM bills WHERE category_id IS NOT NULL
      UNION SELECT c.id FROM bills t
        JOIN json_each(CASE WHEN json_valid(t.financial_details_json)
                            THEN t.financial_details_json END, '\$.splits') part
        JOIN categories c ON c.sync_id = json_extract(part.value, '\$.category_id')
      UNION SELECT category_id FROM budgets WHERE category_id IS NOT NULL
      UNION SELECT category_id FROM recurring_transactions WHERE category_id IS NOT NULL
    ''').get();
    final needed = {for (final row in ids) row.read<int>('id')};
    // Per-ledger sorting is a real edit even without a single transaction.
    final configured = await (db.select(db.ledgers)
          ..where((l) =>
              l.categoryPreferences.isNotNull() & l.myRole.equals('owner')))
        .get();
    for (final ledger in configured) {
      final pref = LedgerCategoryPreferences.fromLedger(ledger);
      final keys = {...pref.order, ...pref.disabled};
      needed
          .addAll(candidates.keys.where((id) => keys.contains(candidates[id])));
    }
    // A real child (including one edited by the user) also needs its parent.
    for (final row in all) {
      if (row.parentId != null &&
          (!candidates.containsKey(row.id) || needed.contains(row.id))) {
        needed.add(row.parentId!);
      }
    }
    return {
      for (final row in candidates.entries)
        if (!needed.contains(row.key) ||
            _remoteCategoryIds?.contains(row.value) == true)
          row.value
    };
  }
}
