import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/services/export/share_poster_data_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BeeDatabase db;
  late LocalRepository repo;
  setUp(() async {
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,month_start_day) VALUES(1,'QA CNY','CNY',1)");
    await db.customStatement(
        "INSERT INTO categories(id,name,kind) VALUES(1,'QA Food','expense'),(2,'QA Salary','income')");
  });
  tearDown(() => db.close());
  Future<void> tx(DateTime date, double amount,
      {String type = 'expense', double? native, bool excluded = false}) async {
    await db.customStatement(
        'INSERT INTO transactions(ledger_id,type,amount,native_amount,category_id,happened_at,exclude_from_stats) VALUES(?,?,?,?,?,?,?)',
        [
          1,
          type,
          amount,
          native,
          type == 'income' ? 2 : 1,
          date.millisecondsSinceEpoch ~/ 1000,
          excluded ? 1 : 0
        ]);
  }

  for (final c in <({String name, DateTime start, DateTime end, int days})>[
    (
      name: 'single day',
      start: DateTime(2026, 10, 25),
      end: DateTime(2026, 10, 25),
      days: 1
    ),
    (
      name: 'crosses month boundary',
      start: DateTime(2026, 9, 28),
      end: DateTime(2026, 10, 2),
      days: 5
    ),
    (
      name: 'includes leap day',
      start: DateTime(2024, 2, 28),
      end: DateTime(2024, 3, 1),
      days: 3
    ),
    (
      name: 'future end capped at today',
      start: DateTime(2026, 10, 20),
      end: DateTime(2026, 11, 1),
      days: 6
    ),
  ]) {
    test('custom range: ${c.name}', () async {
      final now = DateTime(2026, 10, 25, 23, 59);
      final end = c.end.isAfter(now) ? now : c.end;
      await tx(c.start.subtract(const Duration(days: 1)), 999);
      await tx(c.start, 10, native: 310);
      await tx(DateTime(end.year, end.month, end.day, 23, 59), 10,
          type: 'income', native: 620);
      await tx(c.start, 1000, excluded: true);
      await tx(DateTime(end.year, end.month, end.day + 1), 999);
      final data = await SharePosterDataService(repo, clock: () => now)
          .calculateCustomRangeSummary(
              ledgerId: 1, start: c.start, endInclusive: c.end, title: c.name);
      expect(data.customTitle, c.name);
      expect(data.totalExpense, 310);
      expect(data.totalIncome, 620);
      expect(data.balance, 310);
      expect(data.avgDailyExpense, closeTo(310 / c.days, 1e-8));
      expect(data.topExpenseCategories.single.total, 310);
    });
  }
  for (final c in <({String name, DateTime now, int year, int sd, int months})>[
    (
      name: 'current natural year October',
      now: DateTime(2026, 10, 25),
      year: 2026,
      sd: 1,
      months: 10
    ),
    (
      name: 'ended year',
      now: DateTime(2026, 1, 1),
      year: 2025,
      sd: 1,
      months: 12
    ),
    (
      name: 'custom current year before boundary',
      now: DateTime(2026, 10, 9),
      year: 2026,
      sd: 10,
      months: 9
    ),
    (
      name: 'custom current year at boundary',
      now: DateTime(2026, 10, 10),
      year: 2026,
      sd: 10,
      months: 10
    ),
    (
      name: 'custom prior year still current',
      now: DateTime(2026, 1, 5),
      year: 2025,
      sd: 10,
      months: 12
    ),
    (
      name: 'custom year first day',
      now: DateTime(2026, 1, 10),
      year: 2026,
      sd: 10,
      months: 1
    ),
    (
      name: 'year before first custom period',
      now: DateTime(2026, 1, 9),
      year: 2026,
      sd: 10,
      months: 0
    ),
    (
      name: 'future year',
      now: DateTime(2026, 10, 25),
      year: 2027,
      sd: 1,
      months: 0
    ),
  ]) {
    test(c.name, () async {
      await db.customStatement(
          'UPDATE ledgers SET month_start_day=? WHERE id=1', [c.sd]);
      await tx(DateTime(c.year, 1, c.sd), 10, native: 1200);
      await tx(DateTime(c.year, 1, c.sd), 20, type: 'income', native: 2400);
      await tx(DateTime(c.year, 1, c.sd), 999, excluded: true);
      await tx(DateTime(c.year + 1, 1, c.sd), 999);
      final data = await SharePosterDataService(repo, clock: () => c.now)
          .calculateYearSummary(ledgerId: 1, year: c.year);
      expect(data.totalExpense, 1200);
      expect(data.totalIncome, 2400);
      expect(data.avgMonthlyExpense, c.months == 0 ? 0 : 1200 / c.months);
      expect(data.avgMonthlyIncome, c.months == 0 ? 0 : 2400 / c.months);
      expect(data.avgMonthlyExpense.isFinite, isTrue);
    });
  }
}
