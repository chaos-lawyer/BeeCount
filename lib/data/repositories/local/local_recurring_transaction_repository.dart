import 'dart:convert';

import 'package:drift/drift.dart' as d;
import 'package:uuid/uuid.dart';

import '../../../cloud/sync/change_tracker.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../db.dart';
import '../recurring_transaction_repository.dart';

/// 本地周期记账Repository实现
/// 基于 Drift 数据库实现
class LocalRecurringTransactionRepository
    implements RecurringTransactionRepository {
  final BeeDatabase db;
  final ChangeTracker? changeTracker;

  LocalRecurringTransactionRepository(this.db, {this.changeTracker});

  Future<String> _encodeTags(int ledgerId, List<int> tagIds) async {
    if (tagIds.isEmpty) return jsonEncode(tagIds);
    final ledger = await db.loadLedgerPickerContext(ledgerId);
    final selected = ledger?.isEditorInShared == true
        ? (await db.filterTagsForLedger(const [], ledger))
            .where((tag) => tagIds.contains(tag.id))
            .toList()
        : await (db.select(db.tags)..where((tag) => tag.id.isIn(tagIds))).get();
    final ids = <String>[];
    for (final tag in selected) {
      var syncId = tag.syncId;
      if (syncId == null) {
        syncId = const Uuid().v4();
        await (db.update(db.tags)..where((row) => row.id.equals(tag.id)))
            .write(TagsCompanion(syncId: d.Value(syncId)));
        await changeTracker?.recordUserGlobalChange(
          entityType: 'tag',
          entityId: tag.id,
          entitySyncId: syncId,
          action: 'upsert',
        );
      }
      ids.add(syncId);
    }
    return jsonEncode(ids);
  }

  @override
  Future<List<RecurringTransaction>> getAllRecurringTransactions() async {
    return await (db.select(db.recurringTransactions)
          ..where((t) => t.cloudHandoffKey.isNull()))
        .get();
  }

  @override
  Future<List<RecurringTransaction>> getRecurringTransactionsByLedger(
      int ledgerId) async {
    return await (db.select(db.recurringTransactions)
          ..where((t) =>
              (t.ledgerId.equals(ledgerId) & t.cloudHandoffKey.isNull())))
        .get();
  }

  @override
  Future<List<RecurringTransaction>> getEnabledRecurringTransactions(
      int ledgerId) async {
    return await (db.select(db.recurringTransactions)
          ..where((t) =>
              (t.ledgerId.equals(ledgerId) & t.cloudHandoffKey.isNull()) &
              t.enabled.equals(true)))
        .get();
  }

  @override
  Future<int> addRecurringTransaction({
    required int ledgerId,
    required String type,
    required double amount,
    int? categoryId,
    int? accountId,
    int? toAccountId,
    String? note,
    required String frequency,
    required int interval,
    int? dayOfMonth,
    int? dayOfWeek,
    int? monthOfYear,
    required DateTime startDate,
    DateTime? endDate,
    bool enabled = true,
    String executionMode = 'auto',
    int? reminderDays,
    bool notifyAfter = false,
    DateTime? lastGeneratedDate,
    DateTime? lastSkippedDate,
    String? currencyCode,
    List<int>? tagIds,
  }) =>
      db.transaction(() async {
        _validateOptions(executionMode, reminderDays);
        final tags =
            tagIds == null ? null : await _encodeTags(ledgerId, tagIds);
        return db.into(db.recurringTransactions).insert(
              RecurringTransactionsCompanion.insert(
                ledgerId: ledgerId,
                type: type,
                amount: amount,
                categoryId: d.Value(categoryId),
                accountId: d.Value(accountId),
                toAccountId: d.Value(toAccountId),
                note: d.Value(note),
                frequency: frequency,
                interval: d.Value(interval),
                dayOfMonth: d.Value(dayOfMonth),
                dayOfWeek: d.Value(dayOfWeek),
                monthOfYear: d.Value(monthOfYear),
                startDate: _dateOnly(startDate),
                endDate: d.Value(endDate == null ? null : _dateOnly(endDate)),
                enabled: d.Value(enabled),
                executionMode: d.Value(executionMode),
                reminderDays: d.Value(reminderDays),
                notifyAfter: d.Value(executionMode != 'remind' && notifyAfter),
                lastGeneratedDate: d.Value(lastGeneratedDate == null
                    ? null
                    : _dateOnly(lastGeneratedDate)),
                lastSkippedDate: d.Value(lastSkippedDate == null
                    ? null
                    : _dateOnly(lastSkippedDate)),
                currencyCode: d.Value(_normalizeCurrency(currencyCode)),
                tagSyncIdsJson:
                    tags == null ? const d.Value.absent() : d.Value(tags),
              ),
            );
      });

  static void _validateOptions(String? mode, int? days) {
    if (mode != null && !const {'auto', 'confirm', 'remind'}.contains(mode)) {
      throw ArgumentError.value(mode, 'executionMode');
    }
    if (days != null) {
      RangeError.checkValueInInterval(days, 0, 365, 'reminderDays');
    }
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// 币种统一大写存储(与 transactions.currency_code 一致);空串按 null。
  static String? _normalizeCurrency(String? code) {
    if (code == null) return null;
    final trimmed = code.trim();
    return trimmed.isEmpty ? null : trimmed.toUpperCase();
  }

  @override
  Future<void> updateRecurringTransaction({
    required int id,
    required int ledgerId,
    required String type,
    required double amount,
    int? categoryId,
    int? accountId,
    int? toAccountId,
    String? note,
    required String frequency,
    required int interval,
    int? dayOfMonth,
    int? dayOfWeek,
    int? monthOfYear,
    required DateTime startDate,
    DateTime? endDate,
    bool? enabled,
    String? executionMode,
    int? reminderDays,
    bool? notifyAfter,
    DateTime? lastGeneratedDate,
    bool updateLastGeneratedDate = false,
    String? currencyCode,
    List<int>? tagIds,
  }) =>
      db.transaction(() async {
        _validateOptions(executionMode, reminderDays);
        final tags =
            tagIds == null ? null : await _encodeTags(ledgerId, tagIds);
        final notify = executionMode == 'remind' ? false : notifyAfter;
        // A receipt belongs to the original ledger and transaction. Do not
        // relabel a previous posting with a new payee, category or account.
        final previous = await (db.select(db.recurringTransactions)
              ..where((r) => r.id.equals(id)))
            .getSingleOrNull();
        final clearNotice = notify == false ||
            updateLastGeneratedDate ||
            previous?.ledgerId != ledgerId ||
            previous?.type != type ||
            previous?.categoryId != categoryId ||
            previous?.accountId != accountId ||
            previous?.toAccountId != toAccountId ||
            previous?.note != note;
        await (db.update(db.recurringTransactions)
              ..where((t) => t.id.equals(id) & t.cloudHandoffKey.isNull()))
            .write(
          RecurringTransactionsCompanion(
            ledgerId: d.Value(ledgerId),
            type: d.Value(type),
            amount: d.Value(amount),
            categoryId: d.Value(categoryId),
            accountId: d.Value(accountId),
            toAccountId: d.Value(toAccountId),
            note: d.Value(note),
            frequency: d.Value(frequency),
            interval: d.Value(interval),
            dayOfMonth: d.Value(dayOfMonth),
            dayOfWeek: d.Value(dayOfWeek),
            monthOfYear: d.Value(monthOfYear),
            startDate: d.Value(_dateOnly(startDate)),
            endDate: d.Value(endDate == null ? null : _dateOnly(endDate)),
            enabled:
                enabled != null ? d.Value(enabled) : const d.Value.absent(),
            executionMode: d.Value.absentIfNull(executionMode),
            reminderDays: executionMode != null || reminderDays != null
                ? d.Value(reminderDays)
                : const d.Value.absent(),
            notifyAfter: d.Value.absentIfNull(notify),
            postedNoticeAt:
                clearNotice ? const d.Value(null) : const d.Value.absent(),
            postedNoticeAmount:
                clearNotice ? const d.Value(null) : const d.Value.absent(),
            postedNoticeCurrency:
                clearNotice ? const d.Value(null) : const d.Value.absent(),
            lastSkippedDate: updateLastGeneratedDate
                ? const d.Value(null)
                : const d.Value.absent(),
            lastGeneratedDate: updateLastGeneratedDate
                ? d.Value(lastGeneratedDate == null
                    ? null
                    : _dateOnly(lastGeneratedDate))
                : const d.Value.absent(),
            // null 即写 NULL(改回本位币要能清掉旧外币),与本方法其它字段同语义
            currencyCode: d.Value(_normalizeCurrency(currencyCode)),
            tagSyncIdsJson:
                tags == null ? const d.Value.absent() : d.Value(tags),
            updatedAt: d.Value(DateTime.now()),
          ),
        );
      });

  @override
  Future<void> deleteRecurringTransaction(int id) async {
    await (db.delete(db.recurringTransactions)
          ..where((t) => t.id.equals(id) & t.cloudHandoffKey.isNull()))
        .go();
  }

  @override
  Future<void> toggleRecurringTransaction(int id, bool enabled) async {
    await (db.update(db.recurringTransactions)
          ..where((t) => t.id.equals(id) & t.cloudHandoffKey.isNull()))
        .write(RecurringTransactionsCompanion(
      enabled: d.Value(enabled),
      updatedAt: d.Value(DateTime.now()),
    ));
  }

  @override
  Future<void> updateLastGeneratedDate(int id, DateTime date) async {
    await (db.update(db.recurringTransactions)
          ..where((t) => t.id.equals(id) & t.cloudHandoffKey.isNull()))
        .write(RecurringTransactionsCompanion(
      lastGeneratedDate: d.Value(_dateOnly(date)),
      updatedAt: d.Value(DateTime.now()),
    ));
  }

  @override
  Future<int> getActiveRecurringCountByAccount(int accountId) async {
    final rows = await (db.select(db.recurringTransactions)
          ..where((t) =>
              t.enabled.equals(true) &
              (t.accountId.equals(accountId) |
                  t.toAccountId.equals(accountId))))
        .get();
    return rows.length;
  }

  @override
  Stream<List<RecurringTransaction>> watchAllRecurringTransactions() {
    return (db.select(db.recurringTransactions)
          ..where((t) => t.cloudHandoffKey.isNull()))
        .watch();
  }

  @override
  Stream<List<RecurringTransaction>> watchRecurringTransactionsByLedger(
      int ledgerId) {
    return (db.select(db.recurringTransactions)
          ..where((t) =>
              (t.ledgerId.equals(ledgerId) & t.cloudHandoffKey.isNull())))
        .watch();
  }

  @override
  Future<void> batchInsertRecurringTransactions(
      List<RecurringTransactionsCompanion> items) async {
    await db.batch((batch) {
      batch.insertAll(db.recurringTransactions, items);
    });
  }
}
