import 'package:beecount/pages/auth/splash_page.dart';
import 'package:beecount/pages/main/home_page.dart';
import 'package:beecount/pages/transaction/transaction_editor_page.dart';
import 'package:beecount/app.dart';
import 'package:beecount/cloud/sync_service.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/reimbursement_activity.dart';
import 'package:beecount/providers/recording_preferences.dart';
import 'package:beecount/providers/reimbursement_provider.dart';
import 'package:beecount/providers/security_providers.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/services/platform/app_link_service.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

void main() {
  final now = DateTime.now();
  final currentMonth = DateTime(now.year, now.month);
  final previousMonth = DateTime(now.year, now.month - 1);
  late BeeDatabase db;
  late LocalRepository repo;
  late ProviderContainer container;
  setUp(() async {
    SharedPreferences.setMockInitialValues(
        {'auto_sync': false, 'openRecordingOnLaunch': true});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    container = ProviderContainer(overrides: [
      reimbursementActivityProvider(1)
          .overrideWith((ref) => Stream.value(ReimbursementActivity([]))),
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(repo),
      currentLedgerIdProvider.overrideWith((ref) => 1),
      selectedMonthProvider.overrideWith((ref) => currentMonth),
      syncServiceProvider.overrideWithValue(LocalOnlySyncService()),
      beecountCloudProviderInstance.overrideWith((ref) async => null),
    ]);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'QA cold lifecycle','CNY')");
    // 本月首日一笔，其余都在上月。排除统计以免跨年时弹出年度报告。
    for (var i = 0; i < 15; i++) {
      await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 10,
        happenedAt: DateTime(now.year, now.month, 1 - i),
        excludeFromStats: true,
      );
    }
    container.read(appInitStateProvider.notifier).state = AppInitState.ready;
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  testWidgets('安卓直接记账：冷启动和返回键退出后首帧打开，切换任务保留原页和草稿', (tester) async {
    final oldInterval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    const quickActions = MethodChannel('plugins.flutter.io/quick_actions');
    const homeWidget = MethodChannel('home_widget');
    const task = MethodChannel('com.beecount.task');
    final backgroundCalls = <bool>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(quickActions, (_) async => null);
    messenger.setMockMethodCallHandler(task, (call) async {
      if (call.method == 'background') {
        backgroundCalls.add(call.arguments as bool);
        return true;
      }
      return false;
    });
    messenger.setMockMethodCallHandler(
        homeWidget,
        (call) async =>
            call.method == 'getInstalledWidgets' ? <dynamic>[] : null);
    tester.view.physicalSize = const Size(398, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final editors = find.byType(TransactionEditorPage, skipOffstage: false);

    // 数据库读取在真实事件循环上执行，路由动画则由测试时钟推进。
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)));
      }
    }

    final lifecycle = tester.binding.handleAppLifecycleStateChanged;

    Future<void> resume({
      bool paused = true,
      bool fromBackExit = false,
      VoidCallback? whilePaused,
      VoidCallback? onFirstFrame,
    }) async {
      lifecycle(AppLifecycleState.inactive);
      if (paused) {
        lifecycle(AppLifecycleState.hidden);
        lifecycle(AppLifecycleState.paused);
        whilePaused?.call();
        await tester.pump(const Duration(milliseconds: 100));
      }
      // MainActivity 在 super.onResume 之前通知 Flutter，窗口稍后才获焦。
      if (fromBackExit) {
        const codec = StandardMethodCodec();
        final data =
            codec.encodeMethodCall(const MethodCall('onBackExitReturn'));
        await messenger.handlePlatformMessage(task.name, data, (_) {});
      }
      if (paused) {
        lifecycle(AppLifecycleState.hidden);
        lifecycle(AppLifecycleState.inactive);
      }
      await tester.pump();
      onFirstFrame?.call();
      lifecycle(AppLifecycleState.resumed);
      await settle();
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(editors, findsNothing);
    }

    ScrollController journal() =>
        tester.widget<FlutterListView>(find.byType(FlutterListView)).controller!;

    Future<void> browseHistory() async {
      journal().jumpTo(580);
      await settle();
      expect(journal().offset, greaterThan(0));
      expect(container.read(selectedMonthProvider), previousMonth);
    }

    void expectHomeReset() {
      expect(container.read(selectedMonthProvider), currentMonth);
      expect(journal().offset, 0);
    }

    try {
      // 生产启动阶段已预读开关。即使初始化早于窗口获焦，也不能先显示首页。
      await container.read(openRecordingOnLaunchProvider.future);
      lifecycle(AppLifecycleState.inactive);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: beeTheme(),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const BeeApp())));
      await settle();
      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
      lifecycle(AppLifecycleState.resumed);
      await settle();
      expect(editors, findsOneWidget, reason: '冷启动只打开一个编辑器');
      await back();
      await resume(paused: false);
      expect(editors, findsNothing, reason: '短暂失焦后恢复不应打开记账页');
      await browseHistory();
      final offset = journal().offset;
      await resume();
      expect(editors, findsNothing, reason: 'Home 或最近任务切换后应保留首页');
      expect(container.read(selectedMonthProvider), previousMonth);
      expect(journal().offset, offset, reason: '普通任务切换应保留明细阅读位置');

      for (final paused in [true, false]) {
        if (!paused) {
          // 列表已经在顶部，只有月份需要复位。
          container.read(selectedMonthProvider.notifier).state = previousMonth;
          await tester.pump();
        }
        final calls = backgroundCalls.length;
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(backgroundCalls.length, calls + 1, reason: '只有首页返回才将任务移到后台');
        expect(backgroundCalls.last, isTrue, reason: '重开要记账时不应保存首页快照');
        await resume(
          paused: paused,
          fromBackExit: true,
          onFirstFrame: () {
            expect(find.byType(TransactionEditorPage), findsOneWidget,
                reason: '窗口获焦前第一帧就应显示记账页');
            expect(find.byType(HomePage), findsNothing, reason: '不能闪现首页');
            final route =
                ModalRoute.of(tester.element(editors))! as TransitionRoute;
            expect(route.transitionDuration, Duration.zero);
            expect(route.reverseTransitionDuration,
                const Duration(milliseconds: 300));
          },
        );
        expect(editors, findsOneWidget, reason: '获焦时不可再次打开记账页');
        await back();
        expectHomeReset();
        await resume();
        expect(editors, findsNothing, reason: '返回退出只消费一次');
      }

      final nav = Navigator.of(tester.element(find.byType(BeeApp)));
      nav.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('普通子页'))));
      await settle();
      await resume(onFirstFrame: () {
        expect(find.text('普通子页'), findsOneWidget);
      });
      expect(editors, findsNothing, reason: '切换应用不能抢占子页');
      expect(find.text('普通子页'), findsOneWidget);
      await back();
      expect(backgroundCalls, [true, true], reason: '返回上一级不等于退出应用');

      final setting = container.read(openRecordingOnLaunchProvider.notifier);
      await setting.setEnabled(false);
      await browseHistory();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(backgroundCalls.last, isFalse, reason: '关闭直接记账时保留系统任务预览');
      await resume();
      expect(editors, findsNothing, reason: '关闭直接记账后应立即生效');
      expectHomeReset();
      await setting.setEnabled(true);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app_lock_enabled', true);
      container.read(appLockEnabledProvider.notifier).state = true;
      await resume(
          fromBackExit: true,
          onFirstFrame: () {
            expect(editors, findsNothing, reason: '未完成应用锁检查前不得抢先进入记账页');
          });
      expect(container.read(isAppLockedProvider), isTrue);
      expect(editors, findsNothing, reason: '锁定期间不能在锁屏下方打开记账页');
      container.read(isAppLockedProvider.notifier).state = false;
      await tester.pump();
      expect(find.byType(TransactionEditorPage), findsOneWidget,
          reason: '解锁第一帧直接记账');
      expect(find.byType(HomePage), findsNothing);
      await settle();
      expect(editors, findsOneWidget, reason: '解锁后只补开一次');
      await back();
      await resume();
      expect(container.read(isAppLockedProvider), isTrue);
      container.read(isAppLockedProvider.notifier).state = false;
      await settle();
      expect(editors, findsNothing, reason: '切换应用再解锁仍应显示原页');
      container.read(appLockEnabledProvider.notifier).state = false;
      await prefs.setBool('app_lock_enabled', false);

      for (final interrupted in [false, true]) {
        await resume(
            fromBackExit: true,
            whilePaused: () {
              container.read(pendingNewTransactionTypeProvider.notifier).state =
                  'income';
              container.read(pendingAppLinkActionProvider.notifier).state =
                  AppLinkAction.newTransaction;
            });
        if (interrupted) {
          // 首次恢复只推进 600 ms，深链已经落盘，尚未到 700 ms 的派发时间。
          expect(container.read(pendingAppLinkActionProvider), isNull);
          expect(prefs.containsKey('pending_deeplink_action'), isTrue);
          expect(editors, findsNothing);
          await resume();
          expect(editors, findsNothing, reason: '第二次恢复应等待仍有效的深链，不先弹支出页');
        }
        await settle();
        expect(editors, findsOneWidget, reason: '深链打开收入页时不叠加默认支出页');
        expect(tester.widget<TransactionEditorPage>(editors).initialKind,
            'income');
        expect(prefs.containsKey('pending_deeplink_action'), isFalse);
        await back();
      }

      await resume(fromBackExit: true);
      expect(editors, findsOneWidget);
      expect(
          tester.widget<TransactionEditorPage>(editors).initialKind, 'expense',
          reason: '下一次普通恢复不能重放收入深链');
      final editor = tester.state(editors);
      final amount = find.byKey(const ValueKey('recording-amount'));
      await tester.tap(find.byKey(const ValueKey('recording-key-8')));
      await tester.pump();
      final value = tester.widget<Text>(amount).data;
      expect(value, contains('8'));
      final note = find.byKey(const ValueKey('recording-note'));
      await tester.enterText(note, '未保存的午餐');
      await tester.pump();
      await resume();
      expect(editors, findsOneWidget, reason: '已有草稿时不能再压入新页面');
      nav.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('草稿上的选择页'))));
      await settle();
      await resume();
      expect(find.text('草稿上的选择页'), findsOneWidget);
      expect(editors, findsOneWidget, reason: '草稿仍在路由栈内时不重复打开');
      await tester.binding.handlePopRoute();
      await settle();
      expect(tester.state(editors), same(editor));
      expect(tester.widget<Text>(amount).data, value);
      expect(tester.widget<TextField>(note).controller!.text, '未保存的午餐');
      nav.pop();
      await settle();
      expect(editors, findsNothing);

      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      VisibilityDetectorController.instance.updateInterval = oldInterval;
      messenger.setMockMethodCallHandler(quickActions, null);
      messenger.setMockMethodCallHandler(homeWidget, null);
      messenger.setMockMethodCallHandler(task, null);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
