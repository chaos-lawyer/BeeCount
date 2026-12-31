import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/pages/main/home/bindings/transaction_list.dart';
import 'package:beecount/pages/main/home/widgets/day_section_header.dart';
import 'package:beecount/providers.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

TransactionDisplayItem _row(int id, DateTime day,
    {String kind = 'expense', double? amount, FinancialDetails? details}) {
  const account = Account(
    id: 1,
    ledgerId: 1,
    name: '微信钱包',
    type: 'cash',
    currency: 'CNY',
    initialBalance: 0,
    sortOrder: 0,
    hidden: false,
    excludeFromTotal: false,
  );
  return (
    t: Transaction(
      id: id,
      ledgerId: 1,
      type: kind,
      amount: amount ?? 10.25 * id,
      financialDetailsJson: details?.toStorage(),
      syncId: 'tx-$id',
      happenedAt: day,
      excludeFromBudget: false,
      excludeFromStats: false,
      accountId: 1,
      categoryId: 1,
    ),
    category: Category(
        id: 1,
        name: kind == 'expense' ? '用餐' : '奖励',
        kind: kind,
        level: 1,
        sortOrder: 0,
        iconType: 'material'),
    account: account,
    accountName: account.name,
    toAccount: null,
    toAccountName: null,
    tags: const <Tag>[],
    attachmentCount: 0,
  );
}

void main() {
  final today = DateTime(2026, 12, 29, 13, 25);
  final yesterday = DateTime(2026, 12, 28, 9, 20);
  final rows = [
    _row(1, today),
    _row(2, today, kind: 'income'),
    _row(3, yesterday)
  ];
  late BeeDatabase db;
  late ProviderContainer container;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    final repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'生活','CNY')");
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo),
      homeTodayProvider.overrideWith((ref) => DateUtils.dateOnly(today)),
    ]);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> mount(WidgetTester tester, List<TransactionDisplayItem> items,
      {double width = 398,
      double scale = 1,
      bool hideAmounts = false,
      bool ready = true,
      Object? error,
      TargetPlatform platform = TargetPlatform.android}) async {
    tester.view.physicalSize = Size(width, 810);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: beeTheme(
                  brightness: scale > 1 ? Brightness.dark : Brightness.light)
              .copyWith(platform: platform),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: MediaQueryData(
                size: Size(width, 810), textScaler: TextScaler.linear(scale)),
            child: Scaffold(
                body: TransactionList(
              ledgerId: 1,
              transactionsWithDetails: items,
              hideAmounts: hideAmounts,
              flatSurface: true,
              leading: const SizedBox(height: 12),
              sourceReady: ready,
              sourceError: error,
            )),
          ),
        )));
    if (ready) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder surface(Finder child) => find
      .ancestor(of: child, matching: find.byType(Material, skipOffstage: false))
      .first;

  testWidgets('同日支出和待报销分列，跨日退款、报销只冲减待收，隐藏金额生效', (tester) async {
    final payments = [
      _row(1, yesterday, amount: 127.20),
      _row(2, yesterday,
          amount: 13.60, details: const FinancialDetails(reimbursable: true)),
    ];
    final heads = find.byType(BeeTransactionDayHeader, skipOffstage: false);
    List<String> totals(int i) =>
        tester.widget<BeeTransactionDayHeader>(heads.at(i)).totals;
    await mount(tester, payments, width: 320);
    expect(totals(0), ['净支出 127.20', '待报销 13.60']);
    final settled = [
      _row(3, today,
          kind: 'income',
          amount: 3.60,
          details: const FinancialDetails(
              settlementKind: 'refund', originalTransactionId: 'tx-2')),
      _row(4, today,
          kind: 'income',
          amount: 8,
          details: const FinancialDetails(
              settlementKind: 'reimbursement_receipt',
              originalTransactionId: 'tx-2')),
      ...payments,
    ];
    await mount(tester, settled, width: 320);
    expect(totals(0), ['报销到账 8.00']);
    expect(totals(1), ['净支出 127.20', '待报销 2.00']);
    await mount(tester, settled, hideAmounts: true);
    expect(totals(0), isEmpty);
    expect(totals(1), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    // Drain the row subscriptions under the widget test clock.
    container.dispose();
    await tester.pumpAndSettle();
  });

  testWidgets('每日待报销与报销到账沿用专属颜色，不随收支反转', (tester) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme:
              beeTheme(brightness: dark ? Brightness.dark : Brightness.light),
          themeAnimationDuration: Duration.zero,
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
              body: DaySectionHeader(
            dateText: '2026-12-29',
            expense: 0,
            income: 0,
            advances: 55,
            receipts: 33,
            hide: false,
          )),
        ),
      ));
      for (final incomeIsRed in [true, false]) {
        container.read(incomeExpenseColorSchemeProvider.notifier).state =
            incomeIsRed;
        await tester.pumpAndSettle();
        final totals = tester
            .widget<BeeTransactionDayHeader>(
                find.byType(BeeTransactionDayHeader))
            .totals;
        expect(
            totals.map(
                (text) => tester.widget<Text>(find.text(text)).style?.color),
            [beeAdvanceInk(dark), beeReceiptInk(dark)]);
      }
    }
  });

  testWidgets('隐藏金额后收支行使用同一中性色', (tester) async {
    await mount(tester, rows, hideAmounts: true);
    final tiles = find.byType(BeeTransactionRow, skipOffstage: false);
    final neutral = Theme.of(tester.element(tiles.first)).colorScheme.onSurface;
    expect(tiles, findsNWidgets(3));
    for (final tile in tester.widgetList<BeeTransactionRow>(tiles)) {
      expect(tile.hidden, isTrue);
      expect(tile.amountColor, neutral);
    }
  });

  testWidgets('每日小计与账单一起跟随收支配色切换', (tester) async {
    await mount(tester, rows);
    final head =
        find.byType(BeeTransactionDayHeader, skipOffstage: false).first;
    for (final incomeIsRed in [true, false]) {
      container.read(incomeExpenseColorSchemeProvider.notifier).state =
          incomeIsRed;
      await tester.pumpAndSettle();
      final totals = tester.widget<BeeTransactionDayHeader>(head).totals;
      final tiles = tester
          .widgetList<BeeTransactionRow>(
              find.byType(BeeTransactionRow, skipOffstage: false))
          .toList();
      for (var i = 0; i < 2; i++) {
        final expected = beeTransactionColor(tester.element(head),
            i == 0 ? BeeTransactionKind.expense : BeeTransactionKind.income,
            incomeIsRed: incomeIsRed);
        expect(
            tester
                .widget<Text>(find.text(totals[i], skipOffstage: false))
                .style
                ?.color,
            expected);
        expect(tiles[i].amountColor, expected);
      }
    }
  });

  for (final width in [320.0, 398.0]) {
    testWidgets('Android 首页按日成卡，内外边界与每日汇总一致 $width', (tester) async {
      await mount(tester, rows, width: width, scale: width == 320 ? 1.4 : 1);
      final heads = find.byType(BeeTransactionDayHeader, skipOffstage: false);
      final tiles = find.byType(BeeTransactionRow, skipOffstage: false);
      expect(heads, findsNWidgets(2));
      expect(tiles, findsNWidgets(3));
      final first = tester.widget<BeeTransactionDayHeader>(heads.first);
      final second = tester.widget<BeeTransactionDayHeader>(heads.last);
      expect(first.title, '今天');
      expect(second.title, '昨天');
      expect(first.totals.join(), contains('10.25'));
      expect(first.totals.join(), contains('20.50'));
      expect(second.totals.single, contains('30.75'));
      final parts = [
        heads.first,
        tiles.first,
        tiles.at(1),
        heads.last,
        tiles.last
      ].map(surface).toList();
      final rects = parts.map(tester.getRect).toList();
      final feedback = find.byKey(
          const ValueKey('transaction-day-press-2026-12-29'),
          skipOffstage: false);
      final gesture = await tester.startGesture(tester.getCenter(heads.first));
      await tester.pump();
      final press = tester.getRect(feedback);
      final theme = Theme.of(tester.element(feedback));
      final overlay =
          tester.widget<DecoratedBox>(feedback).decoration as BoxDecoration;
      expect(
          overlay.color,
          theme.colorScheme.onSurface.withValues(
              alpha: theme.brightness == Brightness.dark ? .12 : .065));
      expect(overlay.borderRadius, BorderRadius.zero);
      expect(press.left, rects.first.left);
      expect(press.right, rects.first.right);
      expect(press.top, rects.first.top);
      expect(press.bottom, closeTo(rects.first.bottom - 1, .01));
      expect(
          tester.widget<Material>(parts.first).clipBehavior, isNot(Clip.none));
      await gesture.cancel();
      await tester.pump();
      for (var i = 0; i < parts.length; i++) {
        final rect = rects[i];
        expect(rect.left, 16);
        expect(rect.right, width - 16);
        if (i > 0) {
          expect(rect.top - rects[i - 1].bottom, closeTo(i == 3 ? 12 : 0, .01));
        }
        final radius =
            tester.widget<Material>(parts[i]).borderRadius! as BorderRadius;
        expect(radius.topLeft.x, i == 0 || i == 3 ? 16 : 0);
        expect(radius.bottomRight.x, i == 2 || i == 4 ? 16 : 0);
      }
      expect(
          tester
              .getRect(find.text(second.totals.single, skipOffstage: false))
              .right,
          closeTo(tester.getRect(tiles.last).right, .01));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('按日分卡不暴露隐私金额，长列表仍按行懒加载并按月跳转', (tester) async {
    await mount(
        tester,
        [
          for (var id = 1; id <= 200; id++) _row(id, today),
          _row(201, DateTime(2026, 9, 11)),
        ],
        hideAmounts: true);
    final state =
        tester.state<TransactionListState>(find.byType(TransactionList));
    expect(state.loadedTransactionCount, 201);
    expect(
        find.byType(BeeTransactionRow, skipOffstage: false).evaluate().length,
        lessThan(100));
    expect(
        tester
            .widget<BeeTransactionDayHeader>(
                find.byType(BeeTransactionDayHeader, skipOffstage: false))
            .totals,
        isEmpty);
    expect(state.jumpToMonth(DateTime(2026, 9)), isTrue);
    await tester.pumpAndSettle();
    expect(
        find
            .byKey(const ValueKey('add-transaction-2026-09-11'),
                skipOffstage: false)
            .hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final status in ['空账本', '加载中', '读取失败']) {
    testWidgets('Android $status 卡片对齐汇总且支持下拉', (tester) async {
      await mount(tester, [],
          ready: status != '加载中',
          error: status == '读取失败' ? StateError('synthetic') : null);
      final content = switch (status) {
        '加载中' => find.byType(CircularProgressIndicator, skipOffstage: false),
        '读取失败' => find.byType(TextButton, skipOffstage: false),
        _ => find.byType(BeeEmptyState, skipOffstage: false),
      };
      final card = surface(content);
      final rect = tester.getRect(card);
      expect(rect.left, 16);
      expect(rect.right, 398 - 16);
      expect(tester.widget<Material>(card).borderRadius,
          BorderRadius.circular(16));
      final list = tester.widget<FlutterListView>(find.byType(FlutterListView));
      expect(list.physics!.parent, isA<AlwaysScrollableScrollPhysics>());
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('非 Android 首页保持原有连续列表边距', (tester) async {
    await mount(tester, rows, platform: TargetPlatform.iOS);
    final first = surface(
        find.byType(BeeTransactionDayHeader, skipOffstage: false).first);
    expect(tester.getRect(first).left, 17);
    expect(tester.widget<Material>(first).borderRadius, isNull);
  });
}
