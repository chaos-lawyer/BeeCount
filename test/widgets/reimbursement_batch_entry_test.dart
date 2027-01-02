import 'dart:async';

import 'package:beecount/pages/shared/selectors/account_selector.dart';
import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/providers/account_groups_provider.dart';
import 'package:beecount/providers/reimbursement_provider.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_page.dart';
import 'package:beecount/pages/transaction/reimbursement/reimbursement_batch_page.dart';
import 'package:beecount/pages/transaction/reimbursement/settlement_defaults.dart';
import 'package:beecount/utils/shared_ledger_picker_filter.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/recording_preferences.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart'
    show CloudBackendType, CloudServiceConfig;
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

  TextField field(WidgetTester t, int id) =>
      t.widget<TextField>(find.descendant(
          of: key('batch-amount-$id'), matching: find.byType(TextField)));
  Future<Account?> remembered() async => ReimbursementAccountPreference(
          (await repo.getLedgerById(1))!, 'CNY', 'local')
      .read(repo);

  Future<void> choose(WidgetTester t, {bool restored = false}) async {
    await tap(t, key('batch-reimburse'));
    await tap(t, key('batch-select-$first'));
    expect(t.widget<CheckboxListTile>(key('batch-select-$foreign')).onChanged,
        isNull);
    expect(t.widget<BeeButton>(key('batch-next')).onPressed, isNull);
    await tap(t, find.text('全选'));
    expect(find.text('已选择 2 笔'), findsOneWidget);
    await tap(t, key('batch-next'));
    expect(find.text('100.50'), findsOneWidget);
    expect(field(t, first).controller!.text, isEmpty);
    expect(field(t, first).decoration!.hintText, '100.50');
    expect(field(t, second).controller!.text, isEmpty);
    expect(field(t, second).decoration!.hintText, '18.00');
    expect(find.textContaining('合计 ¥118.50'), findsOneWidget);
    expect(find.text('美元卡'), findsNothing);
    if (restored) {
      expect(t.widget<BeeButton>(key('batch-confirm')).onPressed, isNotNull);
      return;
    }
    expect(t.widget<BeeButton>(key('batch-confirm')).onPressed, isNull);
    await tap(t, key('batch-account'));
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
    await t.enterText(key('batch-note'), '差旅报销');
    await t.pumpAndSettle();
    await tap(t, key('batch-confirm'));
    expect(find.byType(ReimbursementBatchTile), findsOneWidget);
    final activity = ProviderScope.containerOf(
            t.element(find.byType(ReimbursementPage)),
            listen: false)
        .read(reimbursementActivityProvider(1))
        .requireValue;
    expect(activity.receipts, hasLength(2));
    expect(activity.receipts.every((r) => r.t.note == '差旅报销'), isTrue);
    expect(activity.batches.values.toSet().single.totalMinor, 11900);
    expect(activity.balances[first]!.closed, isTrue);
    expect(activity.balances[second]!.closed, isTrue);
    expect(activity.balances[foreign]!.closed, isFalse);
    expect((await remembered())?.name, '收款卡');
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

  testWidgets('从到账清单修改原批次的账户、日期、时间和分摊，保存后原地刷新', (t) async {
    final newId = await repo.createAccount(ledgerId: 1, name: '备用卡');
    await mount(t);
    await choose(t);
    await t.enterText(key('batch-amount-$first'), '90.00');
    await t.pumpAndSettle();
    await tap(t, key('batch-confirm'));
    final batch = t
        .widget<ReimbursementBatchTile>(find.byType(ReimbursementBatchTile))
        .batch;
    final before = batch.receipts;
    expect(before, hasLength(2));
    final previous = before.first.happenedAt.toLocal();
    await tap(t, find.byType(ReimbursementBatchTile));
    await tap(t, key('edit-reimbursement-batch'));
    expect(find.text('修改报销到账'), findsOneWidget);
    expect(field(t, first).controller!.text, '90.00');
    expect(field(t, second).controller!.text, '18.00');
    expect(find.descendant(of: key('batch-account'), matching: find.text('收款卡')),
        findsOneWidget);
    expect(
        find.descendant(
            of: key('batch-date'),
            matching: find.textContaining(
                '${previous.hour.toString().padLeft(2, '0')}:${previous.minute.toString().padLeft(2, '0')}')),
        findsOneWidget);
    expect(t.widget<BeeButton>(key('batch-confirm')).onPressed, isNull);
    await tap(t, key('batch-account'));
    await tap(t, find.text('备用卡'));
    await tap(t, key('batch-date'));
    Navigator.of(t.element(key('recording-datetime-confirm')))
        .pop(DateTime(2026, 8, 23, 13, 46));
    await t.pumpAndSettle();
    await t.enterText(key('batch-note'), '修改后的备注');
    await t.pumpAndSettle();
    await t.enterText(key('batch-amount-$second'), '');
    await t.pumpAndSettle();
    expect(t.widget<BeeButton>(key('batch-confirm')).onPressed, isNull);
    await t.enterText(key('batch-amount-$second'), '12.50');
    await t.pumpAndSettle();
    expect(find.textContaining('合计 ¥102.50'), findsOneWidget);
    await tap(t, key('batch-confirm'));
    expect(find.byType(ReimbursementBatchPage), findsOneWidget);
    expect(find.text('¥102.50'), findsOneWidget);
    final activity = ProviderScope.containerOf(
            t.element(find.byType(ReimbursementBatchPage)),
            listen: false)
        .read(reimbursementActivityProvider(1))
        .requireValue;
    expect(activity.receipts, hasLength(2));
    expect(activity.balances[first]!.remaining, 1050);
    expect(activity.balances[second]!.remaining, 550);
    for (final original in before) {
      final row = (await repo.getTransactionById(original.id))!;
      expect(row.syncId, original.syncId);
      expect(row.financialDetailsJson, original.financialDetailsJson);
      expect(row.accountId, newId);
      expect(row.happenedAt.toLocal(), DateTime(2026, 8, 23, 13, 46));
    }
    expect((await remembered())?.name, '收款卡');
    await tap(t, key('edit-reimbursement-batch'));
    expect(field(t, second).controller!.text, '12.50');
    expect(find.descendant(of: key('batch-account'), matching: find.text('备用卡')),
        findsOneWidget);
    expect(t.widget<TextField>(key('batch-note')).controller!.text, '修改后的备注');
    await t.enterText(key('batch-amount-$second'), '99');
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('¥102.50'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('修改金额保留各笔原有的不同账户和时间', (t) async {
    final bank = await repo.createAccount(ledgerId: 1, name: '另一张卡');
    for (final originalId in [first, second]) {
      final original = (await repo.getTransactionById(originalId))!;
      await repo.addTransaction(
          ledgerId: 1,
          type: 'income',
          amount: 10,
          happenedAt: DateTime(2026, 12, originalId == first ? 23 : 24, 14, 13),
          accountId: originalId == first ? bank : null,
          financialDetailsJson: FinancialDetails(
                  settlementKind: 'reimbursement_receipt',
                  reimbursementBatchId: 'trip',
                  originalTransactionId: original.syncId)
              .toStorage());
    }
    await mount(t);
    final container = ProviderScope.containerOf(
        t.element(find.byType(ReimbursementPage)),
        listen: false);
    final batch = container
        .read(reimbursementActivityProvider(1))
        .requireValue
        .batches
        .values
        .first;
    unawaited(Navigator.of(t.element(find.byType(ReimbursementPage)))
        .push<void>(MaterialPageRoute(
            builder: (_) => ReimbursementBatchPage(batch: batch))));
    await t.pumpAndSettle();
    await tap(t, key('edit-reimbursement-batch'));
    expect(find.text('保留各笔原账户'), findsOneWidget);
    expect(find.textContaining('保留各笔原时间'), findsOneWidget);
    await t.enterText(key('batch-amount-$first'), '21');
    await t.pumpAndSettle();
    await tap(t, key('batch-confirm'));
    for (final original in batch.receipts) {
      final current = (await repo.getTransactionById(original.id))!;
      expect(current.accountId, original.accountId);
      expect(current.happenedAt, original.happenedAt);
    }
    expect(find.text('¥31.00'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 3));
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
    expect(await remembered(), isNull);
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

  testWidgets('批量到账恢复收款账户和清空后的默认金额，隐私模式遮盖提示', (t) async {
    final ledger = (await repo.getLedgerById(1))!;
    final account = (await repo.getAccount(1))!;
    await ReimbursementAccountPreference(ledger, 'CNY', 'local')
        .remember(account);
    await mount(t);
    await choose(t, restored: true);
    await t.enterText(key('batch-amount-$first'), '25.');
    await t.pumpAndSettle();
    expect(t.widget<BeeButton>(key('batch-confirm')).onPressed, isNull);
    await t.enterText(key('batch-amount-$first'), '');
    await t.pumpAndSettle();
    expect(find.textContaining('合计 ¥118.50'), findsOneWidget);
    final container = ProviderScope.containerOf(t.element(key('batch-confirm')),
        listen: false);
    container.read(hideAmountsProvider.notifier).state = true;
    await t.pumpAndSettle();
    expect(field(t, first).obscureText, isTrue);
    expect(field(t, first).decoration!.hintText, '•••');
    expect(find.textContaining('118.50'), findsNothing);
    await tap(t, key('batch-confirm'));
    final activity =
        container.read(reimbursementActivityProvider(1)).requireValue;
    expect(activity.batches.values.toSet().single.totalMinor, 11850);
    expect(activity.receipts.every((r) => r.t.accountId == account.id), isTrue);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });

  testWidgets('收款账户失效时批量提交失败，不覆盖之前成功到账的偏好', (t) async {
    final ledger = (await repo.getLedgerById(1))!;
    final account = (await repo.getAccount(1))!;
    final replacementId = await repo.createAccount(ledgerId: 1, name: '另一张卡');
    await ReimbursementAccountPreference(ledger, 'CNY', 'local')
        .remember(account);
    await mount(t);
    await choose(t, restored: true);
    await tap(t, key('batch-account'));
    await tap(t, find.text('另一张卡'));
    await t.pump(const Duration(seconds: 2));
    await repo.setAccountHidden(replacementId, true);
    await tap(t, key('batch-confirm'));
    expect((await remembered())?.id, account.id);
    expect(
        await repo
            .getSettlementReceipts((await repo.getTransactionById(second))!),
        isEmpty);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });

  test('切换登录用户时更新偏好作用域，未登录不读取离线本地偏好', () async {
    final profile = StateProvider<String?>((_) => 'alice');
    final container = ProviderContainer(overrides: [
      activeCloudConfigProvider.overrideWith((_) async =>
          const CloudServiceConfig(
              type: CloudBackendType.beecountCloud, name: 'QA')),
      accountGroupSessionProvider.overrideWith((ref) {
        final user = ref.watch(profile);
        if (user == null) return null;
        return AccountGroupSession(user, (_) => throw UnimplementedError(),
            () => throw UnimplementedError());
      }),
    ]);
    addTearDown(container.dispose);
    expect(await container.read(reimbursementUserProvider.future), 'alice');
    container.read(profile.notifier).state = 'bob';
    expect(await container.read(reimbursementUserProvider.future), 'bob');
    container.read(profile.notifier).state = null;
    expect(await container.read(reimbursementUserProvider.future), isNull);
  });

  test('收款偏好按用户、账本和币种独立，账户改名可用，隐藏或被替换则留空', () async {
    final ledger = (await repo.getLedgerById(1))!;
    final other =
        (await repo.getLedgerById(await repo.createLedger(name: '其他')))!;
    final account = (await repo.getAccount(1))!;
    final preference = ReimbursementAccountPreference(ledger, 'CNY', 'alice');
    await preference.remember(account);
    for (final scope in [
      ReimbursementAccountPreference(other, 'CNY', 'alice'),
      ReimbursementAccountPreference(ledger, 'USD', 'alice'),
      ReimbursementAccountPreference(ledger, 'CNY', 'bob'),
      ReimbursementAccountPreference(ledger, 'CNY', null),
    ]) {
      expect(await scope.read(repo), isNull);
    }
    await db.customStatement("UPDATE accounts SET name='新名称' WHERE id=1");
    expect((await preference.read(repo))?.name, '新名称');
    await repo.setAccountHidden(1, true);
    expect(await preference.read(repo), isNull);
    await db.customStatement(
        "UPDATE accounts SET hidden=0, sync_id='replacement' WHERE id=1");
    expect(await preference.read(repo), isNull);
  });

  test('共享账本编辑者仅能恢复本账本可用的共享账户', () async {
    await db.customStatement(
        "UPDATE ledgers SET is_shared=1, my_role='editor', sync_id='shared'");
    final ledger = (await repo.getLedgerById(1))!;
    final preference = ReimbursementAccountPreference(ledger, 'CNY', 'alice');
    await preference.remember((await repo.getAccount(1))!);
    expect(await preference.read(repo), isNull);
    await db.customStatement(
        "INSERT INTO shared_ledger_accounts(ledger_sync_id,sync_id,name,account_type,currency,updated_at) VALUES('shared','card','共享卡','cash','CNY',1)");
    final account = (await db.findAccountBySyntheticId(
        syntheticIdForSyncId('card'),
        ledgerSyncId: 'shared'))!;
    await preference.remember(account);
    expect((await preference.read(repo))?.syncId, 'card');
    await db.customStatement(
        'UPDATE shared_ledger_accounts SET exclude_from_total=1');
    expect(await preference.read(repo), isNull);
    await db.customStatement(
        "UPDATE shared_ledger_accounts SET exclude_from_total=0,ledger_sync_id='other'");
    expect(await preference.read(repo), isNull);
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
