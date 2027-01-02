import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/credit_statement_store.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/home/widgets/home_reminders.dart';
import 'package:beecount/pages/transaction/transaction_editor_page.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/budget_providers.dart';
import 'package:beecount/providers/local_day_provider.dart';
import 'package:beecount/utils/credit_card_statement.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late BeeDatabase db;
  late LocalRepository repo;
  late int bank, card, disabledCard;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'auto_sync': false,
      HomeReminderPolicy.budgetKey: true,
    });
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'日常','CNY')");
    bank = await repo.createAccount(
        ledgerId: 1, name: '还款储蓄卡', type: 'bank_card', initialBalance: 500);
    final day = DateTime.now().day.clamp(1, 28);
    Future<int> createCard(String name) => repo.createAccount(
        ledgerId: 1,
        name: name,
        type: 'credit_card',
        initialBalance: -120,
        billingDay: day,
        paymentDueDay: day);
    card = await createCard('日常信用卡');
    disabledCard = await createCard('未开启提醒的卡');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('cc_reminder_enabled_$card', true);
    await prefs.setInt('cc_reminder_days_$card', 0);
  });

  tearDown(() => db.close());

  Future<void> open(WidgetTester tester,
      {DateTime? today, Locale locale = const Locale('zh')}) async {
    await tester.pumpWidget(ProviderScope(
        overrides: [
          if (today != null) ...[
            localDayProvider.overrideWithValue(today),
            creditCardStatementClockProvider.overrideWithValue(() => today),
          ],
          databaseProvider.overrideWithValue(db),
          repositoryProvider.overrideWithValue(repo),
          syncServiceProvider.overrideWithValue(LocalOnlySyncService()),
          beecountCloudProviderInstance.overrideWith((ref) async => null),
          budgetOverviewProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
            theme: beeTheme().copyWith(platform: TargetPlatform.android),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
                body: HomeReminders(onAnnual: (_) {}, onBudget: () {})))));
    await tester.pumpAndSettle();
  }

  testWidgets('多张卡独立提醒，隐藏金额和切换到他人账本时保护隐私', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,is_shared,my_role) VALUES(2,'他人账本','CNY',1,'editor')");
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('cc_reminder_enabled_$disabledCard', true);
    await open(tester);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeReminders)),
        listen: false);
    final first = find.byKey(ValueKey('home-credit-reminder-$card'));
    final second = find.byKey(ValueKey('home-credit-reminder-$disabledCard'));
    try {
      expect(first, findsOneWidget);
      expect(second, findsOneWidget);
      container.read(hideAmountsProvider.notifier).state = true;
      await tester.pumpAndSettle();
      expect(find.textContaining('120.00'), findsNothing);
      expect(find.textContaining('••••'), findsNWidgets(2));
      expect(
          tester
              .widget<TextButton>(
                  find.descendant(of: first, matching: find.byType(TextButton)))
              .onPressed,
          isNull);

      await repo.addTransaction(
          ledgerId: 1,
          type: 'transfer',
          accountId: bank,
          toAccountId: disabledCard,
          amount: 1,
          happenedAt: DateTime.now());
      container.read(statsRefreshProvider.notifier).state++;
      await tester.pumpAndSettle();
      expect(first, findsOneWidget);
      expect(second, findsNothing);

      container.read(currentLedgerIdProvider.notifier).state = 2;
      await tester.pumpAndSettle();
      expect(first, findsNothing);
      container.read(currentLedgerIdProvider.notifier).state = 1;
      await tester.pumpAndSettle();
      expect(first, findsOneWidget);
      await prefs.setBool('cc_reminder_enabled_$card', false);
      container.read(statsRefreshProvider.notifier).state++;
      await tester.pumpAndSettle();
      expect(first, findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('首页已还款直接确认本机本期，不新增流水或改余额，可撤销', (tester) async {
    const rule = CreditBillingDayRule.currentCycle;
    await CreditCardBillingRuleStore.save(card, rule);
    final changes = (await db.select(db.localChanges).get()).length;
    final reminder = find.byKey(ValueKey('home-credit-reminder-$card'));
    await open(tester);
    try {
      final button = find.descendant(of: reminder, matching: find.text('已还款'));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(TransactionEditorPage), findsNothing);
      expect(reminder, findsNothing);
      expect(find.textContaining('已确认还清'), findsOneWidget);
      final saved =
          await LocalRepository(db).getCreditCardStatement(card, rule: rule);
      expect(saved?.confirmedPaid, isTrue);
      expect(saved?.remainingDue, 0);
      expect(await repo.getCreditCardStatement(card), isNull);
      expect(await repo.getAccountBalance(card), -120);
      expect(await repo.getTransactionsByLedger(1), isEmpty);
      expect((await db.select(db.localChanges).get()).length, changes);

      await tester.tap(find.text('撤销'));
      await tester.pumpAndSettle();
      expect(reminder, findsOneWidget);
      expect(await repo.getCreditCardStatement(card, rule: rule), isNull);
      expect(await repo.getTransactionsByLedger(1), isEmpty);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('确认后若银行金额已另行修改，首页撤销不能覆盖新值', (tester) async {
    final account = (await repo.getAccount(card))!;
    final store = await CreditStatementStore.open();
    const rule = CreditBillingDayRule.nextCycle;
    await open(tester);
    try {
      await tester.tap(find.text('已还款'));
      await tester.pumpAndSettle();
      final saved = (await repo.getCreditCardStatement(card))!;
      const revised = (amountMinor: 9999, confirmedPaid: true);
      expect(
          await store.save(account, saved.cycle.statementDate, rule,
              expected: saved.adjustment, next: revised),
          isTrue);
      await tester.tap(find.text('撤销'));
      await tester.pumpAndSettle();
      expect(store.read(account, saved.cycle.statementDate, rule), revised);
      expect(find.text('已还款'), findsNothing);
      expect(await repo.getTransactionsByLedger(1), isEmpty);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    }
  });

  for (final (locale, label) in [
    (const Locale('zh'), '上期待还'),
    (const Locale('zh', 'TW'), '上期待還'),
    (const Locale('en'), 'Previous statement due'),
  ]) {
    testWidgets('仅确认上期手填账单，保留原出账额和本期状态 $locale', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final today = DateTime(2027, 1, 2);
      final date = DateTime(2026, 11, 22);
      const rule = CreditBillingDayRule.nextCycle;
      await db.customStatement(
          'UPDATE accounts SET billing_day=22, payment_due_day=10 WHERE id=?',
          [card]);
      final account = (await repo.getAccount(card))!;
      await repo.addTransaction(
          ledgerId: 1,
          type: 'transfer',
          accountId: bank,
          toAccountId: card,
          amount: 20,
          happenedAt: DateTime(2026, 12, 5));
      const original = (amountMinor: 8500, confirmedPaid: false);
      final store = await CreditStatementStore.open();
      expect(
          await store.save(account, date, rule,
              expected: noStatementAdjustment, next: original),
          isTrue);
      await open(tester, today: today, locale: locale);
      try {
        final l =
            AppLocalizations.of(tester.element(find.byType(HomeReminders)));
        expect(find.textContaining(label), findsOneWidget);
        expect(find.textContaining('65.00'), findsOneWidget);
        await tester.tap(find.text(l.creditCardReminderPaid));
        await tester.pumpAndSettle();
        expect(find.byType(TransactionEditorPage), findsNothing);
        expect(find.textContaining(label), findsNothing);
        expect(store.read(account, date, rule),
            (amountMinor: 8500, confirmedPaid: true));
        final current = (await repo.getCreditCardStatement(card, now: today))!;
        expect(current.adjustment, noStatementAdjustment);
        expect(current.remainingDue, 100);
        expect(await repo.getTransactionsByLedger(1), hasLength(1));
        await tester.tap(find.text(l.billCardUndo));
        await tester.pumpAndSettle();
        expect(store.read(account, date, rule), original);
        expect(find.textContaining('65.00'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 3));
      }
    });
  }

  testWidgets('首页到期提醒不能关闭，取消后保留，部分还款即消失，撤销后恢复', (tester) async {
    tester.view.physicalSize = const Size(398, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final reminder = find.byKey(ValueKey('home-credit-reminder-$card'));
    final editor = find.byType(TransactionEditorPage);
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> openRepayment() async {
      await tap(find.descendant(of: reminder, matching: find.text('日常信用卡')));
      final page = tester.widget<TransactionEditorPage>(editor);
      expect(page.initialKind, 'transfer');
      expect(page.initialToAccountId, card);
      expect(page.initialAmount, 120);
      final pair = find.byType(BeeTransferAccountPair);
      expect(tester.widget<BeeTransferAccountPair>(pair).toName, '日常信用卡');
      await tap(
          find.descendant(of: pair, matching: find.byType(BeeMenuRow)).first);
      await tap(find.byKey(ValueKey('account-grid-item-$bank')));
    }

    try {
      await open(tester);
      expect(reminder, findsOneWidget);
      expect(find.byKey(ValueKey('home-credit-reminder-$disabledCard')),
          findsNothing);
      final close =
          MaterialLocalizations.of(tester.element(reminder)).closeButtonTooltip;
      expect(find.descendant(of: reminder, matching: find.byTooltip(close)),
          findsNothing);
      expect(find.descendant(of: reminder, matching: find.byType(Dismissible)),
          findsNothing);

      await openRepayment();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(find.text('确定'));
      expect(reminder, findsOneWidget);
      expect(await repo.getTransactionsByLedger(1), isEmpty);

      await openRepayment();
      await tap(find.byKey(const ValueKey('recording-key-⌫')));
      await tap(find.byKey(const ValueKey('recording-save')));
      expect(editor, findsNothing);
      final partial = (await repo.getTransactionsByLedger(1)).single;
      expect(partial.type, 'transfer');
      expect(partial.accountId, bank);
      expect(partial.toAccountId, card);
      expect(partial.amount, 12);
      expect(await repo.getAccountBalance(card), -108);
      expect(reminder, findsNothing);
      await repo.deleteTransaction(partial.id);
      final container = ProviderScope.containerOf(
          tester.element(find.byType(HomeReminders)),
          listen: false);
      container.read(statsRefreshProvider.notifier).state++;
      await tester.pumpAndSettle();
      expect(reminder, findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }
  });
}
