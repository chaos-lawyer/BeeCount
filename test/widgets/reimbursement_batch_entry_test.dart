import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/providers/reimbursement_provider.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_page.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_batch_page.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/recording_preferences.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late BeeDatabase db;
  late LocalRepository repo;
  late int first, second, foreign;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'日常生活','CNY')");
    await repo.createAccount(
        ledgerId: 1, name: '收款卡', type: 'bank_card', brandIcon: 'bocom');
    await repo.createAccount(ledgerId: 1, name: '美元卡', currency: 'USD');
    Future<int> advance(String note, String category, double amount, int month,
            {String currency = 'CNY'}) async =>
        repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          note: note,
          amount: amount,
          currencyCode: currency,
          categoryId:
              await repo.createCategory(name: category, kind: 'expense'),
          happenedAt: DateTime(2026, month, 16),
          financialDetailsJson:
              const FinancialDetails(reimbursable: true).toStorage(),
        );
    first = await advance('返程车票', '交通', 120.50, 12);
    second = await advance('寄送样品', '快递', 18, 11);
    foreign = await advance('外币餐费', '餐饮', 7, 10, currency: 'USD');
    await repo.addTransaction(
      ledgerId: 1,
      type: 'income',
      amount: 20,
      happenedAt: DateTime(2026, 12, 17),
      financialDetailsJson: FinancialDetails(
              settlementKind: 'refund',
              originalTransactionId:
                  (await repo.getTransactionById(first))!.syncId)
          .toStorage(),
    );
  });

  tearDown(() => db.close());

  Future<void> mount(WidgetTester t, {bool available = true}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 760);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        repositoryProvider.overrideWithValue(repo),
        currentLedgerIdProvider.overrideWith((ref) => 1),
        currentLedgerProvider.overrideWith((ref) => repo.watchLedger(1)),
        syncServiceProvider.overrideWithValue(LocalOnlySyncService()),
        reimbursementBatchesAvailableProvider
            .overrideWith((_) async => available),
        accountFeatureEnabledProvider.overrideWith((_) async => true),
      ],
      child: MaterialApp(
        theme: beeTheme(),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ReimbursementPage(ledgerId: 1),
      ),
    ));
    await t.pumpAndSettle();
  }

  Finder key(String label) => find.byKey(ValueKey(label));
  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  Future<void> choose(WidgetTester t) async {
    await tap(t, key('batch-reimburse'));
    await tap(t, key('batch-select-$first'));
    expect(t.widget<CheckboxListTile>(key('batch-select-$foreign')).onChanged,
        isNull);
    expect(t.widget<BeeButton>(key('batch-next')).onPressed, isNull);
    await tap(t, find.text('全选'));
    expect(find.text('已选择 2 笔'), findsOneWidget);
    await tap(t, key('batch-next'));
    expect(find.text('100.50'), findsOneWidget);
    expect(find.textContaining('合计 ¥118.50'), findsOneWidget);
    expect(find.text('美元卡'), findsNothing);
    expect(t.widget<BeeButton>(key('batch-confirm')).onPressed, isNull);
    await tap(t, find.text('收款卡'));
    await t.pump(const Duration(seconds: 2)); // account preference debounce
  }

  testWidgets(
      'multi-select an advance net of refunds, adjust amounts, post and search by original',
      (t) async {
    await mount(t);
    await choose(t);
    final input = key('batch-amount-$second');
    await t.enterText(input, '0');
    await t.pumpAndSettle();
    expect(t.widget<BeeButton>(key('batch-confirm')).onPressed, isNull);
    await t.enterText(input, '18,50');
    await t.pumpAndSettle();
    expect(find.textContaining('超额到账 ¥0.50'), findsOneWidget);
    expect(find.textContaining('合计 ¥119.00'), findsOneWidget);
    await tap(t, key('batch-confirm'));
    expect(find.byType(ReimbursementBatchTile), findsOneWidget);
    final activity = ProviderScope.containerOf(
            t.element(find.byType(ReimbursementPage)),
            listen: false)
        .read(reimbursementActivityProvider(1))
        .requireValue;
    expect(activity.receipts, hasLength(2));
    expect(activity.batches.values.toSet().single.totalMinor, 11900);
    expect(activity.balances[first]!.closed, isTrue);
    expect(activity.balances[second]!.closed, isTrue);
    expect(activity.balances[foreign]!.closed, isFalse);
    await t.enterText(find.byType(TextField), '寄送样品');
    await t.pumpAndSettle();
    expect(find.byType(ReimbursementBatchTile), findsOneWidget);
    expect(
        t
            .widget<ReimbursementBatchTile>(find.byType(ReimbursementBatchTile))
            .batch
            .receipts,
        hasLength(2));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });

  testWidgets('back navigation never posts or loses the selected rows',
      (t) async {
    await mount(t);
    await choose(t);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('已选择 2 笔'), findsOneWidget);
    await tap(t, find.byType(CloseButton));
    expect(key('batch-reimburse'), findsOneWidget);
    expect(
        ProviderScope.containerOf(t.element(find.byType(ReimbursementPage)),
                listen: false)
            .read(reimbursementActivityProvider(1))
            .requireValue
            .receipts,
        isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });

  testWidgets('older cloud does not offer a batch write', (t) async {
    await mount(t, available: false);
    await tap(t, key('batch-reimburse'));
    expect(key('batch-next'), findsNothing);
    expect(find.textContaining('请先升级云端服务'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });
}
