import 'dart:async';
import 'dart:convert';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/main/home_page.dart';
import 'pages/main/analytics_page.dart';
import 'pages/account/accounts_page.dart';
import 'pages/budget/budget_page.dart';
import 'pages/main/mine_page.dart';
import 'pages/auth/splash_page.dart';
import 'pages/transaction/transaction_editor_page.dart';
import 'pages/transaction/recording/bindings/recording_category_section.dart';
import 'providers.dart';
import 'providers/recording_preferences.dart';
import 'l10n/app_localizations.dart';
import 'pages/shared/navigation/ledger_tab_bar.dart';
import 'pages/shared/navigation/quick_add_actions.dart';
import 'cloud/sync_service.dart';
import 'cloud/statement_reminders.dart';
import 'cloud/transactions_sync_manager.dart';
import 'cloud/sync/sync_engine.dart';
import 'utils/voice_billing_helper.dart';
import 'utils/image_billing_helper.dart';
import 'pages/ai/ai_chat_page.dart';
import 'pages/ai/task_center/ai_task_center_page.dart';
import 'services/ai/task_center/ai_task_models.dart';
import 'services/ai/task_center/ai_task_providers.dart';
import 'services/platform/app_link_service.dart';
import 'services/platform/quick_actions_service.dart';
import 'services/billing/post_processor.dart';
import 'services/data/recurring_transaction_service.dart';
import 'pages/transaction/recurring_transaction_page.dart';
import 'services/system/logger_service.dart';
import 'services/security/app_lock_service.dart';
import 'services/automation/page_rules_runtime.dart';
import 'providers/security_providers.dart';
import 'styles/header_skins.dart';

class BeeApp extends ConsumerStatefulWidget {
  const BeeApp({super.key});

  @override
  ConsumerState<BeeApp> createState() => _BeeAppState();
}

class _BeeAppState extends ConsumerState<BeeApp>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _visitedTabs = <int>{};
  final _pages = const [
    HomePage(),
    AnalyticsPage(),
    AccountsPage(asTab: true),
    MinePage(),
  ];

  // 双击检测：记录最后一次点击的时间和索引
  DateTime? _lastTapTime;
  int? _lastTappedIndex;

  // AppLink 监听订阅
  ProviderSubscription<AppLinkAction?>? _appLinkSubscription;
  StatementReminders? _statementReminders;
  StreamSubscription<AiTaskToastEvent>? _aiTaskToastSub;

  // 快捷操作服务
  final QuickActionsService _quickActionsService = QuickActionsService();

  // 防止 AppLink 动作重复执行（使用静态变量，跨实例共享）
  static bool _isHandlingAppLink = false;
  static DateTime? _lastAppLinkHandleTime;
  // 冷启动自动打开记账页仅执行一次，避免主题切换/锁屏解锁重建 BeeApp 时重复弹出
  static bool _handledOpenRecordingOnLaunch = false;

  // 0 is the cold entry. Each Android background trip is a separate request,
  // independent of the sync debounce and preserved until the app is unlocked.
  int _entry = 0;
  int? _pendingRecording = _handledOpenRecordingOnLaunch ? null : 0;
  static const _taskChannel = MethodChannel('com.beecount.task');
  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  ({bool hasEntryTarget, bool quickReturn})? _nativeResume;
  int? _pendingDeepLinkTs;
  bool _holdingColdLaunchCover = false;

  bool _wasPaused = false;
  DateTime? _lastResumeSync;

  // 记录最近一次完成周期账单扫描的本地自然日（BeeApp 挂载时 Splash 已完成当日扫描，
  // 常驻后台跨零点后切回前台 resumed 时自动补跑当日扫描）。
  DateTime _lastRecurringScanDay =
      RecurringTransactionService.dateOnly(DateTime.now());

  // 记账按钮相关状态
  late AnimationController _expandController;
  late CurvedAnimation _expandAnimation;
  Offset? _fanPointer;
  bool _fanClosing = false;
  int? _hoveredIndex;
  OverlayEntry? _overlayEntry;
  final GlobalKey _centerButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_android) {
      _statementReminders = ref.read(statementRemindersProvider.notifier);
      _taskChannel.setMethodCallHandler(_handleTaskCall);
    }
    if (_pendingRecording == 0 &&
        !_handledOpenRecordingOnLaunch &&
        ref.read(openRecordingOnLaunchProvider).valueOrNull == true &&
        !ref.read(isAppLockedProvider) &&
        !_isHandlingAppLink &&
        ref.read(pendingAppLinkActionProvider) == null) {
      _holdingColdLaunchCover = true;
    }

    // 初始化记账按钮动画控制器
    _expandController = AnimationController(
      duration: const Duration(milliseconds: 200),
      reverseDuration: BeeMotion.color,
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      parent: _expandController,
      curve: Curves.easeOut,
    )..addListener(_updateHoveredIndex);

    ref.listenManual<bool>(isAppLockedProvider, (previous, locked) {
      if (!locked && previous == true) {
        _drainPendingDeepLink(trigger: 'unlock');
        unawaited(_openPendingReminders());
      }
    });
    ref.listenManual<int>(currentLedgerIdProvider, (_, ledger) {
      if (mounted) _warmLedger(ledger);
    });
    _warmLedger(ref.read(currentLedgerIdProvider));
    // 延迟监听 AppLink，确保 context 可用
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _handledOpenRecordingOnLaunch = true;
      _refreshLedgersStatusInBackground();
      _setupAppLinkListener();
      _setupQuickActions();
      _setupAiTaskToastListener();
      unawaited(_openPendingReminders());
    });
  }

  /// 设置快捷操作
  void _setupQuickActions() {
    logger.info('QuickActions', 'BeeApp: 设置快捷操作服务...');
    _quickActionsService.onNavigate = (action) {
      if (mounted) {
        logger.info('QuickActions', 'BeeApp: 执行快捷操作 $action');
        _handleAppLinkAction(action);
      }
    };
    _quickActionsService.initialize();
    // 处理可能在初始化前就触发的快捷操作
    _quickActionsService.processPendingAction();
    logger.info('QuickActions', 'BeeApp: 快捷操作服务已设置');
  }

  Future<dynamic> _handleTaskCall(MethodCall call) async {
    if (call.method == 'onAndroidResume' && call.arguments is Map) {
      final args = call.arguments as Map;
      _nativeResume = (
        hasEntryTarget: args['hasEntryTarget'] == true,
        quickReturn: args['quickReturn'] == true,
      );
    }
    return null;
  }

  Future<bool> _taskFlag(String method) async {
    try {
      return await _taskChannel.invokeMethod<bool>(method) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error) {
      logger.warning('App', '无法确认安卓入口', error);
      return method == 'hasEntryTarget';
    }
  }

  bool _hasActivePendingDeepLinkSync() {
    final ts = _pendingDeepLinkTs;
    if (ts == null) return false;
    final ageMs = DateTime.now().millisecondsSinceEpoch - ts;
    return ageMs >= 0 && ageMs <= 20000;
  }

  void _pushLaunchRecordingPage(NavigatorState nav) {
    unawaited(nav.push<void>(_InstantEnterMaterialPageRoute(
      builder: (_) => const TransactionEditorPage(
        initialKind: 'expense',
        quickAdd: true,
      ),
    )));
  }

  bool _tryOpenRecordingOnResumeSync(
      ({bool hasEntryTarget, bool quickReturn})? nativeResume) {
    if (!_android || nativeResume == null) return false;
    final fromQuickReturn = nativeResume.quickReturn && _pendingRecording == null;
    final shouldTrigger = _pendingRecording == _entry || fromQuickReturn;
    if (!shouldTrigger || nativeResume.hasEntryTarget) return false;
    if (ref.read(appLockEnabledProvider) || ref.read(isAppLockedProvider)) {
      return false;
    }
    if (ref.read(openRecordingOnLaunchProvider).valueOrNull != true) {
      return false;
    }
    if (_isHandlingAppLink ||
        ref.read(pendingAppLinkActionProvider) != null ||
        _hasActivePendingDeepLinkSync()) {
      return false;
    }
    final nav = Navigator.of(context);
    if (fromQuickReturn) _entry++;
    _pendingRecording = null;
    if (!TransactionEditorPage.isOpenIn(nav)) {
      _pushLaunchRecordingPage(nav);
    }
    return true;
  }

  Future<bool> _hasAndroidEntryTarget({bool? nativeHasEntryTarget}) async {
    if (!_android) return false;
    if (nativeHasEntryTarget ?? await _taskFlag('hasEntryTarget')) return true;
    // A second pause may have interrupted the delayed deep-link dispatch.
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _readPendingDeepLink(prefs) == null) return false;
    _drainPendingDeepLink(trigger: 'entry');
    return true;
  }

  Future<void> _openPendingReminders({bool? nativeHasEntryTarget}) async {
    final entry = _entry;
    try {
      if (await PageRulesRuntime.openPending(context, ref) ||
          await _resumeStatementReminders()) {
        if (entry == _entry) _pendingRecording = null;
        return;
      }
      if (!mounted || _pendingRecording != entry) return;
      final enabled = ref.read(openRecordingOnLaunchProvider).valueOrNull ??
          await ref.read(openRecordingOnLaunchProvider.future) == true;
      final targeted = enabled &&
          await _hasAndroidEntryTarget(
              nativeHasEntryTarget: nativeHasEntryTarget);
      if (!mounted ||
          _pendingRecording != entry ||
          ref.read(isAppLockedProvider) ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      // Consume once even when a picker, shortcut or existing draft takes
      // precedence. A later focus change alone must not open another editor.
      _pendingRecording = null;
      if (!enabled ||
          targeted ||
          _isHandlingAppLink ||
          ref.read(pendingAppLinkActionProvider) != null) {
        return;
      }
      final nav = Navigator.of(context);
      if ((entry == 0 && nav.canPop()) || TransactionEditorPage.isOpenIn(nav)) {
        return;
      }
      _pushLaunchRecordingPage(nav);
    } finally {
      if (_holdingColdLaunchCover && mounted) {
        setState(() => _holdingColdLaunchCover = false);
      }
    }
  }

  void _setupAiTaskToastListener() {
    _aiTaskToastSub?.cancel();
    _aiTaskToastSub =
        ref.read(aiTaskQueueServiceProvider).toastEvents.listen((event) {
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      if (event.status == AiTaskStatus.pendingReview) {
        showBeeToast(
          context,
          l.aiTaskToastPendingReady(event.savedOrPendingCount),
          tone: BeeTone.neutral,
        );
      } else if (event.status == AiTaskStatus.autoBooked) {
        final amountStr = (event.firstAmount ?? 0).toStringAsFixed(2);
        showBeeToast(
          context,
          l.aiTaskToastAutoBooked(amountStr),
          tone: BeeTone.success,
        );
      } else if (event.status == AiTaskStatus.noBill) {
        showBeeToast(
          context,
          l.aiOcrNoBill,
          tone: BeeTone.warning,
          duration: const Duration(seconds: 3),
        );
      } else if (event.status == AiTaskStatus.failed) {
        final msg = event.errorMessage?.trim().isNotEmpty == true
            ? l.aiOcrFailed(event.errorMessage!.trim())
            : l.aiTaskToastFailed;
        showBeeToast(
          context,
          msg,
          tone: BeeTone.error,
          duration: const Duration(seconds: 4),
        );
      }
    });
  }

  /// 设置 AppLink 监听
  void _setupAppLinkListener() {
    logger.info('AppLink', 'BeeApp: 设置 AppLink 监听...');
    _appLinkSubscription = ref.listenManual<AppLinkAction?>(
      pendingAppLinkActionProvider,
      (previous, next) {
        logger.info('AppLink',
            'BeeApp: 监听触发 previous=$previous, next=$next, mounted=$mounted');
        if (next != null && mounted) {
          _pendingRecording = null;
          // 不在此处直接 push：冷启动 / 厂商主题变更(themeChanged)会重建页面树,
          // 此刻多半处于 inactive/hidden,push 的路由会被丢弃(deep-link「没打开」根因)。
          // 改为持久化待处理深链,等 ready + 前台 resumed 后在最终页面树上认领打开。
          _persistPendingDeepLink(
            next,
            ref.read(pendingNewTransactionTypeProvider),
            categoryId: ref.read(pendingNewTransactionCategoryIdProvider),
            page: ref.read(pendingOpenPageProvider),
            taskId: ref.read(pendingOpenTaskIdProvider),
          );
          ref.read(pendingAppLinkActionProvider.notifier).state = null;
          ref.read(pendingOpenTaskIdProvider.notifier).state = null;
          _drainPendingDeepLink(trigger: 'listener');
        }
      },
      fireImmediately: true,
    );
    logger.info('AppLink', 'BeeApp: AppLink 监听已设置');
  }

  void _warmLedger(int ledger) {
    // Start the small local category reads before the first "+" tap. Heavier
    // aggregates are scheduled after Home has had its first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(currentLedgerIdProvider) == ledger) {
        unawaited(prewarmInsights(ref));
      }
    });
  }

  void _refreshLedgersStatusInBackground() {
    // Watching creates one sync graph per active configuration. Cloud
    // bootstrap belongs to that graph, never to a page or resume event.
    ref.listenManual<SyncService>(syncServiceProvider, (_, service) async {
      if (service is! TransactionsSyncManager) return;
      try {
        await service.refreshAllLedgersStatus();
        if (mounted) ref.read(ledgerListRefreshProvider.notifier).state++;
      } catch (error) {
        logger.warning('AppStart', '刷新备份状态失败', error);
      }
    }, fireImmediately: true);
  }

  /// 处理「桌面长按图标快捷项」的动作:立即执行,带 1s 防抖去重。
  /// (URL deep-link / 桌面小组件走 _persistPendingDeepLink → _drainPendingDeepLink
  ///  的「重建可恢复」路径;两条路径最终都汇到 [_openDeepLink] 统一派发。)
  void _handleAppLinkAction(AppLinkAction action) {
    _pendingRecording = null;
    // 防止重复执行（使用时间戳和标志双重检查）
    final now = DateTime.now();
    if (_isHandlingAppLink ||
        (_lastAppLinkHandleTime != null &&
            now.difference(_lastAppLinkHandleTime!) <
                const Duration(seconds: 1))) {
      logger.info('AppLink', 'BeeApp: 忽略重复的动作 $action');
      return;
    }
    _isHandlingAppLink = true;
    _lastAppLinkHandleTime = now;

    // 延迟重置标志，允许下一次动作
    Future.delayed(const Duration(seconds: 1), () {
      _isHandlingAppLink = false;
    });

    String? type;
    int? categoryId;
    String? page;
    String? taskId;
    if (action == AppLinkAction.newTransaction) {
      type = ref.read(pendingNewTransactionTypeProvider) ?? 'expense';
      categoryId = ref.read(pendingNewTransactionCategoryIdProvider);
      ref.read(pendingNewTransactionTypeProvider.notifier).state = null;
      ref.read(pendingNewTransactionCategoryIdProvider.notifier).state = null;
    } else if (action == AppLinkAction.open) {
      page = ref.read(pendingOpenPageProvider);
      taskId = ref.read(pendingOpenTaskIdProvider);
      ref.read(pendingOpenPageProvider.notifier).state = null;
      ref.read(pendingOpenTaskIdProvider.notifier).state = null;
    }
    _openDeepLink(action, type,
        categoryId: categoryId, page: page, taskId: taskId);
  }

  // ——— 深链「重建可恢复」打开 ———
  // 背景:部分厂商(如 ColorOS)在浏览器→App 拉起 deep-link 时会触发主题变更
  // (onConfigurationChanged: themeChanged),导致页面树/Activity 重建;若在重建前就
  // push,路由会被丢弃,用户看到「没打开」。做法:把待打开的深链持久化(跨重建/重置
  // 存活),等 appInitState==ready 且生命周期 resumed(前台稳定)后,在最终页面树上认领
  // 打开,认领即清除并去重,确保只打开一次。
  static const String _kPendingDeepLink = 'pending_deeplink_action';
  int? _lastDrainedDeepLinkTs;
  Timer? _drainTimer;

  void _persistPendingDeepLink(
    AppLinkAction action,
    String? type, {
    int? categoryId,
    String? page,
    String? taskId,
  }) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    _pendingDeepLinkTs = ts;
    SharedPreferences.getInstance().then((p) {
      p.setString(
          _kPendingDeepLink,
          jsonEncode({
            'action': action.name,
            'type': type,
            if (categoryId != null) 'categoryId': categoryId,
            if (page != null) 'page': page,
            if (taskId != null) 'taskId': taskId,
            'ts': ts,
          }));
    }).catchError((_) {});
  }

  void _drainPendingDeepLink({String trigger = ''}) {
    if (!mounted) return;
    if (ref.read(appInitStateProvider) != AppInitState.ready ||
        ref.read(isAppLockedProvider)) {
      return;
    }
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    // 重建有时在 resumed 之后还会再发生一次:延迟一拍再认领,只在「存活过这段缓冲期」的
    // 最终页面树上打开。若本页在缓冲期内被销毁(重建),timer 随 dispose 取消,新页面会
    // 重新排程,自然落到稳定的页面树上。
    _drainTimer?.cancel();
    _drainTimer =
        Timer(const Duration(milliseconds: 700), () => _executeDrain(trigger));
  }

  /// 入口判断和延迟派发共用有效期，避免过期深链阻止普通记账。
  ({int ts, AppLinkAction action, Map<String, dynamic> data})?
      _readPendingDeepLink(SharedPreferences prefs) {
    final raw = prefs.getString(_kPendingDeepLink);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return null;
      final ts = data['ts'];
      if (ts is! int) return null;
      final ageMs = DateTime.now().millisecondsSinceEpoch - ts;
      if (ageMs < 0 || ageMs > 20000) return null;
      for (final action in AppLinkAction.values) {
        if (action.name == data['action']) {
          return (ts: ts, action: action, data: data);
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<void> _executeDrain(String trigger) async {
    if (!mounted) return;
    // 必须就绪 + 前台稳定:冷启动/主题变更的重建窗口(inactive/hidden)里打开会被丢弃
    if (ref.read(appInitStateProvider) != AppInitState.ready ||
        ref.read(isAppLockedProvider)) {
      return;
    }
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }

    SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final pending = _readPendingDeepLink(prefs);
    if (pending == null) {
      _pendingDeepLinkTs = null;
      if (prefs.containsKey(_kPendingDeepLink)) {
        await prefs.remove(_kPendingDeepLink);
      }
      return;
    }
    final (:ts, :action, :data) = pending;
    // 同一条只认领一次(listener / resumed 多次触发去重)
    if (_lastDrainedDeepLinkTs == ts) return;

    // 认领成功:打标 + 清持久化,再打开(用根 Navigator,落在最终稳定的页面树上)
    _pendingRecording = null;
    _pendingDeepLinkTs = null;
    _lastDrainedDeepLinkTs = ts;
    await prefs.remove(_kPendingDeepLink);
    if (!mounted) return;
    final type = data['type'] as String?;
    final categoryId = (data['categoryId'] as num?)?.toInt();
    final page = data['page'] as String?;
    final taskId = data['taskId'] as String?;
    logger.info('AppLink',
        'BeeApp: drain($trigger) 打开深链 $action type=$type categoryId=$categoryId page=$page taskId=$taskId');
    _openDeepLink(action, type,
        categoryId: categoryId, page: page, taskId: taskId);
  }

  /// AppLink 动作的唯一派发出口:快捷项([_handleAppLinkAction])与
  /// URL deep-link / 小组件([_executeDrain])两条路径共用,避免分叉。
  ///
  /// [categoryId] 仅 [AppLinkAction.newTransaction] 使用(小组件「快速记账」
  /// 预填分类);[page] 仅 [AppLinkAction.open] 使用(小组件「净资产/预算/
  /// 最近交易」卡片点击落地页,见 [_openPageForDeepLink])。
  void _openDeepLink(
    AppLinkAction action,
    String? type, {
    int? categoryId,
    String? page,
    String? taskId,
  }) {
    final nav = Navigator.of(context, rootNavigator: true);
    switch (action) {
      case AppLinkAction.voice:
        VoiceBillingHelper.startVoiceBilling(context, ref);
        break;
      case AppLinkAction.image:
        ImageBillingHelper.pickImageForBilling(context, ref);
        break;
      case AppLinkAction.camera:
        ImageBillingHelper.openCameraForBilling(context, ref);
        break;
      case AppLinkAction.aiChat:
        nav.push(MaterialPageRoute(builder: (_) => const AIChatPage()));
        break;
      case AppLinkAction.newTransaction:
        // 小组件「快速记账」点分类格携带 categoryId 时,预填该分类(见
        // TransactionEditorPage.initialCategoryId);普通「记一笔」categoryId 为 null。
        nav.push(MaterialPageRoute(
          builder: (_) => TransactionEditorPage(
            initialKind: type ?? 'expense',
            quickAdd: true,
            initialCategoryId: categoryId,
          ),
        ));
        break;
      case AppLinkAction.open:
        _openPageForDeepLink(nav, page, taskId: taskId);
        break;
      default:
        break;
    }
  }

  /// 桌面卡片点击后，打开独立页面或切换到已有的明细、统计标签。
  void _openPageForDeepLink(
    NavigatorState nav,
    String? page, {
    String? taskId,
  }) {
    final tab = AppLinkService.mainTabForOpenPage(page);
    if (tab != null) {
      nav.popUntil((route) => route.isFirst);
      ref.read(bottomTabIndexProvider.notifier).state = tab;
      return;
    }
    switch (page) {
      case 'assets':
        nav.push(MaterialPageRoute(builder: (_) => const AccountsPage()));
        break;
      case 'budget':
        nav.push(MaterialPageRoute(builder: (_) => const BudgetPage()));
        break;
      case 'recurring':
        nav.push(MaterialPageRoute(
            builder: (_) => RecurringTransactionPage(
                initialLedgerId: int.tryParse(taskId ?? ''))));
        break;
      case 'ai_tasks':
        nav.push(MaterialPageRoute(
            builder: (_) => AiTaskCenterPage(focusTaskId: taskId)));
        break;
      default:
        logger.warning('AppLink', 'open 未知 page: $page');
        break;
    }
  }

  @override
  void dispose() {
    if (_android) {
      _taskChannel.setMethodCallHandler(null);
    }
    _statementReminders?.pause();
    _drainTimer?.cancel();
    _appLinkSubscription?.close();
    _aiTaskToastSub?.cancel();
    _removeOverlay();
    _expandAnimation.dispose();
    _expandController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _removeOverlay() {
    _fanPointer = null;
    _hoveredIndex = null;
    _fanClosing = false;
    _overlayEntry?.remove();
    _overlayEntry?.dispose();
    _overlayEntry = null;
  }

  void _onLongPressStart(LongPressStartDetails details) {
    _fanClosing = false;
    _fanPointer = null;
    _hoveredIndex = null;
    if (_overlayEntry == null) {
      _showOverlay();
    } else {
      // A second press can interrupt a closing fan.
      _overlayEntry!.markNeedsBuild();
    }
    if (BeeMotion.reduced(context)) {
      _expandController.value = 1;
    } else {
      _expandController.forward();
    }
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    _fanPointer = details.globalPosition;
    _updateHoveredIndex();
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (_overlayEntry == null || _fanClosing) return;
    _fanPointer = details.globalPosition;
    _updateHoveredIndex();
    _dismissOverlay(_hoveredIndex);
  }

  List<SpeedDialAction> get _centerActions => [
        SpeedDialAction(
          icon: Icons.camera_alt_rounded,
          label: AppLocalizations.of(context).fabActionCamera,
          onTap: () => ImageBillingHelper.openCameraForBilling(context, ref),
        ),
        SpeedDialAction(
          icon: Icons.photo_library_rounded,
          label: AppLocalizations.of(context).fabActionGallery,
          onTap: () => ImageBillingHelper.pickImageForBilling(context, ref),
        ),
        SpeedDialAction(
          icon: Icons.mic_rounded,
          label: AppLocalizations.of(context).fabActionVoice,
          onTap: () => VoiceBillingHelper.startVoiceBilling(context, ref),
        ),
      ];

  void _dismissOverlay([int? selected]) {
    final entry = _overlayEntry;
    if (entry == null || _fanClosing) return;
    _fanPointer = null;
    _fanClosing = true;
    if (BeeMotion.reduced(context) || _expandController.isDismissed) {
      _expandController.value = 0;
      _removeOverlay();
    } else {
      entry.markNeedsBuild();
      _expandController.reverse().then((_) {
        if (_fanClosing && identical(entry, _overlayEntry)) _removeOverlay();
      });
    }
    if (selected != null) {
      final action = _centerActions[selected];
      if (action.enabled) action.onTap?.call();
    }
  }

  void _showOverlay() {
    final RenderBox? renderBox =
        _centerButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final position = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    _overlayEntry = OverlayEntry(
      builder: (context) => ExcludeSemantics(
        excluding: _fanClosing,
        child: IgnorePointer(
          ignoring: _fanClosing,
          child: _SpeedDialOverlay(
            buttonPosition: position,
            buttonSize: size,
            actions: _centerActions,
            animation: _expandAnimation,
            hoveredIndex: _hoveredIndex,
            onDismiss: _dismissOverlay,
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _updateHoveredIndex() {
    final pointer = _fanPointer;
    if (pointer == null || _overlayEntry == null || _fanClosing) return;
    final renderBox =
        _centerButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final center = renderBox.localToGlobal(renderBox.size.center(Offset.zero));
    final origin =
        BeeQuickAddFan.safeOrigin(center, MediaQuery.sizeOf(context));
    final index =
        BeeQuickAddFan.hitTest(origin, pointer, _expandAnimation.value);
    if (index != _hoveredIndex) {
      if (index != null) HapticFeedback.selectionClick();
      _hoveredIndex = index;
      _overlayEntry?.markNeedsBuild();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.inactive) {
      _nativeResume = null;
      _statementReminders?.pause();
      // 多任务切换时显示隐私模糊屏（仅在应用锁启用时）
      if (ref.read(appLockEnabledProvider)) {
        ref.read(showPrivacyScreenProvider.notifier).state = true;
      }
    } else if (state == AppLifecycleState.paused) {
      _nativeResume = null;
      // 系统拖拽/侧边栏弹出时，强制关闭扇形菜单
      _removeOverlay();
      _expandController.value = 0;
      // 记录进入后台时间
      _wasPaused = true;
      if (_android) _pendingRecording = ++_entry;
      AppLockService.recordBackgroundTime();
    } else if (state == AppLifecycleState.resumed) {
      final nativeResume = _nativeResume;
      _nativeResume = null;
      if (_tryOpenRecordingOnResumeSync(nativeResume)) {
        ref.read(showPrivacyScreenProvider.notifier).state = false;
        _drainPendingDeepLink(trigger: 'resumed');
        unawaited(_resumeStatementReminders());
      } else {
        // Keep the privacy cover until the background timeout is resolved.
        unawaited(_checkAppLockOnResume(nativeResume: nativeResume));
      }
      // 跨自然日切回前台时自动补扫到期周期账单（解决常驻后台不冷启动不触发问题）
      unawaited(_scanRecurringOnResumeIfNeeded());
      // Permission sheets only enter inactive. For a real return, debounce
      // alongside reconnect and retry all pending ledgers in the background.
      if (_wasPaused) {
        _wasPaused = false;
        final last = _lastResumeSync;
        final now = DateTime.now();
        final sync = ref.read(syncServiceProvider);
        if (sync is SyncEngine &&
            (last == null || now.difference(last) >= const Duration(seconds: 15))) {
          _lastResumeSync = now;
          sync.triggerAutoSync(reason: 'app_resumed');
        }
      }
      // 当app从后台恢复到前台时，更新小组件数据
      _updateWidget();
      // 回到前台自动续跑可能被 iOS 挂起的 AI 识别队列
      ref.read(aiTaskQueueServiceProvider).resumeQueue();
    }
  }

  Future<void> _scanRecurringOnResumeIfNeeded() async {
    if (!mounted) return;
    if (ref.read(appInitStateProvider) != AppInitState.ready) return;
    final today = RecurringTransactionService.dateOnly(DateTime.now());
    if (!today.isAfter(_lastRecurringScanDay)) return;
    _lastRecurringScanDay = today;
    try {
      final ledgerIds =
          await RecurringTransactionService.generatePendingTransactionsStatic(
        repository: ref.read(repositoryProvider),
        rescanIfBusy: true,
      );
      if (!mounted || ledgerIds.isEmpty) return;
      for (final ledgerId in ledgerIds) {
        await PostProcessor.run(ref, ledgerId: ledgerId);
        if (!mounted) return;
      }
      await _updateWidget();
    } catch (e, st) {
      logger.error('App', '恢复前台扫描周期账单失败', e, st);
    }
  }

  Future<void> _checkAppLockOnResume(
      {({bool hasEntryTarget, bool quickReturn})? nativeResume}) async {
    final entry = _entry;
    // Home → app can finish before Android sends onStop. Only a native
    // task switch or launcher action counts, never a focus change alone.
    final quickReturn = _android &&
        (nativeResume?.quickReturn ?? await _taskFlag('consumeQuickReturn'));
    final shouldLock = await AppLockService.shouldLockOnResume();
    if (!mounted ||
        entry != _entry ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    if (quickReturn && _pendingRecording == null) _pendingRecording = ++_entry;
    if (shouldLock) {
      ref.read(isAppLockedProvider.notifier).state = true;
      ref.read(showPrivacyScreenProvider.notifier).state = false;
      return;
    }
    if (ref.read(isAppLockedProvider)) {
      ref.read(showPrivacyScreenProvider.notifier).state = false;
      return;
    }
    _drainPendingDeepLink(trigger: 'resumed');
    try {
      await _openPendingReminders(
          nativeHasEntryTarget: nativeResume?.hasEntryTarget);
    } finally {
      if (mounted) {
        ref.read(showPrivacyScreenProvider.notifier).state = false;
      }
    }
  }

  Future<bool> _resumeStatementReminders() async {
    final reminders = _statementReminders;
    if (!mounted || reminders == null || ref.read(isAppLockedProvider) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return false;
    }
    return reminders.resume(() {
      if (mounted) {
        showBeeToast(context, AppLocalizations.of(context).statementInboxOpenFailed,
            tone: BeeTone.warning);
      }
    });
  }

  Future<void> _updateWidget() => updateAppWidget(ref);

  Future<void> _backgroundTask() async {
    try {
      if (await _taskChannel.invokeMethod<bool>('background') == true) return;
    } on PlatformException catch (error) {
      logger.warning('App', '无法将任务移至后台', error);
    } on MissingPluginException {
      // Flutter hosts without the Android task channel use platform back.
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(openRecordingOnLaunchProvider);
    if (_holdingColdLaunchCover) {
      return const SplashPage();
    }
    final idx = ref.watch(bottomTabIndexProvider);
    _visitedTabs.add(idx);
    ref.listen(recordingPreloadProvider(ref.watch(currentLedgerIdProvider)), (_, __) {});
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final l10n = AppLocalizations.of(context);
    final primaryColor = ref.watch(displaySkinPrimaryColorProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    // 头部皮肤可附带悬浮 tab 装饰层(如一周年皮肤),随皮肤选择联动。
    final headerSkin = headerSkinById(ref.watch(displayHeaderSkinProvider));

    final viewport = MediaQuery.sizeOf(context);
    final rail = Theme.of(context).platform == TargetPlatform.android &&
        viewport.width >= 680 &&
        viewport.height >= 420;
    final navigation = LedgerTabBar(
      rail: rail,
      currentIndex: idx,
      primaryColor: primaryColor,
      isDark: isDark,
      bottomPadding: bottomPadding,
      l10n: l10n,
      skin: headerSkin,
      centerButtonKey: _centerButtonKey,
      onTabTap: (index) {
        final now = DateTime.now();
        if (_lastTappedIndex == index &&
            _lastTapTime != null &&
            now.difference(_lastTapTime!) < const Duration(milliseconds: 300)) {
          if (index == 0) {
            ref.read(homeTabReselectProvider.notifier).state++;
          }
          _lastTapTime = null;
          _lastTappedIndex = null;
        } else {
          _lastTapTime = now;
          _lastTappedIndex = index;
          ref.read(bottomTabIndexProvider.notifier).state = index;
        }
      },
      onCenterTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const TransactionEditorPage(
              initialKind: 'expense',
              quickAdd: true,
            ),
          ),
        );
      },
      onCenterLongPressStart: _onLongPressStart,
      onCenterLongPressMoveUpdate: _onLongPressMoveUpdate,
      onCenterLongPressEnd: _onLongPressEnd,
      onCenterCancel: _dismissOverlay,
    );
    return PopScope(
      // Keep the Android Activity and Flutter engine alive on root back,
      // including launchers which otherwise finish the Activity.
      canPop: idx == 0 && !android,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (idx != 0) {
          ref.read(bottomTabIndexProvider.notifier).state = 0;
        } else if (android) {
          unawaited(_backgroundTask());
        }
      },
      child: Scaffold(
        extendBody: true, // 让页面内容延伸到底部栏后面
        // IndexedStack 靠 Offstage 藏起非当前页,而 **Offstage 不会停
        // Ticker** —— 五个页面的 header 皮肤会同时满帧跑,在 ProMotion
        // 机型上就是 5×120fps 的持续重绘,机器明显发烫。
        //
        // TickerMode 关掉后,非当前页的 AnimationController 被 mute(仍
        // isAnimating,只是不再 tick),切回来自动恢复。动态皮肤是最先
        // 暴露这个问题的,但收益覆盖所有页内动画。
        // Preserve the same page elements on rotation or multi-window resize.
        body: Row(children: [
          if (rail) navigation,
          Expanded(
              child: IndexedStack(
            index: idx,
            children: [
              for (var i = 0; i < _pages.length; i++)
                TickerMode(
                  enabled: i == idx,
                  child: _visitedTabs.contains(i) ? _pages[i] : const SizedBox.shrink(),
                ),
            ],
          )),
        ]),
        bottomNavigationBar: rail ? null : navigation,
        // Scaffold 随导航栏实际高度摆放按钮，避免遮挡「我的」。
        floatingActionButton: kDebugMode &&
                !const bool.fromEnvironment('BEECOUNT_V4_RECORDING')
            ? FloatingActionButton.small(
                heroTag: 'themeSwitcher',
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : Colors.black,
                onPressed: () {
                  final current = ref.read(themeModeProvider);
                  final next = current == ThemeMode.dark
                      ? ThemeMode.light
                      : ThemeMode.dark;
                  ref.read(themeModeProvider.notifier).state = next;
                },
                child: Icon(
                  Theme.of(context).brightness == Brightness.dark
                      ? Icons.light_mode
                      : Icons.dark_mode,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.black
                      : Colors.white,
                ),
              )
            : null,
      ),
    );
  }
}

/// Opens immediately without animating over the previous route while keeping
/// the standard Material exit animation when popped.
class _InstantEnterMaterialPageRoute<T> extends MaterialPageRoute<T> {
  _InstantEnterMaterialPageRoute({required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);
}

/// Adapts original platform actions/animation to the shared controlled fan.
class _SpeedDialOverlay extends StatelessWidget {
  const _SpeedDialOverlay(
      {required this.buttonPosition,
      required this.buttonSize,
      required this.actions,
      required this.animation,
      required this.hoveredIndex,
      required this.onDismiss});
  final Offset buttonPosition;
  final Size buttonSize;
  final List<SpeedDialAction> actions;
  final Animation<double> animation;
  final int? hoveredIndex;
  final ValueChanged<int?> onDismiss;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final origin = BeeQuickAddFan.safeOrigin(
        buttonPosition + Offset(buttonSize.width / 2, buttonSize.height / 2),
        MediaQuery.sizeOf(context));
    return AnimatedBuilder(
        animation: animation,
        builder: (context, _) => BeeQuickAddFan(
            origin: origin,
            progress: animation.value,
            hoveredIndex: hoveredIndex,
            title: l.widgetQuickEntryTitle,
            hint: l.v4QuickAddSlideHint,
            cancelLabel: l.commonClose,
            actions: [
              for (var i = 0; i < actions.length && i < 3; i++)
                BeeAction(
                    id: '$i',
                    label: actions[i].label,
                    icon: BeeLineIcon(['Camera', 'Images', 'Mic'][i], size: 24))
            ],
            disabled: {
              for (var i = 0; i < actions.length; i++)
                if (!actions[i].enabled) '$i'
            },
            onDismiss: () => onDismiss(null),
            onSelected: (id) => onDismiss(int.parse(id))));
  }
}
