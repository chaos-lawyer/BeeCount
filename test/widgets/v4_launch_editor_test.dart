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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

void main() {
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
      selectedMonthProvider.overrideWith((ref) => DateTime(2026, 10)),
      syncServiceProvider.overrideWithValue(LocalOnlySyncService()),
      beecountCloudProviderInstance.overrideWith((ref) async => null),
    ]);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'QA cold lifecycle','CNY')");
    container.read(appInitStateProvider.notifier).state = AppInitState.ready;
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  testWidgets('安卓直接记账：冷启动一次，真正从后台返回时打开，保留已有草稿和子页', (tester) async {
    final oldInterval = VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    const quickActions = MethodChannel('plugins.flutter.io/quick_actions');
    const homeWidget = MethodChannel('home_widget');
    const task = MethodChannel('com.beecount.task');
    var hasEntryTarget = false;
    var quickReturn = false;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(quickActions, (_) async => null);
    messenger.setMockMethodCallHandler(task, (call) async {
      if (call.method == 'hasEntryTarget') return hasEntryTarget;
      if (call.method != 'consumeQuickReturn') return null;
      final result = quickReturn;
      quickReturn = false;
      return result;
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

    Future<void> resume({bool paused = true, VoidCallback? whilePaused}) async {
      final lifecycle = tester.binding.handleAppLifecycleStateChanged;
      lifecycle(AppLifecycleState.inactive);
      if (paused) {
        lifecycle(AppLifecycleState.hidden);
        lifecycle(AppLifecycleState.paused);
        whilePaused?.call();
        await tester.pump(const Duration(milliseconds: 100));
        lifecycle(AppLifecycleState.hidden);
        lifecycle(AppLifecycleState.inactive);
      }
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

    try {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: beeTheme(),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const BeeApp())));
      await settle();
      expect(editors, findsOneWidget, reason: '冷启动只打开一个编辑器');
      await back();
      await resume(paused: false);
      expect(editors, findsNothing, reason: '短暂失焦后恢复不应打开记账页');

      quickReturn = true;
      await resume(paused: false);
      expect(editors, findsOneWidget, reason: '桌面动画结束前快速返回也应打开记账页');
      await back();
      await resume(paused: false);
      expect(editors, findsNothing, reason: '一次快速返回仅触发一次');

      for (var i = 1; i <= 2; i++) {
        await resume();
        expect(editors, findsOneWidget, reason: '第 $i 次从后台恢复');
        await back();
      }

      final nav = Navigator.of(tester.element(find.byType(BeeApp)));
      nav.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('普通子页'))));
      await settle();
      expect(find.text('普通子页'), findsOneWidget);
      await resume();
      expect(editors, findsOneWidget, reason: '后台前位于子页也应打开记账页');
      expect(find.text('普通子页'), findsNothing);
      await back();
      expect(find.text('普通子页'), findsOneWidget, reason: '关闭后回到原子页');
      await back();

      final setting = container.read(openRecordingOnLaunchProvider.notifier);
      await setting.setEnabled(false);
      await resume();
      expect(editors, findsNothing, reason: '关闭直接记账后应立即生效');

      await setting.setEnabled(true);
      hasEntryTarget = true;
      await resume();
      expect(editors, findsNothing, reason: '选择器返回有指定目标，不抢占页面');
      hasEntryTarget = false;
      await resume();
      expect(editors, findsOneWidget, reason: '下一次普通恢复仍应打开记账页');
      await back();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app_lock_enabled', true);
      container.read(appLockEnabledProvider.notifier).state = true;
      await resume();
      expect(container.read(isAppLockedProvider), isTrue);
      expect(editors, findsNothing, reason: '锁定期间不能在锁屏下方打开记账页');
      container.read(isAppLockedProvider.notifier).state = false;
      await settle();
      expect(editors, findsOneWidget, reason: '解锁后只补开一次');
      await back();
      container.read(appLockEnabledProvider.notifier).state = false;
      await prefs.setBool('app_lock_enabled', false);

      for (final interrupted in [false, true]) {
        await resume(whilePaused: () {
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

      await resume();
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

      // 原生 onResume 提前推送入口标志时，应在 resumed 同步无动画切入记账页，不先闪旧页。
      Future<void> sendAndroidResume({
        required bool hasEntryTarget,
        required bool quickReturn,
      }) async {
        const codec = StandardMethodCodec();
        final data = codec.encodeMethodCall(MethodCall('onAndroidResume', {
          'hasEntryTarget': hasEntryTarget,
          'quickReturn': quickReturn,
        }));
        await messenger.handlePlatformMessage(task.name, data, (_) {});
      }

      nav.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('返回前页面'))));
      await settle();
      expect(find.text('返回前页面'), findsOneWidget);

      final lifecycle = tester.binding.handleAppLifecycleStateChanged;
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.paused);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.inactive);
      await sendAndroidResume(hasEntryTarget: false, quickReturn: false);
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      expect(editors, findsOneWidget, reason: '应在 resumed 首帧同步打开记账页，不经过异步等待');
      expect(find.text('返回前页面'), findsNothing, reason: '首帧不应闪现之前退出的页面');
      final route = ModalRoute.of(tester.element(editors))! as TransitionRoute;
      expect(route.transitionDuration, Duration.zero,
          reason: '自动进入记账页不应播放从旧页过渡的入场动画');
      expect(route.reverseTransitionDuration, const Duration(milliseconds: 300),
          reason: '关闭记账页返回旧页时仍保留标准退场动画');
      await back();
      expect(find.text('返回前页面'), findsOneWidget);

      // 快速返回（未触发 paused）也应在首帧同步打开记账页。
      lifecycle(AppLifecycleState.inactive);
      await sendAndroidResume(hasEntryTarget: false, quickReturn: true);
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      expect(editors, findsOneWidget, reason: '快速返回也应首帧同步打开记账页');
      await back();

      // 有明确入口目标时（如选择器返回/通知/深链）不抢占页面。
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.paused);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.inactive);
      await sendAndroidResume(hasEntryTarget: true, quickReturn: false);
      lifecycle(AppLifecycleState.resumed);
      await settle();
      expect(editors, findsNothing, reason: '原生标记有入口目标时不应打开默认记账页');
      await back();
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
