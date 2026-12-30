import 'dart:convert';

import 'package:drift/drift.dart' as d;
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:uuid/uuid.dart';

import 'db.dart';
import 'repositories/local/local_repository.dart';

/// A ledger overrides only selection and sibling order. Global names, hierarchy
/// and the IDs referenced by historical transactions always stay intact.
class LedgerCategoryPreferences {
  const LedgerCategoryPreferences(
      {this.disabled = const [], this.order = const []});

  final List<String> disabled;
  final List<String> order;

  factory LedgerCategoryPreferences.fromLedger(Ledger ledger) {
    final raw = ledger.categoryPreferences;
    if (raw != null) {
      try {
        return parse(jsonDecode(raw)) ?? const LedgerCategoryPreferences();
      } on FormatException {
        // A damaged preference must not prevent access to the category library.
      }
    }
    return const LedgerCategoryPreferences();
  }

  /// A missing field from an older peer is different from an explicit reset.
  static LedgerCategoryPreferences? parse(Object? value) {
    if (value is! Map) return null;
    List<String>? ids(String key) {
      if (!value.containsKey(key)) return const [];
      final list = value[key];
      if (list is! List ||
          list.any((id) => id is! String || id.trim().isEmpty)) {
        return null;
      }
      return list.cast<String>().toSet().toList();
    }

    final disabled = ids('disabled');
    final order = ids('order');
    return disabled == null || order == null
        ? null
        : LedgerCategoryPreferences(disabled: disabled, order: order);
  }

  bool get isDefault => disabled.isEmpty && order.isEmpty;
  Map<String, dynamic> toJson() => {'disabled': disabled, 'order': order};
  String? get stored => isDefault ? null : jsonEncode(toJson());

  bool isDisabled(Category category) => disabled.contains(category.syncId);

  /// The picker, automation rules and recurring rules all consume an ordered
  /// library. Preserve global order for unranked (including new) categories.
  List<T> choices<T>(List<T> rows,
      {required String? Function(T) id,
      required String? Function(T) parent,
      bool includeDisabled = false}) {
    if (isDefault) return rows;
    final hidden = includeDisabled ? const <String>{} : disabled.toSet();
    final byId = <String, T>{};
    final rest = <T>[];
    final ranked = order.toSet();
    for (final row in rows) {
      final key = id(row);
      if (hidden.contains(key) || hidden.contains(parent(row))) continue;
      if (key != null && ranked.contains(key)) {
        byId[key] = row;
      } else {
        rest.add(row);
      }
    }
    return [
      for (final key in ranked)
        if (byId.containsKey(key)) byId[key]!,
      ...rest,
    ];
  }

  List<Category> apply(List<Category> categories,
      {bool includeDisabled = false}) {
    if (isDefault) return categories;
    final keys = {for (final c in categories) c.id: c.syncId};
    final selected = choices(categories,
        id: (c) => c.syncId,
        parent: (c) => keys[c.parentId],
        includeDisabled: includeDisabled);
    // CategoryHierarchy and several other pickers re-sort by sortOrder.
    // Change only the returned view, never the category table.
    if (order.isEmpty) return selected;
    return [
      for (final (i, category) in selected.indexed)
        category.copyWith(sortOrder: i),
    ];
  }
}

/// Legacy imports may contain categories without a portable ID. Repair those
/// once, before the editor starts referencing them.
Future<void> ensureCategorySyncIds(LocalRepository repo) =>
    repo.db.transaction(() async {
      final db = repo.db;
      final rows = await (db.select(db.categories)
            ..where((c) => c.syncId.isNull() | c.syncId.equals(''))
            ..orderBy([(c) => d.OrderingTerm.asc(c.level)]))
          .get();
      for (final row in rows) {
        final id = const Uuid().v4();
        await (db.update(db.categories)..where((c) => c.id.equals(row.id)))
            .write(CategoriesCompanion(syncId: d.Value(id)));
        await repo.changeTracker?.recordUserGlobalChange(
            entityType: 'category',
            entityId: row.id,
            entitySyncId: id,
            action: 'update');
      }
    });

Future<void> saveLedgerCategoryPreferences(LocalRepository repo, int ledgerId,
        LedgerCategoryPreferences preferences) =>
    repo.db.transaction(() async {
      final ledger = await repo.getLedgerById(ledgerId);
      if (ledger == null || ledger.myRole != 'owner') {
        throw StateError('Only the ledger owner can configure categories');
      }
      final normalized = LedgerCategoryPreferences.parse(preferences.toJson());
      if (normalized == null) throw ArgumentError.value(preferences);
      if (normalized.stored == ledger.categoryPreferences) return;
      final db = repo.db;
      await (db.update(db.ledgers)..where((l) => l.id.equals(ledgerId))).write(
          LedgersCompanion(categoryPreferences: d.Value(normalized.stored)));
      // An unsynced seed ledger will carry the preferences on its first full push.
      if (ledger.syncId?.isNotEmpty == true) {
        await repo.changeTracker?.recordLedgerChange(
          entityType: 'ledger',
          entityId: ledgerId,
          entitySyncId: ledger.syncId!,
          ledgerId: ledgerId,
          action: 'update',
          payloadJson: jsonEncode({'categoryPreferences': normalized.toJson()}),
        );
      }
    });
