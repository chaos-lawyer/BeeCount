import 'financial_reporting_sql.dart';
import '../../../models/financial_amounts.dart';
import 'package:drift/drift.dart' as d;
import 'package:uuid/uuid.dart';

import '../../db.dart';
import '../budget_repository.dart';
import '../../../utils/month_range.dart';

const _uuid = Uuid();

/// 本地预算Repository实现
/// 基于 Drift 数据库实现
///
/// 这里 NOT 直接调 changeTracker;changeTracker 的注入是通过 LocalRepository
/// 包装层(lib/data/repositories/local/local_repository.dart)在 CRUD 前后
/// 统一 recordChange,保持跟 transaction / account 的代码结构一致。
class LocalBudgetRepository implements BudgetRepository {
  final BeeDatabase db;

  LocalBudgetRepository(this.db);

  Future<Ledger?> _budgetLedger(int ledgerId) async {
    try {
      return await (db.select(db.ledgers)..where((l) => l.id.equals(ledgerId)))
          .getSingleOrNull();
    } catch (_) {
      return null;
    }
  }

  // ============================================
  // 基础 CRUD 操作
  // ============================================

  @override
  Future<int> createBudget({
    required int ledgerId,
    required String type,
    int? categoryId,
    required double amount,
    String period = 'monthly',
    int startDay = 1,
  }) async {
    // 每条新建预算分配一个 UUID,跨设备 LWW 用。syncId 在 DB schema 上允许
    // NULL,只是为了 v22 migration 对老数据兼容;新建走这里永远填。
    return await db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            ledgerId: ledgerId,
            type: d.Value(type),
            categoryId: d.Value(categoryId),
            amount: amount,
            period: d.Value(period),
            startDay: d.Value(startDay),
            syncId: d.Value(_uuid.v4()),
          ),
        );
  }

  @override
  Future<void> updateBudget(
    int id, {
    double? amount,
    int? startDay,
    bool? enabled,
  }) async {
    await (db.update(db.budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(
        amount: amount != null ? d.Value(amount) : const d.Value.absent(),
        startDay: startDay != null ? d.Value(startDay) : const d.Value.absent(),
        enabled: enabled != null ? d.Value(enabled) : const d.Value.absent(),
        updatedAt: d.Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> deleteBudget(int id) async {
    // 先获取预算信息，判断是否为总预算
    final budget = await (db.select(db.budgets)..where((b) => b.id.equals(id)))
        .getSingleOrNull();

    if (budget == null) return;

    if (budget.type == 'total') {
      // 删除总预算时，同时删除该账本的所有分类预算
      await (db.delete(db.budgets)
            ..where((b) => b.ledgerId.equals(budget.ledgerId)))
          .go();
    } else {
      // 删除单个分类预算
      await (db.delete(db.budgets)..where((b) => b.id.equals(id))).go();
    }
  }

  @override
  Future<Budget?> getTotalBudget(int ledgerId) async {
    // 使用 .get() 然后取第一个，避免多条脏数据时报错
    final budgets = await (db.select(db.budgets)
          ..where((b) =>
              b.ledgerId.equals(ledgerId) &
              b.type.equals('total') &
              b.enabled.equals(true))
          ..orderBy([(b) => d.OrderingTerm(expression: b.createdAt)]))
        .get();
    return budgets.firstOrNull;
  }

  @override
  Future<List<Budget>> getCategoryBudgets(int ledgerId) async {
    return await (db.select(db.budgets)
          ..where((b) =>
              b.ledgerId.equals(ledgerId) &
              b.type.equals('category') &
              b.enabled.equals(true)))
        .get();
  }

  @override
  Future<Budget?> getBudgetByCategory(int ledgerId, int categoryId) async {
    return await (db.select(db.budgets)
          ..where((b) =>
              b.ledgerId.equals(ledgerId) &
              b.type.equals('category') &
              b.categoryId.equals(categoryId) &
              b.enabled.equals(true)))
        .getSingleOrNull();
  }

  @override
  Future<List<Budget>> getAllBudgets(int ledgerId) async {
    return await (db.select(db.budgets)
          ..where((b) => b.ledgerId.equals(ledgerId))
          ..orderBy([
            (b) => d.OrderingTerm(expression: b.type),
            (b) => d.OrderingTerm(expression: b.createdAt),
          ]))
        .get();
  }

  @override
  Future<List<Budget>> getAllBudgetsForExport() async {
    return await (db.select(db.budgets)
          ..orderBy([
            (b) => d.OrderingTerm(expression: b.ledgerId),
            (b) => d.OrderingTerm(expression: b.type),
            (b) => d.OrderingTerm(expression: b.createdAt),
          ]))
        .get();
  }

  // ============================================
  // 预算统计
  // ============================================

  @override
  Future<BudgetUsage> getBudgetUsage(int budgetId, DateTime month) async {
    final budget = await (db.select(db.budgets)
          ..where((b) => b.id.equals(budgetId)))
        .getSingleOrNull();

    if (budget == null) {
      return BudgetUsage(used: 0, budget: 0);
    }

    // 预算周期跟随账本 monthStartDay(设计 D5:budget.startDay 弃用,列保留
    // 兼容历史同步数据)。month 参数语义 = 「包含该日期的周期」,调用方传 now
    // (见 budget_providers.dart)。
    final ledger = await _budgetLedger(budget.ledgerId);
    return _getBudgetUsage(
        budget, periodContaining(month, ledger?.monthStartDay ?? 1));
  }

  Future<BudgetUsage> _getBudgetUsage(Budget budget, DateRange range) async {
    final startDate = range.start;
    final endDate = range.end;

    // 查询该周期内的支出
    double used = 0;
    if (budget.type == 'total') {
      // 总预算：统计所有支出
      final result = await db.customSelect(
        '''
        SELECT COALESCE(SUM($netExpenseSql), 0) as total
        FROM transactions
        WHERE ledger_id = ?
          AND type = 'expense'
          AND exclude_from_budget = 0
          AND $valuedPostingSql AND $recognizedExpenseSql
          AND happened_at >= ?
          AND happened_at < ?
        ''',
        variables: [
          d.Variable.withInt(budget.ledgerId),
          d.Variable.withDateTime(startDate),
          d.Variable.withDateTime(endDate),
        ],
        readsFrom: {db.transactions},
      ).getSingle();
      used = _parseDouble(result.data['total']);
    } else {
      final totals = await _categoryTotals(budget.ledgerId, range);
      used = totals.used[budget.categoryId] ?? 0.0;
    }

    return BudgetUsage(used: used, budget: budget.amount);
  }

  @override
  Future<BudgetOverview> getBudgetOverview(int ledgerId, DateTime month) async {
    final ledger = await _budgetLedger(ledgerId);
    final startDay = ledger?.monthStartDay ?? 1;
    final period = periodContaining(month, startDay);
    final totalBudget = await getTotalBudget(ledgerId);
    final totalUsage =
        totalBudget == null ? null : await _getBudgetUsage(totalBudget, period);
    final categoryUsages = await _getCategoryBudgetUsages(ledgerId, period);

    // month 是统计锚点。按本地日历含当天计算，避免时分秒、夏令时和设备时钟
    // 让同一个账期在打开预留后多出一天。
    final daysRemaining =
        DateTime.utc(period.end.year, period.end.month, period.end.day)
            .difference(DateTime.utc(month.year, month.month, month.day))
            .inDays;

    // 计算日均可用
    final remaining = totalUsage?.remaining ?? 0;
    final dailyAvailable = daysRemaining > 0 ? remaining / daysRemaining : 0.0;

    return BudgetOverview(
      totalBudget: totalUsage,
      categoryBudgets: categoryUsages,
      daysRemaining: daysRemaining,
      dailyAvailable: dailyAvailable > 0 ? dailyAvailable : 0,
      scope: ledger == null
          ? null
          : (ledgerId: ledgerId, currency: ledger.currency, period: period),
      totalBudgetSyncId: totalBudget?.syncId,
    );
  }

  @override
  Future<List<CategoryBudgetUsage>> getCategoryBudgetUsages(
    int ledgerId,
    DateTime month,
  ) async {
    final ledger = await _budgetLedger(ledgerId);
    return _getCategoryBudgetUsages(
        ledgerId, periodContaining(month, ledger?.monthStartDay ?? 1));
  }

  // All budgets in a period share the same aggregates. A split entry is
  // posted to its parts only; each child rolls up once into its parent.
  Future<({Map<int, Category> categories, Map<int, double> used})>
      _categoryTotals(int ledgerId, DateRange period) async {
    final categories = {
      for (final c in await db.select(db.categories).get()) c.id: c
    };
    final bySync = {
      for (final c in categories.values)
        if (c.syncId != null) c.syncId!: c.id
    };
    final used = <int, double>{};
    void add(int? key, double value) {
      if (key == null) return;
      used[key] = (used[key] ?? 0) + value;
      final parent = categories[key]?.parentId;
      if (parent != null) used[parent] = (used[parent] ?? 0) + value;
    }

    const criteria = """
      FROM transactions WHERE ledger_id = ? AND type = 'expense'
        AND exclude_from_budget = 0 AND $valuedPostingSql AND $recognizedExpenseSql
        AND happened_at >= ? AND happened_at < ?
    """;
    final variables = [
      d.Variable.withInt(ledgerId),
      d.Variable.withDateTime(period.start),
      d.Variable.withDateTime(period.end),
    ];
    const split = r"json_extract(financial_details_json, '$.splits')";
    final groups = await db.customSelect(
        'SELECT category_id, SUM($netExpenseSql) AS used $criteria AND $split IS NULL GROUP BY category_id',
        variables: variables,
        readsFrom: {db.transactions}).get();
    for (final row in groups) {
      add(row.readNullable<int>('category_id'), row.read<double>('used'));
    }
    final parts = await db.customSelect(
        'SELECT financial_details_json, COALESCE(native_amount,amount) AS gross, $netExpenseSql AS used $criteria AND $split IS NOT NULL',
        variables: variables,
        readsFrom: {db.transactions}).get();
    for (final row in parts) {
      final detail = FinancialDetails.fromStorage(
          row.read<String>('financial_details_json'));
      final amounts = detail.categoryAmounts(row.read<double>('used'),
          gross: row.read<double>('gross'));
      for (final part in amounts.entries) {
        add(bySync[part.key], part.value);
      }
    }
    return (categories: categories, used: used);
  }

  /// Match the same postings used by the budget, including post-period
  /// receipts, and return excluded entries separately for review.
  Future<List<({Transaction tx, double net, double refunded, bool excluded})>>
      categoryPostings(BudgetPeriodScope scope, int categoryId) async {
    final categories = await (db.select(db.categories)
          ..where(
              (c) => c.id.equals(categoryId) | c.parentId.equals(categoryId)))
        .get();
    final ids = categories.map((c) => c.id).toSet();
    final keys = categories.map((c) => c.syncId).whereType<String>().toSet();
    final rows = await db.customSelect("""
      SELECT *, $netExpenseSql AS posted, ($valuedPostingSql AND $recognizedExpenseSql) AS recognized
      FROM transactions
      WHERE ledger_id=? AND type='expense' AND happened_at>=? AND happened_at<?
      ORDER BY happened_at DESC, id DESC
    """, variables: [
      d.Variable.withInt(scope.ledgerId),
      d.Variable.withDateTime(scope.period.start),
      d.Variable.withDateTime(scope.period.end),
    ], readsFrom: {
      db.transactions
    }).get();
    final result =
        <({Transaction tx, double net, double refunded, bool excluded})>[];
    for (final row in rows) {
      final tx = db.transactions.map(row.data);
      final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
      final paid = tx.nativeAmount ?? tx.amount;
      final net = row.read<double>('posted');
      if (details.splits.isEmpty
          ? !ids.contains(tx.categoryId) &&
              !keys.contains(tx.categorySyncIdOverride)
          : !details.splits.any((p) => keys.contains(p.categoryId))) {
        continue;
      }
      double portion(double amount) => details.splits.isEmpty
          ? amount
          : details
              .categoryAmounts(amount, gross: paid)
              .entries
              .where((e) => keys.contains(e.key))
              .fold<double>(0, (a, b) => a + b.value);
      final used = portion(net);
      result.add((
        tx: tx,
        net: used,
        refunded: portion(paid) - used,
        excluded: tx.excludeFromBudget || row.read<int>('recognized') == 0
      ));
    }
    return result;
  }

  Future<List<CategoryBudgetUsage>> _getCategoryBudgetUsages(
    int ledgerId,
    DateRange period,
  ) async {
    final budgets = await getCategoryBudgets(ledgerId);
    if (budgets.isEmpty) return [];
    final result = <CategoryBudgetUsage>[];
    final totals = await _categoryTotals(ledgerId, period);
    for (final budget in budgets) {
      final category = totals.categories[budget.categoryId];
      if (category == null) continue;
      final usage = BudgetUsage(
          used: totals.used[category.id] ?? 0, budget: budget.amount);

      result.add(CategoryBudgetUsage(
        budgetId: budget.id,
        categoryId: category.id,
        categoryName: category.name,
        categoryIcon: category.icon,
        // 透传完整 Category 给 UI,让 CategoryBudgetTile 能用 CategoryIconWidget
        // 渲染 iconType='custom' 的自定义图片图标(只有 categoryIcon 字符串时
        // 走 CategoryService.getCategoryIcon switch,自定义路径会兜底成
        // Icons.category 通用占位 — 这是用户报"分类预算图标不正确"的根因)。
        category: category,
        usage: usage,
      ));
    }

    // 按使用率降序排列
    result.sort((a, b) => b.usage.rate.compareTo(a.usage.rate));

    return result;
  }

  // ============================================
  // 监听
  // ============================================

  @override
  Stream<List<Budget>> watchBudgets(int ledgerId) {
    return (db.select(db.budgets)
          ..where((b) => b.ledgerId.equals(ledgerId))
          ..orderBy([
            (b) => d.OrderingTerm(expression: b.type),
            (b) => d.OrderingTerm(expression: b.createdAt),
          ]))
        .watch();
  }

  // ============================================
  // 辅助方法
  // ============================================

  double _parseDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is num) return v.toDouble();
    return 0.0;
  }
}
