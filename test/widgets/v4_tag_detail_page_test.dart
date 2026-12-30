import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/pages/tag/tag_detail_page.dart';
import 'package:beecount/pages/transaction/transaction_editor_page.dart';
import 'package:beecount/pages/main/home/widgets/day_section_header.dart';
import 'package:beecount/pages/shared/transactions/transaction_day_card_row.dart';
import 'package:beecount/pages/tag/detail/bindings/tag_detail.dart';
import 'package:beecount/pages/tag/detail/widgets/tag_detail_sections.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/local_day_provider.dart';
import 'package:beecount/utils/shared_ledger_picker_filter.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TagDetailTestRepository extends LocalRepository {
  TagDetailTestRepository(super.db);
  bool failReferencesOnce = false;
  @override
  Future<List<Category>> getAllCategoriesIncludingShared() {
    if (failReferencesOnce) {
      failReferencesOnce = false;
      throw StateError('Synthetic resource read failure');
    }
    return super.getAllCategoriesIncludingShared();
  }
}

void main() {
  late BeeDatabase db;
  late TagDetailTestRepository repo;
  late ProviderContainer container;
  late int tag, food, cash, bank;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = TagDetailTestRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,month_start_day) VALUES(1,'日常生活','CNY',8),(2,'美元旅行','USD',1)");
    tag = await repo.createTag(name: '旅行', color: '#219c9c');
    food = await repo.createCategory(name: '餐饮', kind: 'expense');
    cash = await repo.createAccount(ledgerId: 1, name: '现金');
    bank = await repo.createAccount(ledgerId: 1, name: '银行卡');
    container = ProviderContainer(overrides: [
      recordingClockProvider
          .overrideWithValue(() => DateTime(2026, 12, 30, 21, 15, 23)),
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo)
    ]);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  Future<int> tx(
      {double amount = 12,
      double? native = 85.2,
      String currency = 'USD',
      String type = 'expense',
      int ledger = 1,
      bool exclude = false,
      String note = '咖啡',
      DateTime? at}) async {
    final id = await repo.addTransaction(
        ledgerId: ledger,
        type: type,
        amount: amount,
        nativeAmount: native,
        currencyCode: currency,
        accountId: cash,
        toAccountId: type == 'transfer' ? bank : null,
        categoryId: food,
        note: note,
        happenedAt: at ?? DateTime.now().copyWith(hour: 12, minute: 34),
        excludeFromStats: exclude,
        excludeFromBudget: exclude);
    await repo.addTagToTransaction(transactionId: id, tagId: tag);
    return id;
  }

  Future<void> open(WidgetTester tester,
      {bool all = false,
      int? id,
      double scale = 1,
      Size size = const Size(398, 900)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: beeTheme(
                brightness: scale > 1 ? Brightness.dark : Brightness.light),
            locale: const Locale('zh'),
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
                                builder: (_) => TagDetailPage(
                                    tagId: id ?? tag,
                                    tagName: '旅行',
                                    allLedgers: all))),
                        child: const Text('打开真实标签')))))));
    await tester.tap(find.text('打开真实标签'));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  TagDetailSections section(WidgetTester t) =>
      t.widget<TagDetailSections>(find.byType(TagDetailSections));
  BeeResourceHero hero(WidgetTester t) =>
      t.widget<BeeResourceHero>(find.byType(BeeResourceHero));

  testWidgets('标签日头按原始汇率区分待报销与净支出，关联到账无需同一标签', (tester) async {
    final day = DateTime(2026, 1, 8);
    Future<String> pay(double amount, {bool pending = false}) async {
      final id = await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          categoryId: food,
          amount: amount,
          currencyCode: 'USD',
          nativeAmount: amount * 7,
          happenedAt: day,
          excludeFromStats: pending,
          financialDetailsJson:
              FinancialDetails(reimbursable: pending).toStorage());
      await repo.addTagToTransaction(transactionId: id, tagId: tag);
      return (await repo.getTransactionById(id))!.syncId!;
    }

    Future<int> receive(String origin, double amount, String kind) =>
        repo.addTransaction(
            ledgerId: 1,
            type: 'income',
            amount: amount,
            currencyCode: 'USD',
            nativeAmount: amount * 8,
            happenedAt: DateTime(2026, 2, 4),
            financialDetailsJson: FinancialDetails(
                    originalTransactionId: origin, settlementKind: kind)
                .toStorage());

    final advance = await pay(10, pending: true);
    await receive(advance, 1, 'refund');
    await receive(advance, 3, 'reimbursement_receipt');
    await receive(await pay(20), 5, 'refund');
    await open(tester, size: const Size(430, 1500));
    DaySectionHeader header() =>
        tester.widget<DaySectionHeader>(find.byType(DaySectionHeader));
    expect((header().expense, header().advances), (105.0, 42.0));
    expect((header().income, header().receipts), (0.0, 0.0));
    expect(section(tester).stats.requireValue.expense, 140);
    await receive(advance, 2, 'reimbursement_receipt');
    await tester.pumpAndSettle();
    expect(header().advances, 28);
    container.read(hideAmountsProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(header().advances, 0);
    expect(
        tester
            .widget<BeeTransactionDayHeader>(
                find.byType(BeeTransactionDayHeader))
            .totals,
        isEmpty);
    await close(tester);
    // Drain Drift stream cancellation before leaving the widget test clock.
    container.dispose();
    await tester.pumpAndSettle();
  });

  testWidgets('按标签分日，转账与不计收支只显示明细，隐藏金额时日头不透露收支', (tester) async {
    final date = DateTime(2026, 1, 1);
    final previous = DateTime(2025, 12, 31, 23, 59);
    await tx(at: date);
    await tx(at: date, amount: 9, native: 9, currency: 'CNY', type: 'income');
    await tx(at: date, native: 5, exclude: true);
    await tx(at: date, native: 20, type: 'transfer');
    await tx(at: previous, native: 12);
    await open(tester, size: const Size(430, 1530));
    final days = tester
        .widgetList<DaySectionHeader>(find.byType(DaySectionHeader))
        .toList();
    expect(days.map((d) => d.dateText), ['2026-01-01', '2025-12-31']);
    expect(days.map((d) => (d.expense, d.income)), [(85.2, 9.0), (12.0, 0.0)]);
    final rows = tester
        .widgetList<TransactionDayCardRow>(find.byType(TransactionDayCardRow))
        .toList();
    expect(rows, hasLength(5));
    expect(rows.first.first, isTrue);
    expect(rows[3].last, isTrue);
    expect(rows.last.separated, isTrue);
    container.read(hideAmountsProvider.notifier).state = true;
    await tester.pumpAndSettle();
    final headers = tester.widgetList<BeeTransactionDayHeader>(
        find.byType(BeeTransactionDayHeader));
    expect(headers, hasLength(2));
    expect(headers.every((h) => h.totals.isEmpty), isTrue);
    await tester.tap(find.byType(DaySectionHeader).last);
    await tester.pumpAndSettle();
    final editor = tester
        .widget<TransactionEditorPage>(find.byType(TransactionEditorPage));
    expect(editor.initialTagIds, [tag]);
    expect(editor.initialDate, DateTime(2025, 12, 31, 21, 15, 23));
    await close(tester);
  });

  testWidgets('真实统计保留原币快照、排除标记、时间、账户、标签和附件', (tester) async {
    final id = await tx();
    await tx(
        amount: 3, native: 3, currency: 'CNY', exclude: true, note: '不计支出');
    await tx(amount: 9, native: 9, currency: 'CNY', type: 'income');
    await tx(amount: 2, native: 2, currency: 'CNY', type: 'transfer');
    await repo.createAttachment(
        transactionId: id, fileName: 'synthetic.png', fileSize: 20);
    container.read(showTransactionTimeProvider.notifier).state = true;
    final before = await repo.getTransactionsByLedger(1);
    await open(tester);
    expect(hero(tester).amount, '85.20');
    expect(section(tester).stats.requireValue,
        (count: 4, expense: 85.2, income: 9.0));
    final data = section(tester).data.requireValue;
    expect(data.rows, hasLength(4));
    expect(data.rows.singleWhere((r) => r.t.id == id).t.nativeAmount, 85.2);
    expect(data.tags[id]!.single.id, tag);
    expect(data.attachments[id], 1);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    final rows = tester
        .widgetList<BeeTransactionRow>(find.byType(BeeTransactionRow))
        .toList();
    expect(
        rows.any((r) =>
            r.amount.contains(r'US$12.00') &&
            r.converted == '≈ ¥85.20' &&
            r.showTime &&
            r.attachmentCount == 1),
        isTrue);
    expect(
        rows.any((r) =>
            r.kind == BeeTransactionKind.transfer &&
            r.accountName == '现金 → 银行卡'),
        isTrue);
    expect(await repo.getTransactionsByLedger(1), before);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('全部范围以当前账本币种折算，明细保留原账本快照', (tester) async {
    await tx(amount: 10, native: 10, currency: 'CNY');
    await tx(amount: 20, native: 20, ledger: 2);
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '7.1');
    await open(tester);
    expect(section(tester).stats.requireValue.count, 1);
    await close(tester);
    await open(tester, all: true);
    expect(section(tester).stats.requireValue,
        (count: 2, expense: 152.0, income: 0.0));
    expect(section(tester).data.requireValue.ledgers[2]!.currency, 'USD');
    final l = AppLocalizations.of(tester.element(find.byType(TagDetailPage)));
    expect(find.text(l.v4DetailConvertedScope('CNY')), findsOneWidget);
    expect(
        section(tester)
            .data
            .requireValue
            .rows
            .singleWhere((r) => r.t.ledgerId == 2)
            .t
            .nativeAmount,
        20);
    await close(tester);
  });

  testWidgets('真实流新增后统计同步刷新，不依赖手动页面重开', (tester) async {
    await tx(amount: 10, native: 10, currency: 'CNY');
    await open(tester);
    expect(hero(tester).amount, '10.00');
    await tx(amount: 20, native: 20, currency: 'CNY');
    await tester.pumpAndSettle();
    expect(hero(tester).amount, '30.00');
    expect(section(tester).stats.requireValue.count, 2);
    await close(tester);
  });

  testWidgets('删除标签取消不变，确认只删标签关系而不删除账单', (tester) async {
    await tx();
    final before = await repo.getTransactionsByLedger(1);
    await open(tester);
    await tester.tap(find.byTooltip('删除'));
    await tester.pumpAndSettle();
    expect(find.byType(BeeDialog), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect((await repo.getAllTags()).any((t) => t.id == tag), isTrue);
    await tester.tap(find.byTooltip('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除').last);
    await tester.pumpAndSettle();
    expect((await repo.getAllTags()).any((t) => t.id == tag), isFalse);
    expect(await repo.getTransactionsByLedger(1), before);
    expect(await repo.getTagsForTransaction(before.single.id), isEmpty);
    await close(tester);
  });

  testWidgets('带标签记账传递真实身份，返回取消不新增交易', (tester) async {
    await open(tester);
    final l = AppLocalizations.of(tester.element(find.byType(TagDetailPage)));
    await tester.ensureVisible(find.text(l.v4TagRecord));
    await tester.tap(find.text(l.v4TagRecord));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TransactionEditorPage>(find.byType(TransactionEditorPage))
            .initialTagIds,
        [tag]);
    await tester.tap(find.byTooltip(l.commonBack));
    await tester.pumpAndSettle();
    expect(await repo.getTransactionsByLedger(1), isEmpty);
    await close(tester);
  });

  testWidgets('真实资源读取失败可重试，320深色大字不溢出', (tester) async {
    await tx();
    repo.failReferencesOnce = true;
    await open(tester, size: const Size(320, 568), scale: 1.4);
    expect(section(tester).data.hasError, isTrue);
    await tester.ensureVisible(find.text('重试'));
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(section(tester).data.requireValue.rows, hasLength(1));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  test('自定义8日起始日和全部历史范围保持', () {
    final range = tagDetailRange(TagDetailPeriod.month, 8, DateTime(2026, 10));
    expect(range!.start, DateTime(2026, 10, 8));
    expect(range.end, DateTime(2026, 11, 8));
    expect(tagDetailRange(TagDetailPeriod.all, 8, DateTime(2026, 10)), isNull);
    expect(tagDetailColor('invalid', Colors.teal), Colors.teal);
  });

  test('共享synthetic标签保留原共享账户身份与完整快照', () async {
    final book = await db.into(db.ledgers).insert(LedgersCompanion.insert(
        name: '共享',
        syncId: const Value('shared-book'),
        myRole: const Value('editor'),
        isShared: const Value(true)));
    await db.into(db.sharedLedgerTags).insert(SharedLedgerTagsCompanion.insert(
        ledgerSyncId: 'shared-book',
        syncId: 'shared-tag',
        name: '共享标签',
        updatedAt: DateTime(2026)));
    await db.into(db.sharedLedgerAccounts).insert(
        SharedLedgerAccountsCompanion.insert(
            ledgerSyncId: 'shared-book',
            syncId: 'shared-cash',
            name: '共享现金',
            updatedAt: DateTime(2026)));
    final id = await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
            ledgerId: book,
            type: 'expense',
            amount: 12,
            nativeAmount: const Value(85.2),
            currencyCode: const Value('USD'),
            syncId: const Value('shared-tx'),
            accountSyncIdOverride: const Value('shared-cash')));
    await db.into(db.transactionTagOverrides).insert(
        TransactionTagOverridesCompanion.insert(
            transactionSyncId: 'shared-tx',
            tagSyncId: 'shared-tag',
            createdAt: DateTime(2026)));
    final raw = await repo
        .watchTransactionsByTag(syntheticIdForSyncId('shared-tag'),
            ledgerId: book)
        .first;
    final data = await container.read(tagDetailRowsProvider(raw).future);
    expect(data.rows.single.t.id, id);
    expect(data.rows.single.t.nativeAmount, 85.2);
    expect(data.rows.single.account!.name, '共享现金');
    expect(data.rows.single.account!.id, syntheticIdForSyncId('shared-cash'));
  });
}
