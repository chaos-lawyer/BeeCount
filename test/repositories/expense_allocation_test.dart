import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'one bank posting, two category budgets, priority refund and exact shares',
      () async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    final db = BeeDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'test','CNY')");
    final day = DateTime(2026, 12, 25, 12);
    final bank = await repo.createAccount(
        ledgerId: 1, name: '储蓄卡', type: 'bank_card', initialBalance: 1000);
    final home =
        await repo.createCategory(name: '日用品', kind: 'expense', icon: 'home');
    final parent = await repo.createCategory(
        name: '餐饮', kind: 'expense', icon: 'restaurant');
    final food = await repo.createSubCategory(
        name: '午餐', kind: 'expense', parentId: parent);
    final homeId = (await repo.getCategoryById(home))!.syncId!;
    final foodId = (await repo.getCategoryById(food))!.syncId!;
    final details = FinancialDetails(
      splits: [
        ExpenseSplit(homeId, '日用品', 9800),
        ExpenseSplit(foodId, '午餐', 3000)
      ],
      payer: '甲',
      refundCategoryId: foodId,
      shares: const [
        (name: '甲', amountMinor: 6400),
        (name: '乙', amountMinor: 6400)
      ],
    );
    final json = details.toStorage();
    expect(FinancialDetails.fromStorage(json).toStorage(), json);
    expect(() => details.validateAllocations('expense', 12700),
        throwsArgumentError);
    expect(() => details.validateAllocations('income', 12800),
        throwsArgumentError);
    expect(details.categoryAmounts(80, gross: 128), {homeId: 80, foodId: 0});
    expect(
        details.categoryAmounts(826, gross: 896), {homeId: 686, foodId: 140});
    final total =
        await repo.createBudget(ledgerId: 1, type: 'total', amount: 200);
    final meals = await repo.createBudget(
        ledgerId: 1, type: 'category', categoryId: parent, amount: 100);
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        syncId: 'buy',
        amount: 128,
        accountId: bank,
        categoryId: home,
        happenedAt: day,
        financialDetailsJson: json);
    expect(await repo.getAccountBalance(bank), 872);
    expect((await repo.getBudgetUsage(meals, day)).used, 30);
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: 10,
        accountId: bank,
        happenedAt: DateTime(2027, 1, 1),
        excludeFromStats: true,
        excludeFromBudget: true,
        financialDetailsJson: const FinancialDetails(
                settlementKind: 'refund', originalTransactionId: 'buy')
            .toStorage());
    expect(await repo.getAccountBalance(bank), 882);
    expect((await repo.getBudgetUsage(total, day)).used, 118);
    expect((await repo.getBudgetUsage(meals, day)).used, 20);
    final categories = await repo.totalsByCategoryWithHierarchy(
        ledgerId: 1,
        type: 'expense',
        start: DateTime(2026, 12),
        end: DateTime(2027));
    expect(categories.singleWhere((c) => c.id == food).parentId, parent);
    expect({for (final c in categories) c.id: c.total},
        {home: 98.0, food: 20.0});
    expect(await repo.monthlyTotals(ledgerId: 1, month: day), (0.0, 118.0));
  });
}
