import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/ai/task_center/ai_task_center_page.dart';
import 'package:beecount/pages/main/home/widgets/home_pending_billing.dart';
import 'package:beecount/pages/main/home/widgets/home_reminders.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/security_providers.dart';
import 'package:beecount/services/ai/task_center/ai_task_models.dart';
import 'package:beecount/services/automation/page_rule_ledger.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late ProviderContainer container;
  late PageRuleLedger service;
  late int ledgerId, categoryId, receiptNumber;
  final now = DateTime(2026, 12, 29, 13, 28);
  final card = find.byKey(const ValueKey('home-pending-billing'));
  final ignore = find.byKey(const ValueKey('home-pending-ignore'));
  final confirm = find.byKey(const ValueKey('home-pending-confirm'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    ledgerId = await repo.createLedger(name: '日常账本');
    await repo.createAccount(ledgerId: ledgerId, name: '微信钱包');
    categoryId = await repo.createCategory(name: '餐饮', kind: 'expense');
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo),
      currentLedgerIdProvider.overrideWith((_) => ledgerId),
    ]);
    receiptNumber = 0;
    service = PageRuleLedger(container,
        clock: () => now.add(Duration(seconds: receiptNumber)));
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<String> receipt({
    bool uncertain = false,
    int cents = 2850,
    int? inLedger,
  }) async {
    receiptNumber++;
    final options = await service.handle({'op': 'options'});
    final ledger = (options['ledgers'] as List)
        .cast<Map>()
        .singleWhere((e) => e['id'] == (inLedger ?? ledgerId));
    final account = (ledger['accounts'] as List).first as Map;
    final category = (ledger['categories'] as List).first as Map;
    final result = await service.handle({
      'op': 'bill',
      'app': 'wechat',
      'page': 'success',
      'ruleId': 'sample',
      'rule': {
        'id': 'sample',
        'app': 'wechat',
        'page': 'success',
        'name': '微信支付',
        'enabled': true,
        'verified': true,
        'owner': options['owner'],
        'ledgerId': ledger['id'],
        'ledgerKey': ledger['key'],
        'currency': 'CNY',
        'accountId': account['id'],
        'accountKey': account['key'],
        'channel': '微信钱包',
        'categoryId': categoryId,
        'categoryKey': category['key'],
      },
      'occurredAt': now.millisecondsSinceEpoch - 3000,
      'capturedAt': now.millisecondsSinceEpoch,
      'merchant': '合成面馆',
      'amountCents': cents,
      'channel': '微信钱包',
      'mode': 'silent',
      'safe': !uncertain,
      'orderHash': receiptNumber.toRadixString(16).padLeft(64, '0'),
      'reason': '',
    });
    expect(result['status'], 'pending');
    return result['taskId'] as String;
  }

  Future<void> aiDrafts(int ledger, String id) async {
    await db
        .into(db.aiRecognitionTasks)
        .insert(AiRecognitionTasksCompanion.insert(
          id: id,
          sourceType: AiTaskSourceType.screenshot,
          status: AiTaskStatus.pendingReview,
          landingMode: AiTaskLandingMode.review,
          targetLedgerId: ledger,
        ));
    for (var i = 0; i < 2; i++) {
      await db.into(db.aiRecognitionDrafts).insert(
          AiRecognitionDraftsCompanion.insert(
              id: '$id-$i',
              taskId: id,
              type: 'expense',
              amount: 15.5 + i,
              categoryName: const Value('餐饮'),
              categoryId: Value(categoryId),
              currencyCode: const Value('CNY'),
              sortIndex: Value(i),
              note: const Value('合成早餐'),
              ledgerId: ledger,
              happenedAt: now,
              status: AiDraftStatus.pending));
    }
  }

  Future<void> mount(WidgetTester tester,
      {String lang = 'zh',
      double width = 398,
      double scale = 1,
      bool reminders = false}) async {
    tester.view.physicalSize = Size(width, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(lang),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: beeTheme().copyWith(platform: TargetPlatform.android),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Column(children: [
            Consumer(
                builder: (_, ref, __) => HomePendingBilling(
                    ledgerId: ref.watch(currentLedgerIdProvider))),
            if (reminders)
              HomeReminders(
                  pendingInOverview: true,
                  now: now,
                  onBudget: () {},
                  onMonthly: (_) {},
                  onAnnual: (_) {},
                  onAiTasks: () {}),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  }

  testWidgets('静默页面待办在首页仅出现一次，取消不写账，保存一笔后移除', (tester) async {
    await receipt();
    await mount(tester, reminders: true);
    expect(card, findsOneWidget);
    expect(find.byKey(const ValueKey('home-ai-task-banner')), findsNothing);
    expect(find.text('1 笔待确认'), findsOneWidget);
    expect(find.textContaining('28.50'), findsOneWidget);
    expect(find.text('合成面馆'), findsNothing);
    for (final button in ['取消', '保存']) {
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.textContaining('合成面馆'), findsOneWidget);
      expect(await db.select(db.transactions).get(), isEmpty);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }
    expect(card, findsNothing);
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.amount, 28.5);
    expect(tx.ledgerId, ledgerId);
    await close(tester);
  });

  testWidgets('审核期间通知先处理时不重复入账', (tester) async {
    final id = await receipt();
    await mount(tester);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    await service.handle({'op': 'confirm', 'taskId': id});
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), hasLength(1));
    expect(card, findsNothing);
    await close(tester);
  });

  testWidgets('两笔同额但订单不同的页面账单都展示，隐藏金额与锁屏保护全部待办', (tester) async {
    await receipt();
    await receipt();
    await mount(tester);
    expect(find.text('2 笔待确认'), findsOneWidget);
    expect(find.textContaining('28.50'), findsNWidgets(2));
    expect(find.text('合成面馆'), findsNothing);
    expect(ignore, findsNWidgets(2));
    container.read(hideAmountsProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(find.textContaining('28.50'), findsNothing);
    expect(find.text('餐饮'), findsNothing);
    expect(ignore, findsNothing);
    container.read(isAppLockedProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(find.text('2 笔待确认'), findsNothing);
    await close(tester);
  });

  testWidgets('三笔逐行展示，确认第二笔时又收到第四笔，只保存原先选中的订单', (tester) async {
    await receipt(cents: 1101);
    final target = await receipt(cents: 2202);
    await receipt(cents: 3303);
    await mount(tester);
    expect(find.text('3 笔待确认'), findsOneWidget);
    expect(confirm.hitTestable(), findsNWidgets(3));
    for (final amount in ['11.01', '22.02', '33.03']) {
      expect(find.textContaining(amount), findsOneWidget);
    }
    await tester.tap(confirm.at(1));
    await tester.pumpAndSettle();
    await receipt(cents: 4404);
    await tester.pumpAndSettle();
    expect(find.textContaining('22.02'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.amount, 22.02);
    final drafts = await db.select(db.aiRecognitionDrafts).get();
    expect(drafts.singleWhere((d) => d.taskId == target).confirmedTransactionId,
        tx.id);
    expect(find.textContaining('22.02'), findsNothing);
    expect(find.textContaining('44.04'), findsOneWidget);
    expect(find.text('3 笔待确认'), findsOneWidget);
    await close(tester);
  });

  testWidgets('四笔页面待办折叠，专页只处理本账本页面账单，忽略一笔后首页恢复三行', (tester) async {
    final other = await repo.createLedger(name: '其他');
    await receipt(cents: 1101);
    await receipt(cents: 2202);
    await receipt(cents: 3303);
    final newest = await receipt(cents: 4404);
    await receipt(cents: 5505, inLedger: other);
    await aiDrafts(ledgerId, 'ai');
    await mount(tester, reminders: true);
    expect(find.text('4 笔待确认'), findsOneWidget);
    expect(find.text('2 笔待确认'), findsOneWidget);
    expect(find.textContaining('15.50'), findsOneWidget);
    expect(find.textContaining('44.04'), findsNothing);
    expect(find.textContaining('55.05'), findsNothing);
    expect(find.byKey(const ValueKey('home-ai-task-banner')), findsNothing);
    expect(ignore, findsOneWidget);
    expect(confirm, findsOneWidget);

    await tester.tap(find.text('4 笔待确认'));
    await tester.pumpAndSettle();
    expect(find.byType(AiTaskCenterPage), findsOneWidget);
    expect(find.textContaining('44.04'), findsOneWidget);
    expect(find.textContaining('55.05'), findsNothing);
    expect(find.textContaining('15.50'), findsNothing);
    expect(find.text('全部确认入账'), findsNothing);
    expect(find.text('修改'), findsWidgets);
    await tester.tap(find.text('忽略').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('44.04'), findsNothing);
    expect(find.textContaining('33.03'), findsOneWidget);
    final drafts = await db.select(db.aiRecognitionDrafts).get();
    expect(
        drafts.singleWhere((d) => d.status == AiDraftStatus.discarded).taskId,
        newest);
    expect(await db.select(db.transactions).get(), isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('3 笔待确认'), findsOneWidget);
    expect(find.text('2 笔待确认'), findsOneWidget);
    expect(ignore, findsNWidgets(4));
    for (final amount in ['11.01', '22.02', '33.03', '15.50']) {
      expect(find.textContaining(amount), findsOneWidget);
    }
    container.read(currentLedgerIdProvider.notifier).state = other;
    await tester.pumpAndSettle();
    expect(find.text('1 笔待确认'), findsOneWidget);
    expect(find.textContaining('55.05'), findsOneWidget);
    expect(find.textContaining('15.50'), findsNothing);
    expect(ignore, findsOneWidget);
    await close(tester);
  });

  testWidgets('警告草稿进入任务中心，忽略单项不生成账单', (tester) async {
    await receipt(uncertain: true);
    await mount(tester);
    expect(find.text('去确认'), findsOneWidget);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.byType(AiTaskCenterPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(ignore);
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect((await db.select(db.aiRecognitionDrafts).get()).single.status,
        AiDraftStatus.discarded);
    expect(await db.select(db.transactions).get(), isEmpty);
    await close(tester);
  });

  testWidgets('按当前账本显示 AI 批次，忽略只处理当前一笔，隐私模式不显示金额与分类', (tester) async {
    final other = await repo.createLedger(name: '其他');
    await aiDrafts(ledgerId, 'ai');
    await mount(tester);
    expect(find.text('2 笔待确认'), findsOneWidget);
    expect(find.textContaining('15.50'), findsOneWidget);
    await tester.tap(ignore);
    await tester.pumpAndSettle();
    expect(find.text('1 笔待确认'), findsOneWidget);
    expect(find.textContaining('16.50'), findsOneWidget);
    container.read(hideAmountsProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(find.textContaining('16.50'), findsNothing);
    expect(find.text('餐饮'), findsNothing);
    expect(find.text('••••'), findsOneWidget);
    expect(ignore, findsNothing);
    container.read(isAppLockedProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    container.read(isAppLockedProvider.notifier).state = false;
    container.read(currentLedgerIdProvider.notifier).state = other;
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(await db.select(db.transactions).get(), isEmpty);
    await close(tester);
  });

  testWidgets('窄屏英文大字保留全部按钮', (tester) async {
    await receipt();
    await mount(tester, lang: 'en', width: 320, scale: 1.5);
    expect(ignore.hitTestable(), findsOneWidget);
    expect(confirm.hitTestable(), findsOneWidget);
    await close(tester);
  });

  testWidgets('点较早回单金额进入专页时置顶该笔，确认只处理对应草稿', (tester) async {
    final target = await receipt(cents: 1101);
    await receipt(cents: 2202);
    await mount(tester);
    await tester.tap(find.textContaining('11.01'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.textContaining('11.01')).dy,
        lessThan(tester.getTopLeft(find.textContaining('22.02')).dy));
    await tester.tap(find.text('确认入账').first);
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.amount, 11.01);
    final drafts = await db.select(db.aiRecognitionDrafts).get();
    expect(drafts.singleWhere((d) => d.taskId == target).confirmedTransactionId,
        tx.id);
    expect(find.text('1 笔待确认'), findsOneWidget);
    expect(find.textContaining('22.02'), findsOneWidget);
    await close(tester);
  });

  testWidgets('折叠列表隐藏金额，显式查看后可逐笔处理到空列表', (tester) async {
    for (var n = 1; n <= 4; n++) {
      await receipt(cents: n * 1001);
    }
    container.read(hideAmountsProvider.notifier).state = true;
    await mount(tester, lang: 'en', width: 320, scale: 1.5);
    expect(confirm, findsNothing);
    expect(ignore, findsNothing);
    await tester.tap(find.text('4 to review'));
    await tester.pumpAndSettle();
    expect(find.textContaining('40.04'), findsNothing);
    expect(find.text('Ignore'), findsNothing);
    await tester.tap(find.text('Show amounts'));
    await tester.pumpAndSettle();
    expect(find.textContaining('40.04'), findsOneWidget);
    for (var n = 4; n > 0; n--) {
      expect(find.text('$n to review'), findsOneWidget);
      await tester.tap(find.text('Ignore').first);
      await tester.pumpAndSettle();
    }
    expect(find.text('0 to review'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    await close(tester);
  });
}
