import '../transaction/reimbursement/reimbursement_page.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import '../../dev/component_gallery/component_gallery_page.dart';
import 'home/widgets/home_reminders.dart';
import 'home/widgets/home_overview.dart';
import 'home/widgets/home_journal.dart';
import 'home/widgets/home_pull_search.dart';
import 'home/widgets/home_pending_billing.dart';
import 'home/widgets/home_recurring.dart';
import 'home/bindings/home_transaction_feed.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'dart:async';
import '../budget/budget_page.dart';
import '../../providers.dart';
import '../../providers/local_day_provider.dart';
import '../../models/home_transaction_preview.dart';
import 'home/widgets/home_header.dart';
import '../shared/pickers/wheel_date_picker.dart';
import 'home/bindings/transaction_list.dart';
import '../transaction/search_page.dart';
import '../transaction/transaction_detail_page.dart';
import '../transaction/search/bindings/transaction_search.dart';
import '../ai/ai_chat_page.dart';
import '../ai/task_center/ai_task_center_page.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/month_range.dart';
import '../report/annual_report_page.dart';
import '../calendar/calendar_page.dart';
import '../cloud/beecount_cloud_sync_page.dart';
import '../settings/appearance_settings_page.dart';
import '../shared/selectors/ledger_picker_sheet.dart';
import 'ledgers_page_new.dart';
import '../../providers/shared_ledger_providers.dart';
import '../../providers/home_startup_preview_provider.dart';

// A double tap can animate locally. Save and ledger-change signals must jump
// immediately, even if the journal is currently hidden by another route.
final homeTabReselectProvider = StateProvider<int>((ref) => 0);
final homeExitProvider = StateProvider<int>((ref) => 0);

// Follow the real ledger period, independently of the month being browsed.
// A resume within the same period must not move the list.
final _androidHomePeriod = Provider.autoDispose<DateTime?>((ref) {
  if (ref.watch(homePeriodOnlyProvider).valueOrNull != true) return null;
  return labelForDate(
      ref.watch(localDayProvider), ref.watch(currentMonthStartDayProvider));
});

// 优化版首页 - 使用FlutterListView实现精准定位和丝滑跳转
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  late FlutterListViewController _listController;
  final _summaryScroll = ScrollController();
  HomeStartupPreview? _startupPreview;
  final _overviewKey = GlobalKey();
  final _headerProgress = ValueNotifier<double>(0);
  bool _headerUpdateScheduled = false;
  bool _isJumping = false;
  bool _sessionPeriodOnly = false;
  bool get _android => Theme.of(context).platform == TargetPlatform.android;
  bool get _periodOnly =>
      _android ? ref.read(_androidHomePeriod) != null : _sessionPeriodOnly;
  final GlobalKey<TransactionListState> _transactionListKey =
      GlobalKey<TransactionListState>();

  // 可见性管理
  final Set<String> _visibleHeaders = {}; // 当前可见的日期头部
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _listController = FlutterListViewController()
      ..addListener(_scheduleHeaderUpdate);
    _startupPreview = ref
        .read(homeStartupPreviewHandoffProvider)
        .take(ref.read(repositoryProvider), ref.read(currentLedgerIdProvider));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // The first child build has received the handoff. A later subtree
      // remount must read fresh data instead of replaying these startup rows.
      _startupPreview = null;
    });
  }

  void _openAIChat() {
    _transactionListKey.currentState?.switchToStreamMode();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AIChatPage()),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _headerProgress.dispose();
    _listController.dispose();
    _summaryScroll.dispose();
    super.dispose();
  }

  void _scheduleHeaderUpdate() {
    if (_headerUpdateScheduled) return;
    _headerUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _headerUpdateScheduled = false;
      if (!mounted || !_listController.hasClients) return;
      final offset = _listController.offset;
      final overview = _overviewKey.currentContext?.findRenderObject();
      final introHeight = overview is RenderBox && overview.hasSize
          ? overview.size.height
          : null;
      const overlap = 24.0;
      _headerProgress.value = offset <= 0
          ? 0
          : introHeight == null
              ? 1
              : (1 - (introHeight - offset) / overlap).clamp(0.0, 1.0);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  // 精准月份跳转 - 使用TransactionList组件的跳转功能
  Future<void> _jumpToTargetMonth(DateTime targetMonth) async {
    if (_isJumping) return; // 防止重复跳转

    setState(() {
      _isJumping = true;
    });

    try {
      // 使用TransactionList组件的跳转方法
      final transactionListState = _transactionListKey.currentState;
      if (transactionListState != null && mounted) {
        transactionListState.jumpToMonth(
          targetMonth,
          startDay: ref.read(currentMonthStartDayProvider),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isJumping = false;
        });
      }
    }
  }

  // 日期头部可见性变化
  void _onHeaderVisibilityChanged(String dateKey, bool isVisible) {
    if (!mounted || _isJumping) return;

    if (isVisible) {
      _visibleHeaders.add(dateKey);
    } else {
      _visibleHeaders.remove(dateKey);
    }

    // 防抖更新月份
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 100), () {
      _updateCurrentMonth();
    });
  }

  // 更新当前月份
  void _updateCurrentMonth() {
    if (!mounted || _periodOnly || _isJumping || _visibleHeaders.isEmpty) {
      return;
    }

    try {
      // 获取最顶部的可见日期头部（按日期排序，取最新的）
      final sortedDates = _visibleHeaders.toList()
        ..sort((a, b) => b.compareTo(a));
      final topDateKey = sortedDates.first;

      final dateParts = topDateKey.split('-');
      if (dateParts.length != 3) return;

      final year = int.parse(dateParts[0]);
      final month = int.parse(dateParts[1]);
      final day = int.parse(dateParts[2]);
      // 交易日期 → 它所属周期的标签月(startDay>1 时月初几天属上个标签月)
      final sd = ref.read(currentMonthStartDayProvider);
      final detectedMonth = labelForDate(DateTime(year, month, day), sd);

      // 更新选中月份
      final currentSelected = ref.read(selectedMonthProvider);
      if (currentSelected.year != detectedMonth.year ||
          currentSelected.month != detectedMonth.month) {
        ref.read(selectedMonthProvider.notifier).state = detectedMonth;
      }
    } catch (e) {
      // 忽略错误，继续正常运行
    }
  }

  // FlutterListView不需要手动计算偏移量，直接使用jumpToIndex即可！

  DateTime get _lastMonthDate =>
      Theme.of(context).platform == TargetPlatform.android
          ? DateUtils.addDaysToDate(DateTime.now(), 365)
          : DateTime.now();

  Future<void> _handleDateSelection() async {
    final res = await showWheelDatePicker(
      context,
      initial: ref.read(selectedMonthProvider),
      mode: WheelDatePickerMode.ym,
      maxDate: _lastMonthDate,
    );
    if (mounted && res != null) _selectMonth(DateTime(res.year, res.month));
  }

  void _stepMonth(int step) {
    if (_isJumping) return;
    final current = ref.read(selectedMonthProvider);
    final next = DateTime(current.year, current.month + step);
    if (next.year < 2000 || next.isAfter(_lastMonthDate)) return;
    HapticFeedback.selectionClick();
    _selectMonth(next);
  }

  void _selectMonth(DateTime month) {
    // A pending notification about the old visible rows must not undo a swipe.
    _debounceTimer?.cancel();
    ref.read(selectedMonthProvider.notifier).state = month;
    if (_periodOnly) {
      _transactionListKey.currentState?.jumpToTop();
    } else {
      unawaited(_jumpToTargetMonth(month));
    }
  }

  void _resetJournal({DateTime? month}) {
    _visibleHeaders.clear();
    _debounceTimer?.cancel();
    if (month != null && month != ref.read(selectedMonthProvider)) {
      ref.read(selectedMonthProvider.notifier).state = month;
    }
    _transactionListKey.currentState?.jumpToTop();
    if (_summaryScroll.hasClients) _summaryScroll.jumpTo(0);
    _headerProgress.value = 0;
  }

  void _togglePeriod() {
    setState(() => _sessionPeriodOnly = !_sessionPeriodOnly);
    _resetJournal();
  }

  void _openJournalSearch(
      {bool batch = false, bool filters = false, bool pulled = false}) {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    _transactionListKey.currentState?.switchToStreamMode();
    final scope = _periodOnly || batch || filters
        ? TransactionSearchFilter.period(ref.read(selectedMonthProvider),
            ref.read(currentMonthStartDayProvider))
        : const TransactionSearchFilter();
    final page = SearchPage(
      initialBatchMode: batch,
      initialFilter: scope,
      initialOpenFilter: filters,
      autofocus: pulled,
    );
    if (!pulled) {
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
      return;
    }
    // Continue the downward motion into the search field without sliding
    // the whole journal sideways. The reverse transition restores its offset.
    Navigator.push(
        context,
        PageRouteBuilder<void>(
          transitionDuration:
              BeeMotion.duration(context, const Duration(milliseconds: 230)),
          reverseTransitionDuration:
              BeeMotion.duration(context, BeeMotion.standard),
          pageBuilder: (_, __, ___) => page,
          transitionsBuilder: (_, animation, __, child) {
            final enter = animation.drive(CurveTween(curve: BeeMotion.curve));
            return FadeTransition(
              opacity: enter,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -.035), end: Offset.zero)
                    .animate(enter),
                child: child,
              ),
            );
          },
        ));
  }

  void _openHomeTool(String value) {
    switch (value) {
      case 'journal-settings':
        Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => const AppearanceSettingsPage(
                    section: PreferenceSection.journal)));
      case 'filter':
        _openJournalSearch(filters: true);
      case 'reimbursement':
        final ledgerId = ref.read(currentLedgerIdProvider);
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ReimbursementPage(ledgerId: ledgerId)));
      case 'budget':
        Navigator.push(
            context, MaterialPageRoute(builder: (_) => const BudgetPage()));
      case 'batch':
        _openJournalSearch(batch: true);
      case 'calendar':
        Navigator.push(
            context, MaterialPageRoute(builder: (_) => const CalendarPage()));
      case 'ai-tasks':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AiTaskCenterPage()));
      case 'components':
        if (kDebugMode) {
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const ComponentGalleryPage()));
        }
      case 'theme':
        if (kDebugMode) {
          final current = ref.read(themeModeProvider);
          ref.read(themeModeProvider.notifier).state =
              current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ledgerId = ref.watch(currentLedgerIdProvider);
    final android = _android;
    final currentPeriod = android ? ref.watch(_androidHomePeriod) : null;
    final periodOnly = android ? currentPeriod != null : _sessionPeriodOnly;
    final hide = ref.watch(hideAmountsProvider);
    final initialPreview =
        _startupPreview?.matches(ref.watch(repositoryProvider), ledgerId) ==
                true
            ? _startupPreview
            : null;

    if (android) {
      ref.listen(_androidHomePeriod, (previous, next) {
        if (previous != next) _resetJournal(month: next);
      });
      ref.listen(homeExitProvider, (_, __) {
        _resetJournal(
            month: labelForDate(ref.read(localDayProvider),
                ref.read(currentMonthStartDayProvider)));
      });
    }
    ref.listen<int>(currentLedgerIdProvider, (_, __) {
      _resetJournal(month: android ? ref.read(_androidHomePeriod) : null);
    });

    // 监听滚动到顶部的信号
    ref.listen<int>(homeScrollToTopProvider, (previous, next) {
      if (previous != next) {
        _transactionListKey.currentState?.jumpToTop();
      }
    });
    ref.listen<int>(homeTabReselectProvider, (_, __) {
      _transactionListKey.currentState?.jumpToTop(userInitiated: true);
    });

    // 监听切换到 Stream 模式的信号
    ref.listen<int>(homeSwitchToStreamProvider, (previous, next) {
      if (previous != next) {
        _transactionListKey.currentState?.switchToStreamMode();
      }
    });

    // D 方案后:Drift JOIN + SharedLedger* table-watch 已经在 Repository 层
    // 自动响应共享资源变化(分类 / 账户),tx stream 会重 emit 出带新 name
    // 的记录。不再需要在 HomePage 强制 _streamBuilderKey++ / invalidate
    // accountForTxProvider 这种激进刷新 — 那会让 Editor 编辑 tx 的本地
    // push-pull 循环触发整个 StreamBuilder 子树重建("首页全局刷新"症状)。
    // 如果有 forceStreamModeImmediate 的语义需要(强制把 preloaded 切到
    // live stream),可以单独 listen sharedResourceRefreshProvider 处理,
    // 但 StreamBuilder key 重建保持不动。
    ref.listen<int>(sharedResourceRefreshProvider, (previous, next) {
      if (previous != next) {
        _transactionListKey.currentState?.forceStreamModeImmediate();
      }
    });

    void openLedger() {
      final ledger = ref.read(currentLedgerProvider).valueOrNull;
      if (ledger == null) {
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) =>
                    const LedgersPageNew(autoOpenCreateDialog: true)));
      } else {
        showLedgerPicker(context, ref);
      }
    }

    final periodMonth = periodOnly ? ref.watch(selectedMonthProvider) : null;
    final visiblePeriod = periodMonth == null
        ? null
        : periodForLabel(periodMonth.year, periodMonth.month,
            ref.watch(currentMonthStartDayProvider));
    final overview = NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _scheduleHeaderUpdate();
          return false;
        },
        child: SizeChangedLayoutNotifier(
            child: Column(key: _overviewKey, children: [
          Padding(
              padding: android
                  ? const EdgeInsets.fromLTRB(16, 6, 16, 12)
                  : const EdgeInsets.fromLTRB(17, 2, 17, 8),
              child: HomeOverview(
                  showIdentity: false,
                  jumping: _isJumping,
                  onLedgerTap: openLedger,
                  onMonthTap: _handleDateSelection,
                  onMonthStep: android ? _stepMonth : null,
                  actions: const [])),
          HomeSubsequentRefunds(ledgerId: ledgerId),
          HomeReimbursementEntry(ledgerId: ledgerId),
          HomeRecurring(ledgerId: ledgerId),
          if (android) HomePendingBilling(ledgerId: ledgerId),
          HomeReminders(
              pendingInOverview: android,
              onAnnual: (year) => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => AnnualReportPage(initialYear: year))),
              onBudget: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const BudgetPage())),
              onCloudVersion: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const BeeCountCloudSyncPage())),
              onAiTasks: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AiTaskCenterPage()))),
        ])));

    Widget journal(bool split) {
      Widget feed(
              Widget? heading, ValueChanged<HomeTransactionPreview> onReady) =>
          HomeTransactionFeed(
            startupPreview: initialPreview,
            visiblePeriod: visiblePeriod,
            onPreviewReady: onReady,
            ledgerId: ledgerId,
            hideAmounts: hide,
            listKey: _transactionListKey,
            controller: _listController,
            leading: Column(children: [
              if (!split) overview,
              if (heading != null) heading,
            ]),
            onDateVisibilityChanged: _onHeaderVisibilityChanged,
            emptyWidget: BeeEmptyState(
              title: AppLocalizations.of(context).homeNoRecords,
              message: AppLocalizations.of(context).homeNoRecordsSubtext,
            ),
          );

      return NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) _scheduleHeaderUpdate();
          return false;
        },
        // The Android toolbar reads counts only when its sheet is opened.
        // Reject any count cached before this preview without rebuilding rows.
        child: android
            ? feed(
                null,
                (preview) =>
                    ref.invalidate(countsForLedgerProvider(preview.ledgerId)))
            : HomeJournalFrame(
                initialPreview: initialPreview?.preview,
                periodOnly: periodOnly,
                onTogglePeriod: _togglePeriod,
                onCalendar: () => _openHomeTool('calendar'),
                onFilter: () => _openJournalSearch(filters: true),
                onBatch: () => _openJournalSearch(batch: true),
                scrollBuilder: feed,
              ),
      );
    }

    return V4PageScaffold(
      locallyComposedSkin: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: LayoutBuilder(builder: (context, constraints) {
        // Use the width left after the rail, including in split-screen windows.
        final split =
            android && constraints.maxWidth >= JournalDetailRegion.minimumWidth;
        return Column(children: [
          // A virtualized header is disposed when scrolled out of view.
          RecurringMonitor(ledgerId: ledgerId),
          ValueListenableBuilder<double>(
            valueListenable: _headerProgress,
            builder: (context, progress, _) => HomeHeaderBinding(
                collapseProgress: split ? 0 : progress,
                jumping: _isJumping,
                periodOnly: periodOnly,
                onMonth: _handleDateSelection,
                onMonthStep: android ? _stepMonth : null,
                onAI: _openAIChat,
                onSearch: _openJournalSearch,
                onTool: _openHomeTool,
                onLedger: openLedger),
          ),
          Expanded(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                if (split)
                  SizedBox(
                      width: JournalDetailRegion.summaryWidth(
                          constraints.maxWidth),
                      child: SingleChildScrollView(
                          controller: _summaryScroll,
                          primary: false, child: overview)),
                Expanded(
                    key: const ValueKey('home-journal'),
                    child: Padding(
                        padding: split
                            ? const EdgeInsets.only(top: 6)
                            : EdgeInsets.zero,
                        child: JournalDetailRegion(
                            split: split,
                            leadingInset: MediaQuery.sizeOf(context).width -
                                constraints.maxWidth,
                            child: android
                                ? HomePullSearch(
                                    onSearch: () =>
                                        _openJournalSearch(pulled: true),
                                    child: journal(split),
                                  )
                                : journal(split)))),
              ])),
        ]);
      }),
    );
  }
}
