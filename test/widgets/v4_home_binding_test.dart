import 'package:beecount/pages/settings/appearance_settings_page.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:beecount/pages/main/home/bindings/transaction_list.dart';
import 'package:beecount/styles/header_skins.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:beecount/pages/main/home_page.dart';
import 'package:beecount/pages/transaction/transaction_detail_page.dart';
import 'package:beecount/pages/transaction/search_page.dart';
import 'package:beecount/pages/transaction/transaction_editor_page.dart';
import 'package:beecount/pages/shared/transactions/transaction_list_item.dart';
import 'dart:convert';
import 'dart:io';
import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/budget_repository.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/home_transaction_preview.dart';
import 'package:beecount/pages/main/home/widgets/home_journal.dart';
import 'package:beecount/pages/main/home/widgets/home_overview.dart';
import 'package:beecount/pages/main/home/widgets/ledger_cover_editor.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/local_day_provider.dart';
import 'package:beecount/providers/transaction_gesture_preferences.dart';
import 'package:beecount/providers/budget_providers.dart';
import 'package:beecount/providers/ledger_cover.dart';
import 'package:beecount/pages/shared/branding/bee_artwork.dart';
import 'package:beecount/pages/shared/appearance/primary_header.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _HomeRecordingRepository extends LocalRepository {
  _HomeRecordingRepository(super.db);

  Completer<void>? totalsGate;
  bool failTotals = false;
  final totalsReads = <DateTime>[];

  @override
  Future<(double, double)> monthlyTotals(
      {required int ledgerId, required DateTime month}) async {
    totalsReads.add(month);
    await totalsGate?.future;
    if (failTotals) throw StateError('Synthetic month unavailable');
    return super.monthlyTotals(ledgerId: ledgerId, month: month);
  }

  Completer<void>? releaseNewRow;

  @override
  Stream<List<TransactionRowData>> transactionsWithCategoryAll(
      {int? ledgerId}) {
    final rows = super.transactionsWithCategoryAll(ledgerId: ledgerId);
    final gate = releaseNewRow;
    if (gate == null) return rows;
    return rows.asyncMap((items) async {
      if (items.any((item) => item.t.amount == 7)) await gate.future;
      return items;
    });
  }
}

void main() {
  late BeeDatabase db;
  late _HomeRecordingRepository repo;
  late _HomeCoverStore covers;
  late ProviderContainer container;
  late bool disposed;
  final today = StateProvider((_) => DateUtils.dateOnly(DateTime.now()));
  final events = <String>[];
  final contract = jsonDecode(
          File('test/fixtures/v4-home-design-geometry.json').readAsStringSync())
      as Map<String, dynamic>;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    disposed = false;
    events.clear();
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = _HomeRecordingRepository(db);
    covers = _HomeCoverStore();
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'日常生活','CNY')");
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: 12000,
        happenedAt: DateTime(2026, 10, 20));
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 3286.5,
        happenedAt: DateTime(2026, 10, 20));
    container = ProviderContainer(overrides: [
      localDayProvider.overrideWith((ref) => ref.watch(today)),
      headerSkinsEnabledProvider.overrideWith((_) => true),
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo),
      ledgerCoverStoreProvider.overrideWithValue(covers),
      ledgerCoverPickerProvider.overrideWithValue(() async => covers.picked),
      currentLedgerIdProvider.overrideWith((ref) => 1),
      currentLedgerProvider.overrideWith(
          (ref) => repo.watchLedger(ref.watch(currentLedgerIdProvider))),
      selectedMonthProvider.overrideWith((ref) => DateTime(2026, 10)),
      syncServiceProvider.overrideWithValue(LocalOnlySyncService()),
      budgetOverviewProvider.overrideWith((ref) async => BudgetOverview(
          totalBudget: BudgetUsage(used: 3286.5, budget: 5000),
          categoryBudgets: const [],
          daysRemaining: 10,
          dailyAvailable: 171.35)),
    ]);
  });
  tearDown(() async {
    if (!disposed) container.dispose();
    await db.close();
  });

  Future<void> open(WidgetTester tester,
      {Size size = const Size(398, 844),
      double scale = 1,
      bool brandControl = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    padding: const EdgeInsets.only(top: 37, bottom: 24),
                    textScaler: TextScaler.linear(scale)),
                child: child!),
            home: Scaffold(
                body: Container(
                    decoration: BoxDecoration(border: Border.all()),
                    child: Column(children: [
                      PrimaryHeader(
                          title: '',
                          showTitleSection: false,
                          padding: const EdgeInsets.fromLTRB(17, 6, 17, 8),
                          content: HomeOverview(
                              onLedgerTap: () => events.add('ledger'),
                              onMonthTap: () => events.add('month'),
                              actions: [
                                if (brandControl)
                                  Consumer(
                                      builder: (context, ref, _) => TextButton(
                                          onPressed: () => setHomeBrandVisible(
                                              ref,
                                              !ref.read(
                                                  homeBrandVisibleProvider)),
                                          child: const Text('切换品牌')))
                              ])),
                      Expanded(
                          child: HomeJournalFrame(
                              onCalendar: () => events.add('calendar'),
                              onFilter: () => events.add('filter'),
                              onBatch: () => events.add('batch'),
                              child: const SizedBox.expand())),
                    ]))))));
    await tester.pumpAndSettle();
  }

  testWidgets('金额简写偏好切换立即更新首页汇总', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<BeeSummaryCard>(
                find.byType(BeeSummaryCard, skipOffstage: false))
            .income,
        '12,000.00');
    container.read(compactAmountProvider.notifier).state = true;
    await tester.pump();
    expect(
        tester
            .widget<BeeSummaryCard>(
                find.byType(BeeSummaryCard, skipOffstage: false))
            .income,
        '1.2万');
    container.read(compactAmountProvider.notifier).state = false;
    await tester.pump();
    expect(
        tester
            .widget<BeeSummaryCard>(
                find.byType(BeeSummaryCard, skipOffstage: false))
            .income,
        '12,000.00');
  });

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    // Drain Drift stream cancellations on the widget test's own clock.
    container.dispose();
    disposed = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  testWidgets('历史月份读取期间不显示假零，分页写入更新汇总并保留同月数据', (tester) async {
    await open(tester);
    BeeSummaryCard card() =>
        tester.widget<BeeSummaryCard>(find.byType(BeeSummaryCard));
    expect(card().amount, '3,286.50');
    final september = DateTime(2026, 9);
    final october = DateTime(2026, 10);
    repo.totalsGate = Completer<void>();
    container.read(selectedMonthProvider.notifier).state = september;
    await tester.pump();
    expect((card().amount, card().income, card().expense), ('—', '—', '—'));
    expect(card().onAmountTap, isNull);
    repo.totalsGate!.complete();
    await tester.pumpAndSettle();
    expect(card().amount, '0.00', reason: '已查明的空账期可以显示零');
    // Simulate a committed history page. No explicit stats tick or completed
    // cloud sync. The visible month must follow the same local write as rows.
    repo.totalsReads.clear();
    await db.transaction(() async {
      for (final value in [14.9, 8.6, 8.1, 8.7]) {
        await repo.addTransaction(
            ledgerId: 1,
            type: 'expense',
            amount: value,
            happenedAt: DateTime(2026, 9, 30, 12));
      }
    });
    await tester.pumpAndSettle();
    expect(card().amount, '40.30');
    expect(card().expense, '-40.30');
    expect(repo.totalsReads, [september], reason: '不为已经离开的月份保留查询');
    repo.totalsGate = Completer<void>();
    await repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: 100,
        happenedAt: DateTime(2026, 9, 29));
    await tester.pump();
    expect(card().amount, '40.30');
    repo.totalsGate!.complete();
    await tester.pumpAndSettle();
    expect(card().expense, '59.70');
    container.read(selectedMonthProvider.notifier).state = october;
    await tester.pumpAndSettle();
    final reads = repo.totalsReads.length;
    container.read(selectedMonthProvider.notifier).state = september;
    await tester.pump();
    expect(card().amount, '40.30');
    expect(repo.totalsReads.length, reads);
    await close(tester);
  });

  testWidgets('月汇总失败不伪装成零收入，可原地重试', (tester) async {
    repo.failTotals = true;
    await open(tester);
    final summary = find.byType(BeeSummaryCard);
    expect(tester.widget<BeeSummaryCard>(summary).income, '—');
    final retry = find.textContaining('重试');
    expect(retry, findsOneWidget);
    repo.failTotals = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(tester.widget<BeeSummaryCard>(summary).income, '12,000.00');
    expect(retry, findsNothing);
    await close(tester);
  });

  Future<void> openAndroidHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final interval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    addTearDown(
        () => VisibilityDetectorController.instance.updateInterval = interval);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: beeTheme().copyWith(platform: TargetPlatform.android),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomePage(),
        )));
    await tester.pumpAndSettle();
  }

  testWidgets('明细滚动收起卡片后，顶部月份仍可滑动，空月份也保留选中', (tester) async {
    for (var i = 0; i < 25; i++) {
      await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: 1,
          happenedAt: DateTime(2024, 6, 25 - i));
    }
    await openAndroidHome(tester);
    await tester.drag(find.byType(FlutterListView), const Offset(0, -630));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 150));
    final chip = find.byKey(const ValueKey('home-compact-month'));
    expect(chip.hitTestable(), findsOneWidget);
    final before = container.read(selectedMonthProvider);
    await tester.drag(chip, const Offset(0, 65));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 240));
    expect(container.read(selectedMonthProvider),
        DateTime(before.year, before.month - 1));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  Future<void> openJournalSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('home-journal-tools')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-period-toggle')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-tool-journal-settings')));
    await tester.pumpAndSettle();
    final page = tester.widget<AppearanceSettingsPage>(
        find.byType(AppearanceSettingsPage));
    expect(page.section, PreferenceSection.journal);
  }

  testWidgets('顶部下拉进入搜索并聚焦，保留当前月份范围，返回后仍是首页', (tester) async {
    container.read(today.notifier).state = DateTime(2026, 10, 20);
    await openAndroidHome(tester);
    await openJournalSettings(tester);
    await tester.tap(find.byKey(const ValueKey('home-period-toggle')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final list = find.byType(FlutterListView);
    final gesture = await tester.startGesture(tester.getCenter(list));
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(0, 9));
      await tester.pump(const Duration(milliseconds: 12));
    }
    expect(find.text('松开搜索'), findsOneWidget);
    expect(find.byType(SearchPage), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    final page = tester.widget<SearchPage>(find.byType(SearchPage));
    expect(page.autofocus, isTrue);
    expect(page.initialFilter.start, DateTime(2026, 10));
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsNothing);
    expect(find.byKey(const ValueKey('home-pull-search-hint')), findsNothing);
    expect(tester.widget<TransactionList>(find.byType(TransactionList))
        .visiblePeriod!.start, DateTime(2026, 10));

    // The tile's tap recognizer competes for the very first drag update.
    final tile = find.byType(TransactionListItem, skipOffstage: false).first;
    final fast = await tester.startGesture(tester.getCenter(tile));
    await fast.moveBy(const Offset(0, 108));
    await fast.up();
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('安卓三种汇总样式按月上下滑，跨年、取消和点选不干扰本期明细', (tester) async {
    await openAndroidHome(tester);
    await container.read(homePeriodOnlyProvider.notifier).setEnabled(true);
    await tester.pumpAndSettle();
    final month = find.byKey(const ValueKey('home-month-stepper'),
        skipOffstage: false);
    DateTime selected() => container.read(selectedMonthProvider);
    await container.read(swipeDistancesProvider.notifier)
        .save(const SwipeDistances(vertical: 64));
    for (final style in BeeHomeSummaryStyle.values) {
      container.read(homeSummaryStyleProvider.notifier).state = style;
      container.read(selectedMonthProvider.notifier).state = DateTime(2025, 12);
      await tester.pumpAndSettle();
      expect(month.hitTestable(), findsOneWidget);
      expect(tester.getSize(month).width, lessThan(230));
      final before = tester.getRect(month);
      final label = find.descendant(
          of: month,
          matching: find.byType(Text, skipOffstage: false),
          skipOffstage: false).first;
      final y = tester.getCenter(label).dy;
      final finger = await tester.startGesture(before.center);
      await finger.moveBy(const Offset(0, -48));
      await tester.pump();
      expect(tester.getCenter(label).dy, lessThan(y));
      expect(tester.getRect(month), before);
      await finger.up();
      await tester.pumpAndSettle();
      expect(selected(), DateTime(2025, 12));
      await tester.drag(month, const Offset(0, -74));
      await tester.pumpAndSettle();
      expect(selected(), DateTime(2026));
      expect(tester.widget<TransactionList>(find.byType(TransactionList))
          .visiblePeriod!.start, DateTime(2026));
      await tester.drag(month, const Offset(0, 70));
      await tester.pumpAndSettle();
      expect(selected(), DateTime(2025, 12));
      final gesture = await tester.startGesture(tester.getCenter(month));
      await gesture.moveBy(const Offset(0, -66));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(selected(), DateTime(2025, 12));
      await tester.tap(month);
      await tester.pumpAndSettle();
      expect(find.byType(BeeDateWheels), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(selected(), DateTime(2025, 12));
    }
    container.read(selectedMonthProvider.notifier).state = DateTime(2000);
    await tester.pumpAndSettle();
    await tester.drag(month, const Offset(0, 70));
    await tester.pumpAndSettle();
    expect(selected(), DateTime(2000));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final startDay in [1, 10]) {
    testWidgets('只看本期按账本起始日 $startDay 跨年，空月不回退，允许临时查看历史', (tester) async {
      await db.customStatement(
          'UPDATE ledgers SET month_start_day = ? WHERE id = 1', [startDay]);
      for (var day = 10; day <= 31; day++) {
        await repo.addTransaction(
            ledgerId: 1,
            type: 'expense',
            amount: 2,
            happenedAt: DateTime(2026, 12, day));
      }
      container.read(today.notifier).state = DateTime(2026, 12, 31);
      await openAndroidHome(tester);
      final journal = find.byType(FlutterListView);
      final scroll = tester.widget<FlutterListView>(journal).controller!;
      DateTime selected() => container.read(selectedMonthProvider);
      DateTime start() => tester
          .widget<TransactionList>(find.byType(TransactionList))
          .visiblePeriod!.start;
      await container.read(homePeriodOnlyProvider.notifier).setEnabled(true);
      await tester.pumpAndSettle();
      expect(start(), DateTime(2026, 12, startDay));
      scroll.jumpTo(500);
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      if (startDay > 1) {
        container.read(today.notifier).state = DateTime(2027, 1, 1);
        await tester.pumpAndSettle();
        expect(selected(), DateTime(2026, 12));
        expect(scroll.offset, greaterThan(0));
      }
      container.read(today.notifier).state = DateTime(2027, 1, startDay);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 200));
      expect(selected(), DateTime(2027, 1));
      expect(start(), DateTime(2027, 1, startDay));
      expect(scroll.offset, 0);
      expect(find.byType(TransactionListItem, skipOffstage: false), findsNothing);
      expect(find.text('还没有记账', skipOffstage: false), findsOneWidget);
      final summary = tester.widget<BeeSummaryCard>(
          find.byType(BeeSummaryCard, skipOffstage: false));
      expect(summary.amount, '0.00');

      final month = find.byKey(const ValueKey('home-month-stepper'),
          skipOffstage: false);
      await tester.drag(month, const Offset(0, 90));
      await tester.pumpAndSettle();
      expect(selected(), DateTime(2026, 12));
      scroll.jumpTo(500);
      container.read(today.notifier).state = DateTime(2027, 1, startDay + 1);
      await tester.pumpAndSettle();
      expect(selected(), DateTime(2026, 12), reason: '同一账期内可以继续查看上月');
      expect(scroll.offset, greaterThan(0));
      container.read(homeExitProvider.notifier).state++;
      await tester.pumpAndSettle();
      expect(start(), DateTime(2027, 1, startDay));
      expect(scroll.offset, 0);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  testWidgets('Android 首页通过账单显示设置保存本期偏好，保留总笔数、日历、批量和预算', (tester) async {
    await openAndroidHome(tester);
    final l = AppLocalizations.of(tester.element(find.byType(HomePage)));
    final summary = find.byType(BeeSummaryCard, skipOffstage: false);
    expect(tester.widget<BeeSummaryCard>(summary).prominent, isTrue);
    expect(tester.getRect(summary).left, 16);
    expect(
        tester
            .widget<BeeHomeIdentity>(find.byType(BeeHomeIdentity))
            .ledgerFirst,
        isTrue);
    expect(find.text(l.homeAppTitle), findsNothing);
    final feed =
        tester.state<TransactionListState>(find.byType(TransactionList));
    final tools = find.byKey(const ValueKey('home-journal-tools'));
    final toggle = find.byKey(const ValueKey('home-period-toggle'));
    final heading = find.byType(BeeTransactionDayHeader, skipOffstage: false).first;
    expect(find.byType(BeeTransactionStreamHeader, skipOffstage: false), findsNothing);
    expect(toggle, findsNothing);
    expect(tester.getRect(tools).bottom, lessThan(tester.getRect(summary).top));
    expect(tester.getCenter(tools).dx, greaterThan(260));
    await tester.tap(tools);
    await tester.pumpAndSettle();
    expect(find.text('全部明细 · 2笔'), findsOneWidget);
    expect(toggle, findsNothing);
    await tester.tap(find.text(l.mineJournalSettings));
    await tester.pumpAndSettle();
    expect(tester.widget<BeeToggleRow>(toggle).value, isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<BeeToggleRow>(toggle).value, isTrue);
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    expect(await restored.read(homePeriodOnlyProvider.future), isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TransactionList>(find.byType(TransactionList))
            .visiblePeriod,
        isNotNull);
    expect(tester.widget<BeeIconButton>(tools).selected, isTrue);
    await openJournalSettings(tester);
    expect(tester.widget<BeeToggleRow>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    restored.invalidate(homePeriodOnlyProvider);
    expect(await restored.read(homePeriodOnlyProvider.future), isFalse);
    expect(
        tester
            .widget<TransactionList>(find.byType(TransactionList))
            .visiblePeriod,
        isNull);
    expect(tester.state<TransactionListState>(find.byType(TransactionList)),
        same(feed));
    await tester.tap(
        find.byKey(const ValueKey('home-journal-tools'), skipOffstage: false));
    await tester.pumpAndSettle();
    for (final title in [l.calendarTitle, l.searchFilterTitle, l.v4HomeBatch]) {
      expect(find.widgetWithText(BeeMenuRow, title), findsOneWidget);
    }
    expect(find.text(l.budgetTitle), findsOneWidget);
    expect(find.text(l.recordingReimbursement), findsOneWidget);
    expect(find.byKey(const ValueKey('home-reimbursement-entry'), skipOffstage: false), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(890, 680);
    await tester.pumpAndSettle();
    expect(
        tester.getRect(summary).right, lessThan(tester.getRect(heading).left));
    expect(tester.state<TransactionListState>(find.byType(TransactionList)),
        same(feed));
    final row = find.byType(BeeTransactionRow, skipOffstage: false).first;
    final origin = tester.getRect(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    final panel = find.byType(TransactionDetailPage);
    expect(tester.getRect(panel).right, lessThanOrEqualTo(origin.left));
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(tester.getSize(panel).width, 390);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(tester.state<TransactionListState>(find.byType(TransactionList)),
        same(feed));
    expect(tester.getRect(summary).bottom,
        lessThanOrEqualTo(tester.getRect(heading).top));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final width in [320.0, 398.0]) {
    testWidgets('首页分类图标与星期表头共用左边界 $width', (tester) async {
      // Isolate the standard two-line layout. With Ahem's fixed-width
      // digits, a five-figure amount uses the wide-amount fallback at 320.
      await db.customStatement('UPDATE transactions SET amount=12 WHERE ledger_id=1');
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final interval = VisibilityDetectorController.instance.updateInterval;
      VisibilityDetectorController.instance.updateInterval = Duration.zero;
      addTearDown(() =>
          VisibilityDetectorController.instance.updateInterval = interval);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: beeTheme(),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const HomePage())));
      await tester.pumpAndSettle();
      for (var i = 0;
          i < 40 &&
              find
                  .byType(BeeTransactionRow, skipOffstage: false)
                  .evaluate()
                  .isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final header =
          find.byType(BeeTransactionDayHeader, skipOffstage: false).first;
      final title = tester.widget<BeeTransactionDayHeader>(header).title;
      final titleBox = tester.getRect(find.descendant(
          skipOffstage: false,
          of: header,
          matching: find.text(title, skipOffstage: false)));
      final row = tester.widget<BeeTransactionRow>(
          find.byType(BeeTransactionRow, skipOffstage: false).first);
      final icon = tester.getRect(find.byWidget(row.icon, skipOffstage: false));
      // The 34px icon remains centered in a 36px slot inside its tap target.
      expect(icon.left, closeTo(titleBox.left + 1, .1));
      expect(icon.width, 34);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  for (final dark in [false, true]) {
    testWidgets('全部明细行只透过一层共享材质 dark=$dark', (t) async {
      const backdrop = Color(0xff336699);
      final boundary = GlobalKey();
      t.view.physicalSize = const Size(398, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final interval = VisibilityDetectorController.instance.updateInterval;
      VisibilityDetectorController.instance.updateInterval = Duration.zero;
      addTearDown(() =>
          VisibilityDetectorController.instance.updateInterval = interval);
      final recent =
          await repo.getRecentTransactionsWithCategory(ledgerId: 1, limit: 20);
      final details = recent
          .map((row) => (
                t: row.t,
                category: row.category,
                account: row.account,
                toAccount: row.toAccount,
                tags: <Tag>[],
                attachmentCount: 0,
                accountName: row.account?.name,
                toAccountName: row.toAccount?.name,
              ))
          .toList();
      final list = TransactionList(
          transactionsWithDetails: details,
          flatSurface: true,
          hideAmounts: false,
          ledgerId: 1);
      final page = Center(
          child: SizedBox(
              width: 364, height: 300, child: BeeSurface(child: list)));
      final material = BeePageMaterial(enabled: true, child: page);
      final imageHost = RepaintBoundary(
          key: boundary, child: ColoredBox(color: backdrop, child: material));
      await t.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: beeTheme(
                  brightness: dark ? Brightness.dark : Brightness.light),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: imageHost)));
      await t.pumpAndSettle();
      for (var i = 0;
          i < 40 &&
              find
                  .byType(BeeTransactionRow, skipOffstage: false)
                  .evaluate()
                  .isEmpty;
          i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await t.pump(const Duration(milliseconds: 16));
      }
      final row = find.byType(BeeTransactionRow, skipOffstage: false).first;
      final tile = find
          .ancestor(
              of: row,
              matching: find.byWidgetPredicate(
                  (w) => w is Container && w.key.toString().contains('tx-'),
                  skipOffstage: false))
          .first;
      expect((t.widget<Container>(tile).decoration! as BoxDecoration).color,
          Colors.transparent);
      final origin = t.getTopLeft(find.byKey(boundary));
      final rect = t.getRect(tile).shift(-origin);
      final surface = BeeCardTheme.of(t.element(row)).surface;
      final expected = Color.alphaBlend(surface, backdrop);
      final color = await t.runAsync(() async {
        final box = boundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image = await box.toImage(pixelRatio: 1);
        final bytes =
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                .buffer
                .asUint8List();
        final offset =
            (rect.center.dy.floor() * image.width + rect.left.floor() + 39) * 4;
        final value = Color.fromARGB(bytes[offset + 3], bytes[offset],
            bytes[offset + 1], bytes[offset + 2]);
        image.dispose();
        return value;
      });
      expect((color!.r - expected.r).abs(), lessThanOrEqualTo(1 / 255));
      expect((color.g - expected.g).abs(), lessThanOrEqualTo(1 / 255));
      expect((color.b - expected.b).abs(), lessThanOrEqualTo(1 / 255));
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  testWidgets('首页真实汇总与 HTML 区域对齐，默认显示品牌且入口独立', (tester) async {
    await open(tester);
    final identity = tester.getRect(find.byType(BeeHomeIdentity));
    final summary =
        tester.getRect(find.byType(BeeSummaryCard, skipOffstage: false));
    final header = tester
        .getRect(find.byType(BeeTransactionStreamHeader, skipOffstage: false));
    final expected = contract['boxes'] as Map<String, dynamic>;
    expect(identity.top, closeTo(expected['topbar']['y'] as num, 1));
    expect(identity.height, 64);
    expect(summary.left, expected['summary']['x']);
    expect(summary.top, closeTo(expected['summary']['y'] as num, 1));
    expect(summary.width, expected['summary']['width']);
    expect(summary.height, closeTo(expected['summary']['height'] as num, 1.5));
    expect(header.top, closeTo(expected['streamHeader']['y'] as num, 1.5));
    expect(find.byType(BeeIcon), findsOneWidget);
    expect(find.text('蜜蜂记账'), findsOneWidget);
    expect(find.text('2笔', skipOffstage: false), findsOneWidget);
    expect(find.text('12,000.00', skipOffstage: false), findsOneWidget);
    expect(
        find.textContaining('5,000.00', skipOffstage: false), findsOneWidget);
    await tester.tap(find.text('日常生活'));
    await tester.tap(find.text('2026年 10月', skipOffstage: false));
    await tester.tap(find.bySemanticsLabel('日历'));
    await tester.tap(find.bySemanticsLabel('筛选'));
    await tester.tap(find.text('批量', skipOffstage: false));
    expect(events, ['ledger', 'month', 'calendar', 'filter', 'batch']);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final skin in ['anniversary', 'anniv_cake']) {
    for (final dark in [false, true]) {
      testWidgets('首页整页原画与共享材质不挤压首卡 $skin dark=$dark', (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        container.read(headerSkinProvider.notifier).state = skin;
        container.read(skinAnimationEnabledProvider.notifier).state = false;
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(padding: const EdgeInsets.only(top: 37)),
                    child: child!),
                theme: beeTheme(
                    brightness: dark ? Brightness.dark : Brightness.light),
                locale: const Locale('zh'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: const HomePage())));
        await tester.pumpAndSettle();
        final artwork = tester
            .widget<HeaderSkinPageArtwork>(find.byType(HeaderSkinPageArtwork));
        expect(artwork.role, HeaderSkinPageRole.home);
        expect(artwork.skin.id, skin);
        expect(artwork.dark, dark);
        expect(tester.getSize(find.byType(HeaderSkinPageArtwork)),
            const Size(320, 568));
        final summary = find.byType(BeeSummaryCard, skipOffstage: false);
        expect(tester.widget<BeeSummaryCard>(summary).background, isNull,
            reason: '首卡不再有独立渐变遮罩，统一消费页面材质');
        expect(BeeCardTheme.of(tester.element(summary)).surface.a,
            closeTo(.4, .001));
        final original = tester.getRect(summary);
        container.read(headerSkinProvider.notifier).state = 'none';
        await tester.pumpAndSettle();
        expect(tester.getRect(summary), original);
        expect(find.byType(HeaderSkinPageArtwork), findsNothing);
        expect(tester.takeException(), isNull);
        await close(tester);
      });
    }
  }

  testWidgets('首页隐私同时隐藏月汇总与预算金额，保留笔数', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('隐藏金额', skipOffstage: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('3,286.5', findRichText: true), findsNothing);
    expect(find.textContaining('1,713.5'), findsNothing);
    expect(find.textContaining('5,000'), findsNothing);
    expect(find.text('2笔', skipOffstage: false), findsOneWidget);
    expect(container.read(hideAmountsProvider), isTrue);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final scale in [1.0, 1.4]) {
    testWidgets('首页小屏与大字体布局无溢出 $scale', (tester) async {
      await open(tester, size: const Size(320, 568), scale: scale);
      expect(find.byType(BeeTransactionStreamHeader, skipOffstage: false),
          findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  testWidgets('首页品牌选择写入偏好，重新读取后仍可切换', (tester) async {
    await open(tester, brandControl: true);
    expect(find.byType(BeeIcon), findsOneWidget);
    await tester.tap(find.text('切换品牌'));
    await tester.pumpAndSettle();
    expect(find.byType(BeeIcon), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('v4_home_show_brand'), isFalse);
    container.read(homeBrandVisibleProvider.notifier).state = true;
    container.invalidate(homeBrandPreferenceInitProvider);
    await tester.pumpAndSettle();
    expect(find.byType(BeeIcon), findsNothing);
    await tester.tap(find.text('切换品牌'));
    await tester.pumpAndSettle();
    expect(prefs.getBool('v4_home_show_brand'), isTrue);
    expect(find.byType(BeeIcon), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  testWidgets('Android 首页收到空流后不回退到旧缓存，空态与明细表头边缘对齐', (tester) async {
    tester.view.physicalSize = const Size(398, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final interval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    addTearDown(
        () => VisibilityDetectorController.instance.updateInterval = interval);
    final recent =
        await repo.getRecentTransactionsWithCategory(ledgerId: 1, limit: 20);
    expect(recent, hasLength(2));
    container.read(cachedTransactionsProvider.notifier).state = recent
        .map((row) => (
              t: row.t,
              category: row.category,
              account: row.account,
              toAccount: row.toAccount,
              tags: <Tag>[],
              attachmentCount: 0,
              accountName: row.account?.name,
              toAccountName: row.toAccount?.name,
            ))
        .toList();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme().copyWith(platform: TargetPlatform.android),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomePage())));
    await tester.pumpAndSettle();
    for (var i = 0;
        i < 20 &&
            find
                    .byType(TransactionListItem, skipOffstage: false)
                    .evaluate()
                    .length !=
                2;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    // 该自定义 sliver 未实现 debugVisitOnstageChildren，显式遍历并核对绘制位置。
    expect(find.byType(TransactionListItem, skipOffstage: false),
        findsNWidgets(2));
    final viewport = tester.getRect(find.byType(TransactionList));
    for (final row
        in find.byType(TransactionListItem, skipOffstage: false).evaluate()) {
      expect(
          tester
              .getRect(find.byWidget(row.widget, skipOffstage: false))
              .overlaps(viewport),
          isTrue);
    }
    for (final row in recent) {
      await repo.deleteTransaction(row.t.id);
    }
    await tester.pumpAndSettle();
    for (var i = 0;
        i < 20 &&
            find
                .byType(TransactionListItem, skipOffstage: false)
                .evaluate()
                .isNotEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(TransactionListItem, skipOffstage: false), findsNothing);
    final l10n = AppLocalizations.of(tester.element(find.byType(HomePage)));
    expect(find.text(l10n.homeNoRecords, skipOffstage: false), findsOneWidget);
    // 核对实际绘制背景的材质，不仅仅是外层列表的宽度。
    Rect cardRect(Type content) => tester.getRect(find
        .ancestor(
            of: find.byType(content, skipOffstage: false),
            matching: find.byType(Material, skipOffstage: false))
        .first);
    for (final width in [398.0, 320.0, 890.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      final empty = cardRect(BeeEmptyState);
      final list = tester.getRect(find.byType(TransactionList));
      expect(empty.left, closeTo(list.left + 16, .1));
      expect(empty.right, closeTo(list.right - 16, .1));
      expect(find.byType(BeeTransactionStreamHeader, skipOffstage: false), findsNothing);
      if (width < 800) {
        final overview = tester.getRect(find.byType(BeeSummaryCard, skipOffstage: false));
        expect(empty.left, closeTo(overview.left, .1));
        expect(empty.right, closeTo(overview.right, .1));
      }
    }
    // 启动缓存有意保留为旧值，验证真实空流的优先级而非清缓存掩盖问题。
    expect(container.read(cachedTransactionsProvider), hasLength(2));
    expect((await repo.getCountsForLedger(ledgerId: 1)).txCount, 0);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  testWidgets('首页键盘压缩后恢复仍复用列表订阅并显示新账单', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(398, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final interval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    addTearDown(
        () => VisibilityDetectorController.instance.updateInterval = interval);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomePage())));
    await tester.pumpAndSettle();
    final listState = tester.state<TransactionListState>(
        find.byType(TransactionList, skipOffstage: false));
    // A note keyboard can reduce the covered Home route below the compact
    // layout boundary. Returning from the editor restores the full height.
    for (final height in [568.0, 900.0, 568.0, 900.0]) {
      tester.view.physicalSize = Size(398, height);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
          tester.state<TransactionListState>(
              find.byType(TransactionList, skipOffstage: false)),
          same(listState));
    }
    final id = await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 32.5,
        happenedAt: DateTime(2026, 10, 25),
        note: '键盘返回后真实新增');
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 20));
      final list = tester.widget<TransactionList>(
          find.byType(TransactionList, skipOffstage: false));
      if (list.transactions!.any((row) => row.t.id == id)) break;
    }
    final list = tester.widget<TransactionList>(
        find.byType(TransactionList, skipOffstage: false));
    expect(list.transactions!.map((row) => row.t.id), contains(id));
    expect(list.transactions, hasLength(3));
    expect((await repo.getTransactionById(id))!.amount, 32.5);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  for (final compact in [false, true]) {
    testWidgets('新记账后首页回到最新流水，取消记账保留浏览位置 ${compact ? '小屏再记一笔' : '标准屏保存'}',
        (tester) async {
      tester.view.physicalSize =
          compact ? const Size(320, 568) : const Size(398, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final categoryId = await repo.createCategory(
          name: '验收餐饮', kind: 'expense', sortOrder: 0);
      for (var i = 0; i < 30; i++) {
        await repo.addTransaction(
            ledgerId: 1,
            type: 'expense',
            categoryId: categoryId,
            amount: 1,
            note: '旧流水 $i',
            happenedAt: DateTime(2020, 1, 31 - i));
      }
      final interval = VisibilityDetectorController.instance.updateInterval;
      VisibilityDetectorController.instance.updateInterval = Duration.zero;
      final releaseNewRow = repo.releaseNewRow = Completer<void>();
      try {
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: beeTheme(),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: const HomePage(),
                bottomNavigationBar: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const TransactionEditorPage(
                              initialKind: 'expense')),
                    ),
                    child: const Text('记账'),
                  ),
                ),
              ),
            )));
        await tester.pumpAndSettle();
        final journal = find.byType(FlutterListView);
        final list = tester.widget<FlutterListView>(journal).controller!;
        await tester.drag(journal, const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(list.offset, greaterThan(0));
        final oldOffset = list.offset;
        final compactToolbar =
            find.byKey(const ValueKey('home-compact-toolbar'));
        expect(compactToolbar, findsOneWidget);
        expect(
            find.byKey(const ValueKey('home-compact-month')), findsOneWidget);

        Future<void> begin() async {
          await tester.tap(find.text('记账'));
          await tester.pumpAndSettle();
          expect(find.byType(TransactionEditorPage), findsOneWidget);
        }

        Future<void> back() async {
          final editor = tester.element(find.byType(TransactionEditorPage));
          Navigator.of(editor).maybePop();
          await tester.pumpAndSettle();
        }

        await begin();
        await back();
        expect(list.offset, closeTo(oldOffset, .01));
        expect((await db.select(db.transactions).get()).length, 32);

        await begin();
        await tester
            .tap(find.byKey(ValueKey('recording-category-$categoryId')));
        await tester.tap(find.byKey(const ValueKey('recording-key-7')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(
            ValueKey(compact ? 'recording-save-next' : 'recording-save')));
        await tester.pumpAndSettle();
        if (compact) {
          expect(find.byType(TransactionEditorPage), findsOneWidget);
          expect(container.read(homeScrollToTopProvider), 0);
          await back();
        }
        expect(find.byType(TransactionEditorPage), findsNothing);
        final rows = await db.select(db.transactions).get();
        expect(rows.length, 33);
        final saved = rows.singleWhere((row) => row.amount == 7);
        // The custom sliver does not implement debugVisitOnstageChildren.
        final latest =
            find.byKey(ValueKey('tx-${saved.id}-1'), skipOffstage: false);
        expect(latest, findsNothing);
        expect(container.read(homeScrollToTopProvider), 1);
        expect(list.offset, closeTo(0, .01), reason: '保存返回时应先回顶，即使新流水尚未发布');
        expect(compactToolbar, findsNothing);
        releaseNewRow.complete();
        await tester.pumpAndSettle();
        expect(
            tester
                .state<TransactionListState>(find.byType(TransactionList))
                .loadedTransactionCount,
            33);
        expect(list.offset, closeTo(0, .01), reason: '新日期进入列表后仍应留在顶部');
        expect(latest, findsOneWidget);
        expect(compactToolbar, findsNothing);
        // The reimbursement card can put the first transaction below the
        // fold on a short screen even when the list is already at offset 0.
        final viewport = tester.getRect(journal);
        if (compact && !viewport.contains(tester.getRect(latest).center)) {
          await tester.drag(journal, const Offset(0, -210));
          await tester.pumpAndSettle();
        }
        expect(viewport.contains(tester.getRect(latest).center), isTrue);
        final item = tester.widget<TransactionListItem>(find.descendant(
            of: latest,
            skipOffstage: false,
            matching: find.byType(TransactionListItem, skipOffstage: false)));
        expect(item.gestureTransaction?.id, saved.id);
        expect(item.category?.id, categoryId);
        expect(item.amount, 7);
        expect(item.isExpense, isTrue);
        expect(
            tester.getRect(latest).overlaps(tester.getRect(journal)), isTrue);
        expect(compactToolbar, findsNothing);

        final transactions =
            tester.state<TransactionListState>(find.byType(TransactionList));
        expect(transactions.jumpToMonth(DateTime(2020, 1)), isTrue);
        await tester.pumpAndSettle();
        final target =
            find.byKey(const Key('header-2020-01-31'), skipOffstage: false);
        expect(target, findsOneWidget);
        expect(tester.getRect(target).top,
            closeTo(tester.getRect(journal).top + 12, 1), reason: '跳转后保留日卡上边距');
        expect(compactToolbar, findsOneWidget);
        expect(find.text('记账').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        if (!releaseNewRow.isCompleted) releaseNewRow.complete();
        await close(tester);
        VisibilityDetectorController.instance.updateInterval = interval;
      }
    });
  }

  Future<void> openAppearance(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(HomePage))).push(
        MaterialPageRoute<void>(builder: (_) => const AppearanceSettingsPage()));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  for (final small in [false, true]) {
    testWidgets('首页操作合并，外观偏好在设置中可达，${small ? '320深色大字' : '标准屏'}', (tester) async {
      tester.view.physicalSize =
          small ? const Size(320, 568) : const Size(398, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final interval = VisibilityDetectorController.instance.updateInterval;
      VisibilityDetectorController.instance.updateInterval = Duration.zero;
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                theme: beeTheme(
                    brightness: small ? Brightness.dark : Brightness.light).copyWith(platform: TargetPlatform.android),
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(small ? 1.4 : 1)),
                    child: child!),
                locale: const Locale('zh'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: const Scaffold(
                    body: HomePage(),
                    bottomNavigationBar: SizedBox(height: 76)))));
        await tester.pumpAndSettle();
        final l = AppLocalizations.of(tester.element(find.byType(HomePage)));
        final menu = find.byKey(const ValueKey('home-journal-tools'));
        expect(find.byType(BeeMenuButton<String>), findsNothing);
        expect(menu, findsOneWidget);
        expect(
            tester.getSemantics(menu).hasFlag(SemanticsFlag.isButton), isTrue);
        expect(
            tester.getSemantics(menu).hasFlag(SemanticsFlag.isImage), isFalse);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        for (final title in [
          l.calendarTitle, l.searchFilterTitle, l.v4HomeBatch, l.budgetTitle, l.recordingReimbursement,
        ]) {
          expect(find.widgetWithText(BeeMenuRow, title), findsOneWidget);
        }
        for (final title in [
          '月账单分享', l.annualReportTitle, l.homeManageLedgers, l.homeDefaultBrandIcon,
          l.ledgerIconTitle, l.ledgerCoverTitle, l.v4HomeSummaryStyle,
        ]) {
          expect(find.widgetWithText(BeeMenuRow, title), findsNothing);
        }
        await back(tester);
        Future<void> toggleBrand() async {
          await openAppearance(tester);
          final toggle = find.text(l.homeDefaultBrandIcon);
          await tester.ensureVisible(toggle);
          await tester.pumpAndSettle();
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          await back(tester);
        }
        await toggleBrand();
        expect(
            (await SharedPreferences.getInstance())
                .getBool('v4_home_show_brand'),
            isFalse);
        expect(
            tester
                .widget<BeeHomeIdentity>(find.byType(BeeHomeIdentity))
                .showBrand,
            isFalse);
        await toggleBrand();
        expect(
            (await SharedPreferences.getInstance())
                .getBool('v4_home_show_brand'),
            isTrue);
        if (small) {
          final journal = find.byType(FlutterListView);
          final controller =
              tester.widget<FlutterListView>(journal).controller!;
          await tester.drag(journal, const Offset(0, -350));
          await tester.pumpAndSettle();
          expect(controller.offset, greaterThan(0));
          container.read(homeScrollToTopProvider.notifier).state++;
          await tester.pumpAndSettle();
          expect(controller.offset, 0);
          controller.jumpTo(80);
          await tester.pumpAndSettle();
          container.read(homeTabReselectProvider.notifier).state++;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(controller.offset, inExclusiveRange(0, 80));
          await tester.pumpAndSettle();
          expect(controller.offset, 0);
        }
        expect((await repo.getCountsForLedger(ledgerId: 1)).txCount, 2);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
        await close(tester);
        VisibilityDetectorController.instance.updateInterval = interval;
      }
    });
  }
  for (final small in [false, true]) {
    testWidgets('首页账本弹窗真实列表、当前状态、搜索与选择保持原数据 ${small ? '小屏键盘大字' : '标准屏'}',
        (tester) async {
      tester.view.physicalSize =
          small ? const Size(320, 568) : const Size(398, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await db.customStatement(
          "INSERT INTO ledgers(id,name,currency) VALUES(2,'旅行','USD')");
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(small ? 1.4 : 1),
                      viewInsets: EdgeInsets.only(bottom: small ? 180 : 0)),
                  child: child!),
              theme: beeTheme(),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const HomePage())));
      await tester.pumpAndSettle();
      await tester.tap(find.text('日常生活').first);
      await tester.pumpAndSettle();
      final picker =
          tester.widget<BeeLedgerPicker>(find.byType(BeeLedgerPicker));
      expect(picker.currentId, '1');
      expect(picker.ledgers.map((l) => l.name), ['日常生活', '旅行']);
      expect(picker.ledgers.first.detail, '2笔');
      await tester.enterText(
          find.descendant(
              of: find.byType(BeeSearchField),
              matching: find.byType(TextField)),
          '旅行');
      await tester.pumpAndSettle();
      expect(find.text('日常生活'), findsOneWidget); // underlying home identity
      await tester.ensureVisible(find.widgetWithText(BeeMenuRow, '旅行'));
      await tester.tap(find.widgetWithText(BeeMenuRow, '旅行'));
      await tester.pumpAndSettle();
      expect(find.byType(BeeLedgerPicker), findsNothing);
      expect(container.read(currentLedgerIdProvider), 2);
      expect((await repo.getCountsForLedger(ledgerId: 1)).txCount, 2);
      expect((await repo.getCountsForLedger(ledgerId: 2)).txCount, 0);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  testWidgets('外观设置选择三种汇总样式，可取消且不重建明细或改数据', (tester) async {
    final original = await repo.getTransactionsByLedger(1);
    tester.view.physicalSize = const Size(398, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final interval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    addTearDown(
        () => VisibilityDetectorController.instance.updateInterval = interval);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomePage())));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(HomePage)));
    final card = find.byType(BeeSummaryCard, skipOffstage: false);
    expect(tester.widget<BeeSummaryCard>(card).style, BeeHomeSummaryStyle.full);
    final feed =
        tester.state<TransactionListState>(find.byType(TransactionList));

    Future<void> openStyles(String current) async {
      await openAppearance(tester);
      await tester.ensureVisible(find.text(l.v4HomeSummaryStyle));
      expect(find.text(current), findsOneWidget);
      await tester.tap(find.text(l.v4HomeSummaryStyle));
      await tester.pumpAndSettle();
      expect(find.byType(BeeDialog), findsOneWidget);
      expect(
          tester
              .widget<BeeMenuRow>(find.widgetWithText(
                  BeeMenuRow, l.v4HomeSummaryStyleOption(current)))
              .selected,
          true);
    }

    Future<void> pick(String label) async {
      await tester.tap(find.text(l.v4HomeSummaryStyleOption(label)));
      await tester.pumpAndSettle();
      expect(find.byType(BeeDialog), findsNothing);
      await back(tester);
    }

    await openStyles(l.v4HomeSummaryFull);
    await back(tester);
    await back(tester);
    expect(tester.widget<BeeSummaryCard>(card).style, BeeHomeSummaryStyle.full);
    expect((await SharedPreferences.getInstance()).get(homeSummaryStyleKey),
        isNull);

    await openStyles(l.v4HomeSummaryFull);
    await pick(l.v4HomeSummaryCompact);
    final summary = tester.widget<BeeSummaryCard>(card);
    final compactHeight = tester.getSize(card).height;
    expect(summary.style, BeeHomeSummaryStyle.compact);
    expect(summary.income, '12,000.00');
    expect(summary.expense, '8,713.50');
    expect(summary.currencyLabel, 'CNY');
    expect(summary.budget, isNull);
    expect(
        tester
            .widget<BeeHomeBudgetIndicator>(
                find.byType(BeeHomeBudgetIndicator, skipOffstage: false))
            .value,
        '34%');
    expect(
        identical(feed,
            tester.state<TransactionListState>(find.byType(TransactionList))),
        true);
    expect(
        (await SharedPreferences.getInstance()).getString(homeSummaryStyleKey),
        'compact');
    await openStyles(l.v4HomeSummaryCompact);
    await pick(l.v4HomeSummarySliding);
    expect(
        tester.widget<BeeSummaryCard>(card).style, BeeHomeSummaryStyle.sliding);
    expect(tester.getSize(card).height, lessThan(compactHeight));
    expect(find.byType(PageView, skipOffstage: false), findsOneWidget);
    await tester
        .tap(find.bySemanticsLabel(l.v4AmountsHide, skipOffstage: false).first);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<BeeHomeBudgetIndicator>(
                find.byType(BeeHomeBudgetIndicator, skipOffstage: false))
            .value,
        '••');
    expect(
        (await SharedPreferences.getInstance()).getString(homeSummaryStyleKey),
        'sliding');
    await openStyles(l.v4HomeSummarySliding);
    await pick(l.v4HomeSummaryFull);
    expect(tester.widget<BeeSummaryCard>(card).style, BeeHomeSummaryStyle.full);
    expect(
        identical(feed,
            tester.state<TransactionListState>(find.byType(TransactionList))),
        true);
    expect(
        (await SharedPreferences.getInstance()).getString(homeSummaryStyleKey),
        'full');
    expect(
        (await repo.getTransactionsByLedger(1)).map((t) => t.toJson()).toList(),
        original.map((t) => t.toJson()).toList());
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('Android 账本图标支持预设、取消、Emoji、切换与恢复默认', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,sync_id) VALUES(2,'旅行','USD','travel-2')");
    tester.view.physicalSize = const Size(398, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final interval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    addTearDown(
        () => VisibilityDetectorController.instance.updateInterval = interval);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme().copyWith(platform: TargetPlatform.android),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomePage())));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(HomePage)));
    final identity = find.byType(BeeHomeIdentity);
    final bee = find.descendant(of: identity, matching: find.byType(BeeIcon));
    final emoji = find.descendant(of: identity, matching: find.text('🎒'));

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> edit() async {
      await tap(find.text('日常生活').first);
      expect(find.text(l.homeManageLedgers), findsOneWidget);
      await tap(find.text(l.ledgerIconTitle));
    }

    expect(bee, findsOneWidget);
    await edit();
    await tap(find.byKey(const ValueKey('account-icon-gift')));
    expect(bee, findsNothing);
    await edit();
    await tap(find.byType(CloseButton));
    expect(bee, findsNothing);
    await edit();
    await tester.enterText(
        find.byKey(const ValueKey('account-icon-emoji')), '🎒');
    await tester.pump();
    await tap(find.byKey(const ValueKey('account-icon-emoji-confirm')));
    expect(emoji, findsOneWidget);
    await tap(find.text('日常生活').first);
    expect(find.descendant(
        of: find.byType(BeeLedgerPicker), matching: find.text('🎒')), findsOneWidget);
    await tap(find.widgetWithText(BeeMenuRow, '旅行'));
    expect(emoji, findsNothing);
    expect(bee, findsOneWidget);
    await tap(find.text('旅行').first);
    await tap(find.widgetWithText(BeeMenuRow, '日常生活'));
    expect(emoji, findsOneWidget);
    await edit();
    await tap(find.byKey(const ValueKey('account-icon-auto')));
    expect(emoji, findsNothing);
    expect(bee, findsOneWidget);
    expect((await repo.getCountsForLedger(ledgerId: 1)).txCount, 2);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('Android 账本背景图预览遵守隐私，取消不写入，保存与恢复只影响当前账本', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(2,'旅行','USD')");
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');
    covers.directory = Directory.systemTemp.createTempSync('home-covers-');
    addTearDown(() => covers.directory.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(398, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final interval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    addTearDown(
        () => VisibilityDetectorController.instance.updateInterval = interval);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme().copyWith(platform: TargetPlatform.android),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomePage())));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(HomePage)));
    final pick = find.byKey(const ValueKey('ledger-cover-pick'));
    final save = find.byKey(const ValueKey('ledger-cover-save'));
    final reset = find.byKey(const ValueKey('ledger-cover-reset'));
    final image =
        find.byKey(const ValueKey('ledger-cover-image'), skipOffstage: false);
    final sheet = find.byType(BeeSheet);

    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> edit() async {
      await tap(find.text('日常生活').first);
      expect(find.text(l.homeManageLedgers), findsOneWidget);
      await tap(find.text(l.ledgerCoverTitle));
      expect(tester.widget<BeeButton>(save).onPressed, isNull);
    }

    await tap(find.byTooltip(l.v4AmountsHide, skipOffstage: false));
    await edit();
    await tap(pick); // Dismiss the system picker without selecting a photo.
    expect(image, findsNothing);
    expect(tester.widget<BeeButton>(save).onPressed, isNull);
    covers.picked = XFile.fromData(png);
    await tap(pick);
    expect(tester.widget<Image>(image).image, isA<MemoryImage>());
    final preview =
        find.descendant(of: sheet, matching: find.byType(BeeSummaryCard));
    expect(tester.widget<BeeSummaryCard>(preview).hidden, isTrue);
    for (final amount in ['3,286.5', '12,000', '1,713.5', '5,000']) {
      expect(
          find.descendant(
              of: sheet,
              matching: find.textContaining(amount, findRichText: true)),
          findsNothing);
    }
    await tap(find.text(l.commonCancel));
    expect(sheet, findsNothing);
    expect(image, findsNothing);
    expect(covers.files, isEmpty);

    await edit();
    await tap(pick);
    await tap(save);
    expect(sheet, findsNothing);
    expect(covers.files.keys, [1]);
    expect(covers.files[1]!.readAsBytesSync(), png);
    final savedImage = FileImage(covers.files[1]!);
    expect(tester.widget<Image>(image).image, savedImage);
    expect(container.read(hideAmountsProvider), isTrue);

    await tap(find.text('日常生活').first);
    await tap(find.widgetWithText(BeeMenuRow, '旅行'));
    expect(container.read(currentLedgerIdProvider), 2);
    expect(image, findsNothing);
    await tap(find.text('旅行').first);
    await tap(find.widgetWithText(BeeMenuRow, '日常生活'));
    expect(tester.widget<Image>(image).image, savedImage);

    await edit();
    expect(
        tester.widget<Image>(find.descendant(of: sheet, matching: image)).image,
        savedImage);
    await tap(reset);
    expect(find.descendant(of: sheet, matching: image), findsNothing);
    expect(tester.widget<Image>(image).image, savedImage);
    await tap(save);
    expect(image, findsNothing);
    expect(covers.files, isEmpty);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  test('首页汇总样式兼容旧偏好，新样式优先且无效值回退', () async {
    expect(container.read(homeSummaryStyleProvider), BeeHomeSummaryStyle.full);
    await container.read(homeSummaryPreferenceInitProvider.future);
    expect(container.read(homeSummaryStyleProvider), BeeHomeSummaryStyle.full);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(homeCompactSummaryKey, true);
    final restored = ProviderContainer();
    try {
      await restored.read(homeSummaryPreferenceInitProvider.future);
      expect(
          restored.read(homeSummaryStyleProvider), BeeHomeSummaryStyle.compact);
      await preferences.setString(homeSummaryStyleKey, 'sliding');
      await restored.refresh(homeSummaryPreferenceInitProvider.future);
      expect(
          restored.read(homeSummaryStyleProvider), BeeHomeSummaryStyle.sliding);
      await preferences.setString(homeSummaryStyleKey, 'unknown');
      await restored.refresh(homeSummaryPreferenceInitProvider.future);
      expect(
          restored.read(homeSummaryStyleProvider), BeeHomeSummaryStyle.compact);
    } finally {
      restored.dispose();
    }
  });
}

// Keep decoding and filesystem futures off the widget test's fake clock.
class _HomeCoverStore extends LedgerCoverStore {
  XFile? picked;
  late Directory directory;
  final files = <int, File>{};

  @override
  Future<Uint8List> prepare(XFile input) => input.readAsBytes();

  @override
  Future<File?> load(Ledger ledger) async => files[ledger.id];

  @override
  Future<void> save(Ledger ledger, Uint8List? bytes) async {
    if (bytes == null) {
      files.remove(ledger.id);
    } else {
      files[ledger.id] = File('${directory.path}/${ledger.id}.png')
        ..writeAsBytesSync(bytes);
    }
  }
}
