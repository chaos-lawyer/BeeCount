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
  late int ledgerId, categoryId;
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
    service = PageRuleLedger(container, clock: () => now);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<String> receipt({bool uncertain = false}) async {
    final options = await service.handle({'op': 'options'});
    final ledger = (options['ledgers'] as List).first as Map;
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
        'ledgerId': ledgerId,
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
      'amountCents': 2850,
      'channel': '微信钱包',
      'mode': 'silent',
      'safe': !uncertain,
      'orderHash': 'a' * 64,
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
        home: Scaffold(
            body: MediaQuery(
          data: MediaQueryData(
              size: Size(width, 768), textScaler: TextScaler.linear(scale)),
          child: Column(children: [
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
        )),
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
}
