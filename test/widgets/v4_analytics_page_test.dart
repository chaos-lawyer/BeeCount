import 'package:beecount/styles/tokens.dart';
import 'package:beecount/pages/main/analytics/widgets/category_changes_panel.dart';
import 'package:beecount/pages/main/analytics/bindings/category_changes.dart';
import 'package:beecount/pages/transaction/category_detail_page.dart';
import 'package:beecount/pages/transaction/transaction_detail_page.dart';
import 'dart:async';
import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/analytics_page.dart';
import 'package:beecount/pages/main/analytics/widgets/analytics_content.dart';
import 'package:beecount/pages/main/analytics/bindings/analytics_data.dart';
import 'package:beecount/pages/main/analytics/widgets/analytics_ranking.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/insights_preferences.dart';
import 'package:beecount/providers/transaction_gesture_preferences.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo extends LocalRepository {
  _Repo(super.db);
  bool fail = false;
  int countReads = 0;
  Completer<void>? gate;
  @override
  Future<int> countByTypeInRange(
      {required int ledgerId,
      required String type,
      required DateTime start,
      required DateTime end}) async {
    countReads++;
    await gate?.future;
    if (fail) throw StateError('synthetic analytics unavailable');
    return super.countByTypeInRange(
        ledgerId: ledgerId, type: type, start: start, end: end);
  }
}

void main() {
  late BeeDatabase db;
  late _Repo repo;
  late ProviderContainer c;
  late int parent, child;
  final now = DateTime.now(),
      month = DateTime(DateTime.now().year, DateTime.now().month);
  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = _Repo(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'统计合成账本','CNY')");
    parent = await repo.createCategory(
        name: '统计餐饮', kind: 'expense', icon: 'restaurant');
    child = await repo.createCategory(
        name: '统计午餐',
        kind: 'expense',
        icon: 'restaurant',
        parentId: parent,
        level: 2);
    final at =
        DateTime(now.year, now.month, 1, 12).millisecondsSinceEpoch ~/ 1000;
    await db.customStatement(
        '''INSERT INTO transactions(ledger_id,type,amount,native_amount,currency_code,category_id,happened_at,note,exclude_from_stats,exclude_from_budget) VALUES
      (1,'expense',12,85.2,'USD',$child,$at,'原币快照',0,0),
      (1,'expense',30,NULL,'CNY',$child,${at + 3600},'不计收支',1,0),
      (1,'expense',10,NULL,'CNY',$parent,${at + 7200},'仅排除预算',0,1),
      (1,'income',12000,NULL,'CNY',NULL,${at + 10800},'收入',0,0),
      (1,'transfer',500,NULL,'CNY',NULL,${at + 14400},'转账',0,0)''');
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo),
      currentLedgerIdProvider.overrideWith((ref) => 1),
      selectedMonthProvider.overrideWith((ref) => month),
      syncServiceProvider.overrideWithValue(LocalOnlySyncService())
    ]);
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });
  Future<AnalyticsResult> load(String scope, String type,
          {DateTime? at, int sd = 1}) =>
      loadAnalyticsData(repo,
          ledgerId: 1,
          scope: scope,
          type: type,
          selMonth: at ?? month,
          startDay: sd,
          clock: now);
  Future<void> ready(WidgetTester t, Finder f) async {
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 30));
      if (f.evaluate().isNotEmpty) {
        await t.pump(const Duration(milliseconds: 200));
        return;
      }
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    expect(f, findsWidgets);
  }

  Future<void> open(WidgetTester t, {bool narrow = false}) async {
    t.view.physicalSize = narrow ? const Size(320, 568) : const Size(398, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            theme: beeTheme(
                brightness: narrow ? Brightness.dark : Brightness.light),
            locale: narrow ? const Locale('en') : const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(narrow ? 1.4 : 1)),
                child: child!),
            home: const AnalyticsPage())));
    await ready(t, find.byType(BeeAnalyticsSummary));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 2));
  }

  test('自定义月比较相同已过天数，贡献排行含归零类与新增类，结余反向计支出', () {
    final periods = comparisonPeriods('month',
        (start: DateTime(2026, 12, 20), end: DateTime(2027, 1, 1)), 20);
    expect(periods.previous,
        (start: DateTime(2026, 11, 20), end: DateTime(2026, 12, 2)));
    AnalyticsCategory item(int id, double value) => (
          id: id,
          name: 'test$id',
          icon: null,
          category: null,
          total: value,
          directTotal: value,
          subCategories: []
        );
    final changes = largestCategoryChanges({
      'expense': [item(1, 80), item(2, 90)]
    }, {
      'expense': [item(2, 70), item(3, 35), item(4, 15)]
    }, balance: true);
    expect(changes.map((item) => item.id), [1, 3, 2]);
    expect(changes.map((item) => item.contribution), [80, -35, 20]);
  });

  testWidgets('分类贡献按来源账期进入明细，返回后仍在原图表', (t) async {
    final previous = DateTime(month.year, month.month - 1, 1, 12);
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        categoryId: parent,
        happenedAt: previous,
        amount: 30);
    await open(t);
    final change = find.descendant(
        of: find.byType(CategoryChangesPanel), matching: find.byType(ListTile));
    await ready(t, change);
    await t.ensureVisible(change.first);
    await t.tap(change.first);
    await t.pumpAndSettle();
    await t.tap(find.byType(ListTile).last);
    await t.pumpAndSettle();
    expect(
        t.widget<CategoryDetailPage>(find.byType(CategoryDetailPage)).startDate,
        DateTime(previous.year, previous.month));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(CategoryChangesPanel), findsOneWidget);
    await close(t);
  });

  for (final dark in [false, true]) {
    testWidgets('洞察明细与首页共用两套收支颜色，结余保持中性 dark=$dark', (t) async {
      await open(t, narrow: dark);
      final summaryFinder = find.byType(BeeAnalyticsSummary);
      final context = t.element(summaryFinder);
      expect(Theme.of(context).brightness,
          dark ? Brightness.dark : Brightness.light);
      for (final incomeIsRed in [true, false]) {
        c.read(incomeExpenseColorSchemeProvider.notifier).state = incomeIsRed;
        await t.pumpAndSettle();
        final income = beeTransactionColor(context, BeeTransactionKind.income,
            incomeIsRed: incomeIsRed);
        final expense = beeTransactionColor(context, BeeTransactionKind.expense,
            incomeIsRed: incomeIsRed);
        final summary = t.widget<BeeAnalyticsSummary>(summaryFinder);
        expect(summary.amountColor, expense);
        expect(
            t.widget<BeeColumnChart>(find.byType(BeeColumnChart)).seriesColor,
            expense);
        final ranking = t.widget<BeeAnalyticsRankingList>(
            find.byType(BeeAnalyticsRankingList));
        expect(ranking.amountColor, expense);
        expect(
            t
                .widget<Text>(find.descendant(
                    of: summaryFinder, matching: find.text(summary.average)))
                .style
                ?.color,
            expense);
        expect(
            t
                .widget<Text>(find.descendant(
                    of: summaryFinder, matching: find.text(summary.count)))
                .style
                ?.color,
            isNull);
        for (final view in ['income', 'balance', 'expense']) {
          t.widget<BeeAnalyticsSummary>(summaryFinder).onViewChanged!(view);
          await t.pumpAndSettle();
          expect(
              t.widget<BeeAnalyticsSummary>(summaryFinder).amountColor,
              view == 'balance'
                  ? isNull
                  : view == 'income'
                      ? income
                      : expense);
          if (view == 'balance') {
            final composition = t.widget<BeeAnalyticsComposition>(
                find.byType(BeeAnalyticsComposition));
            expect(composition.incomeColor, income);
            expect(composition.expenseColor, expense);
          }
        }
      }
      await close(t);
    });
  }

  testWidgets('净支出与资金流水同一笔账符号相反但颜色相同，退报转账独立', (t) async {
    final at =
        DateTime(now.year, now.month, 1, 14).millisecondsSinceEpoch ~/ 1000;
    await db.customStatement("UPDATE transactions SET sync_id = 'qa-' || id");
    await db.customStatement(
        """INSERT INTO transactions(ledger_id,type,amount,currency_code,happened_at,note,financial_details_json,exclude_from_stats,exclude_from_budget) VALUES
      (1,'income',2,'CNY',$at,'退回测试','{"settlement_kind":"refund","original_transaction_id":"qa-1"}',0,0),
      (1,'income',1,'CNY',$at,'到账测试','{"settlement_kind":"reimbursement_receipt","original_transaction_id":"qa-3"}',0,0)""");
    await db.customStatement(
        """UPDATE transactions SET financial_details_json = '{"fee_minor":58}' WHERE type='transfer'""");
    await open(t);
    t.widget<BeeAnalyticsSummary>(find.byType(BeeAnalyticsSummary)).onTotal!();
    await ready(t, find.text('资金流水'));
    final context = t.element(find.text('资金流水'));
    Text amount(String note) => t
        .widget<ListTile>(find
            .ancestor(
                of: find.textContaining(note), matching: find.byType(ListTile))
            .first)
        .trailing! as Text;
    final expense = beeTransactionColor(context, BeeTransactionKind.expense);
    final income = beeTransactionColor(context, BeeTransactionKind.income);
    expect(amount('原币快照').data, startsWith('+'));
    expect(amount('原币快照').style?.color, expense);
    await t.tap(find.text('资金流水'));
    await t.pumpAndSettle();
    expect(amount('原币快照').data, startsWith('−'));
    expect(amount('原币快照').style?.color, expense);
    expect(amount('收入 · 收入').style?.color, income);
    expect(amount('退回测试').style?.color, BeeTokens.textSecondary(context));
    expect(
        amount('到账测试').style?.color, BeeTokens.reimbursementReceipt(context));
    expect(amount('手续费').style?.color, expense);
    expect(amount('转账 · 转账').style?.color,
        Theme.of(context).colorScheme.onSurfaceVariant);
    c.read(incomeExpenseColorSchemeProvider.notifier).state = false;
    await t.pumpAndSettle();
    expect(amount('原币快照').style?.color, income);
    expect(amount('收入 · 收入').style?.color, expense);
    expect(amount('退回测试').style?.color, BeeTokens.textSecondary(context));
    c.read(hideAmountsProvider.notifier).state = true;
    await t.pumpAndSettle();
    expect(amount('原币快照').data, '••••');
    expect(amount('原币快照').style?.color, isNull);
    await close(t);
  });

  testWidgets('总额可切资金流水，转账本金单列，点付款行可达原单', (t) async {
    await open(t);
    final summary =
        t.widget<BeeAnalyticsSummary>(find.byType(BeeAnalyticsSummary));
    summary.onTotal!();
    await ready(t, find.text('资金流水'));
    await t.tap(find.text('资金流水'));
    await t.pumpAndSettle();
    expect(find.textContaining('转账 ↔'), findsOneWidget);
    await t.tap(find.text('净支出').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('原币快照'));
    await t.pumpAndSettle();
    expect(find.byType(TransactionDetailPage), findsOneWidget);
    await close(t);
  });

  test('真实仓库本币快照/排除规则/父子聚合不变', () async {
    final d = await load('month', 'expense');
    expect(d.total, closeTo(95.2, 1e-8));
    expect(d.count, 2); // 不计收支的行也不参与笔数。
    expect(d.categories, hasLength(1));
    expect(d.categories.single.id, parent);
    expect(d.categories.single.subCategories.single.id, child);
    expect(d.categories.single.subCategories.single.total, 85.2);
    expect(d.values.fold(0.0, (a, b) => a + b), closeTo(95.2, 1e-8));
    expect((await repo.getTransactionById(1))!.nativeAmount, 85.2);
  });
  for (final scope in ['month', 'year', 'all']) {
    test('$scope 收支/结余及平均数沿用真实序列', () async {
      final e = await load(scope, 'expense'),
          i = await load(scope, 'income'),
          b = await load(scope, 'balance');
      expect(e.total, closeTo(95.2, 1e-8));
      expect(i.total, 12000);
      expect(b.total, closeTo(11904.8, 1e-8));
      expect(b.count, 3);
      expect(b.empty, false);
      expect(b.values.fold(0.0, (a, b) => a + b), closeTo(11904.8, 1e-8));
      expect(e.average, e.total / e.values.length);
    });
  }
  test('空历史周期与自定义起始日边界保持', () async {
    expect((await load('month', 'expense', at: DateTime(2020, 2))).empty, true);
    // 每月 8 日开始：11 月 4 日仍属于 10 月周期，不能假定自然月就是当前周期。
    Future<AnalyticsResult> period(int labelMonth) => loadAnalyticsData(repo,
        ledgerId: 1,
        scope: 'month',
        type: 'expense',
        selMonth: DateTime(2026, labelMonth),
        startDay: 8,
        clock: DateTime(2026, 11, 4));
    final current = await period(10);
    expect(current.start, DateTime(2026, 10, 8));
    expect(current.end, DateTime(2026, 11, 5));
    final future = await period(11);
    expect(future.start, DateTime(2026, 11, 8));
    expect(future.end, DateTime(2026, 12, 8));
  });
  testWidgets('默认月支出/三视角Tab/结余收支构成且不写账单', (t) async {
    await open(t);
    final content = t.widget<AnalyticsContent>(find.byType(AnalyticsContent));
    expect(content.type, 'expense');
    expect(content.data.total, closeTo(95.2, 1e-8));
    await t.tap(find.text('结余'));
    await ready(t, find.byType(BeeAnalyticsSummary));
    final changed = t.widget<AnalyticsContent>(find.byType(AnalyticsContent));
    expect(changed.type, 'balance');
    expect(changed.data.total, closeTo(11904.8, 1e-8));
    expect(find.byType(AnalyticsRanking), findsNothing);
    expect(find.byType(BeeAnalyticsComposition), findsOneWidget);
    final composition =
        t.widget<BeeAnalyticsComposition>(find.byType(BeeAnalyticsComposition));
    expect(composition.income, '¥12,000');
    expect(composition.expense, '¥95.2');
    expect((await db.select(db.transactions).get()).length, 5);
    await close(t);
  });
  testWidgets('预热和开页复用同一次本地读取，结余不重复查询，重挂首帧可见', (t) async {
    late WidgetRef ref;
    await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: Consumer(builder: (_, reader, __) {
          ref = reader;
          return const SizedBox();
        })));
    await t.runAsync(() => prewarmInsights(ref));
    expect(repo.countReads, 2, reason: '每个收支方向只查一次笔数');
    repo.gate = Completer<void>();
    await open(t);
    expect(repo.countReads, 2);
    await close(t);
    await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            theme: beeTheme(brightness: Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AnalyticsPage())));
    expect(t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).data.total,
        closeTo(95.2, 1e-8));
    expect(repo.countReads, 2);
    repo.gate!.complete();
    await close(t);
  });

  testWidgets('切换账本不显示旧账本缓存，切回后保留同账期且刷新能更新数据', (t) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,month_start_day) VALUES(2,'新账本','USD',8)");
    await open(t);
    repo.gate = Completer<void>();
    c.read(currentLedgerIdProvider.notifier).state = 2;
    await t.pump();
    expect(find.byType(AnalyticsContent), findsNothing);
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byType(AnalyticsContent), findsNothing);
    repo.gate!.complete();
    await ready(t, find.byType(AnalyticsContent));
    AnalyticsResult result() =>
        t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).data;
    expect(result().total, 0);
    expect(result().start.day, 8);
    c.read(currentLedgerIdProvider.notifier).state = 1;
    await ready(t, find.byType(AnalyticsContent));
    expect(result().total, closeTo(95.2, 1e-8));
    await db.customUpdate(
        "UPDATE transactions SET amount=15 WHERE note='仅排除预算'",
        updates: {db.transactions});
    await ready(
        t,
        find.byWidgetPredicate((w) =>
            w is AnalyticsContent && (w.data.total - 100.2).abs() < 1e-8));
    await close(t);
  });

  testWidgets('同周期视角切换同步显示正确值且不卸载页面或重新请求', (t) async {
    await open(t);
    final beforeReads = repo.countReads;
    final summaryElement = t.element(find.byType(BeeAnalyticsSummary));
    repo.gate = Completer<void>();
    for (final view in [
      ('收入', 'income', 12000.0),
      ('结余', 'balance', 11904.8),
      ('支出', 'expense', 95.2),
    ]) {
      await t.tap(find
          .descendant(
              of: find.byType(BeeAnalyticsSummary),
              matching: find.text(view.$1))
          .first);
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final content = t.widget<AnalyticsContent>(find.byType(AnalyticsContent));
      expect(content.type, view.$2);
      expect(content.data.total, closeTo(view.$3, 1e-8));
      expect(t.element(find.byType(BeeAnalyticsSummary)), same(summaryElement));
      expect(repo.countReads, beforeReads);
    }
    repo.gate!.complete();
    await close(t);
  });
  final trend = find.byType(BeeColumnChart);
  final plot = find.byKey(const ValueKey('column-chart-plot'));

  Future<void> refreshTrend(WidgetTester t) async {
    final content = find.byType(AnalyticsContent);
    final old = t.widget<AnalyticsContent>(content).data;
    c.read(statsRefreshProvider.notifier).state++;
    await ready(
        t,
        find.byWidgetPredicate(
            (w) => w is AnalyticsContent && !identical(w.data, old)));
  }

  testWidgets('同一账期统计刷新不重播趋势淡入，选中的日期同步显示最新金额', (t) async {
    await open(t);
    final element = t.element(trend);
    await t.tapAt(t.getTopLeft(plot) + const Offset(3, 50));
    await t.pumpAndSettle();
    expect(t.widget<BeeColumnChart>(trend).selected, 0);
    await refreshTrend(t);
    expect(t.element(trend), same(element));
    expect(t.widget<BeeColumnChart>(trend).selected, 0);

    await db.customStatement(
        "UPDATE transactions SET amount = 15 WHERE note = '仅排除预算'");
    await refreshTrend(t);
    expect(t.element(trend), same(element));
    final updated = t.widget<BeeColumnChart>(trend);
    expect(updated.selected, 0);
    expect(updated.values.first, closeTo(100.2, 1e-8));
    expect(find.byKey(const ValueKey('column-point-detail')), findsOneWidget);

    await t.tap(find.text('收入'));
    await t.pump();
    expect(t.element(trend), isNot(same(element)));
    expect(t.widget<BeeColumnChart>(trend).selected, isNull);
    await close(t);
  });

  testWidgets('全部年份趋势补录更早账单后仍选中原年份，移除所选年份后取消选择', (t) async {
    await open(t);
    await t.tap(find.text('全部'));
    await ready(t, trend);
    await t.tapAt(t.getTopLeft(plot) + const Offset(15, 50));
    await t.pumpAndSettle();
    expect(t.widget<BeeColumnChart>(trend).selected, 0);

    final prior = DateTime(now.year - 2, 6, 1).millisecondsSinceEpoch ~/ 1000;
    await db.customStatement(
        "INSERT INTO transactions(ledger_id,type,amount,category_id,happened_at,note) VALUES(1,'expense',35,$child,$prior,'历史')");
    await refreshTrend(t);
    final updated = t.widget<BeeColumnChart>(trend);
    expect(
        updated.labels, ['${now.year - 2}', '${now.year - 1}', '${now.year}']);
    expect(updated.selected, 2);

    await db.customStatement("DELETE FROM transactions WHERE note != '历史'");
    await refreshTrend(t);
    expect(t.widget<BeeColumnChart>(trend).selected, isNull);
    expect(find.byKey(const ValueKey('column-point-detail')), findsNothing);
    await close(t);
  });

  testWidgets('统计刷新保留当前内容，分类管理入口贴齐卡片右边界', (t) async {
    await open(t);
    final element = t.element(find.byType(BeeAnalyticsSummary));
    final manage = find.widgetWithText(TextButton, '分类管理');
    await t.ensureVisible(manage);
    await t.pumpAndSettle();
    final button = t.getRect(manage);
    final surface =
        find.ancestor(of: manage, matching: find.byType(BeeSurface)).first;
    expect(t.getRect(surface).right - button.right, closeTo(18, 1));
    repo.gate = Completer<void>();
    c.read(statsRefreshProvider.notifier).state++;
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(t.element(find.byType(BeeAnalyticsSummary)), same(element));
    repo.gate!.complete();
    await t.pumpAndSettle();
    await close(t);
  });
  final period = find.byKey(const ValueKey('analytics-period-stepper'));
  final loaded = find.byWidgetPredicate(
      (widget) => widget is AnalyticsContent && !widget.changingPeriod);

  testWidgets('按年偏好只决定初始视图，临时查看月份不改默认，设置变更立即生效', (t) async {
    SharedPreferences.setMockInitialValues({'insights.defaultScope': 'year'});
    await open(t);
    String scope() => t.widget<AnalyticsContent>(loaded).scope;
    expect(scope(), 'year');
    expect(repo.countReads, greaterThan(0));
    await t.tap(find.text('月'));
    await ready(t, loaded);
    expect(scope(), 'month');
    expect(c.read(insightsDefaultScopeProvider).requireValue, 'year');
    await close(t);
    await open(t);
    expect(scope(), 'year');
    await c.read(insightsDefaultScopeProvider.notifier).setScope('month');
    await ready(t, loaded);
    expect(scope(), 'month');
    expect(c.read(selectedMonthProvider), month);
    await close(t);
  });

  testWidgets('月年标题上下滑共用距离，跨年、回拉、取消和边界不误触', (t) async {
    await c
        .read(swipeDistancesProvider.notifier)
        .save(const SwipeDistances(vertical: 64));
    c.read(selectedMonthProvider.notifier).state = DateTime(2024);
    await open(t);
    DateTime current() => c.read(selectedMonthProvider);
    Future<void> step(double dy, DateTime target) async {
      await t.drag(period, Offset(0, dy));
      await ready(t, loaded);
      expect(current(), target);
      expect(t.widget<AnalyticsContent>(loaded).month, target);
    }

    expect(t.widget<BeeVerticalStepper>(period).threshold, 64);
    await step(55, DateTime(2024));
    final finger = await t.startGesture(t.getCenter(period));
    await finger.moveBy(const Offset(0, 92));
    await t.pump();
    await finger.cancel();
    await t.pumpAndSettle();
    expect(current(), DateTime(2024));
    await step(120, DateTime(2023, 12));
    await step(-80, DateTime(2024));
    await t.tap(find.text('年'));
    await ready(t, loaded);
    expect(t.widget<AnalyticsContent>(loaded).scope, 'year');
    await step(120, DateTime(2023));
    await step(-82, DateTime(2024));
    await step(35, DateTime(2024));
    c.read(selectedMonthProvider.notifier).state = DateTime(2000);
    await ready(t, loaded);
    await step(88, DateTime(2000));
    c.read(selectedMonthProvider.notifier).state = month;
    await ready(t, loaded);
    await step(-88, month);
    await t.tap(find.text('月'));
    await ready(t, loaded);
    await step(-88, month);
    await t.tap(period);
    await t.pumpAndSettle();
    expect(find.byType(BeeDateWheels), findsOneWidget);
    await t.tap(find.byType(CloseButton).last);
    await t.pumpAndSettle();
    expect(current(), month);
    await close(t);
  });

  testWidgets('连续换月保持标题跟手，查询期间不显示上期金额或可点击的旧明细', (t) async {
    await open(t);
    final element = t.element(period);
    final control =
        find.descendant(of: period, matching: find.byType(TextButton));
    final before = t.getCenter(control).dy;
    repo.gate = Completer<void>();
    final finger = await t.startGesture(t.getCenter(period));
    await finger.moveBy(const Offset(0, 76));
    await t.pump();
    expect(t.getCenter(control).dy, greaterThan(before));
    expect(c.read(selectedMonthProvider), month);
    await finger.up();
    await t.pump();
    expect(t.getCenter(control).dy, lessThan(before));
    expect(t.element(period), same(element));
    final summary =
        t.widget<BeeAnalyticsSummary>(find.byType(BeeAnalyticsSummary));
    expect(summary.total, '—');
    expect(summary.onTotal, isNull);
    expect(summary.onAverage, isNull);
    expect(find.byType(AnalyticsRanking), findsNothing);
    await t.drag(period, const Offset(0, 92));
    await t.pump();
    final target = DateTime(month.year, month.month - 2);
    expect(c.read(selectedMonthProvider), target);
    repo.gate!.complete();
    await ready(t, loaded);
    final result = t.widget<AnalyticsContent>(loaded);
    expect(result.data.start, target);
    expect(result.data.count, 0);
    expect(t.element(period), same(element));
    await close(t);
  });

  testWidgets('月年全部切换、原年月滚轮取消与不允许未来', (t) async {
    await open(t);
    final l = AppLocalizations.of(t.element(find.byType(AnalyticsContent)));
    void noFooter() {
      expect(find.text(l.annualReportTitle), findsNothing);
      expect(find.text(l.annualReportShareButton), findsNothing);
    }

    noFooter();
    expect(find.byTooltip(l.sharePosterShare), findsNothing);
    expect(find.text(l.annualReportShareButton), findsNothing);
    await t.tap(find.text('年'));
    await ready(t, find.byType(BeeAnalyticsSummary));
    expect(t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).scope,
        'year');
    noFooter();
    expect(find.byTooltip(l.sharePosterShare), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, '${now.year}年'));
    await t.pumpAndSettle();
    await t.tap(find.byType(CloseButton).last);
    await t.pumpAndSettle();
    expect(c.read(selectedMonthProvider), month);
    await t.tap(find.text('全部'));
    await ready(t, find.byType(BeeAnalyticsSummary));
    noFooter();
    expect(period, findsNothing);
    expect(
        t
            .widget<BeeAnalyticsSummary>(find.byType(BeeAnalyticsSummary))
            .onPeriod,
        isNull);
    await close(t);
  });
  testWidgets('Android 分类排行默认显示，占比切换保留二级展开', (t) async {
    await open(t);
    await t.scrollUntilVisible(
        find.byKey(ValueKey('analytics-category-expand-$parent')), 250,
        scrollable: find.byType(Scrollable).last);
    await t.tap(find.byKey(ValueKey('analytics-category-expand-$parent')));
    await t.pump();
    expect(find.text('统计午餐'), findsOneWidget);
    expect(
        t
            .widget<BeeAnalyticsRankingList>(
                find.byType(BeeAnalyticsRankingList))
            .items
            .single
            .children
            .map((item) => (item.label, item.description)),
        [('统计午餐', '89.5%'), ('未细分', '10.5%')]);
    expect(find.byType(BeeAnalyticsProportion), findsNothing);
    expect(find.byType(BeeAnalyticsRankingList), findsOneWidget);
    final toggle = find.byKey(const ValueKey('analytics-category-view'));
    await t.ensureVisible(toggle);
    await t.tap(toggle);
    await t.pump();
    expect(find.byType(BeeAnalyticsProportion), findsOneWidget);
    expect(find.byType(BeeAnalyticsRankingList), findsNothing);
    final chart =
        t.widget<BeeAnalyticsProportion>(find.byType(BeeAnalyticsProportion));
    expect(chart.items.single.fraction, 1);
    expect(chart.items.single.valueLabel, '100.0%');
    expect(chart.selected, 0);
    await t.tap(toggle);
    await t.pump();
    expect(find.text('统计午餐'), findsOneWidget);
    await close(t);
  });
  testWidgets('原始读取失败可重试不改金融数据', (t) async {
    repo.fail = true;
    t.view.physicalSize = const Size(398, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            theme: beeTheme(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AnalyticsPage())));
    await ready(t, find.text('重试'));
    repo.fail = false;
    await t.tap(find.text('重试'));
    await ready(t, find.byType(BeeAnalyticsSummary));
    expect((await db.select(db.transactions).get()).length, 5);
    await close(t);
  });
  testWidgets('空周期仍保留年月与视角入口及补折算取消不写入', (t) async {
    final at =
        DateTime(now.year, now.month, 1, 17).millisecondsSinceEpoch ~/ 1000;
    await db.customStatement(
        "INSERT INTO transactions(ledger_id,type,amount,native_amount,currency_code,happened_at,note) VALUES(1,'expense',7,7,'USD',$at,'未折算合成数据')");
    await open(t);
    await ready(t, find.text('补折算'));
    final before =
        await db.customSelect('SELECT * FROM transactions ORDER BY id').get();
    await t.tap(find.text('补折算'));
    await ready(t, find.byType(BeeDialog));
    await t.tap(find.text('取消'));
    await t.pumpAndSettle();
    expect(
        (await db.customSelect('SELECT * FROM transactions ORDER BY id').get())
            .map((e) => e.data)
            .toList(),
        before.map((e) => e.data).toList());
    c.read(selectedMonthProvider.notifier).state = DateTime(2020, 2);
    await ready(t, find.text('暂无数据'));
    expect(
        t
            .widget<BeeAnalyticsSummary>(find.byType(BeeAnalyticsSummary))
            .onPeriod,
        isNotNull);
    await t.tap(find.text('收入'));
    await t.pumpAndSettle();
    expect(t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).type,
        'income');
    await t.tap(find.text('切换到结余'));
    await ready(t, find.byType(BeeAnalyticsSummary));
    expect(t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).type,
        'balance');
    await close(t);
  });
  testWidgets('横滑不改变视角或周期，均线与三项Tab保护原数据', (t) async {
    final before =
        (await db.customSelect('SELECT * FROM transactions ORDER BY id').get())
            .map((e) => e.data)
            .toList();
    await open(t);
    final original = c.read(selectedMonthProvider);
    await t.drag(find.byType(BeeColumnChart), const Offset(-220, 0));
    await t.pump();
    expect(t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).type,
        'expense');
    expect(c.read(selectedMonthProvider), original);
    final column = t.widget<BeeColumnChart>(find.byType(BeeColumnChart));
    final loaded =
        t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).data;
    expect(column.average, loaded.average);
    expect(column.average,
        loaded.values.reduce((a, b) => a + b) / loaded.values.length);
    await t.tap(find.byKey(const ValueKey('column-average-label')));
    await ready(t, find.byType(BeeDialog));
    await t.tap(find.text('知道了'));
    await t.pumpAndSettle();
    await t.tap(find.text('收入'));
    await ready(t, find.byType(BeeAnalyticsSummary));
    expect(t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).data.total,
        12000);
    await t.tap(find.text('结余'));
    await ready(t, find.byType(BeeAnalyticsComposition));
    final balance =
        t.widget<AnalyticsContent>(find.byType(AnalyticsContent)).data;
    expect(balance.incomeTotal - balance.expenseTotal, balance.total);
    expect(
        (await db.customSelect('SELECT * FROM transactions ORDER BY id').get())
            .map((e) => e.data)
            .toList(),
        before);
    await close(t);
  });
  testWidgets('隐藏金额覆盖均线、点柱与占比文本，不泄露真实金额', (t) async {
    c.read(hideAmountsProvider.notifier).state = true;
    await open(t);
    expect(
        t.widget<BeeAnalyticsSummary>(find.byType(BeeAnalyticsSummary)).total,
        '****');
    expect(t.widget<BeeColumnChart>(find.byType(BeeColumnChart)).averageLabel,
        contains('****'));
    expect(
        t
            .widget<BeeColumnChart>(find.byType(BeeColumnChart))
            .valueLabels
            .every((s) => s == '****'),
        true);
    expect(
        t
            .widget<BeeAnalyticsRankingList>(
                find.byType(BeeAnalyticsRankingList))
            .items
            .single
            .fraction,
        0);
    final toggle = find.byKey(const ValueKey('analytics-category-view'));
    await t.ensureVisible(toggle);
    await t.tap(toggle);
    await t.pump();
    expect(
        t
            .widget<BeeAnalyticsProportion>(find.byType(BeeAnalyticsProportion))
            .items
            .every((s) => s.valueLabel == '****' && s.fraction == 0),
        true);
    await t.ensureVisible(find.byKey(const ValueKey('column-average-label')));
    await t.tap(find.byKey(const ValueKey('column-average-label')));
    await ready(t, find.byType(BeeDialog));
    expect(find.textContaining('95.2', findRichText: true), findsNothing);
    expect(find.textContaining('12,000', findRichText: true), findsNothing);
    await close(t);
  });
  testWidgets('均线、趋势与区间汇总都截止到今天，排除未来日期', (t) async {
    final future =
        DateTime(now.year, now.month, 16, 12).millisecondsSinceEpoch ~/ 1000;
    await db.customStatement(
        "INSERT INTO transactions(ledger_id,type,amount,category_id,happened_at,note) VALUES(1,'expense',50,$parent,$future,'趋势原口径边界')");
    final data = await loadAnalyticsData(repo,
        ledgerId: 1,
        scope: 'year',
        type: 'expense',
        selMonth: month,
        startDay: 1,
        clock: DateTime(now.year, now.month, 15));
    expect(data.total, closeTo(95.2, 1e-8));
    expect(data.values.reduce((a, b) => a + b), closeTo(95.2, 1e-8));
    await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            theme: beeTheme(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
                body: AnalyticsContent(
                    data: data,
                    scope: 'year',
                    type: 'expense',
                    month: month,
                    onTypeChanged: (_) {},
                    onRecalculate: (_) {})))));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('column-average-label')));
    await ready(t, find.byType(BeeDialog));
    expect(find.textContaining('145.2 ÷'), findsNothing);
    expect(find.textContaining('95.2 ÷'), findsOneWidget);
    expect((await db.select(db.transactions).get()).length, 6);
    await close(t);
  });
  testWidgets('320英文深色140%三范围三视角均无溢出且仍为真实数据', (t) async {
    await open(t, narrow: true);
    for (final scope in ['Month', 'Year', 'All']) {
      await t.tap(find.descendant(
          of: find.byType(BeeCompactTabs<String>).first,
          matching: find.text(scope)));
      await ready(t, find.byType(BeeAnalyticsSummary));
      for (final label in ['Expense', 'Income', 'Balance']) {
        await t.tap(find.descendant(
            of: find.byType(BeeAnalyticsSummary), matching: find.text(label)));
        await ready(t, find.byType(BeeAnalyticsSummary));
        expect(t.takeException(), isNull, reason: '$scope $label');
        final actual =
            t.widget<AnalyticsContent>(find.byType(AnalyticsContent));
        expect(
            actual.data.count,
            label == 'Expense'
                ? 2
                : label == 'Income'
                    ? 1
                    : 3);
        if (label == 'Balance') {
          expect(actual.data.incomeTotal, 12000);
          expect(actual.data.expenseTotal, closeTo(95.2, 1e-8));
          expect(find.byType(BeeAnalyticsComposition), findsOneWidget);
        }
      }
    }
    await close(t);
  });
  testWidgets('320英文深色140%结构无溢出', (t) async {
    await open(t, narrow: true);
    expect(t.takeException(), isNull);
    expect(
        t.widget<BeeAnalyticsSummary>(find.byType(BeeAnalyticsSummary)).count,
        '2');
    await t.drag(
        find.byType(SingleChildScrollView).last, const Offset(0, -600));
    await t.pump();
    expect(t.takeException(), isNull);
    await close(t);
  });
}
