import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/models/reimbursement_activity.dart';
import 'package:beecount/models/reporting_postings.dart';
import 'package:beecount/pages/main/home_page.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_page.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/home_startup_preview_provider.dart';
import 'package:beecount/styles/tokens.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_tracking.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

void main() {
  test('按提交日计等待天数，预计到账当日未逾期，发票缺口始终按实际附件重算', () {
    final record = ReimbursementFollowUp(
        project: '差旅',
        party: '财务',
        submitted: DateTime(2026, 12, 26),
        expected: DateTime(2026, 12, 31));
    final next = ReimbursementFollowUp.read(record.encode(), true);
    final now = DateTime(2027, 1, 1, 1);
    expect(next.overdue(DateTime(2026, 12, 31, 23)), isFalse);
    expect(next.matches(FollowUpFilter.overdue, 15000, now), isTrue);
    expect(next.matches(FollowUpFilter.partial, 15000, now), isTrue);
    expect(next.matches(FollowUpFilter.submitted, 0, now), isTrue);
    expect(next.matches(FollowUpFilter.unsubmitted, 0, now), isFalse);
    expect(next.waiting(now, DateTime(2026, 12, 1)), 6);
    expect(next.missing, isTrue);
    expect(ReimbursementFollowUp.read(next.encode(), false).missing, isFalse);
    expect(next.project, '差旅');
    expect(next.party, '财务');
  });

  late BeeDatabase db;
  late LocalRepository repo;
  final originDate = DateTime(2026, 11, 28);
  final receiptDate = DateTime(2026, 12, 18);
  const advanceDetails = FinancialDetails(reimbursable: true);

  Future<void> addReceipt(
          String origin, String id, String kind, double amount) =>
      repo.addTransaction(
        ledgerId: 1,
        type: 'income',
        amount: amount,
        happenedAt: receiptDate,
        syncId: id,
        excludeFromStats: true,
        financialDetailsJson: FinancialDetails(
                settlementKind: kind, originalTransactionId: origin)
            .toStorage(),
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,month_start_day) VALUES(1,'日常生活','CNY',15)");
    final train =
        await repo.createCategory(name: '火车', kind: 'expense', icon: 'train');
    final delivery = await repo.createCategory(
        name: '快递', kind: 'expense', icon: 'local_shipping');
    await repo.addTransaction(
      ledgerId: 1,
      type: 'expense',
      categoryId: train,
      amount: 100,
      happenedAt: originDate,
      syncId: 'advance',
      note: '跨月车票',
      financialDetailsJson: advanceDetails.toStorage(),
    );
    await repo.addTransaction(
      ledgerId: 1,
      type: 'expense',
      categoryId: delivery,
      amount: 60,
      happenedAt: receiptDate,
      syncId: 'closed',
      note: '已付快递',
      financialDetailsJson:
          advanceDetails.copyWith(reimbursementClosed: true).toStorage(),
    );
    await addReceipt('advance', 'refund', 'refund', 20);
    await addReceipt('advance', 'receipt', 'reimbursement_receipt', 30);
  });

  tearDown(() => db.close());

  test('ledger projection separates refunds, receipts and custom start dates',
      () async {
    final rows = await repo.watchReimbursementTransactions(1).first;
    final activity = ReimbursementActivity(rows);
    final advance =
        activity.advances.singleWhere((row) => row.t.syncId == 'advance');
    expect(activity.balances[advance.t.id],
        (received: 3000, remaining: 5000, closed: false));
    expect(activity.outstanding('CNY'), {'CNY': 50});
    expect(activity.receipts.map((row) => row.t.syncId), ['receipt']);
    expect(
        activity.receivedBetween(
            DateTime(2026, 12, 15), DateTime(2027, 1, 15), 'CNY'),
        {'CNY': 30});

    final preview = await repo.getHomeTransactionPreview(ledgerId: 1, limit: 1);
    expect(preview.dayTotals['2026-12-18'], (income: 50.0, expense: 60.0));
    expect(preview.reimbursementDayTotals['2026-12-18'],
        (advances: 0.0, receipts: 30.0));
    expect(
        preview.reportedDayTotals['2026-12-18'], (income: 0.0, expense: 60.0));
    expect(await repo.getReimbursementDayTotals(1, originDate),
        (advances: 50.0, receipts: 0.0));

    final updated = repo
        .watchReimbursementTransactions(1)
        .map(ReimbursementActivity.new)
        .firstWhere(
            (activity) => activity.balances[advance.t.id]?.closed == true);
    await addReceipt('advance', 'receipt-2', 'reimbursement_receipt', 50);
    expect((await updated).outstanding('CNY'), isEmpty);
    expect(await repo.getReimbursementDayTotals(1, originDate),
        (advances: 0.0, receipts: 0.0));
  });

  test('跨月退款和报销减少待报销，手动结清后只统计自付，超收不重复计入到账', () async {
    Future<void> check(
        double pending, double expense, double receipts, double excess) async {
      final snapshot = await repo.getHomeTransactionPreview(ledgerId: 1);
      final rows = snapshot.rows.map((r) => r.t);
      final index = ReportingPostings(rows);
      final tx = rows.singleWhere((tx) => tx.syncId == 'advance');
      expect(index.pendingReimbursement(tx), pending);
      expect(index.net(tx), expense);
      expect(snapshot.reimbursementDayTotals['2026-11-28']?.advances, pending);
      expect(snapshot.reportedDayTotals['2026-11-28']?.expense, expense);
      final incoming = rows.where((tx) => tx.type == 'income');
      expect(
          incoming.fold<double>(0, (v, t) => v + index.reimbursementReceipt(t)),
          receipts);
      expect(snapshot.reimbursementDayTotals['2026-12-18']?.receipts, receipts);
      expect(snapshot.reportedDayTotals['2026-12-18']?.income, excess);
    }

    await check(50, 0, 30, 0);
    final advance = await repo.getSettlementOrigin(1, 'advance');
    await repo.setReimbursementClosed(advance!.id, true);
    await check(0, 50, 30, 0);
    await repo.setReimbursementClosed(advance.id, false);
    await addReceipt('advance', 'z-extra', 'reimbursement_receipt', 55);
    await check(0, 0, 80, 5);
  });

  testWidgets('Android home opens the center and shows advances and receipts',
      (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final visibility = VisibilityDetectorController.instance;
    final interval = visibility.updateInterval;
    visibility.updateInterval = Duration.zero;
    addTearDown(() => visibility.updateInterval = interval);

    final ledger = (await repo.getLedgerById(1))!;
    final preview = await repo.getHomeTransactionPreview(ledgerId: 1);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        repositoryProvider.overrideWithValue(repo),
        currentLedgerIdProvider.overrideWith((_) => 1),
        selectedMonthProvider.overrideWith((_) => DateTime(2026, 12)),
        currentLedgerProvider.overrideWith((_) => Stream.value(ledger)),
        homeStartupPreviewHandoffProvider.overrideWith(
            (_) => HomeStartupPreviewHandoff()..publish(repo, preview)),
      ],
      child: MaterialApp(
        theme: beeTheme().copyWith(platform: TargetPlatform.android),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: HomePage()),
      ),
    ));

    Future<void> waitFor(Finder finder) async {
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 40));
        if (finder.evaluate().isNotEmpty) return;
      }
      expect(finder, findsWidgets);
    }

    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(HomeReimbursementEntry, skipOffstage: false),
        findsOneWidget);
    final binding = find.byType(HomeReimbursementEntry, skipOffstage: false);
    expect(tester.widget<HomeReimbursementEntry>(binding).ledgerId, ledger.id);
    final scope = ProviderScope.containerOf(tester.element(binding));
    expect(scope.read(currentLedgerProvider).valueOrNull?.id, ledger.id);
    final entry = find.byKey(const ValueKey('home-reimbursement-entry'),
        skipOffstage: false);
    await waitFor(entry);
    await waitFor(find.textContaining('本月到账 ¥30.00', skipOffstage: false));
    await waitFor(find.text('报销到账', skipOffstage: false));
    expect(
        find.textContaining('待收 ¥50.00', skipOffstage: false), findsOneWidget);
    expect(
        tester
            .widget<BeeTransactionRow>(find
                .widgetWithText(BeeTransactionRow, '报销到账', skipOffstage: false))
            .amount,
        '+30.00');
    final gray = BeeTokens.textSecondary(tester.element(entry));
    const blue = Color(0xff205da1);
    void expectCategory(String name, Color tint, {bool journal = false}) {
      final glyph = find.byWidgetPredicate(
          (w) => w is BeeLineIcon && w.name == name,
          skipOffstage: !journal);
      expect(tester.widget<BeeLineIcon>(glyph.first).color, tint);
    }

    void expectReceipt({bool journal = false}) {
      final row = find.widgetWithText(BeeTransactionRow, '报销到账',
          skipOffstage: !journal);
      expect(tester.widget<BeeTransactionRow>(row.first).amountColor,
          const Color(0xff6443a0));
      final arrow = find.descendant(
          of: row,
          matching: find.byIcon(Icons.call_received, skipOffstage: false),
          skipOffstage: false);
      expect(tester.widget<Icon>(arrow.first).color, const Color(0xff6443a0));
    }

    expectCategory('Truck', gray, journal: true);
    expectReceipt(journal: true);
    final refund = find.byIcon(Icons.undo_rounded, skipOffstage: false);
    expect(tester.widget<Icon>(refund.first).color, gray);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(ReimbursementPage), findsOneWidget);
    expect(find.textContaining('跨月车票'), findsOneWidget);
    expectCategory('TrainFront', blue);
    expect(tester.widget<Text>(find.text('部分到账')).style!.color, blue);
    expect(tester.widget<Text>(find.text('待收 50.00')).style!.color, blue);
    final advance =
        tester.widget<BeeTransactionRow>(find.byType(BeeTransactionRow));
    expect(advance.amountColor, blue);
    expect(advance.amount, '80.00');

    await tester.tap(find.widgetWithText(ChoiceChip, '已结清'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已付快递'), findsOneWidget);
    expectCategory('Truck', gray);
    final closedRow = find.byType(BeeTransactionRow);
    expect(tester.widget<BeeTransactionRow>(closedRow).amountColor, gray);
    expect(
        tester
            .widget<Text>(
                find.descendant(of: closedRow, matching: find.text('已结清')))
            .style!
            .color,
        gray);
    await tester.tap(find.widgetWithText(ChoiceChip, '到账记录'));
    await tester.pumpAndSettle();
    expect(find.text('报销到账'), findsOneWidget);
    expectReceipt();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
  });
}
