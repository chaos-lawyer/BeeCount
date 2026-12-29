import 'dart:async';
import 'dart:convert';
import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/transaction/transaction_editor_page.dart';
import 'package:beecount/pages/account/account_edit_page.dart';
import 'package:beecount/pages/transaction/recording/bindings/recording_save.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/recording_preferences.dart';
import 'package:beecount/utils/account_type_utils.dart';
import 'package:beecount/services/currency/exchange_rate_service.dart';
import 'package:beecount/pages/transaction/recording/bindings/amount_editor_sheet.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NoNetworkRates extends ExchangeRateService {
  int calls = 0;
  @override
  Future<RateFetchResult> fetch(String base) async {
    calls++;
    throw StateError('QA deliberately has no rate network');
  }
}

class BlockingTransferRepository extends LocalRepository {
  BlockingTransferRepository(super.db);
  final started = Completer<void>(), release = Completer<void>();
  @override
  Future<void> updateTransactionTags(
      {required int transactionId, required List<int> tagIds}) async {
    if (!started.isCompleted) {
      started.complete();
      await release.future;
    }
    return super
        .updateTransactionTags(transactionId: transactionId, tagIds: tagIds);
  }
}

void inlineTransferTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }
  });
}

void main() {
  late BeeDatabase db;
  late LocalRepository repo;
  late int cnyFrom, cnyTo, usdFrom, usdTo, hidden, tag;
  late NoNetworkRates rates;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    rates = NoNetworkRates();
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency)VALUES(1,'QA 人民币账本','CNY')");
    cnyFrom = await repo.createAccount(
        ledgerId: 1, name: 'QA 人民币现金', currency: 'CNY', initialBalance: 1000);
    cnyTo = await repo.createAccount(
        ledgerId: 1, name: 'QA 人民币银行', currency: 'CNY', initialBalance: 50);
    usdFrom = await repo.createAccount(
        ledgerId: 1, name: 'QA 美元现金', currency: 'USD', initialBalance: 100);
    usdTo = await repo.createAccount(
        ledgerId: 1, name: 'QA 美元银行', currency: 'USD', initialBalance: 5);
    await repo.createAccount(ledgerId: 1, name: 'QA 欧元账户', currency: 'EUR');
    hidden =
        await repo.createAccount(ledgerId: 1, name: 'QA 隐藏美元', currency: 'USD');
    await db
        .customStatement('UPDATE accounts SET hidden=1 WHERE id=?', [hidden]);
    tag = await repo.createTag(name: 'QA 转账标签');
    await repo.upsertAutoRates(
        base: 'CNY',
        rateDate: '2026-10-25',
        rates: {'USD': '7.2', 'EUR': '8.0'},
        source: 'QA',
        fetchedAt: DateTime(2026, 10, 25));
  });
  tearDown(() async => db.close());
  Future<void> open(WidgetTester tester,
      {Widget? page,
      Size size = const Size(398, 844),
      double scale = 1,
      TargetPlatform platform = TargetPlatform.android,
      Brightness brightness = Brightness.light}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          databaseProvider.overrideWithValue(db),
          currentLedgerProvider.overrideWith(
              (ref) => repo.watchLedger(ref.watch(currentLedgerIdProvider))),
          beecountCloudProviderInstance.overrideWith((ref) async => null),
          syncServiceProvider.overrideWithValue(LocalOnlySyncService()),
          exchangeRateServiceProvider.overrideWithValue(rates)
        ],
        child: MaterialApp(
            theme:
                beeTheme(brightness: brightness).copyWith(platform: platform),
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
                                builder: (_) =>
                                    page ??
                                    const TransactionEditorPage(
                                        initialKind: 'transfer'))),
                        child: const Text('打开主记账')))))));
    await tester.tap(find.text('打开主记账'));
    await tester.pumpAndSettle();
  }

  Finder pairRow(bool from) => find
      .descendant(
          of: find.byType(BeeTransferAccountPair),
          matching: find.byType(BeeMenuRow))
      .at(from ? 0 : 1);
  Finder gridItem(int id) => find.byKey(ValueKey('account-grid-item-$id'));
  Future<void> select(WidgetTester tester, bool from, String name) async {
    await tester.ensureVisible(pairRow(from));
    await tester.tap(pairRow(from));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing,
        reason: 'only account selection may open a sheet');
    expect(find.byType(AmountEditorSheet), findsOneWidget);
  }

  Future<void> typeTen(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('recording-key-1')));
    await tester.tap(find.byKey(const ValueKey('recording-key-0')));
    await tester.pumpAndSettle();
  }

  Future<void> switchTransferLedger(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip('更多选项'));
    await tester.pumpAndSettle();
    expect(find.byType(BeeLedgerPicker), findsOneWidget);
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  inlineTransferTest('安卓转账更多直接切同币种账本，跨模式保留账户对、标签和本笔汇率', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency)VALUES(2,'QA 家庭','CNY')");
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: usdFrom,
            initialToAccountId: usdTo,
            initialAmount: 10,
            initialCurrencyCode: 'USD',
            initialNativeAmount: 73,
            initialTagIds: [tag]));
    await tester.enterText(
        find.byKey(const ValueKey('recording-note')), '切换草稿');
    await switchTransferLedger(tester, 'QA 家庭');
    expect(find.text('≈ ¥73.00'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);
    for (final mode in ['支出', '转账']) {
      await tester.tap(find.text(mode).first);
      await tester.pumpAndSettle();
      expect(find.text('切换草稿'), findsOneWidget);
      expect(find.text('≈ ¥73.00'), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.ledgerId, 2);
    expect(tx.accountId, usdFrom);
    expect(tx.toAccountId, usdTo);
    expect(tx.currencyCode, 'USD');
    expect(tx.nativeAmount, 73);
    expect(tx.note, '切换草稿');
    expect((await repo.getTagsForTransaction(tx.id)).single.id, tag);
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('安卓转账跨币种可取消，确认清掉旧金额和不兼容的预填账户，返回转账不复活', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency)VALUES(2,'QA 美国','USD')");
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo,
            initialAmount: 10,
            initialNote: '保留备注',
            initialCurrencyCode: 'CNY',
            initialNativeAmount: 10));
    final editor = find.byType(AmountEditorSheet);
    await switchTransferLedger(tester, 'QA 美国');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(tester.widget<AmountEditorSheet>(editor).ledgerId, 1);
    expect(find.text('10.00'), findsOneWidget);
    expect(find.text('QA 人民币现金'), findsOneWidget);
    await switchTransferLedger(tester, 'QA 美国');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(tester.widget<AmountEditorSheet>(editor).ledgerId, 2);
    for (final mode in ['收入', '转账']) {
      await tester.tap(find.text(mode).first);
      await tester.pumpAndSettle();
      expect(find.text('保留备注'), findsOneWidget);
      expect(find.text('0.00'), findsOneWidget);
    }
    expect(find.text('QA 人民币现金'), findsNothing);
    expect(find.text('QA 人民币银行'), findsNothing);
    expect(tester.widget<AmountEditorSheet>(editor).canSubmit, isFalse);
    await select(tester, true, 'QA 美元现金');
    await select(tester, false, 'QA 美元银行');
    await typeTen(tester);
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.ledgerId, 2);
    expect(tx.currencyCode, 'USD');
    expect(tx.nativeAmount, 10);
    expect(tx.accountId, usdFrom);
    expect(tx.toAccountId, usdTo);
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('切账本后转账写入失败重试锁定目标账本且不重复创建', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency)VALUES(2,'QA 家庭','CNY')");
    final blocked = BlockingTransferRepository(db);
    repo = blocked;
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo,
            initialAmount: 10,
            initialTagIds: [tag]));
    await switchTransferLedger(tester, 'QA 家庭');
    final save = find.byKey(const ValueKey('recording-save'));
    await tester.tap(save);
    for (var i = 0; i < 20 && !blocked.started.isCompleted; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(blocked.started.isCompleted, isTrue);
    blocked.release.completeError(StateError('tag write failed'));
    await tester.pumpAndSettle();
    expect(tester.widget<RecordingHeader>(find.byType(RecordingHeader)).onMore,
        isNull);
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .onLedgerChanged,
        isNull);
    final first = (await db.select(db.transactions).get()).single;
    expect(first.ledgerId, 2);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final retried = (await db.select(db.transactions).get()).single;
    expect(retried.id, first.id);
    expect(retried.ledgerId, 2);
    expect((await repo.getTagsForTransaction(first.id)).single.id, tag);
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('iOS 转账保留原账本只读布局和可折叠的账户列表', (tester) async {
    await open(tester, platform: TargetPlatform.iOS);
    expect(tester.widget<RecordingHeader>(find.byType(RecordingHeader)).onMore,
        isNull);
    expect(
        tester
            .widget<RecordingLedgerControl>(find.byType(RecordingLedgerControl))
            .onTap,
        isNull);
    expect(find.text('QA 人民币账本'), findsOneWidget);
    expect(find.byType(RecordingCompactBar), findsNothing);
    expect(
        find.descendant(
            of: find.byType(RecordingActions),
            matching: find.byKey(const ValueKey('recording-save'))),
        findsOneWidget);
    for (final from in [true, false]) {
      await tester.tap(pairRow(from));
      await tester.pumpAndSettle();
      final picker =
          tester.widget<BeeAccountPicker>(find.byType(BeeAccountPicker));
      expect(picker.grid, isFalse);
      expect(picker.allowUnset, isFalse);
      expect((picker.accounts.first.icon! as AccountTypeIcon).size, 24);
      expect(find.byKey(const ValueKey('account-picker-group-daily')),
          findsOneWidget);
      expect(
          find.byKey(const ValueKey('account-grid-group-daily')), findsNothing);
      await tester.tap(find.text(from ? 'QA 人民币现金' : 'QA 人民币银行').last);
      await tester.pumpAndSettle();
      expect(find.byType(BeeAccountPicker), findsNothing);
    }
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .canSubmit,
        isTrue);
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('安卓转出转入账户分组平铺，按类型搜索并保留不计入标识和选中项', (tester) async {
    await db.customStatement(
        "UPDATE accounts SET type='credit_card', exclude_from_total=1 WHERE id=?",
        [cnyTo]);
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer', initialAccountId: cnyFrom));
    await tester.tap(pairRow(true));
    await tester.pumpAndSettle();
    final selector = find.byType(BeeAccountPicker);
    final from = tester.widget<BeeAccountPicker>(selector);
    expect(from.grid, isTrue);
    expect(from.allowUnset, isFalse);
    expect(from.selected, '$cnyFrom');
    expect(
        from.accounts
            .every((item) => (item.icon! as AccountTypeIcon).size == 30),
        isTrue);
    expect(from.accounts.singleWhere((item) => item.id == '$cnyFrom').status,
        isNull);
    final excluded = from.accounts.singleWhere((item) => item.id == '$cnyTo');
    expect(excluded.status, '不计入');
    expect(excluded.detail, '信用卡 · 不计入');
    for (final group in ['daily', 'liability']) {
      expect(find.byKey(ValueKey('account-grid-group-$group')), findsOneWidget);
      expect(find.byKey(ValueKey('account-picker-group-$group')), findsNothing);
    }
    expect(gridItem(cnyFrom), findsOneWidget);
    expect(gridItem(cnyTo), findsOneWidget);
    expect(gridItem(hidden), findsNothing);
    expect(find.byKey(const ValueKey('account-grid-unset')), findsNothing);
    expect(
        find.descendant(
            of: gridItem(cnyFrom), matching: find.byIcon(Icons.check_rounded)),
        findsOneWidget);
    expect(
        find.descendant(
            of: gridItem(cnyTo), matching: find.byIcon(Icons.check_rounded)),
        findsNothing);
    expect(tester.getSemantics(gridItem(cnyTo)).label, contains('信用卡'));
    expect(
        find.descendant(of: gridItem(cnyTo), matching: find.text('CNY · 不计入')),
        findsOneWidget);
    final search =
        find.descendant(of: selector, matching: find.byType(TextField));
    await tester.enterText(search, '信用卡');
    await tester.pumpAndSettle();
    expect(gridItem(cnyFrom), findsNothing);
    await tester.tap(gridItem(cnyTo));
    await tester.pumpAndSettle();
    expect(selector, findsNothing);
    await tester.tap(pairRow(false));
    await tester.pumpAndSettle();
    final to = tester.widget<BeeAccountPicker>(selector);
    expect(to.grid, isTrue);
    expect(to.allowUnset, isFalse);
    expect(to.accounts.map((item) => item.id), ['$cnyFrom']);
    expect(find.descendant(of: gridItem(cnyFrom), matching: find.text('CNY')),
        findsNothing);
    await tester.tap(gridItem(cnyFrom));
    await tester.pumpAndSettle();
    expect(selector, findsNothing);
    expect(find.descendant(of: pairRow(true), matching: find.text('QA 人民币银行')),
        findsOneWidget);
    expect(find.descendant(of: pairRow(false), matching: find.text('QA 人民币现金')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('安卓转账在小屏大字下隐藏余额，搜索外币账户后仍能选择', (tester) async {
    await open(tester,
        size: const Size(320, 568), scale: 1.4, brightness: Brightness.dark);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(AmountEditorSheet)));
    container.read(hideAmountsProvider.notifier).state = true;
    await tester.pumpAndSettle();
    await tester.tap(pairRow(true));
    await tester.pumpAndSettle();
    final selector = find.byType(BeeAccountPicker);
    final picker = tester.widget<BeeAccountPicker>(selector);
    expect(picker.accounts.every((item) => item.balance == '••••'), isTrue);
    expect(tester.getSemantics(gridItem(cnyFrom)).label, contains('••••'));
    expect(
        tester.getSemantics(gridItem(cnyFrom)).label, isNot(contains('1000')));
    expect(find.descendant(of: selector, matching: find.textContaining('1000')),
        findsNothing);
    final search =
        find.descendant(of: selector, matching: find.byType(TextField));
    await tester.enterText(search, 'usd');
    await tester.pumpAndSettle();
    expect(gridItem(cnyFrom), findsNothing);
    expect(gridItem(usdFrom), findsOneWidget);
    expect(gridItem(usdTo), findsOneWidget);
    expect(find.descendant(of: gridItem(usdFrom), matching: find.text('USD')),
        findsOneWidget);
    await tester.tap(gridItem(usdFrom));
    await tester.pumpAndSettle();
    expect(selector, findsNothing);
    expect(find.descendant(of: pairRow(true), matching: find.text('QA 美元现金')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('安卓转账过滤只读账本，选择账户后权限被撤销也不能写入', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,sync_id,is_shared,my_role) VALUES(2,'QA 可记账','CNY','shared',1,'editor'),(3,'QA 只读','CNY','read-only',1,'viewer')");
    await db.customStatement(
        "INSERT INTO shared_ledger_accounts(ledger_sync_id,sync_id,name,currency,updated_at) VALUES('shared','from','共享现金','CNY',1792713600),('shared','to','共享银行','CNY',1792713600)");
    await open(tester);
    await tester.tap(find.byTooltip('更多选项'));
    await tester.pumpAndSettle();
    final choices =
        tester.widget<BeeLedgerPicker>(find.byType(BeeLedgerPicker)).ledgers;
    expect(choices.map((choice) => choice.id), unorderedEquals(['1', '2']));
    await tester.tap(find.text('QA 可记账'));
    await tester.pumpAndSettle();
    await select(tester, true, '共享现金');
    await select(tester, false, '共享银行');
    await typeTen(tester);
    final save = find.byKey(const ValueKey('recording-save'));
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    // Simulate a role change before the picker's cached ledger is refreshed.
    // Both shared account references are still valid.
    await db.customStatement("UPDATE ledgers SET my_role='viewer' WHERE id=2");
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(find.text('10.00'), findsOneWidget);
    expect(find.text('共享现金'), findsOneWidget);
    expect(find.text('共享银行'), findsOneWidget);
    await db.customStatement("UPDATE ledgers SET my_role='editor' WHERE id=2");
    await tester.tap(save);
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.ledgerId, 2);
    expect(saved.amount, 10);
    expect(saved.accountSyncIdOverride, 'from');
    expect(saved.toAccountSyncIdOverride, 'to');
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('安卓转账键盘左下角在清空和等号之间切换，保存只写一笔', (tester) async {
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo));
    final clear = find.byKey(const ValueKey('recording-clear'));
    final equals = find.byKey(const ValueKey('recording-equals'));
    final save = find.byKey(const ValueKey('recording-save'));
    final origin = tester.getRect(clear);
    await typeTen(tester);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('0.00'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    for (final digit in ['8', '-', '3']) {
      await tester.tap(find.byKey(ValueKey('recording-key-$digit')));
      await tester.pumpAndSettle();
    }
    expect(clear, findsNothing);
    expect(tester.getRect(equals), origin);
    await tester.tap(equals);
    await tester.pumpAndSettle();
    expect(find.text('5.00'), findsOneWidget);
    expect(tester.getRect(clear), origin);
    expect(find.byKey(const ValueKey('recording-save-next')), findsNothing);
    expect(await db.select(db.transactions).get(), isEmpty);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final row = (await db.select(db.transactions).get()).single;
    expect(row.type, 'transfer');
    expect(row.amount, 5);
    expect(row.accountId, cnyFrom);
    expect(row.toAccountId, cnyTo);
  });

  inlineTransferTest('安卓转账切到他人共享账本移除个人账户和标签，重新选择后只写共享引用', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,sync_id,is_shared,my_role) VALUES(2,'QA 共享','CNY','shared',1,'editor')");
    await db.customStatement(
        "INSERT INTO shared_ledger_accounts(ledger_sync_id,sync_id,name,currency,updated_at) VALUES('shared','from','共享现金','USD',1792713600),('shared','to','共享银行','USD',1792713600)");
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: usdFrom,
            initialToAccountId: usdTo,
            initialAmount: 10,
            initialCurrencyCode: 'USD',
            initialNativeAmount: 73,
            initialTagIds: [tag]));
    await switchTransferLedger(tester, 'QA 共享');
    expect(find.text('QA 美元现金'), findsNothing);
    expect(find.text('QA 美元银行'), findsNothing);
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .canSubmit,
        isFalse);
    await tester.tap(pairRow(true));
    await tester.pumpAndSettle();
    final picker =
        tester.widget<BeeAccountPicker>(find.byType(BeeAccountPicker));
    expect(picker.grid, isTrue);
    expect(picker.accounts, hasLength(2));
    expect(
        picker.accounts
            .every((item) => item.balance.isEmpty && item.status == '共享可用'),
        isTrue);
    await tester.tap(find.text('共享现金'));
    await tester.pumpAndSettle();
    await select(tester, false, '共享银行');
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.ledgerId, 2);
    expect(saved.nativeAmount, 73);
    expect(saved.accountId, isNull);
    expect(saved.toAccountId, isNull);
    expect(saved.accountSyncIdOverride, 'from');
    expect(saved.toAccountSyncIdOverride, 'to');
    expect(await repo.getTagsForTransaction(saved.id), isEmpty);
    expect(tester.takeException(), isNull);
  });

  inlineTransferTest('安卓预填外币不被默认账户覆盖，切账本再记一笔后转账不复用旧草稿', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency)VALUES(2,'QA 家庭','CNY')");
    await repo.createCategory(name: '午餐', kind: 'expense');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_expense_account_id', cnyFrom);
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'expense',
            initialAmount: 10,
            initialCurrencyCode: 'USD',
            initialNote: '首笔备注',
            initialTagIds: [tag]));
    expect(find.text('≈ ¥72.00'), findsOneWidget);
    await tester.tap(find.byTooltip('更多选项'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recording-ledger')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA 家庭'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recording-save-next')));
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.ledgerId, 2);
    expect(saved.accountId, isNull);
    expect(saved.currencyCode, 'USD');
    expect(saved.nativeAmount, 72);
    final editor = find.byType(AmountEditorSheet);
    expect(tester.widget<AmountEditorSheet>(editor).initialAccountId, cnyFrom);
    await tester.tap(find.text('转账').first);
    await tester.pumpAndSettle();
    expect(tester.widget<AmountEditorSheet>(editor).ledgerId, 2);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('首笔备注'), findsNothing);
    expect(find.text('QA 转账标签'), findsNothing);
    expect(find.byKey(const ValueKey('recording-conversion')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final state in ['empty', 'unselected', 'selected']) {
    for (final small in [false, true]) {
      inlineTransferTest('转账日期左侧不保留单账户空槽 $state ${small ? '320大字' : '标准屏'}',
          (tester) async {
        if (state == 'empty') {
          await db.customStatement('DELETE FROM accounts');
        }
        await open(tester,
            page: TransactionEditorPage(
                initialKind: 'transfer',
                initialAccountId: state == 'selected' ? cnyFrom : null,
                initialToAccountId: state == 'selected' ? cnyTo : null),
            size: small ? const Size(320, 568) : const Size(398, 844),
            scale: 1.4);
        final details = tester
            .widget<RecordingCompactBar>(find.byType(RecordingCompactBar));
        expect(details.account, isNull,
            reason:
                'transfer accounts are selected above, not a blank Expanded');
        final card =
            tester.getRect(find.byKey(const ValueKey('recording-details')));
        final date =
            tester.getRect(find.byKey(const ValueKey('recording-date')));
        final toolbar =
            tester.getRect(find.byKey(const ValueKey('recording-toolbar')));
        expect(date.left - toolbar.left, inInclusiveRange(0, 12),
            reason: 'date starts the toolbar without a vacant account slot');
        expect(date.right, lessThanOrEqualTo(card.right));
        expect(find.byKey(const ValueKey('recording-tags')), findsOneWidget);
        expect(find.byType(RecordingKeypad), findsOneWidget);
        if (state == 'empty') {
          expect(find.text('暂无账户'), findsOneWidget);
          final add = find.byKey(const ValueKey('transfer-add-account'));
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
          expect(find.byType(AccountEditPage), findsOneWidget);
          await tester.tap(find.byType(BackButton).last);
          await tester.pumpAndSettle();
          expect(find.byType(TransactionEditorPage), findsOneWidget);
          expect(find.text('暂无账户'), findsOneWidget);
        } else {
          expect(find.byType(BeeTransferAccountPair), findsOneWidget);
          if (state == 'selected') {
            expect(find.text('QA 人民币现金'), findsOneWidget);
            expect(find.text('QA 人民币银行'), findsOneWidget);
          } else {
            expect(find.text('选择账户'), findsWidgets);
          }
        }
        expect(await db.select(db.transactions).get(), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }

  Future<void> swipeAccount(WidgetTester tester, bool from,
      {bool up = true}) async {
    await tester.ensureVisible(pairRow(from));
    await tester.drag(pairRow(from), Offset(0, up ? -84 : 84));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  }

  void expectPair(WidgetTester tester, String from, String to) {
    final pair = tester
        .widget<BeeTransferAccountPair>(find.byType(BeeTransferAccountPair));
    expect(pair.fromName, from);
    expect(pair.toName, to);
  }

  inlineTransferTest('安卓转账选择与滑动均使用资产顺序，转入跳过转出账户', (tester) async {
    final extra = await repo.createAccount(
        ledgerId: 1, name: 'QA 人民币备用', syncId: 'extra');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('account_groups.v1.local', jsonEncode({
      'version': 1,
      'groups': [],
      'account_order': [
        'extra',
        (await repo.getAccount(cnyTo))!.syncId!,
        (await repo.getAccount(cnyFrom))!.syncId!,
      ],
    }));
    await open(tester);
    await tester.tap(pairRow(true));
    await tester.pumpAndSettle();
    BeeAccountPicker picker() =>
        tester.widget<BeeAccountPicker>(find.byType(BeeAccountPicker));
    expect(picker().accounts.take(3).map((a) => a.id),
        ['$extra', '$cnyTo', '$cnyFrom']);
    await tester.tap(gridItem(extra));
    await tester.pumpAndSettle();
    await tester.tap(pairRow(false));
    await tester.pumpAndSettle();
    expect(picker().accounts.map((a) => a.id), ['$cnyTo', '$cnyFrom']);
    await tester.tap(gridItem(cnyFrom));
    await tester.pumpAndSettle();
    await swipeAccount(tester, false);
    expectPair(tester, 'QA 人民币备用', 'QA 人民币银行');
    await swipeAccount(tester, true);
    expectPair(tester, 'QA 人民币现金', 'QA 人民币银行');
  });

  inlineTransferTest('安卓转账上下滑动选账户，首尾循环并跳过另一端和不同币种', (tester) async {
    final extra = await repo.createAccount(ledgerId: 1, name: 'QA 人民币备用');
    await open(tester);
    await typeTen(tester);
    await swipeAccount(tester, true);
    await swipeAccount(tester, false, up: false);
    expectPair(tester, 'QA 人民币现金', 'QA 人民币备用');
    await swipeAccount(tester, false);
    expectPair(tester, 'QA 人民币现金', 'QA 人民币银行');
    await swipeAccount(tester, true);
    expectPair(tester, 'QA 人民币备用', 'QA 人民币银行');
    await swipeAccount(tester, true, up: false);
    expectPair(tester, 'QA 人民币现金', 'QA 人民币银行');
    await swipeAccount(tester, true, up: false);
    expectPair(tester, 'QA 人民币备用', 'QA 人民币银行');
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.type, 'transfer');
    expect(tx.accountId, extra);
    expect(tx.toAccountId, cnyTo);
    expect(tx.amount, 10);
    expect(tx.currencyCode, 'CNY');
  });

  inlineTransferTest('安卓转账两端同时滑动也不会切到同一账户', (tester) async {
    await repo.createAccount(ledgerId: 1, name: 'QA 人民币备用');
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo));
    final first = await tester.startGesture(tester.getCenter(pairRow(true)));
    final second = await tester.startGesture(tester.getCenter(pairRow(false)));
    await first.moveBy(const Offset(0, -84));
    await second.moveBy(const Offset(0, -84));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expectPair(tester, 'QA 人民币备用', 'QA 人民币银行');
  });

  inlineTransferTest('安卓转账滑动不会重新选回隐藏账户，保留外币汇率和备注', (tester) async {
    final third =
        await repo.createAccount(ledgerId: 1, name: 'QA 美元备用', currency: 'USD');
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: hidden,
            initialToAccountId: usdTo,
            initialAmount: 10,
            initialNativeAmount: 73,
            initialCurrencyCode: 'USD',
            initialNote: '转账滑动'));
    expectPair(tester, 'QA 隐藏美元', 'QA 美元银行');
    await swipeAccount(tester, true);
    expectPair(tester, 'QA 美元现金', 'QA 美元银行');
    await swipeAccount(tester, false);
    expectPair(tester, 'QA 美元现金', 'QA 美元备用');
    expect(find.text('≈ ¥73.00'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.accountId, usdFrom);
    expect(tx.toAccountId, third);
    expect(tx.nativeAmount, 73);
    expect(tx.note, '转账滑动');
  });

  inlineTransferTest('安卓转账账户轻点打开选择器，横滑切换类型保留两端草稿', (tester) async {
    await repo.createAccount(ledgerId: 1, name: 'QA 人民币备用');
    await repo.createCategory(name: '工资', kind: 'income');
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo));
    await select(tester, true, 'QA 人民币备用');
    expectPair(tester, 'QA 人民币备用', 'QA 人民币银行');
    await tester.drag(pairRow(false), const Offset(126, 0));
    await tester.pumpAndSettle();
    expect(find.byType(BeeTransferAccountPair), findsNothing);
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .transactionKind,
        'income');
    await tester.tap(find.text('转账').first);
    await tester.pumpAndSettle();
    expectPair(tester, 'QA 人民币备用', 'QA 人民币银行');
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  inlineTransferTest('非安卓转账账户保留原点击行为，纵向滑动不选择账户', (tester) async {
    await open(tester, platform: TargetPlatform.iOS);
    await swipeAccount(tester, true);
    expectPair(tester, '选择账户', '选择账户');
    await select(tester, false, 'QA 人民币现金');
    expectPair(tester, '选择账户', 'QA 人民币现金');
  });

  inlineTransferTest('互换转出转入账户并按新方向保存', (tester) async {
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo));
    await typeTen(tester);
    final swap = find.byKey(const ValueKey('transfer-swap-accounts'));
    await tester.ensureVisible(swap);
    await tester.tap(swap);
    await tester.pumpAndSettle();
    expect(find.descendant(of: pairRow(true), matching: find.text('QA 人民币银行')),
        findsOneWidget);
    expect(find.descendant(of: pairRow(false), matching: find.text('QA 人民币现金')),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final transfer = (await db.select(db.transactions).get()).single;
    expect(transfer.accountId, cnyTo);
    expect(transfer.toAccountId, cnyFrom);
    expect(transfer.amount, 10);
  });

  inlineTransferTest('暂无账户可连续新增同币种账户并回到原转账草稿', (tester) async {
    await db.customStatement('DELETE FROM accounts');
    await open(tester,
        page: const TransactionEditorPage(initialKind: 'transfer'));
    await typeTen(tester);
    await tester.enterText(
        find.byKey(const ValueKey('recording-note')), 'QA 保留转账草稿');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    for (final name in ['QA 新现金', 'QA 新银行']) {
      final add = find.byKey(const ValueKey('transfer-add-account'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.byType(AccountEditPage), findsOneWidget);
      await tester.enterText(
          find.descendant(
              of: find.byKey(const ValueKey('account-name')),
              matching: find.byType(TextFormField)),
          name);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BeeButton, '保存'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionEditorPage), findsOneWidget);
      expect(find.text('QA 保留转账草稿'), findsOneWidget);
      expect(find.text('10.00'), findsOneWidget);
    }
    expect(find.text('暂无账户'), findsNothing);
    expect(find.byKey(const ValueKey('transfer-add-account')), findsNothing);
    await select(tester, true, 'QA 新现金');
    await select(tester, false, 'QA 新银行');
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .canSubmit,
        isTrue);
    expect(
        (await repo.getAllAccounts()).map((a) => a.name), ['QA 新现金', 'QA 新银行']);
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final foreign in [false, true]) {
    inlineTransferTest(
        '主记账${foreign ? 'CNY账本 USD→USD' : 'CNY→CNY'}同屏选择、原币余额和统计',
        (tester) async {
      await open(tester);
      expect(find.byType(RecordingKeypad), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await typeTen(tester);
      await tester.enterText(
          find.byKey(const ValueKey('recording-note')), 'QA 同屏草稿');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await select(tester, true, foreign ? 'QA 美元现金' : 'QA 人民币现金');
      await tester.tap(pairRow(false));
      await tester.pumpAndSettle();
      final picker =
          tester.widget<BeeAccountPicker>(find.byType(BeeAccountPicker));
      expect(
          picker.accounts.every(
              (account) => account.currency == (foreign ? 'USD' : 'CNY')),
          isTrue);
      expect(picker.accounts.map((account) => account.name),
          isNot(contains(foreign ? 'QA 人民币银行' : 'QA 美元银行')));
      expect(picker.accounts.map((account) => account.name),
          isNot(contains('QA 隐藏美元')));
      await tester.tap(find.text(foreign ? 'QA 美元银行' : 'QA 人民币银行').last);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('QA 同屏草稿'), findsOneWidget);
      final bar =
          tester.widget<RecordingCompactBar>(find.byType(RecordingCompactBar));
      expect(bar.currency, isNull,
          reason: 'transfer currency follows the pair');
      expect(bar.symbol, foreign ? 'USD' : '¥');
      if (foreign) expect(find.text('≈ ¥72.00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('recording-save')));
      await tester.pumpAndSettle();
      final tx = (await db.select(db.transactions).get()).single;
      expect(tx.type, 'transfer');
      expect(tx.amount, 10);
      expect(tx.nativeAmount, foreign ? 72 : 10);
      expect(tx.currencyCode, foreign ? 'USD' : 'CNY');
      expect(tx.note, 'QA 同屏草稿');
      expect(tx.accountId, foreign ? usdFrom : cnyFrom);
      expect(tx.toAccountId, foreign ? usdTo : cnyTo);
      expect(await repo.getAccountBalance(foreign ? usdFrom : cnyFrom),
          foreign ? 90 : 990);
      expect(await repo.getAccountBalance(foreign ? usdTo : cnyTo),
          foreign ? 15 : 60);
      final totals =
          await repo.yearlyTotals(ledgerId: 1, year: tx.happenedAt.year);
      expect(totals, (0.0, 0.0));
      expect(
          await repo.getAccountCategoryStats(foreign ? usdFrom : cnyFrom,
              type: 'expense'),
          isEmpty);
      expect(find.text('打开主记账'), findsOneWidget);
      expect(rates.calls, 0);
      expect(tester.takeException(), isNull);
    });
  }
  inlineTransferTest('更换账户币种只清旧汇率，保留金额备注标签日期草稿', (tester) async {
    final date = DateTime(2026, 8, 14, 9, 30);
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo,
            initialAmount: 10,
            initialNote: 'QA 保留字段',
            initialDate: date,
            initialTagIds: [tag],
            initialCurrencyCode: 'CNY',
            initialNativeAmount: 10));
    await select(tester, true, 'QA 美元现金');
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .canSubmit,
        isFalse);
    expect(find.text('QA 保留字段'), findsOneWidget);
    expect(find.text('≈ ¥72.00'), findsOneWidget);
    await select(tester, false, 'QA 美元银行');
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.amount, 10);
    expect(tx.currencyCode, 'USD');
    expect(tx.nativeAmount, 72);
    expect(tx.note, 'QA 保留字段');
    expect(tx.happenedAt, date);
    expect((await repo.getTagsForTransaction(tx.id)).single.id, tag);
    expect(tester.takeException(), isNull);
  });
  inlineTransferTest('同账户与不同币种预填不能保存', (tester) async {
    for (final target in [cnyFrom, usdTo]) {
      await open(tester,
          page: TransactionEditorPage(
              initialKind: 'transfer',
              initialAccountId: cnyFrom,
              initialToAccountId: target,
              initialAmount: 10));
      expect(
          tester
              .widget<FilledButton>(
                  find.byKey(const ValueKey('recording-save')))
              .onPressed,
          isNull);
      expect(await db.select(db.transactions).get(), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    }
  });
  inlineTransferTest('缺失汇率和非法汇率阻止保存，可用本笔合法汇率继续', (tester) async {
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: usdFrom,
            initialToAccountId: usdTo,
            initialAmount: 10,
            initialCurrencyCode: 'USD',
            initialNativeAmount: 0));
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), isEmpty);
    await tester.tap(find.byKey(const ValueKey('recording-conversion')));
    await tester.pumpAndSettle();
    final field = find.descendant(
        of: find.byType(BeeDialog), matching: find.byType(TextField));
    for (final invalid in ['0', '-1', 'NaN', 'Infinity']) {
      await tester.enterText(field, invalid);
      await tester.pump();
      expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, '确定'))
              .onPressed,
          isNull);
      expect(await db.select(db.transactions).get(), isEmpty);
    }
    await tester.enterText(field, '7.3');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.nativeAmount, 73);
    expect(tx.amount, 10);
    expect(tx.currencyCode, 'USD');
    expect(rates.calls, 0);
  });
  inlineTransferTest('真正缺失自动汇率仅调用替代源，失败后绝不把原币写成本位币', (tester) async {
    await db.customStatement('DELETE FROM exchange_rates');
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: usdFrom,
            initialToAccountId: usdTo,
            initialAmount: 10));
    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(rates.calls, 1);
    expect(find.textContaining('请手动填写本笔汇率后保存'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  for (final copy in [false, true]) {
    inlineTransferTest('${copy ? '复制同币种' : '历史跨币种隐藏账户编辑'}保留字段、标签和旧快照',
        (tester) async {
      await db.customStatement(
          'UPDATE accounts SET hidden=1 WHERE id=?', [usdFrom]);
      final originalId = await repo.addTransaction(
          ledgerId: 1,
          type: 'transfer',
          amount: 12,
          accountId: usdFrom,
          toAccountId: copy ? usdTo : cnyTo,
          happenedAt: DateTime(2025, 1, 2),
          note: 'QA 历史备注',
          currencyCode: 'USD',
          nativeAmount: 86.4000000000123,
          excludeFromStats: true,
          excludeFromBudget: true);
      await repo
          .updateTransactionTags(transactionId: originalId, tagIds: [tag]);
      final source = (await repo.getTransactionById(originalId))!;
      final now = DateTime(2026, 10, 25, 9);
      final page = copy
          ? TransactionEditorPage.copy(source: source, tagIds: [tag], now: now)
          : TransactionEditorPage(
              initialKind: 'transfer',
              editingTransactionId: originalId,
              initialAccountId: source.accountId,
              initialToAccountId: source.toAccountId,
              initialAmount: source.amount,
              initialNote: source.note,
              initialDate: source.happenedAt,
              initialTagIds: [tag],
              initialCurrencyCode: source.currencyCode,
              initialNativeAmount: source.nativeAmount,
              initialExcludeFromStats: source.excludeFromStats,
              initialExcludeFromBudget: source.excludeFromBudget);
      await open(tester, page: page);
      expect(
          tester.widget<RecordingHeader>(find.byType(RecordingHeader)).onMore,
          isNull);
      expect(
          tester
              .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
              .onLedgerChanged,
          isNull);
      expect(find.text('USD'), findsOneWidget);
      expect(find.text('≈ ¥86.40'), findsOneWidget);
      expect(find.textContaining('已隐藏'), findsOneWidget);
      if (!copy) {
        await swipeAccount(tester, true);
        await swipeAccount(tester, false, up: false);
        expectPair(tester, 'QA 美元现金', 'QA 人民币银行');
      }
      await tester.enterText(
          find.byKey(const ValueKey('recording-note')), 'QA 新备注');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recording-save')));
      await tester.pumpAndSettle();
      final rows = await db.select(db.transactions).get();
      expect(rows, hasLength(copy ? 2 : 1));
      final saved =
          copy ? rows.firstWhere((tx) => tx.id != originalId) : rows.single;
      expect(saved.accountId, usdFrom);
      expect(saved.toAccountId, source.toAccountId);
      expect(saved.currencyCode, 'USD');
      expect(saved.nativeAmount, closeTo(source.nativeAmount!, 1e-10));
      expect(saved.amount, source.amount);
      expect(saved.note, 'QA 新备注');
      expect(saved.happenedAt, copy ? now : source.happenedAt);
      expect(saved.excludeFromStats, isTrue);
      expect(saved.excludeFromBudget, isTrue);
      expect((await repo.getTagsForTransaction(saved.id)).single.id, tag);
      if (copy) expect(await repo.getTransactionById(originalId), source);
      expect(tester.takeException(), isNull);
    });
  }
  inlineTransferTest('取消账户选择、放弃草稿的取消与确认不写数据库', (tester) async {
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo,
            initialAmount: 10));
    await tester.enterText(
        find.byKey(const ValueKey('recording-note')), 'QA 未保存');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(pairRow(true));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(BeeAccountPicker))).pop();
    await tester.pumpAndSettle();
    expect(find.text('QA 未保存'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionEditorPage), findsOneWidget);
    expect(find.text('QA 未保存'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('打开主记账'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(tester.takeException(), isNull);
  });
  inlineTransferTest('保存过程禁用主记账和重复点击，只创建一笔', (tester) async {
    final blocked = BlockingTransferRepository(db);
    repo = blocked;
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: usdFrom,
            initialToAccountId: usdTo,
            initialAmount: 10,
            initialTagIds: [tag]));
    final save = find.byKey(const ValueKey('recording-save'));
    await tester.tap(save);
    await tester.pump();
    for (var i = 0; i < 20 && !blocked.started.isCompleted; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(blocked.started.isCompleted, isTrue);
    expect((await db.select(db.transactions).get()), hasLength(1));
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.tap(save, warnIfMissed: false);
    await tester.pump();
    expect((await db.select(db.transactions).get()), hasLength(1));
    blocked.release.complete();
    await tester.pumpAndSettle();
    expect((await db.select(db.transactions).get()), hasLength(1));
    expect(find.text('打开主记账'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  void expectNoteAboveKeyboard(WidgetTester tester, double keyboardTop) {
    final bar = tester.getRect(find.byType(RecordingCompactBar));
    final note = find.byKey(const ValueKey('recording-note'));
    expect(bar.top + RecordingCompactBar.inputExtent, closeTo(keyboardTop, .1));
    expect(tester.getRect(note).bottom, lessThanOrEqualTo(keyboardTop + .1));
    expect(tester.widget<TextField>(note).focusNode!.hasFocus, isTrue);
    expect(note.hitTestable(), findsOneWidget);
  }

  inlineTransferTest('转账读取本机120%键高，安全区和输入法不重复挤压备注', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(RecordingKeypadHeight.preferenceKey, 120);
    const size = Size(398, 844);
    const safe = FakeViewPadding(top: 31, bottom: 24);
    tester.view.padding = safe;
    tester.view.viewPadding = safe;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);
    await open(tester,
        size: size,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: cnyFrom,
            initialToAccountId: cnyTo,
            initialAmount: 10));
    final keypad = find.byType(RecordingKeypad);
    final note = find.byKey(const ValueKey('recording-note'));
    final save = find.byKey(const ValueKey('recording-save'));
    final padRect = tester.getRect(keypad);
    final noteRect = tester.getRect(note);
    const rowHeight = 52 * 1.2; // Integrated keypad with save/clear actions.
    expect(padRect.height, closeTo(4 * rowHeight + 3 * 5, .1));
    expect(tester.getSize(save).height, closeTo(rowHeight, .1));
    expect(padRect.bottom, closeTo(size.height - safe.bottom - 12, .1));
    await tester.enterText(note, '含安全区');
    tester.view.padding = const FakeViewPadding(top: 31);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    expect(tester.getRect(note), noteRect);
    expect(tester.getRect(keypad), padRect);
    tester.view.viewInsets = const FakeViewPadding(bottom: 380);
    await tester.pumpAndSettle();
    expectNoteAboveKeyboard(tester, size.height - 380);
    expect(tester.getRect(keypad).height, closeTo(padRect.height, .1));
    tester.view.resetViewInsets();
    tester.view.padding = safe;
    await tester.pumpAndSettle();
    expect(tester.getRect(note), noteRect);
    expect(tester.getRect(keypad), padRect);
    expect(find.text('含安全区'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final size in [const Size(398, 844), const Size(320, 568)]) {
    inlineTransferTest('转账深色大字键盘贴底，仅在高输入法遮挡时上移备注 $size', (tester) async {
      addTearDown(tester.view.resetViewInsets);
      await open(tester,
          page: TransactionEditorPage(
              initialKind: 'transfer',
              initialAccountId: usdFrom,
              initialToAccountId: usdTo,
              initialAmount: 10),
          size: size,
          scale: 1.4,
          brightness: Brightness.dark);
      final content = find.byKey(const ValueKey('recording-content'));
      final amount = find.byKey(const ValueKey('recording-amount'));
      final details = find.byKey(const ValueKey('recording-details'));
      final keypad = find.byType(RecordingKeypad);
      final save = find.byKey(const ValueKey('recording-save'));
      expect(find.descendant(of: details, matching: amount), findsOneWidget);
      expect(find.byType(RecordingAmountCard), findsNothing);
      expect(find.byType(RecordingDetailsCard), findsNothing);
      expect(find.descendant(of: keypad, matching: save), findsOneWidget);
      expect(find.byType(RecordingActions), findsNothing);
      expect(find.byKey(const ValueKey('recording-save-next')), findsNothing);
      expect(
          tester.getCenter(save).dy,
          closeTo(
              tester
                  .getCenter(find.byKey(const ValueKey('recording-key-0')))
                  .dy,
              .1));
      expect(tester.getRect(keypad).top - tester.getRect(details).bottom,
          closeTo(8, .1));
      expect(tester.getRect(details).top - tester.getRect(content).bottom,
          closeTo(8, .1));
      expect(
          tester.getRect(find.byKey(const ValueKey('recording-dock'))).bottom,
          closeTo(size.height, .1));
      expect(
          find.byKey(const ValueKey('recording-note-compact')), findsNothing);
      final note = find.byKey(const ValueKey('recording-note'));
      final noteRect = tester.getRect(note);
      final keypadRect = tester.getRect(keypad);
      final contentRect = tester.getRect(content);
      await tester.enterText(note, 'QA 原位备注');
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pumpAndSettle();
      expect(tester.getRect(note), noteRect);
      expect(tester.getRect(keypad), keypadRect);
      expect(tester.getRect(content), contentRect);
      expect(find.byType(RecordingActions), findsNothing);
      const tallInset = 350.0;
      final keyboardTop = size.height - tallInset;
      expect(noteRect.bottom, greaterThan(keyboardTop));
      tester.view.viewInsets = const FakeViewPadding(bottom: tallInset);
      await tester.pumpAndSettle();
      expectNoteAboveKeyboard(tester, keyboardTop);
      expect(find.descendant(of: keypad, matching: save), findsOneWidget);
      expect(find.byType(RecordingActions), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('放弃本次记账？'), findsNothing);
      expect(tester.widget<TextField>(note).focusNode!.hasFocus, isFalse);
      expect(tester.getRect(note), noteRect);
      expect(tester.getRect(keypad), keypadRect);
      expect(tester.getRect(content), contentRect);
      expect(find.text('QA 原位备注'), findsOneWidget);
      expect(find.descendant(of: keypad, matching: save), findsOneWidget);
      expect(find.byType(RecordingActions), findsNothing);
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  inlineTransferTest('最终写入守卫拒绝同账户、跨币种和非法金额快照', (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repo)],
        child: Consumer(builder: (context, value, _) {
          ref = value;
          return const SizedBox();
        })));
    await tester.pump();
    AmountEditorResult draft(
            {double amount = 10,
            double? native = 10,
            String currency = 'CNY'}) =>
        (
          amount: amount,
          continueAdding: false,
          note: null,
          date: DateTime(2026, 10, 25),
          accountId: null,
          tagIds: [],
          pendingAttachments: [],
          financialDetailsJson: null,
          excludeFromStats: false,
          excludeFromBudget: false,
          currencyCode: currency,
          nativeAmount: native
        );
    for (final bad in [
      (to: cnyFrom, result: draft()),
      (to: usdTo, result: draft()),
      (to: cnyTo, result: draft(currency: 'USD')),
      (to: cnyTo, result: draft(amount: double.nan)),
      (to: cnyTo, result: draft(native: null)),
      (to: cnyTo, result: draft(native: double.infinity)),
      (to: cnyTo, result: draft(native: 0)),
      (to: cnyTo, result: draft(native: 11))
    ]) {
      await expectLater(
          persistTransferDraft(ref,
              ledgerId: 1,
              fromAccountId: cnyFrom,
              toAccountId: bad.to,
              result: bad.result,
              editingId: null,
              onCreated: (_) => fail('Invalid transfer must not create')),
          throwsStateError);
      expect(await db.select(db.transactions).get(), isEmpty);
    }
    // The editor was opened on ledger 1 before a move changed the live row.
    final target = await repo.createLedger(name: '转入账本');
    final id = await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 28,
        happenedAt: DateTime(2026, 10, 25),
        note: 'old entry');
    await repo.moveTransactionsLocally(
        sourceLedgerId: 1, targetLedgerId: target, transactionIds: {id});
    await expectLater(
        persistTransferDraft(ref,
            ledgerId: 1,
            fromAccountId: cnyFrom,
            toAccountId: cnyTo,
            result: draft(),
            editingId: id,
            onCreated: (_) => fail('an edit must not create')),
        throwsStateError);
    final moved = await repo.getTransactionById(id);
    expect(
        (moved?.ledgerId, moved?.amount, moved?.type), (target, 28, 'expense'));
  });
}
