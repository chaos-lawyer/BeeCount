import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late ChangeTracker tracker;
  late int parent, first, second, target, payment;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,sync_id) VALUES(1,'test','CNY','book')");
    parent = await repo.createCategory(
        name: '购物', kind: 'expense', syncId: 'parent');
    first = await repo.createSubCategory(
        parentId: parent, name: '日用', kind: 'expense', syncId: 'first');
    second = await repo.createSubCategory(
        parentId: parent, name: '食品', kind: 'expense', syncId: 'second');
    target = await repo.createCategory(
        name: '午餐', kind: 'expense', syncId: 'target');
    payment = await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        syncId: 'payment',
        amount: 128,
        categoryId: first,
        happenedAt: DateTime(2026, 12, 10),
        financialDetailsJson: const FinancialDetails(
            splits: [
              ExpenseSplit('first', '日用', 9800),
              ExpenseSplit('second', '食品', 3000)
            ],
            refundCategoryId: 'second',
            payer: 'A',
            shares: [
              (name: 'A', amountMinor: 6400),
              (name: 'B', amountMinor: 6400)
            ]).toStorage());
    tracker = ChangeTracker(db);
    repo = LocalRepository(db, changeTracker: tracker);
  });
  tearDown(() async => await db.close());

  test('非首拆分保护单删、批删和父类清理，兄弟两项在父类只算一笔', () async {
    expect(await repo.getTransactionCountByCategory(second), 1);
    expect(
        await repo.getTransactionCountByCategory(parent, includeChildren: true),
        1);
    final counts = await repo.getAllCategoryTransactionCounts();
    expect(counts, {parent: 0, first: 1, second: 1, target: 0});
    final usage = await repo.watchCategoriesWithCount().first;
    expect({for (final item in usage) item.category.id: item.transactionCount},
        {parent: 1, first: 1, second: 1, target: 0});
    expect((await repo.getCategorySummary(second)).totalAmount, 30);
    expect((await repo.getTransactionsByCategory(second)).single.id, payment);
    await expectLater(repo.deleteCategory(second), throwsStateError);
    await expectLater(
        repo.deleteCategoriesByIds([target, parent]), throwsStateError);
    expect(await repo.getCategoryById(target), isNotNull);
    expect(await tracker.getUnpushedChangesForLedger(0), isEmpty);
  });

  test('改名保留稳定 ID，迁移非首拆分时同步交易并迁移退款冲减目标', () async {
    await repo.updateCategory(second, name: '餐食');
    final names = await repo.totalsByCategory(
        ledgerId: 1,
        type: 'expense',
        start: DateTime(2026),
        end: DateTime(2027));
    expect(names.singleWhere((c) => c.id == second).name, '餐食');
    expect(
        (await repo.getCategoryMigrationInfo(
                fromCategoryId: second, toCategoryId: target))
            .transactionCount,
        1);
    expect(
        await repo.migrateCategory(
            fromCategoryId: second, toCategoryId: target),
        1);
    final tx = (await repo.getTransactionById(payment))!;
    final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
    expect(tx.categoryId, first);
    expect(details.refundCategoryId, 'target');
    expect(details.splits.last.categoryName, '午餐');
    expect(details.categoryAmounts(118), {'first': 98, 'target': 20});
    expect((await tracker.getUnpushedChangesForLedger(1)).single.entitySyncId,
        'payment');
    await repo.deleteCategory(second);
    expect(await repo.getCategoryById(second), isNull);
    expect(await repo.getTransactionCountByCategory(target), 1);
  });

  test('拆分迁入同单目标时合并金额，记账主体、付款人和分摊不变', () async {
    final moved = await repo.migrateCategoryTransactions(
        fromCategoryId: second, toCategoryId: first);
    expect(moved.migratedTransactions, 1);
    final tx = (await repo.getTransactionById(payment))!;
    final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
    expect(tx.amount, 128);
    expect(tx.categoryId, first);
    expect(details.splits, isEmpty);
    expect(details.refundCategoryId, isNull);
    expect(details.payer, 'A');
    expect(details.shares.length, 2);
    expect((await repo.getCategorySummary(first)).totalAmount, 128);
    expect(await repo.getTransactionCountByCategory(second), 0);
    expect((await tracker.getUnpushedChangesForLedger(1)).single.entitySyncId,
        'payment');
  });
}
