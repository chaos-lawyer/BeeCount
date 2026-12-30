import 'package:drift/drift.dart' as d;
import 'package:uuid/uuid.dart';

import '../../db.dart';
import '../../../models/financial_amounts.dart';
import '../ledger_repository.dart';
import '../../../utils/app_localizations_resolver.dart';

const _uuid = Uuid();

/// 本地账本Repository实现
/// 基于 Drift 数据库实现
class LocalLedgerRepository implements LedgerRepository {
  final BeeDatabase db;

  LocalLedgerRepository(this.db);

  @override
  Stream<List<Ledger>> watchLedgers() => db.select(db.ledgers).watch();

  @override
  Future<List<Ledger>> getAllLedgers() async {
    return db.select(db.ledgers).get();
  }

  @override
  Future<Ledger?> getLedgerById(int id) async {
    final query = db.select(db.ledgers)..where((l) => l.id.equals(id));
    final results = await query.get();
    return results.isEmpty ? null : results.first;
  }

  @override
  Future<int> getLedgerCount() async {
    final row = await db.customSelect('SELECT COUNT(*) AS c FROM ledgers',
        readsFrom: {db.ledgers}).getSingle();
    final v = row.data['c'];
    if (v is int) return v;
    if (v is BigInt) return v.toInt();
    return 0;
  }

  @override
  Future<int> ledgerCount() => getLedgerCount();

  @override
  Future<({int dayCount, int txCount})> getCountsForLedger({
    required int ledgerId,
  }) async {
    final txRow = await db.customSelect(
        'SELECT COUNT(*) AS c FROM transactions WHERE ledger_id = ?1',
        variables: [d.Variable.withInt(ledgerId)],
        readsFrom: {db.transactions}).getSingle();
    // 计算记账天数：今天 - 第一笔记账日期 + 1
    final dayRow = await db.customSelect("""
      SELECT CASE
        WHEN MIN(happened_at) IS NULL THEN 0
        ELSE CAST(julianday('now', 'localtime') - julianday(MIN(happened_at), 'unixepoch', 'localtime') + 1 AS INTEGER)
      END AS c
      FROM transactions WHERE ledger_id = ?1
      """,
        variables: [d.Variable.withInt(ledgerId)],
        readsFrom: {db.transactions}).getSingle();

    int parse(dynamic v) {
      if (v is int) return v;
      if (v is BigInt) return v.toInt();
      if (v is num) return v.toInt();
      return 0;
    }

    return (dayCount: parse(dayRow.data['c']), txCount: parse(txRow.data['c']));
  }

  @override
  Future<({int dayCount, int txCount})> getCountsAll() async {
    final txRow = await db.customSelect(
      'SELECT COUNT(*) AS c FROM transactions',
      readsFrom: {db.transactions},
    ).getSingle();
    // 计算记账天数：今天 - 第一笔记账日期 + 1
    final dayRow = await db.customSelect(
      """
      SELECT CASE
        WHEN MIN(happened_at) IS NULL THEN 0
        ELSE CAST(julianday('now', 'localtime') - julianday(MIN(happened_at), 'unixepoch', 'localtime') + 1 AS INTEGER)
      END AS c
      FROM transactions
      """,
      readsFrom: {db.transactions},
    ).getSingle();

    int parse(dynamic v) {
      if (v is int) return v;
      if (v is BigInt) return v.toInt();
      if (v is num) return v.toInt();
      return 0;
    }

    return (dayCount: parse(dayRow.data['c']), txCount: parse(txRow.data['c']));
  }

  // Preserve the balance semantics of getLedgerStats, including converted
  // transfer discounts and fees. Do not deserialize the entire journal.
  static const _balanceSql = r'''
    TOTAL(CASE
          WHEN type = 'income' THEN COALESCE(native_amount, amount)
          WHEN type = 'expense' THEN -COALESCE(native_amount, amount)
          WHEN type = 'transfer' AND json_valid(financial_details_json)
            THEN (COALESCE(json_extract(financial_details_json, '$.discount_minor'), 0)
                - COALESCE(json_extract(financial_details_json, '$.fee_minor'), 0))
                / 100.0 * COALESCE(1.0 * native_amount / NULLIF(amount, 0), 1)
          ELSE 0 END)
  ''';

  /// Subscribe to rows and totals in one consistent database snapshot.
  Stream<List<({Ledger ledger, int count, double balance})>> watchSummaries() {
    return db.customSelect('''
      SELECT l.*, COALESCE(t.n, 0) AS tx_count, COALESCE(t.balance, 0.0) AS total_balance
      FROM ledgers l LEFT JOIN (
        SELECT ledger_id, COUNT(*) AS n, $_balanceSql AS balance
        FROM transactions GROUP BY ledger_id
      ) t ON t.ledger_id = l.id ORDER BY l.id
    ''', readsFrom: {db.ledgers, db.transactions}).watch().map((rows) => [
      for (final row in rows)
        (
          ledger: db.ledgers.map(row.data),
          count: row.read<int>('tx_count'),
          balance: row.read<double>('total_balance'),
        ),
    ]);
  }

  @override
  Future<({double balance, int transactionCount})> getLedgerStats({
    required int ledgerId,
    bool accountFeatureEnabled = true,
    List<Transaction>? transactions,
  }) async {
    if (transactions == null) {
      // Management and picker only need the aggregate. Keep transfer fees
      // in base currency, exactly as in the in-memory calculation below.
      final row = await db.customSelect('''
        SELECT COUNT(*) AS n, $_balanceSql AS balance
        FROM transactions WHERE ledger_id = ?1
      ''', variables: [d.Variable.withInt(ledgerId)],
          readsFrom: {db.transactions}).getSingle();
      return (transactionCount: row.read<int>('n'), balance: row.read<double>('balance'));
    }
    final rows = transactions;

    // 交易数
    final transactionCount = rows.length;

    // v1.15.0: 账户独立后，账本余额仅计算交易收支，不再叠加账户初始余额
    double balance = 0.0;

    // 账本余额 = 跨账户收支汇总 → 账本维度,读折算值 nativeAmount(?? amount
    // 兜底,单币种账本 native==amount 结果不变)。原先裸加 t.amount 在多币种
    // 账本下把不同币种原值直接相加(CNY+JPY),且改主币种后不随折算更新。
    for (final t in rows) {
      final v = t.nativeAmount ?? t.amount;
      if (t.type == 'income') {
        balance += v;
      } else if (t.type == 'expense') {
        balance -= v;
      } else if (t.type == 'transfer' && t.financialDetailsJson != null) {
        final detail = FinancialDetails.fromStorage(t.financialDetailsJson);
        final rate = t.amount == 0 ? 1 : v / t.amount;
        balance += (detail.discount - detail.fee) / 100 * rate;
      }
    }

    return (balance: balance, transactionCount: transactionCount);
  }

  @override
  Future<int> createLedger({
    required String name,
    String currency = 'CNY',
  }) async {
    // syncId 是跨设备稳定外键。新建账本必须现场写入 UUID，否则 push 侧
    // 的 `ledger.syncId ?? ledger.id.toString()` 会 fallback 到本地 int id，
    // 第二台设备本地 int id 不同 → server 会 auto-create 一个 external_id
    // 为本地 int id 字符串的 duplicate ledger。
    return db.into(db.ledgers).insert(
          LedgersCompanion.insert(
            name: name,
            currency: d.Value(currency),
            syncId: d.Value(_uuid.v4()),
          ),
        );
  }

  @override
  Future<void> updateLedgerName({required int id, required String name}) async {
    await (db.update(db.ledgers)..where((tbl) => tbl.id.equals(id))).write(
      LedgersCompanion(name: d.Value(name)),
    );
  }

  @override
  Future<void> updateLedger({
    required int id,
    String? name,
    String? currency,
    int? monthStartDay,
  }) async {
    final comp = LedgersCompanion(
      name: name != null ? d.Value(name) : const d.Value.absent(),
      currency: currency != null ? d.Value(currency) : const d.Value.absent(),
      monthStartDay: monthStartDay != null
          ? d.Value(monthStartDay.clamp(1, 28))
          : const d.Value.absent(),
    );
    await (db.update(db.ledgers)..where((tbl) => tbl.id.equals(id)))
        .write(comp);
  }

  @override
  Stream<Ledger?> watchLedger(int id) {
    return (db.select(db.ledgers)..where((l) => l.id.equals(id)))
        .watchSingleOrNull();
  }

  @override
  Future<void> deleteLedger(int id) async {
    await db.transaction(() async {
      final syncId = (await getLedgerById(id))?.syncId;
      await clearLedgerTransactions(id);
      await (db.delete(db.recurringTransactions)
            ..where((r) => r.ledgerId.equals(id)))
          .go();
      await (db.delete(db.budgets)..where((b) => b.ledgerId.equals(id))).go();
      await (db.delete(db.ledgers)..where((tbl) => tbl.id.equals(id))).go();

      // 共享镜像按云端 ID 存储。历史重复账本仍在用时不能清理；
      // 主表账户、分类、标签始终属于用户，不能按账本删除。
      if (syncId == null || syncId.isEmpty) return;
      final sameLedger = await (db.select(db.ledgers)
            ..where((l) => l.syncId.equals(syncId))
            ..limit(1))
          .getSingleOrNull();
      if (sameLedger != null) return;
      await (db.delete(db.ledgerMembers)
            ..where((m) => m.ledgerSyncId.equals(syncId)))
          .go();
      await (db.delete(db.sharedLedgerAccounts)
            ..where((a) => a.ledgerSyncId.equals(syncId)))
          .go();
      await (db.delete(db.sharedLedgerCategories)
            ..where((c) => c.ledgerSyncId.equals(syncId)))
          .go();
      await (db.delete(db.sharedLedgerTags)
            ..where((t) => t.ledgerSyncId.equals(syncId)))
          .go();
    });
  }

  @override
  Future<int> getMaxLedgerId() async {
    final row = await db.customSelect(
        'SELECT IFNULL(MAX(id), 0) AS m FROM ledgers',
        readsFrom: {db.ledgers}).getSingle();
    final v = row.data['m'];
    if (v is int) return v;
    if (v is BigInt) return v.toInt();
    if (v is num) return v.toInt();
    return 0;
  }

  @override
  Future<int> getNextFreeLedgerId() async {
    final maxId = await getMaxLedgerId();
    return maxId + 1;
  }

  @override
  Future<void> reassignLedgerId({
    required int fromId,
    required int toId,
  }) async {
    if (fromId == toId) return;
    final existsTo = await (db.select(db.ledgers)
          ..where((l) => l.id.equals(toId)))
        .getSingleOrNull();
    if (existsTo != null) {
      throw StateError(resolveAppLocalizations(null)
          .ledgerTargetIdExists(toId.toString()));
    }
    await db.transaction(() async {
      // 先迁移子表中的外键引用
      await db.customUpdate(
        'UPDATE accounts SET ledger_id = ?1 WHERE ledger_id = ?2',
        variables: [d.Variable<int>(toId), d.Variable<int>(fromId)],
        updates: {db.accounts},
      );
      await db.customUpdate(
        'UPDATE transactions SET ledger_id = ?1 WHERE ledger_id = ?2',
        variables: [d.Variable<int>(toId), d.Variable<int>(fromId)],
        updates: {db.transactions},
      );
      await db.customUpdate(
        'UPDATE recurring_transactions SET ledger_id = ?1 WHERE ledger_id = ?2',
        variables: [d.Variable<int>(toId), d.Variable<int>(fromId)],
        updates: {db.recurringTransactions},
      );
      // 再更新主表ID（SQLite 允许更新 INTEGER PRIMARY KEY 的值）
      await db.customUpdate(
        'UPDATE ledgers SET id = ?1 WHERE id = ?2',
        variables: [d.Variable<int>(toId), d.Variable<int>(fromId)],
        updates: {db.ledgers},
      );
    });
  }

  @override
  Future<int> clearLedgerTransactions(int ledgerId) =>
      db.transaction(() async {
        // 关联表没有外键级联。用子查询限定本账本，避免大账本超过 SQLite 参数上限。
        final tx = db.transactions;
        final ids = db.selectOnly(tx)
          ..addColumns([tx.id])
          ..where(tx.ledgerId.equals(ledgerId));
        final syncIds = db.selectOnly(tx)
          ..addColumns([tx.syncId])
          ..where(tx.ledgerId.equals(ledgerId) & tx.syncId.equals('').not());
        await (db.delete(db.transactionTags)
              ..where((t) => t.transactionId.isInQuery(ids)))
            .go();
        await (db.delete(db.transactionAttachments)
              ..where((a) => a.transactionId.isInQuery(ids)))
            .go();
        // 历史数据可能存在重复的同步 ID，同步标签仍被其他账本引用时保留。
        await (db.delete(db.transactionTagOverrides)
              ..where((t) =>
                  t.transactionSyncId.isInQuery(syncIds) &
                  d.notExistsQuery(db.selectOnly(tx)
                    ..addColumns([tx.id])
                    ..where(tx.syncId.equalsExp(t.transactionSyncId) &
                        tx.ledgerId.equals(ledgerId).not()))))
            .go();
        return (db.delete(tx)..where((t) => t.ledgerId.equals(ledgerId))).go();
      });

  @override
  Future<double> getTotalInitialBalance(int ledgerId) async {
    final accounts = await (db.select(db.accounts)
          ..where((a) => a.ledgerId.equals(ledgerId)))
        .get();

    double total = 0.0;
    for (final account in accounts) {
      total += account.initialBalance;
    }
    return total;
  }
}
