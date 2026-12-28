part of 'sync_engine.dart';

const _conflictPredicate = r'''
  ledger_id IN (0, ?) AND receipt_scope = ? AND pushed_at <= ?
  AND confirmed_change_id IS NOT NULL AND CASE WHEN json_valid(wire_json) THEN
    json_extract(wire_json,'$.scope') = receipt_scope
    AND json_type(wire_json,'$.conflict') IS NOT NULL
    AND (pushed_at >= ? OR json_extract(wire_json,'$.saved') = 1)
  END''';

List<d.Variable> _conflictVariables(int ledgerId, String scope) {
  final now = DateTime.now();
  return [
    d.Variable.withInt(ledgerId),
    d.Variable.withString(scope),
    d.Variable.withDateTime(now),
    d.Variable.withDateTime(now.subtract(const Duration(days: 7)))
  ];
}

class ConflictReview {
  ConflictReview._(this._row, this.reason, this.saved, this.submitted,
      this.current, this.applicable);
  final LocalChange _row;
  final String reason;
  final bool saved;
  final Map<String, dynamic> submitted;
  final Map<String, dynamic> current;
  final Set<String> applicable;
  int get id => _row.id;
  String get entity => _row.entityType;
  DateTime? get date => _row.pushedAt;
  Iterable<String> get differences => {...submitted.keys, ...current.keys}
      .where((key) => jsonEncode(submitted[key]) != jsonEncode(current[key]));
}

extension SyncConflictRecovery on SyncEngine {
  Future<List<LocalChange>> recentConflicts(int ledgerId) async {
    final scope = _receiptScope;
    if (scope.isEmpty || ledgerId <= 0) return [];
    final rows = await db.customSelect(
      'SELECT * FROM local_changes WHERE $_conflictPredicate ORDER BY pushed_at DESC, id DESC',
      variables: _conflictVariables(ledgerId, scope),
      readsFrom: {db.localChanges},
    ).get();
    if (scope != _receiptScope) return [];
    return rows.map((row) => db.localChanges.map(row.data)).toList();
  }

  Future<ConflictReview> reviewConflict(int ledgerId, int id) async {
    final scope = _receiptScope;
    if (ledgerId <= 0 || scope.isEmpty) throw StateError('Inactive session');
    final record = await db.customSelect(
      'SELECT * FROM local_changes WHERE $_conflictPredicate AND id = ?',
      variables: [
        ..._conflictVariables(ledgerId, scope),
        d.Variable.withInt(id)
      ],
    ).getSingle();
    final row = db.localChanges.map(record.data);
    final wire = jsonDecode(row.wireJson!) as Map;
    final change = wire['change'] as Map;
    final submitted = Map<String, dynamic>.from(change['payload'] as Map);
    final current = await _serializeEntityForPush(
        entityType: row.entityType,
        entityId: row.entityId,
        ledgerId: row.ledgerId);
    if (current['syncId'] != row.entitySyncId) current.clear();
    if (scope != _receiptScope ||
        row.entitySyncId != change['entity_sync_id'] ||
        row.entityType != change['entity_type']) {
      throw StateError('Conflict scope changed');
    }
    final allowed = <String>{};
    if (row.entityType == 'transaction' &&
        change['action'] == 'upsert' &&
        current.isNotEmpty &&
        current['type'] == submitted['type'] &&
        current['ledgerSyncId'] == change['ledger_id']) {
      allowed.addAll(['note', 'happenedAt']);
      if (current['financialDetails'] == null &&
          submitted['financialDetails'] == null) {
        allowed.addAll(['excludeFromStats', 'excludeFromBudget']);
        if (current['currencyCode'] == submitted['currencyCode'] &&
            submitted['amount'] is num &&
            (submitted['amount'] as num) > 0) {
          allowed.add('amount');
        }
      }
      final changed = change['changed_fields'] as List?;
      allowed.removeWhere((key) =>
          !submitted.containsKey(key) ||
          (changed != null && !changed.contains(key)));
    }
    return ConflictReview._(
        row,
        wire['conflict']?.toString() ?? '',
        wire['saved'] == true,
        Map.unmodifiable(submitted),
        Map.unmodifiable(current),
        Set.unmodifiable(allowed));
  }

  /// Re-read both versions inside one local write transaction. Never replay
  /// the old sync envelope or silently overwrite another edit.
  Future<void> resolveConflict(int ledgerId, ConflictReview preview,
      {Set<String> fields = const {}, bool saveDraft = false}) async {
    await db.transaction(() async {
      final fresh = await reviewConflict(ledgerId, preview.id);
      if (fresh._row.wireJson != preview._row.wireJson ||
          jsonEncode(preview.current) != jsonEncode(fresh.current) ||
          !fresh.applicable
              .intersection(fresh.differences.toSet())
              .containsAll(fields) ||
          (saveDraft && fields.isNotEmpty)) {
        throw StateError('Review changed');
      }
      if (fields.isNotEmpty) {
        final tx = await repo.getTransactionById(fresh._row.entityId);
        if (tx == null ||
            tx.ledgerId != ledgerId ||
            tx.syncId != fresh._row.entitySyncId) {
          throw StateError('Transaction changed');
        }
        final data = fresh.submitted;
        if (fields.contains('amount') &&
            (await LocalRepository(db).getSettlementReceipts(tx)).isNotEmpty) {
          throw StateError('Linked receipt');
        }
        await repo.updateTransaction(
          id: tx.id,
          type: tx.type,
          amount: fields.contains('amount')
              ? (data['amount'] as num).toDouble()
              : tx.amount,
          categoryId: tx.categoryId,
          categorySyncIdOverride: tx.categorySyncIdOverride,
          accountSyncIdOverride: tx.accountSyncIdOverride,
          toAccountSyncIdOverride: tx.toAccountSyncIdOverride,
          note: fields.contains('note') ? data['note'] as String? : tx.note,
          happenedAt: fields.contains('happenedAt')
              ? DateTime.parse(data['happenedAt'] as String).toLocal()
              : tx.happenedAt,
          excludeFromStats: fields.contains('excludeFromStats')
              ? data['excludeFromStats'] as bool
              : null,
          excludeFromBudget: fields.contains('excludeFromBudget')
              ? data['excludeFromBudget'] as bool
              : null,
        );
      }
      if (_receiptScope != fresh._row.receiptScope) {
        throw StateError('Inactive session');
      }
      final wire = jsonDecode(fresh._row.wireJson!) as Map;
      await (db.update(db.localChanges)..where((c) => c.id.equals(fresh.id)))
          .write(
        LocalChangesCompanion(
            wireJson: d.Value(
                saveDraft ? jsonEncode({...wire, 'saved': true}) : null)),
      );
    });
    if (fields.isNotEmpty) markLocalChanged(ledgerId: ledgerId);
  }
}
