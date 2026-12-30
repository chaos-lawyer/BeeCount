import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/pages/transaction/category_detail_page.dart';
import 'package:beecount/pages/transaction/transaction_editor_page.dart';
import 'package:beecount/pages/main/home/widgets/day_section_header.dart';
import 'package:beecount/pages/shared/transactions/transaction_day_card_row.dart';
import 'package:beecount/pages/transaction/search_page.dart';
import 'package:beecount/pages/transaction/category_detail/bindings/category_detail.dart';
import 'package:beecount/pages/transaction/category_detail/widgets/category_detail_sections.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/local_day_provider.dart';
import 'package:beecount/providers/transaction_swipe_deletion.dart';
import 'package:beecount/pages/shared/transactions/transaction_list_item.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late BeeDatabase db;
  late LocalRepository repo;
  late ProviderContainer container;
  late int parent, child, foreign, direct;
  final now = DateTime.now();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'生活','CNY'),(2,'旅行','USD')");
    parent = await repo.createCategory(
        name: '餐饮', kind: 'expense', icon: 'restaurant');
    child = await repo.createSubCategory(
        parentId: parent, name: '咖啡', kind: 'expense', icon: 'local_cafe');
    direct = await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 3,
        categoryId: parent,
        happenedAt: DateTime(now.year, now.month, 2));
    foreign = await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 12,
        currencyCode: 'USD',
        nativeAmount: 85.2,
        categoryId: child,
        happenedAt: DateTime(now.year, now.month, 3),
        note: '外币咖啡',
        excludeFromStats: true,
        excludeFromBudget: true);
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 9,
        categoryId: child,
        happenedAt: DateTime(now.year, now.month, 0));
    await repo.addTransaction(
        ledgerId: 2,
        type: 'expense',
        amount: 20,
        categoryId: child,
        happenedAt: DateTime(now.year, now.month, 4));
    final tag = await repo.createTag(name: '工作日', color: '#aa8b29');
    await repo.updateTransactionTags(transactionId: foreign, tagIds: [tag]);
    await repo.createAttachment(
        transactionId: foreign, fileName: 'synthetic.png', fileSize: 12);
    container = ProviderContainer(overrides: [
      recordingClockProvider
          .overrideWithValue(() => DateTime(2026, 12, 30, 21, 15, 23)),
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo),
      currentLedgerIdProvider.overrideWith((ref) => 1),
      currentLedgerProvider.overrideWith((ref) => repo.watchLedger(1)),
      accountFeatureEnabledProvider.overrideWith((ref) async => true),
      syncServiceProvider.overrideWithValue(LocalOnlySyncService())
    ]);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  Future<void> open(WidgetTester tester,
      {Size size = const Size(398, 844),
      double scale = 1,
      Locale locale = const Locale('zh'),
      bool fromAnalytics = false,
      int? categoryId,
      String categoryName = '餐饮'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme(),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => CategoryDetailPage(
                                    fromAnalytics: fromAnalytics,
                                    categoryId: categoryId ?? parent,
                                    categoryName: categoryName))),
                        child: const Text('打开分类')))))));
    await tester.tap(find.text('打开分类'));
    await tester.pumpAndSettle();
  }

  CategoryDetailController model(WidgetTester tester) => tester
      .widget<CategoryDetailSections>(find.byType(CategoryDetailSections))
      .data;
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  testWidgets('分类总额、均值、细分与进度条跟随收支色，隐藏时移除颜色', (tester) async {
    await open(tester);
    final hero = find.byType(BeeResourceHero);
    final breakdown = find.byType(BeeResourceBreakdown);
    for (final incomeIsRed in [true, false]) {
      container.read(incomeExpenseColorSchemeProvider.notifier).state =
          incomeIsRed;
      await tester.pumpAndSettle();
      final color = beeTransactionColor(
          tester.element(hero), BeeTransactionKind.expense,
          incomeIsRed: incomeIsRed);
      final summary = tester.widget<BeeResourceHero>(hero);
      expect(summary.amountColor, color);
      expect(summary.metrics[1].color, color);
      expect(summary.metrics[0].color, isNull);
      expect(
          tester
              .widget<LinearProgressIndicator>(find
                  .descendant(
                      of: breakdown,
                      matching: find.byType(LinearProgressIndicator))
                  .first)
              .color,
          color);
    }
    container.read(hideAmountsProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(tester.widget<BeeResourceHero>(hero).amountColor, isNull);
    expect(tester.widget<BeeResourceBreakdown>(breakdown).amountColor, isNull);
    await close(tester);
  });

  testWidgets('分类按时间双向分卡，金额排序保留全局排名和逐笔日期', (tester) async {
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 30,
        categoryId: child,
        happenedAt: DateTime(now.year, now.month, 2, 18));
    await open(tester, size: const Size(430, 1680));
    List<DaySectionHeader> days() => tester
        .widgetList<DaySectionHeader>(find.byType(DaySectionHeader))
        .toList();
    List<TransactionDayCardRow> cards() => tester
        .widgetList<TransactionDayCardRow>(find.byType(TransactionDayCardRow))
        .toList();
    expect(days().map((d) => d.expense), [85.2, 33, 9]);
    expect(cards().map((r) => (r.first, r.last, r.separated)), [
      (true, true, false),
      (true, false, true),
      (false, true, false),
      (true, true, true),
    ]);
    model(tester).chooseSort(CategoryDetailSort.timeAsc);
    await tester.pumpAndSettle();
    expect(days().map((d) => d.expense), [9, 33, 85.2]);
    model(tester).chooseSort(CategoryDetailSort.amountDesc);
    await tester.pumpAndSettle();
    expect(days(), isEmpty);
    expect(cards().where((r) => r.first), hasLength(1));
    expect(cards().where((r) => r.last), hasLength(1));
    expect(model(tester).rows.map((r) => r.t.amount), [30, 12, 9, 3]);
    final rows =
        tester.widgetList<BeeTransactionRow>(find.byType(BeeTransactionRow));
    expect(rows, hasLength(4));
    expect(rows.every((r) => r.showFullDate), isTrue);
    await close(tester);
  });

  for (final analytics in [false, true]) {
    testWidgets('分类日头按分类冲抵跨月退款，区分待报销且不重复扣净额 analytics=$analytics',
        (tester) async {
      final date = DateTime(now.year, now.month, 7);
      final nextMonth = DateTime(now.year, now.month + 1, 2);
      final other = await repo.createCategory(name: '交通', kind: 'expense');
      final coffee = (await repo.getCategoryById(child))!.syncId!;
      final ride = (await repo.getCategoryById(other))!.syncId!;
      final split = await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: 100,
          happenedAt: date,
          financialDetailsJson: FinancialDetails(splits: [
            ExpenseSplit(coffee, '咖啡', 6000),
            ExpenseSplit(ride, '交通', 4000)
          ], refundCategoryId: coffee)
              .toStorage());
      final pending = await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: 10,
          categoryId: child,
          currencyCode: 'USD',
          nativeAmount: 72,
          happenedAt: date,
          financialDetailsJson:
              const FinancialDetails(reimbursable: true).toStorage());
      for (final origin in [split, pending]) {
        final source = (await repo.getTransactionById(origin))!;
        await repo.addTransaction(
            ledgerId: 1,
            type: 'income',
            amount: origin == split ? 30 : 4,
            currencyCode: source.currencyCode,
            nativeAmount: 30,
            happenedAt: nextMonth,
            financialDetailsJson: FinancialDetails(
                    originalTransactionId: source.syncId,
                    settlementKind:
                        origin == split ? 'refund' : 'reimbursement_receipt')
                .toStorage());
      }
      await open(tester, size: const Size(430, 1680), fromAnalytics: analytics);
      model(tester).choosePeriod(CategoryDetailPeriod.month, anchor: date);
      await tester.pumpAndSettle();
      final header =
          tester.widget<DaySectionHeader>(find.byType(DaySectionHeader).first);
      expect(header.expense, 30);
      expect(header.advances, analytics ? 0 : closeTo(43.2, .00001));
      expect((header.income, header.receipts), (0.0, 0.0));
      await close(tester);
      // Drain Drift stream cancellation before leaving the widget test clock.
      container.dispose();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('分类折叠前后整天小计相同，点日期补记沿用分类和日期', (tester) async {
    final date = DateTime(now.year, now.month, 6);
    for (var i = 1; i <= 5; i++) {
      await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: i.toDouble(),
          categoryId: child,
          happenedAt: date.add(Duration(hours: i)));
    }
    await open(tester, size: const Size(430, 1680));
    final day = find.byType(DaySectionHeader).first;
    expect(tester.widget<DaySectionHeader>(day).expense, 15);
    final section = tester
        .widget<CategoryDetailSections>(find.byType(CategoryDetailSections));
    expect(section.showAll, isFalse);
    section.onShowAll();
    await tester.pumpAndSettle();
    expect(tester.widget<DaySectionHeader>(day).expense, 15);
    expect(find.byType(DaySectionHeader), findsNWidgets(4));
    await tester.tap(day);
    await tester.pumpAndSettle();
    final editor = tester
        .widget<TransactionEditorPage>(find.byType(TransactionEditorPage));
    expect(editor.initialDate, date.copyWith(hour: 21, minute: 15, second: 23));
    expect(editor.initialCategoryId, parent);
    expect(editor.initialKind, 'expense');
    await close(tester);
  });

  testWidgets('分类流水支持长按编辑、删除，删除后刷新分类统计', (tester) async {
    await open(tester, size: const Size(430, 1480));
    final row = find.byKey(ValueKey('category-transaction-$direct'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.longPress(row);
    await tester.pumpAndSettle();
    expect(find.text('编辑'), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    final editor = find.byType(TransactionEditorPage);
    expect(tester.widget<TransactionEditorPage>(editor).editingTransactionId,
        direct);
    Navigator.of(tester.element(editor)).pop();
    await tester.pumpAndSettle();
    await tester.longPress(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除').hitTestable());
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('undo-transaction-$direct')), findsOneWidget);
    await tester.pump(transactionUndoDuration);
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    expect(model(tester).count, 2);
    expect(model(tester).amount, closeTo(94.2, .0001));
    expect(await repo.getTransactionById(foreign), isNotNull);
    await close(tester);
  });

  testWidgets('撤销期间失去账本写权限时跳过删除', (tester) async {
    await open(tester, size: const Size(430, 1480));
    final row = find.byKey(ValueKey('category-transaction-$direct'));
    await tester.ensureVisible(row);
    await tester.drag(row, const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('undo-transaction-$direct')), findsOneWidget);
    await db.customStatement(
        "UPDATE ledgers SET is_shared=1, my_role='viewer' WHERE id=1");
    await tester.pump(transactionUndoDuration);
    await tester.pumpAndSettle();
    expect(await repo.getTransactionById(direct), isNotNull);
    expect(model(tester).count, 3);
    await close(tester);
  });

  testWidgets('待删除的交易已改记其他账户时保留更新后的交易', (tester) async {
    final target = await repo.createAccount(
        ledgerId: 1, name: '新钱包', type: 'cash', initialBalance: 100);
    await open(tester, size: const Size(430, 1480));
    final row = find.byKey(ValueKey('category-transaction-$direct'));
    await tester.ensureVisible(row);
    await tester.drag(row, const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('undo-transaction-$direct')), findsOneWidget);
    await repo.updateTransaction(
        id: direct,
        type: 'expense',
        amount: 3,
        accountId: target,
        categoryId: parent);
    await tester.pump(transactionUndoDuration);
    await tester.pumpAndSettle();
    expect((await repo.getTransactionById(direct))?.accountId, target);
    expect(await repo.getAccountBalance(target), 97);
    await close(tester);
  });

  testWidgets('分类详情中的只读账本流水不能长按编辑或删除', (tester) async {
    await db.customStatement(
        "UPDATE ledgers SET is_shared=1, my_role='viewer' WHERE id=1");
    await open(tester, size: const Size(430, 1480));
    final row = find.byKey(ValueKey('category-transaction-$direct'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.longPress(row);
    await tester.pumpAndSettle();
    expect(find.text('编辑'), findsNothing);
    expect(find.text('删除'), findsNothing);
    final tile = tester.widget<TransactionListItem>(
        find.descendant(of: row, matching: find.byType(TransactionListItem)));
    expect(tile.canDelete, isFalse);
    expect(tile.gestureTransaction, isNull);
    await close(tester);
  });

  testWidgets('真实父子分类汇总、外币、标记标签与附件保留，排序和弹窗取消不写数据', (tester) async {
    final before = await repo.getTransactionsByLedger(1);
    await open(tester);
    final l =
        AppLocalizations.of(tester.element(find.byType(CategoryDetailPage)));
    expect(model(tester).count, 3);
    expect(model(tester).amount, closeTo(97.2, .0001));
    expect(find.byType(BeeResourceHero), findsOneWidget);
    expect(find.byType(BeeResourceBreakdown), findsOneWidget);
    await tester.tap(find.text(l.categoryDetailSortAmountAsc));
    await tester.pumpAndSettle();
    expect(model(tester).rows.first.t.id, direct);
    final key = find.byKey(ValueKey('category-transaction-$foreign'));
    await tester.scrollUntilVisible(key, 300,
        scrollable: find
            .descendant(
                of: find.byType(CategoryDetailSections),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    final row = tester.widget<TransactionListItem>(
        find.descendant(of: key, matching: find.byType(TransactionListItem)));
    expect(row.nativeAmount, 85.2);
    expect(row.tags!.single.name, '工作日');
    expect(row.attachmentCount, 1);
    expect(row.excludeFromStats, isTrue);
    expect(row.excludeFromBudget, isTrue);
    await tester.tap(find.byTooltip(l.commonMore));
    await tester.pumpAndSettle();
    expect(find.text(l.categoryMigrationTooltip), findsOneWidget);
    expect(find.text(l.commonEdit), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(await repo.getTransactionsByLedger(1), before);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  testWidgets('分类菜单直接搜索继承分类与周期且不修改原数据', (tester) async {
    final now = DateTime.now();
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 7,
        categoryId: child,
        happenedAt: DateTime(now.year, now.month + 1));
    final before = await repo.getTransactionsByLedger(1);
    await open(tester);
    final l =
        AppLocalizations.of(tester.element(find.byType(CategoryDetailPage)));
    await tester.tap(find.text(l.v4DetailMonth));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.commonMore));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.searchTitle));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
    expect(find.byType(BeeTransactionRow), findsNWidgets(2));
    expect(find.textContaining('88.20'), findsOneWidget);
    expect(await repo.getTransactionsByLedger(1), before);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  testWidgets('未细分占比按家族计算，返回与搜索复位保留同一筛选口径', (tester) async {
    final other = await repo.createCategory(name: '购物', kind: 'expense');
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 100,
        categoryId: other,
        happenedAt: DateTime(now.year, now.month, 2));
    await open(tester);
    final l =
        AppLocalizations.of(tester.element(find.byType(CategoryDetailPage)));
    await tester.tap(find.text(l.v4DetailMonth));
    await tester.pumpAndSettle();
    final items =
        tester.widget<BeeResourceBreakdown>(find.byType(BeeResourceBreakdown)).items;
    expect(items.map((item) => item.fraction).reduce((a, b) => a + b),
        closeTo(1, 1e-8));
    final directLabel = l.analyticsCategoryUnspecified;
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text(directLabel));
      await tester.pumpAndSettle();
      final c = model(tester);
      expect(c.directOnly, isTrue);
      expect(c.rows.single.t.id, direct);
      expect(c.share, closeTo(3 / 88.2, 1e-8));
      expect(find.byType(BeeResourceBreakdown), findsNothing);
      expect(find.byType(CategoryDetailPage, skipOffstage: false), findsOneWidget);
      await tester.tap(find.text(l.categoryDetailBackToFamily));
      await tester.pumpAndSettle();
      expect(model(tester).count, 2);
    }
    await tester.tap(find.text(directLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.commonMore));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.searchTitle));
    await tester.pumpAndSettle();
    expect(find.byType(BeeTransactionRow), findsOneWidget);
    final chip = find.widgetWithText(BeeChoiceChip, '餐饮 · $directLabel');
    expect(chip, findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(chip, findsNothing);
    expect(find.byType(BeeTransactionRow), findsNWidgets(3));
    await close(tester);
  });
  testWidgets('全部不重复展示时间条，月份确认铺满弹层内容宽度', (tester) async {
    await open(tester);
    expect(find.byType(BeeDateRangeBar), findsNothing);
    final l =
        AppLocalizations.of(tester.element(find.byType(CategoryDetailPage)));
    await tester.tap(find.text(l.v4DetailMonth));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BeeDateRangeBar));
    await tester.pumpAndSettle();
    final button = find.widgetWithText(BeeButton, l.commonConfirm);
    expect(tester.getSize(button).width, greaterThan(300));
    await tester.tap(find.byType(CloseButton).last);
    await tester.pumpAndSettle();
    await close(tester);
  });
  testWidgets('日期滚轮取消保留周期，二级导航保留范围，返回保留原排序', (tester) async {
    await open(tester);
    final l =
        AppLocalizations.of(tester.element(find.byType(CategoryDetailPage)));
    await tester.tap(find.text(l.v4DetailMonth));
    await tester.pumpAndSettle();
    expect(model(tester).count, 2);
    final anchor = model(tester).anchor;
    await tester.tap(find.byType(BeeDateRangeBar));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoPicker).last, const Offset(0, -44));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton).last);
    await tester.pumpAndSettle();
    expect(model(tester).anchor, anchor);
    expect(model(tester).count, 2);
    await tester.tap(find.descendant(
        of: find.byType(BeeResourceBreakdown), matching: find.text('咖啡')));
    await tester.pumpAndSettle();
    expect(model(tester).categoryId, child);
    expect(model(tester).period, CategoryDetailPeriod.month);
    expect(model(tester).count, 1);
    await tester.tap(find.descendant(
        of: find.byType(BeePageHeader), matching: find.byType(BackButton)));
    await tester.pumpAndSettle();
    expect(model(tester).categoryId, parent);
    expect(model(tester).count, 2);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  testWidgets('320 短屏大字详情能滚动，隐私不泄露金额或百分比', (tester) async {
    container.read(hideAmountsProvider.notifier).state = true;
    await open(tester, size: const Size(320, 568), scale: 1.4);
    expect(model(tester).count, 3);
    expect(find.text('97.20', findRichText: true), findsNothing);
    final content = find.byType(CategoryDetailSections);
    await tester.drag(
        find.descendant(of: content, matching: find.byType(ListView)),
        const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('≈ ¥85.20'), findsNothing);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final locale in const [
    Locale('zh'),
    Locale('zh', 'TW'),
    Locale('en'),
  ]) {
    testWidgets('跨年账单日期分组头展示完整年份与星期 (${locale.toLanguageTag()})', (tester) async {
      final crossYearCategory = await repo.createCategory(
          name: '交通', kind: 'expense', icon: 'directions_car');
      final date2019 = DateTime(2019, 10, 28, 11, 36);
      final date2015 = DateTime(2015, 11, 24, 9, 15);
      final tx2019 = await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: 88.88,
          categoryId: crossYearCategory,
          happenedAt: date2019);
      final tx2015 = await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: 66.75,
          categoryId: crossYearCategory,
          happenedAt: date2015);

      await open(tester,
          locale: locale,
          categoryId: crossYearCategory,
          categoryName: '交通');
      final scrollable = find
          .descendant(
              of: find.byType(CategoryDetailSections),
              matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(
          find.byKey(ValueKey('category-transaction-$tx2015')), 300,
          scrollable: scrollable);
      await tester.pumpAndSettle();

      final l =
          AppLocalizations.of(tester.element(find.byType(CategoryDetailPage)));
      final headers = tester
          .widgetList<BeeTransactionDayHeader>(
              find.byType(BeeTransactionDayHeader))
          .toList();
      expect(headers.map((h) => h.date), ['2019-10-28', '2015-11-24']);
      expect(headers.map((h) => h.title),
          [l.commonWeekdayMonday, l.commonWeekdayTuesday]);
      expect(headers.every((h) => h.prominent), isTrue);
      expect(
          find.byKey(ValueKey('category-transaction-$tx2019')), findsOneWidget);
      expect(
          find.byKey(ValueKey('category-transaction-$tx2015')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }
}
