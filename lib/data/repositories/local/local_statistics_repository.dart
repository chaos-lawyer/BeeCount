import 'package:drift/drift.dart' as d;

import '../../db.dart';
import '../../../utils/month_range.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../../utils/app_localizations_resolver.dart';
import '../statistics_repository.dart';
import '../../../models/financial_amounts.dart';
import 'financial_reporting_sql.dart';

// Keep the time bounds on the original indexed column. Resolve the reporting
// amount per posting, including linked receipts outside the selected period.
const _reportingWhere = """
  WHERE ledger_id = ?1 AND (type = ?2 OR (?2 = 'expense' AND $reportingFeeSql))
    AND ($recognizedPostingSql)
""";

// Ordinary postings cross the database isolate once per category. Only split
// expenses need their own JSON and gross amount for per-transaction rounding.
const reportingCategoriesSql = """
  WITH grouped AS (
    SELECT type, category_id, category_sync_id_override,
      CASE WHEN type = 'expense'
         AND json_array_length(financial_details_json, '\$.splits') > 0
        THEN id END AS split_id,
      SUM($reportingAmountSql) AS total
    FROM transactions
    $_reportingWhere AND happened_at >= ?3 AND happened_at < ?4
    GROUP BY type, category_id, category_sync_id_override, split_id
  )
  SELECT grouped.type, grouped.category_sync_id_override, grouped.total,
    c.id, c.name, c.icon, c.parent_id, c.level,
    split.financial_details_json, COALESCE(split.native_amount, split.amount) AS gross
  FROM grouped
  LEFT JOIN categories c ON c.id = grouped.category_id
  LEFT JOIN transactions split ON split.id = grouped.split_id
""";

const reportingSeriesSql = """
  SELECT CAST(strftime(?3, happened_at, 'unixepoch', 'localtime', ?4)
              AS INTEGER) AS bucket,
         SUM($reportingAmountSql) AS total
  FROM transactions
  $_reportingWhere
""";

/// 本地统计Repository实现
/// 基于 Drift 数据库实现
class LocalStatisticsRepository implements StatisticsRepository {
  final BeeDatabase db;

  LocalStatisticsRepository(this.db);

  @override
  Future<List<({int? id, String name, String? icon, double total})>>
      totalsByCategory({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    final rows = await totalsByCategoryWithHierarchy(
        ledgerId: ledgerId, type: type, start: start, end: end);
    return [
      for (final r in rows)
        (id: r.id, name: r.name, icon: r.icon, total: r.total)
    ];
  }

  /// 加载当前账本的 SharedLedger 分类索引(by syncId)。单人账本返回空 map,
  /// 共享账本返回 Owner user-global 的镜像。
  Future<Map<String, SharedLedgerCategory>> _loadSharedCategoriesForLedger(
      int ledgerId) async {
    final ledger = await (db.select(db.ledgers)
          ..where((l) => l.id.equals(ledgerId)))
        .getSingleOrNull();
    final syncId = ledger?.syncId;
    if (syncId == null || syncId.isEmpty) return const {};
    final rows = await (db.select(db.sharedLedgerCategories)
          ..where((t) => t.ledgerSyncId.equals(syncId)))
        .get();
    return {for (final r in rows) r.syncId: r};
  }

  @override
  Future<Map<int, Category>> getSharedSyntheticCategoriesForLedger(
      int ledgerId) async {
    final shared = await _loadSharedCategoriesForLedger(ledgerId);
    if (shared.isEmpty) return const {};
    return {
      for (final s in shared.values)
        syntheticIdForSyncId(s.syncId): Category(
          id: syntheticIdForSyncId(s.syncId),
          name: s.name,
          kind: s.kind,
          icon: s.icon,
          sortOrder: s.sortOrder,
          // §7 二级分类 hierarchy:转 synthetic 父 id,让 analytics 的
          // L2→L1 rollup 找到 SharedLedger* 父分类(主表查不到这些 negative id)。
          parentId: (s.parentSyncId != null && s.parentSyncId!.isNotEmpty)
              ? syntheticIdForSyncId(s.parentSyncId!)
              : null,
          level: s.level,
          iconType: s.iconType,
          customIconPath: s.iconType == 'custom' && s.iconCloudSha256 != null
              ? 'custom_icons/shared_${s.iconCloudSha256}.png'
              : null,
          communityIconId: null,
          syncId: s.syncId,
        )
    };
  }

  @override
  Future<
      List<
          ({
            int? id,
            String name,
            String? icon,
            int? parentId,
            int level,
            double total
          })>> totalsByCategoryWithHierarchy({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    final rows = await db.customSelect(reportingCategoriesSql, variables: [
      d.Variable.withInt(ledgerId),
      d.Variable.withString(type),
      d.Variable.withDateTime(start),
      d.Variable.withDateTime(end),
    ], readsFrom: {
      db.transactions,
      db.categories
    }).get();
    if (rows.isEmpty) return const [];
    final shared = await _loadSharedCategoriesForLedger(ledgerId);
    final map = <int?, double>{};
    final categoryInfo =
        <int?, ({String name, String? icon, int? parentId, int level})>{};

    // Resolve every split category at once, including renamed and shared rows.
    final splits = <d.QueryRow, FinancialDetails>{};
    final keys = <String>{};
    for (final row in rows) {
      final json = row.readNullable<String>('financial_details_json');
      if (json == null) continue;
      final detail = FinancialDetails.fromStorage(json);
      splits[row] = detail;
      keys.addAll(detail.splits.map((part) => part.categoryId));
    }
    final localCategories = <String, Category>{};
    if (keys.isNotEmpty) {
      final categories = await (db.select(db.categories)
            ..where((c) => c.kind.equals('expense')))
          .get();
      for (final category in categories) {
        if (keys.contains(category.syncId)) {
          localCategories[category.syncId!] = category;
        }
      }
    }

    for (final r in rows) {
      final amount = r.read<double>('total');
      final override = r.readNullable<String>('category_sync_id_override');
      int? id = r.readNullable<int>('id');

      final detail = splits[r];
      if (detail != null) {
        final amounts =
            detail.categoryAmounts(amount, gross: r.read<double>('gross'));
        for (final part in detail.splits) {
          final local = localCategories[part.categoryId];
          final remote = shared[part.categoryId];
          final key = local?.id ?? syntheticIdForSyncId(part.categoryId);
          final parent = remote?.parentSyncId;
          categoryInfo[key] = (
            name: local?.name ?? remote?.name ?? part.categoryName,
            icon: local?.icon ?? remote?.icon,
            parentId: local?.parentId ??
                (parent == null || parent.isEmpty
                    ? null
                    : syntheticIdForSyncId(parent)),
            level: local?.level ?? remote?.level ?? 1,
          );
          map[key] = (map[key] ?? 0) + amounts[part.categoryId]!;
        }
        continue;
      }

      if (r.read<String>('type') == 'transfer' && type == 'expense') {
        id = transferFeeCategoryId;
        categoryInfo[id] = (
          name: resolveAppLocalizations(null).reportTransferFee,
          icon: null,
          parentId: null,
          level: 1,
        );
      } else if (id != null) {
        categoryInfo[id] = (
          name: r.read<String>('name'),
          icon: r.readNullable<String>('icon'),
          parentId: r.readNullable<int>('parent_id'),
          level: r.read<int>('level'),
        );
      } else if (override != null && shared[override] != null) {
        // §7 共享账本:Editor 写的 tx 用 categorySyncIdOverride 指向 Owner
        // 的分类,主表 join 不到,查 SharedLedger* 兜底。用 synthetic 负 id
        // 做聚合 key,跟 picker filter 保持一致。
        // §7 二级分类 hierarchy:Phase 2 加了 parent_sync_id 后,L2 SharedLedger*
        // 行有父分类 syncId — 转 synthetic 负 id 写入 parentId,让 analytics
        // 的 L2→L1 rollup 正确累加,而不是把 L2 当 orphan 丢掉。
        final s = shared[override]!;
        id = syntheticIdForSyncId(s.syncId);
        final pSyncId = s.parentSyncId;
        final parentSyntheticId = (pSyncId != null && pSyncId.isNotEmpty)
            ? syntheticIdForSyncId(pSyncId)
            : null;
        categoryInfo[id] = (
          name: s.name,
          icon: s.icon,
          parentId: parentSyntheticId,
          level: s.level,
        );
      } else {
        categoryInfo[id] = (
          name: resolveAppLocalizations(null).commonUncategorized,
          icon: null,
          parentId: null,
          level: 1,
        );
      }

      map.update(id, (v) => v + amount, ifAbsent: () => amount);
    }

    final list = map.entries.map((e) {
      final info = categoryInfo[e.key]!;
      return (
        id: e.key,
        name: info.name,
        icon: info.icon,
        parentId: info.parentId,
        level: info.level,
        total: e.value,
      );
    }).toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    return list;
  }

  /// Group on the local calendar. Shifting by startDay - 1 civil days is
  /// equivalent to labelForDate for a 1-28 month start, including January.
  Future<Map<int, double>> _series(int ledgerId, String type, String pattern,
      {DateTime? start, DateTime? end, int startDay = 1}) async {
    final rows = await db.customSelect(
      '$reportingSeriesSql'
      '${start == null ? '' : ' AND happened_at >= ?'}'
      '${end == null ? '' : ' AND happened_at < ?'} GROUP BY bucket',
      variables: [
        d.Variable.withInt(ledgerId),
        d.Variable.withString(type),
        d.Variable.withString(pattern),
        d.Variable.withString('${1 - startDay} days'),
        if (start != null) d.Variable.withDateTime(start),
        if (end != null) d.Variable.withDateTime(end),
      ],
      readsFrom: {db.transactions},
    ).get();
    return {
      for (final r in rows) r.read<int>('bucket'): r.read<double>('total')
    };
  }

  @override
  Future<List<({DateTime day, double total})>> totalsByDay({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    final map = await _series(ledgerId, type, '%Y%m%d', start: start, end: end);
    return [
      for (var d = DateTime(start.year, start.month, start.day);
          d.isBefore(end);
          d = DateTime(d.year, d.month, d.day + 1))
        (day: d, total: map[d.year * 10000 + d.month * 100 + d.day] ?? 0.0),
    ];
  }

  @override
  Future<List<({DateTime month, double total})>> totalsByMonth({
    required int ledgerId,
    required String type,
    required int year,
    DateTime? endExclusive,
  }) async {
    final sd = await _monthStartDayOf(ledgerId);
    final yr = yearRangeFor(year, sd);
    final cutoff = endExclusive != null && endExclusive.isBefore(yr.end)
        ? endExclusive
        : yr.end;
    final map = await _series(ledgerId, type, '%m',
        start: yr.start, end: cutoff, startDay: sd);
    return [
      for (int m = 1; m <= 12; m++)
        (month: DateTime(year, m, 1), total: map[m] ?? 0.0),
    ];
  }

  @override
  Future<List<({int year, double total})>> totalsByYearSeries({
    required int ledgerId,
    required String type,
    DateTime? endExclusive,
  }) async {
    final sd = await _monthStartDayOf(ledgerId);
    final map =
        await _series(ledgerId, type, '%Y', end: endExclusive, startDay: sd);
    if (map.isEmpty) return const [];
    final years = map.keys.toList()..sort();
    return [
      for (var y = years.first; y <= years.last; y++)
        (year: y, total: map[y] ?? 0.0),
    ];
  }

  @override
  Future<List<({DateTime month, double total})>> totalsByMonthInRange({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    if (!start.isBefore(end)) return const [];
    final map = await _series(ledgerId, type, '%Y%m', start: start, end: end);
    return [
      for (var m = DateTime(start.year, start.month);
          m.isBefore(end);
          m = DateTime(m.year, m.month + 1))
        (month: m, total: map[m.year * 100 + m.month] ?? 0.0),
    ];
  }

  @override
  Future<List<({int year, double total})>> totalsByYearInRange({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    if (!start.isBefore(end)) return const [];
    final map = await _series(ledgerId, type, '%Y', start: start, end: end);
    return [
      for (var y = start.year; DateTime(y).isBefore(end); y++)
        (year: y, total: map[y] ?? 0.0),
    ];
  }

  @override
  Future<(double income, double expense)> totalsInRange({
    required int ledgerId,
    required DateTime start,
    required DateTime end,
  }) async {
    // 使用 SQL 聚合查询，比查出全部数据再累加快得多
    final result = await db.customSelect(
      '''
      SELECT $reportingTotalsSql
      FROM transactions
      WHERE ledger_id = ?1 AND happened_at >= ?2 AND happened_at < ?3
      ''',
      variables: [
        d.Variable<int>(ledgerId),
        d.Variable<DateTime>(start),
        d.Variable<DateTime>(end),
      ],
      readsFrom: {db.transactions},
    ).getSingle();

    final income = (result.data['income'] as num?)?.toDouble() ?? 0.0;
    final expense = (result.data['expense'] as num?)?.toDouble() ?? 0.0;
    return (income, expense);
  }

  /// 读取账本的自定义每月起始日(1-28);账本缺失或查询异常时按 1(自然月)降级
  /// —— watch 流经 Stream.fromFuture 包裹,这里抛错会让流永久进 error 态。
  Future<int> _monthStartDayOf(int ledgerId) async {
    try {
      final row = await (db.select(db.ledgers)
            ..where((l) => l.id.equals(ledgerId)))
          .getSingleOrNull();
      return (row?.monthStartDay ?? 1).clamp(1, 28);
    } catch (_) {
      return 1;
    }
  }

  @override
  Future<(double income, double expense)> monthlyTotals({
    required int ledgerId,
    required DateTime month,
  }) async {
    final sd = await _monthStartDayOf(ledgerId);
    final range = periodForLabel(month.year, month.month, sd);
    return totalsInRange(
        ledgerId: ledgerId, start: range.start, end: range.end);
  }

  @override
  Future<(double income, double expense)> yearlyTotals({
    required int ledgerId,
    required int year,
  }) async {
    final sd = await _monthStartDayOf(ledgerId);
    final range = yearRangeFor(year, sd);
    return totalsInRange(
        ledgerId: ledgerId, start: range.start, end: range.end);
  }
}
