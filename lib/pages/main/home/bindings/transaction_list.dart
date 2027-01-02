import '../../../../models/reporting_postings.dart';
import '../../../../models/reimbursement_batch.dart';
import '../../../../providers/reimbursement_provider.dart';
import '../../../transaction/reimbursement/reimbursement_batch_page.dart';
import '../../../../models/financial_amounts.dart';
import '../../../shared/branding/bee_artwork.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../../../../data/db.dart';
import '../../../../data/repositories/local/local_repository.dart';
import '../../../../providers.dart';
import '../../../../services/system/logger_service.dart';
import 'package:beecount_ui/beecount_ui.dart' hide BeeDivider;
import '../../../shared/transactions/transaction_day_card_row.dart';
import '../../../shared/transactions/transaction_list_item.dart';
import '../widgets/day_section_header.dart';
import '../../../../styles/tokens.dart';
import '../../../../utils/transaction_edit_utils.dart';
import '../../../../utils/shared_ledger_picker_filter.dart' show canRecordInLedger;
import '../../../../utils/category_utils.dart';
import '../../../shared/resources/category_icon_adapter.dart';
import '../../../transaction/category_detail_page.dart';
import '../../../transaction/transaction_detail_page.dart';
import '../../../transaction/transaction_move.dart';
import '../../../tag/tag_detail_page.dart';
import '../../../attachment/attachment_preview_page.dart';
import '../../../transaction/detail/bindings/transaction_receipt_dialog.dart';
import '../../../transaction/detail/bindings/transaction_settlement.dart';
import '../../../../providers/recording_preferences.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/attachment_service.dart';
import '../../../../utils/month_range.dart';
import '../../../shared/transactions/bindings/transaction_list_metadata.dart';
import '../../../../models/home_transaction_preview.dart';

/// 可复用的交易列表组件
/// 支持显示分组的交易列表，包含日期头部和交易项
class TransactionList extends ConsumerStatefulWidget {
  /// 完整交易数据（含标签、附件、账户，无需二次加载）
  final List<TransactionDisplayItem>? transactionsWithDetails;

  /// 交易数据（仅含分类，需二次加载标签和附件）
  final List<
      ({
        Transaction t,
        Category? category,
        Account? account,
        Account? toAccount
      })>? transactions;

  /// 是否隐藏金额
  final bool hideAmounts;

  /// 是否启用可见性检测用于月份跳转（主要用于首页）
  final bool enableVisibilityTracking;

  /// 月份变化回调（用于首页月份跳转逻辑）
  final Function(String dateKey, bool isVisible)? onDateVisibilityChanged;

  /// 自定义空状态显示
  final Widget? emptyWidget;

  /// 列表控制器（可选，用于精准跳转）
  final FlutterListViewController? controller;
  final bool flatSurface;
  final Widget? leading;
  final DateRange? visiblePeriod;

  /// Whether the incoming collection is full. An explicit preview needs full
  /// day totals; its row count must never be used as a ledger/day aggregate.
  final bool sourceReady;
  final int? ledgerId;
  final Map<String, TransactionDayTotals>? previewDayTotals;
  final Map<String, ReimbursementDayTotals>? previewReimbursementTotals;
  final Object? sourceError;
  final bool sourceLoading;
  final VoidCallback? onRetrySource;

  const TransactionList({
    super.key,
    this.transactionsWithDetails,
    this.transactions,
    required this.hideAmounts,
    this.enableVisibilityTracking = false,
    this.onDateVisibilityChanged,
    this.emptyWidget,
    this.controller,
    this.flatSurface = false,
    this.leading,
    this.visiblePeriod,
    this.sourceReady = true,
    this.ledgerId,
    this.previewDayTotals,
    this.previewReimbursementTotals,
    this.sourceError,
    this.sourceLoading = false,
    this.onRetrySource,
  }) : assert(transactionsWithDetails != null || transactions != null,
            'Either transactionsWithDetails or transactions must be provided');

  @override
  ConsumerState<TransactionList> createState() => TransactionListState();
}

class TransactionListState extends ConsumerState<TransactionList> {
  late FlutterListViewController _controller;
  int get _leadingCount => widget.leading == null ? 0 : 1;
  List<dynamic> _flatItems = []; // 扁平化的项目列表
  final Map<String, int> _dateIndexMap = {}; // 日期到列表索引的映射

  // 缓存标签数据（仅用于非预加载模式）
  Map<int, List<Tag>> _cachedTagsMap = {};
  int _lastTagRefreshVersion = 0;

  // 缓存附件数量（仅用于非预加载模式）
  Map<int, int> _cachedAttachmentCounts = {};
  int _lastAttachmentRefreshVersion = 0;
  List<
      ({
        Transaction t,
        Category? category,
        Account? account,
        Account? toAccount
      })> _publishedTransactions = const [];
  List<
      ({
        Transaction t,
        Category? category,
        Account? account,
        Account? toAccount
      })>? _flatSource;
  Map<int, ReimbursementBatch>? _previewBatches;
  late ReportingPostings _postings;
  bool _needsLedgerCurrency = false;
  DateRange? _flatPeriod;
  final _refunded = <(int, String), int>{};
  Map<int, ReimbursementBatch> _batches = const {};
  int _detailsGeneration = 0;
  int? _activeLedgerId;
  Object? _activeRepository;
  bool _loadingDetails = false;
  Object? _detailsError;
  bool _publishedIsPreview = false;
  Map<String, TransactionDayTotals> _publishedDayTotals = const {};
  Map<String, ReimbursementDayTotals> _publishedReimbursementTotals = const {};
  ({DateTime month, int startDay})? _pendingMonth;

  /// The published phase, distinct from whether raw full-source rows arrived.
  bool get showingPreview => _publishedIsPreview;
  int get loadedTransactionCount => _publishedTransactions.length;

  // D 方案后:不再需要 _cachedAccountNames / _cachedToAccountNames /
  // _lastSharedResourceRefreshVersion — 账户对象由 watchTransactionsWith*
  // 的 LEFT JOIN 直接挂在 tx 记录,Drift 自然响应主表变化 + SharedLedger*
  // 镜像变化。

  // 标记是否应使用预加载数据（当 Stream 数据与预加载数据不同时切换）
  bool _usePreloadedData = true;

  /// 获取统一格式的交易列表（用于内部处理）
  /// 始终使用 transactions 作为列表数据源，预加载数据只用于详情（标签、附件、账户）
  List<
      ({
        Transaction t,
        Category? category,
        Account? account,
        Account? toAccount
      })> get _transactionsList {
    return _publishedTransactions;
  }

  bool _showingTransactionActions = false;

  Future<void> _showTransactionActions(
    Transaction transaction,
    BuildContext rowContext,
  ) async {
    if (_showingTransactionActions) return;
    _showingTransactionActions = true;
    try {
      final action = await _pickTransactionAction(transaction, rowContext);
      if (action == 'detail' && mounted) {
        switchToStreamMode();
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => TransactionDetailPage(
                transactionId: transaction.id,
                ledgerId: transaction.ledgerId)));
      } else if (action == 'edit' && mounted) {
        switchToStreamMode();
        await TransactionEditUtils.editTransaction(context, ref, transaction, null);
      } else if (action == 'refund' && mounted) {
        switchToStreamMode();
        await showTransactionRefund(context, ref, transaction);
      } else if (action == 'copy' && mounted) {
        switchToStreamMode();
        await TransactionEditUtils.copyTransaction(context, ref, transaction);
      } else if (action == 'delete' && mounted) {
        final repo = ref.read(repositoryProvider);
        final latest = await repo.getTransactionById(transaction.id);
        final ledger = await repo.getLedgerById(transaction.ledgerId);
        if (!mounted || latest != transaction || ledger == null || !canRecordInLedger(ledger)) return;
        switchToStreamMode();
        TransactionListItem.scheduleDeletion(context, ref, transaction);
      } else if (action == 'move' && mounted) {
        switchToStreamMode();
        await showTransactionMove(context, ref,
            sourceLedgerId: transaction.ledgerId,
            transactionIds: {transaction.id});
      } else if (action == 'receipt' && mounted) {
        await TransactionReceiptDialog.open(context, ref, transaction);
      }
    } catch (error, stack) {
      logger.error('TransactionList', '打开交易操作失败', error, stack);
      if (mounted) {
        showBeeToast(
            context, AppLocalizations.of(context).transactionCopyUnavailable,
            tone: BeeTone.warning);
      }
    } finally {
      _showingTransactionActions = false;
    }
  }

  Future<String?> _pickTransactionAction(
      Transaction transaction, BuildContext rowContext) async {
    final row = rowContext.findRenderObject() as RenderBox;
    final anchor = row.localToGlobal(Offset(row.size.width, row.size.height));
    var canMove = false;
    if (ref.read(transactionMoveAvailableProvider).valueOrNull == true) {
      final repo = ref.read(repositoryProvider);
      final ledgers = await repo.getAllLedgers();
      final source = ledgers
          .where((ledger) => ledger.id == transaction.ledgerId)
          .firstOrNull;
      canMove = source != null &&
          ledgers.any((ledger) => canMoveTransactionsBetween(source, ledger));
    }
    if (!mounted || !rowContext.mounted) return null;
    final linked = TransactionEditUtils.linksToOriginal(transaction);
    final ledger = await ref.read(repositoryProvider).getLedgerById(transaction.ledgerId);
    if (!mounted || !rowContext.mounted) return null;
    final canWrite = ledger != null && canRecordInLedger(ledger);
    final canRefund = canWrite && supportsExpenseSettlement(transaction) &&
        await ref.read(recordingFinancialDetailsAvailableProvider.future);
    if (!mounted || !rowContext.mounted) return null;
    final l = AppLocalizations.of(context);
    return await showBeeContextMenu<String>(context, anchor: anchor, items: [
      BeeMenuAction(
          value: 'detail',
          label: l.v4TransactionDetailTitle,
          icon: const BeeLineIcon('FileText', size: 18)),
      if (canWrite)
        BeeMenuAction(
          value: 'edit',
          label: l.commonEdit,
          icon: const Icon(Icons.edit_outlined, size: 18)),
      if (canWrite || linked)
        BeeMenuAction(
          value: 'copy',
          label: linked ? l.settlementViewOriginal : l.transactionCopyAction,
          icon: Icon(linked ? Icons.link : Icons.copy_outlined, size: 18)),
      if (canRefund)
        BeeMenuAction(
          value: 'refund',
          label: l.recordingRefund,
          icon: const Icon(Icons.reply_outlined, size: 18)),
      if (canWrite && canMove && !linked)
        BeeMenuAction(
            value: 'move',
            label: l.transactionMoveAction,
            icon: const BeeLineIcon('BookOpen', size: 18)),
      BeeMenuAction(
          value: 'receipt',
          label: l.transactionReceiptAction,
          icon: const BeeLineIcon('ReceiptText', size: 18)),
      if (canWrite)
        BeeMenuAction(
          value: 'delete',
          label: l.commonDelete,
          icon: const BeeLineIcon('Trash2', size: 18)),
    ]);
  }

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? FlutterListViewController();
    _refreshDetails();
  }

  List<({Transaction t, Category? category, Account? account, Account? toAccount})>
      get _incomingTransactions =>
          widget.transactions ??
          widget.transactionsWithDetails
              ?.map((item) => (
                    t: item.t,
                    category: item.category,
                    account: item.account,
                    toAccount: item.toAccount,
                  ))
              .toList(growable: false) ??
          const [];

  @override
  void didUpdateWidget(covariant TransactionList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(_activeRepository, ref.read(repositoryProvider)) ||
        oldWidget.sourceReady != widget.sourceReady ||
        oldWidget.previewDayTotals != widget.previewDayTotals ||
        oldWidget.previewReimbursementTotals !=
            widget.previewReimbursementTotals ||
        oldWidget.ledgerId != widget.ledgerId ||
        oldWidget.transactionsWithDetails != widget.transactionsWithDetails ||
        !_sameRows(oldWidget.transactions, widget.transactions)) {
      _refreshDetails();
    }
  }

  bool _sameRows(List<dynamic>? previous, List<dynamic>? current) {
    if (identical(previous, current)) return true;
    if (previous == null ||
        current == null ||
        previous.length != current.length) {
      return false;
    }
    for (var i = 0; i < previous.length; i++) {
      if (previous[i] != current[i]) return false;
    }
    return true;
  }

  /// Keep a same-ledger complete snapshot visible during refresh. A new ledger
  /// can never receive the old ledger's data or a late metadata response.
  Future<void> _refreshDetails({bool force = false}) async {
    final generation = ++_detailsGeneration;
    final incoming = List.of(_incomingTransactions, growable: false);
    final ledger = widget.ledgerId ?? incoming.firstOrNull?.t.ledgerId;
    final repo = ref.read(repositoryProvider);
    if (_activeLedgerId != ledger || !identical(_activeRepository, repo)) {
      _activeLedgerId = ledger;
      _activeRepository = repo;
      _usePreloadedData = true;
      _publishedTransactions = const [];
      _cachedTagsMap = {};
      _cachedAttachmentCounts = {};
      _publishedDayTotals = const {};
      _publishedReimbursementTotals = const {};
      _publishedIsPreview = false;
      _pendingMonth = null;
    }
    _detailsError = null;
    _loadingDetails = true;
    if (mounted) setState(() {});
    if (!widget.sourceReady && widget.previewDayTotals == null) return;
    final tags = <int, List<Tag>>{};
    final counts = <int, int>{};
    final missing = incoming.map((row) => row.t.id).toSet();
    // Complete cached row details can avoid reads. A limited preview is only
    // publishable with separately supplied full-day totals; it never owns counts.
    if (_usePreloadedData && !force && _publishedTransactions.isEmpty) {
      final current = {for (final row in incoming) row.t.id: row.t};
      for (final cached in widget.transactionsWithDetails ??
          const <TransactionDisplayItem>[]) {
        if (current[cached.t.id] == cached.t && missing.remove(cached.t.id)) {
          tags[cached.t.id] = cached.tags;
          counts[cached.t.id] = cached.attachmentCount;
        }
      }
    }
    try {
      if (missing.isNotEmpty) {
        final result = await readTransactionListMetadata(
            transactionIds: missing.toList(growable: false),
            isCurrent: () => mounted && generation == _detailsGeneration,
            readTags: repo.getTagsForTransactions,
            readAttachmentCounts: repo.getAttachmentCountsForTransactions);
        tags.addAll(result.tags);
        counts.addAll(result.attachments);
      }
      if (!mounted || generation != _detailsGeneration) return;
      setState(() {
        _publishedTransactions = List.unmodifiable(incoming);
        _cachedTagsMap = tags;
        _cachedAttachmentCounts = counts;
        _loadingDetails = false;
        _detailsError = null;
        _publishedIsPreview = !widget.sourceReady;
        _publishedDayTotals =
            _publishedIsPreview ? Map.of(widget.previewDayTotals!) : const {};
        _publishedReimbursementTotals = _publishedIsPreview
            ? Map.of(widget.previewReimbursementTotals ?? const {})
            : const {};
      });
      if (!_publishedIsPreview && _pendingMonth != null) {
        final pending = _pendingMonth!;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _pendingMonth != pending) return;
          jumpToMonth(pending.month, startDay: pending.startDay);
        });
      }
    } catch (error, stack) {
      if (!mounted || generation != _detailsGeneration) return;
      logger.error('TransactionList', '加载完整交易信息失败', error, stack);
      setState(() {
        _loadingDetails = false;
        _detailsError = error;
      });
    }
  }

  List<Tag> _getTagsForTransaction(int transactionId) =>
      _cachedTagsMap[transactionId] ?? const [];

  int _getAttachmentCountForTransaction(int transactionId) =>
      _cachedAttachmentCounts[transactionId] ?? 0;

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose(); // 只在我们创建的controller时才dispose
    }
    super.dispose();
  }

  /// 跳转到列表顶部
  void jumpToTop({bool userInitiated = false}) {
    _pendingMonth = null;
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final target = position.minScrollExtent;
    final distance = position.pixels - target;
    if (userInitiated &&
        distance > 0 &&
        distance <= position.viewportDimension &&
        !BeeMotion.reduced(context)) {
      _controller.animateTo(target,
          duration: BeeMotion.expand, curve: BeeMotion.curve);
    } else {
      _controller.jumpTo(target);
    }
  }

  /// Full rows are already live. Opening search or a detail page must not
  /// read every tag and attachment again or restart an in-flight handoff.
  void switchToStreamMode() {
    if (!_usePreloadedData) return;
    _usePreloadedData = false;
    if (!widget.sourceReady && !_loadingDetails) _refreshDetails(force: true);
  }

  void forceStreamModeImmediate() {
    if (!mounted) return;
    _usePreloadedData = false;
    _refreshDetails(force: true);
  }

  /// 跳转到指定周期标签月(按账本起始日的周期范围匹配,而非 yyyy-MM 前缀)
  bool jumpToMonth(DateTime targetMonth, {int startDay = 1}) {
    _pendingMonth = null;
    final range = periodForLabel(targetMonth.year, targetMonth.month, startDay);

    // 查找该周期内的任意一天
    for (final entry in _dateIndexMap.entries) {
      final parts = entry.key.split('-');
      if (parts.length != 3) continue;
      final d = DateTime(
          int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
      if (!d.isBefore(range.start) && d.isBefore(range.end)) {
        try {
          _controller.sliverController.jumpToIndex(entry.value + _leadingCount);
          return true;
        } catch (e) {
          // 跳转失败，返回false
          return false;
        }
      }
    }

    if (_publishedIsPreview || !widget.sourceReady || _loadingDetails) {
      _pendingMonth = (month: targetMonth, startDay: startDay);
    }
    return false; // 没有找到目标月份
  }

  /// 构建扁平化的项目列表
  void _buildFlatItems() {
    final transactions = _transactionsList;
    // The first page can stop halfway through one payment. The center's
    // ledger-wide index supplies its full count and amount while it is shown.
    final preview = _publishedIsPreview && widget.ledgerId != null &&
        transactions.any((row) => row.t.type == 'income' &&
            FinancialDetails.fromStorage(row.t.financialDetailsJson).settlementKind == 'reimbursement_receipt')
        ? ref.watch(reimbursementActivityProvider(widget.ledgerId!)
            .select((activity) => activity.valueOrNull?.batches))
        : null;
    if (_flatPeriod == widget.visiblePeriod &&
        identical(_flatSource, transactions) &&
        identical(_previewBatches, preview)) {
      return;
    }
    _flatPeriod = widget.visiblePeriod;
    _flatSource = transactions;
    _postings = ReportingPostings(transactions.map((row) => row.t));
    _previewBatches = preview;
    _batches =
        preview ?? ReimbursementBatch.index(transactions.map((row) => row.t));
    final seen = <ReimbursementBatch>{};

    // 按天分组
    final dateFmt = DateFormat('yyyy-MM-dd');
    final groups = <int, List<TransactionRowData>>{};
    _refunded.clear();
    _needsLedgerCurrency = false;
    for (final item in transactions) {
      if (item.t.nativeAmount == null &&
          (item.t.currencyCode?.isNotEmpty ?? false)) {
        _needsLedgerCurrency = true;
      }
      final tx = item.t;
      if (!_publishedIsPreview &&
          tx.type == 'income' &&
          tx.amount > 0 &&
          tx.financialDetailsJson != null) {
        final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
        final origin = details.originalTransactionId;
        if (details.settlementKind == 'refund' &&
            origin != null &&
            origin.isNotEmpty) {
          final key = (tx.ledgerId, origin);
          _refunded[key] = (_refunded[key] ?? 0) + (tx.amount * 100).round();
        }
      }
      final dt = item.t.happenedAt.toLocal();
      final period = widget.visiblePeriod;
      if (period != null &&
          (dt.isBefore(period.start) || !dt.isBefore(period.end))) {
        continue;
      }
      final day = dt.year * 10000 + dt.month * 100 + dt.day;
      groups.putIfAbsent(day, () => []).add(item);
    }
    final sortedKeys = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    // 构建扁平的项目列表和日期索引映射
    _flatItems = <dynamic>[];
    _dateIndexMap.clear();

    for (final day in sortedKeys) {
      final list = groups[day]!;
      final key = dateFmt.format(list.first.t.happenedAt.toLocal());
      final visible = _batches.isEmpty
          ? list
          : list.where((row) {
              final batch = _batches[row.t.id];
              return batch == null || seen.add(batch);
            }).toList(growable: false);
      if (visible.isEmpty) continue;
      // 记录日期头部在扁平化列表中的索引
      _dateIndexMap[key] = _flatItems.length;
      // 添加日期头部
      _flatItems.add(('header', key, list));
      // Keep all original transactions for the header totals.
      for (final item in visible) {
        _flatItems.add(('transaction', item, visible));
      }
    }

    // 底部留白，避免被悬浮 Tab 栏遮挡
    if (_flatItems.isNotEmpty) {
      _flatItems.add(('loadStatus', null, null));
      _flatItems.add(('bottomSpacer', null, null));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(transactionMoveAvailableProvider);
    // A relationship refresh is one snapshot, never two independent paints.
    final tagVersion = ref.watch(tagListRefreshProvider);
    final attachmentVersion = ref.watch(attachmentListRefreshProvider);
    if (tagVersion != _lastTagRefreshVersion ||
        attachmentVersion != _lastAttachmentRefreshVersion) {
      _lastTagRefreshVersion = tagVersion;
      _lastAttachmentRefreshVersion = attachmentVersion;
      Future.microtask(() {
        if (mounted) _refreshDetails(force: true);
      });
    }

    // D 方案后:不再 watch sharedResourceRefreshProvider 触发 _loadAccountNames
    // —— account / toAccount 由 Drift JOIN + SharedLedger* table-watch 自动
    // 推送,UI 直接读 it.account?.name。

    _buildFlatItems();
    final baseCurrency = _needsLedgerCurrency && !_publishedIsPreview
        ? ref.watch(currentLedgerCurrencyProvider)
        : null;

    if (_flatItems.isEmpty && widget.leading == null) {
      return _emptyContent(context);
    }

    // 使用FlutterListView渲染列表
    final journal = widget.leading != null &&
        Theme.of(context).platform == TargetPlatform.android;
    final list = FlutterListView(
      controller: _controller,
      // Keep the first drag delta when the list wins against a row tap.
      // A fast pull may have no further updates before release.
      dragStartBehavior:
          journal ? DragStartBehavior.down : DragStartBehavior.start,
      physics: journal
          ? const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())
          : const BouncingScrollPhysics(),
      delegate: FlutterListViewDelegate(
        (BuildContext context, int index) {
          if (_leadingCount > 0 && index == 0) return widget.leading!;
          if (_flatItems.isEmpty) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _homeRow(
                      context,
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: _emptyContent(context)),
                      first: true,
                      last: true),
                  _bottomSpacer(context),
                ]);
          }
          final itemIndex = index - _leadingCount;
          final item = _flatItems[itemIndex];
          final type = item.$1 as String;

          if (type == 'loadStatus') {
            final status = _buildLoadStatus(context);
            if (journal && status == null) return const SizedBox.shrink();
            return _homeRow(context, status ?? const SizedBox.shrink(),
                first: true, last: true, separated: true);
          }

          if (type == 'bottomSpacer') return _bottomSpacer(context);

          if (type == 'header') {
            // 渲染日期头部
            final dateKey = item.$2 as String;
            final list = item.$3 as List<
                ({
                  Transaction t,
                  Category? category,
                  Account? account,
                  Account? toAccount
                })>;
            double dayIncome = 0, dayExpense = 0, advances = 0, receipts = 0;
            if (_publishedIsPreview) {
              final complete = _publishedDayTotals[dateKey]!;
              final reimbursement = _publishedReimbursementTotals[dateKey];
              dayIncome = complete.income;
              dayExpense = complete.expense;
              advances = reimbursement?.advances ?? 0;
              receipts = reimbursement?.receipts ?? 0;
            } else {
              for (final it in list) {
                if (baseCurrency != null &&
                    ReportingPostings.missingRate(it.t, baseCurrency)) {
                  continue;
                }
                if (it.t.type == 'income') {
                  dayIncome += _postings.net(it.t);
                  receipts += ReportingPostings.native(
                      it.t, _postings.reimbursementReceipt(it.t));
                }
                if (it.t.type == 'expense' || it.t.type == 'transfer') {
                  dayExpense += _postings.net(it.t);
                  advances += ReportingPostings.native(
                      it.t, _postings.pendingReimbursement(it.t));
                }
              }
            }
            final isFirst = itemIndex == 0;

            Widget header = Column(
              children: [
                if (!isFirst && !journal) const SizedBox(height: 4),
                DaySectionHeader(
                  prominent: journal,
                  dateText: dateKey,
                  income: dayIncome,
                  expense: dayExpense,
                  advances: advances,
                  receipts: receipts,
                  hide: widget.hideAmounts,
                  flatSurface: widget.flatSurface,
                ),
              ],
            );

            // 如果启用可见性跟踪，则包装VisibilityDetector
            if (widget.enableVisibilityTracking &&
                widget.onDateVisibilityChanged != null) {
              header = VisibilityDetector(
                key: Key('header-$dateKey'),
                onVisibilityChanged: (VisibilityInfo info) {
                  // 当可见比例大于50%时认为可见
                  widget.onDateVisibilityChanged!(
                      dateKey, info.visibleFraction > 0.5);
                },
                child: header,
              );
            }

            return _homeRow(context, header,
                first: true, separated: !isFirst, dayHeader: journal);
          } else {
            // 渲染交易项
            final it = item.$2 as ({
              Transaction t,
              Category? category,
              Account? account,
              Account? toAccount
            });
            final allItemsInDay = item.$3 as List<
                ({
                  Transaction t,
                  Category? category,
                  Account? account,
                  Account? toAccount
                })>;
            final isTransfer = it.t.type == 'transfer';
            final isExpense = it.t.type == 'expense';

            // 获取分类显示名称
            final categoryName =
                CategoryUtils.getDisplayName(it.category?.name, context);

            final subtitle = it.t.note ?? '';

            // 检查是否是当天最后一项
            final isLastInGroup = allItemsInDay.last.t.id == it.t.id;

            // 账户名 — D 方案:account / toAccount 已经由 watchTransactionsWith*
            // 的 LEFT JOIN(+ SharedLedger* hydration)直接挂在 tx 记录上,
            // 跟 category 同款。UI 只读 it.account?.name,Drift 自动响应主表
            // accounts 行变化 + 镜像表 sharedLedgerAccounts 变化,无需任何
            // 命令式 cache / setState / provider fallback。
            final accountFeatureEnabled =
                ref.watch(accountFeatureEnabledProvider).valueOrNull ?? true;
            String? accountName;
            String? toAccountName;
            if (accountFeatureEnabled) {
              accountName = it.account?.name;
              if (isTransfer) toAccountName = it.toAccount?.name;
            }

            final row = Container(
              key: Key('tx-${it.t.id}-$itemIndex'),
              margin: widget.flatSurface
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(horizontal: 17),
              decoration: BoxDecoration(
                  color: widget.flatSurface
                      ? Colors.transparent
                      : BeeCardTheme.of(context).surface,
                  borderRadius: BorderRadius.vertical(
                      top: !widget.flatSurface &&
                              allItemsInDay.first.t.id == it.t.id
                          ? const Radius.circular(22)
                          : Radius.zero,
                      bottom: !widget.flatSurface && isLastInGroup
                          ? const Radius.circular(22)
                          : Radius.zero)),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Builder(
                    builder: (context) {
                      final batch = _batches[it.t.id];
                      if (batch != null) {
                        return ReimbursementBatchTile(
                            batch: batch,
                            accountName: accountName,
                            allowDelete: true,
                            horizontalInset: widget.flatSurface ? 0 : 4,
                            hide: widget.hideAmounts,
                            beforeOpen: switchToStreamMode);
                      }
                      // 获取该交易的标签（优先使用预加载数据）
                      final transactionTags = _getTagsForTransaction(it.t.id);
                      final tagsList = transactionTags
                          .map((t) => (id: t.id, name: t.name, color: t.color))
                          .toList();

                      // 转账账户信息
                      final transferAccountInfo = accountName != null && toAccountName != null
                          ? '$accountName → $toAccountName'
                          : accountName ?? toAccountName;

                      // 获取附件数量（优先使用预加载数据）
                      final attachmentCount =
                          _getAttachmentCountForTransaction(it.t.id);

                      return TransactionListItem(
                        journal: journal,
                        gestureTransaction: it.t,
                        // Only the full snapshot has every cross-period refund.
                        // A preview uses the shared ledger activity instead.
                        refundedMinor: !_publishedIsPreview && isExpense
                            ? _refunded[(it.t.ledgerId, it.t.syncId)] ?? 0
                            : null,
                        beforeGestureAction: switchToStreamMode,
                        // Flat lists inherit the frame's gutter. Standalone
                        // cards start at 17px, so add 4px to match the 21px header.
                        horizontalInset: widget.flatSurface ? 0 : 4,
                        canDelete: true,
                        icon: getCategoryIconData(
                            category: it.category, categoryName: categoryName),
                        category: it.category,
                        title: subtitle,
                        transferToCreditCard: it.toAccount?.type == 'credit_card',
                        categoryName: isTransfer ? null : categoryName,
                        amount: it.t.amount,
                        currencyCode: it.t.currencyCode,
                        nativeAmount: it.t.nativeAmount,
                        isExpense: isExpense,
                        isTransfer: isTransfer,
                        hide: widget.hideAmounts,
                        happenedAt: it.t.happenedAt,
                        accountName: isTransfer
                            ? transferAccountInfo // 转账始终在第三行显示账户信息
                            : accountName,
                        tags: tagsList.isNotEmpty ? tagsList : null,
                        attachmentCount: attachmentCount,
                        excludeFromStats: it.t.excludeFromStats,
                        excludeFromBudget: it.t.excludeFromBudget,
                        onAttachmentTap: attachmentCount > 0
                            ? () async {
                                switchToStreamMode(); // 用户交互，切换到 Stream 模式
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AttachmentPreviewPage.fromTransaction(
                                      transactionId: it.t.id,
                                    ),
                                  ),
                                );
                              }
                            : null,
                        onTagTap: (tagId, tagName) async {
                          switchToStreamMode(); // 用户交互，切换到 Stream 模式
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TagDetailPage(
                                tagId: tagId,
                                tagName: tagName,
                              ),
                            ),
                          );
                        },
                        onTap: () async {
                          switchToStreamMode(); // 用户交互，切换到 Stream 模式
                          final financial = FinancialDetails.fromStorage(
                              it.t.financialDetailsJson);
                          if (financial.reimbursable ||
                              financial.settlementKind != null) {
                            await Navigator.of(context)
                                .push(MaterialPageRoute<void>(
                              builder: (_) => TransactionDetailPage(
                                transactionId: it.t.id,
                                ledgerId: it.t.ledgerId,
                              ),
                            ));
                          } else {
                            await TransactionEditUtils.editTransaction(
                              context,
                              ref,
                              it.t,
                              it.category,
                            );
                          }
                        },
                        onLongPressStart: (_) =>
                            _showTransactionActions(it.t, context),
                        onCategoryTap: !isTransfer && it.category?.id != null
                            ? () async {
                                switchToStreamMode(); // 用户交互，切换到 Stream 模式
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => CategoryDetailPage(
                                      categoryId: it.category!.id,
                                      categoryName: categoryName,
                                    ),
                                  ),
                                );
                              }
                            : null,
                      );
                    },
                  ),
                  if (!isLastInGroup)
                    if (journal)
                      const Divider(height: 1, thickness: .6, indent: 48)
                    else
                      BeeDivider.short(indent: 56 + 16, endIndent: 16),
                ],
              ),
            );
            return _homeRow(context, row, last: journal && isLastInGroup);
          }
        },
        childCount:
            _leadingCount + (_flatItems.isEmpty ? 1 : _flatItems.length),
        // An offscreen cached home item can otherwise retain an active loading
        // animation or subscriptions from the overview and reminders.
        disableCacheItems: widget.leading != null,
        keepPosition: true,
        // Keep the reading position while browsing. At the top, a newly
        // published day should become visible even after the scroll has settled.
        keepPositionOffset: 1,
        onItemKey: (index) {
          if (_leadingCount > 0 && index == 0) return 'home-overview';
          if (_flatItems.isEmpty) return 'empty-${widget.ledgerId}';
          final item = _flatItems[index - _leadingCount];
          return item.$1 == 'transaction'
              ? 'transaction-${(item.$2 as TransactionRowData).t.id}'
              : '${item.$1}-${widget.ledgerId}-${item.$2}';
        },
      ),
    );
    return list;
  }

  Widget _bottomSpacer(BuildContext context) =>
      SizedBox(height: MediaQuery.paddingOf(context).bottom + 16);

  Widget _homeRow(BuildContext context, Widget child,
      {bool first = false,
      bool last = false,
      bool separated = false,
      bool dayHeader = false}) {
    if (widget.leading == null) return child;
    // Assemble the daily card from virtual rows, preserving per-row layout,
    // month jumps and the visibility detector on each individual header.
    if (Theme.of(context).platform == TargetPlatform.android) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TransactionDayCardRow(
          first: first,
          last: last,
          separated: separated,
          header: dayHeader ? child : null,
          child: dayHeader ? null : child,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 17),
      child: Material(
        color: BeeCardTheme.of(context).surface,
        borderRadius: last
            ? const BorderRadius.vertical(bottom: Radius.circular(22))
            : null,
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: EdgeInsets.fromLTRB(15, 0, 15, last ? 9 : 0),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _emptyContent(BuildContext context) {
    if (_detailsError != null || widget.sourceError != null) {
      final l = AppLocalizations.of(context);
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(l.commonError),
        TextButton(onPressed: _retry, child: Text(l.v4RecordingRetry)),
      ]));
    }
    if (_loadingDetails || !widget.sourceReady) {
      return const Center(
          child: SizedBox.square(
              dimension: 22, child: CircularProgressIndicator(strokeWidth: 2)));
    }
    return widget.emptyWidget ??
        BeeEmptyState(
          title: AppLocalizations.of(context).commonEmpty,
          message: AppLocalizations.of(context).homeNoRecords,
          icon: DecoratedBox(
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: .08)),
              child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: BeeIcon(
                      size: 52, color: Theme.of(context).colorScheme.primary))),
        );
  }

  void _retry() {
    if (widget.sourceError != null) {
      widget.onRetrySource?.call();
    }
    if (widget.sourceError == null || _detailsError != null) {
      _refreshDetails(force: true);
    }
  }

  Widget? _buildLoadStatus(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_detailsError != null || widget.sourceError != null) {
      return Padding(
          key: const ValueKey('transaction-feed-error'),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l.commonError),
                TextButton(onPressed: _retry, child: Text(l.v4RecordingRetry)),
              ]));
    }
    if (_loadingDetails ||
        _publishedIsPreview ||
        !widget.sourceReady ||
        widget.sourceLoading) {
      // The home preview already shows useful entries while the complete
      // snapshot is loading. Short ledgers can have the tail on screen.
      if (widget.leading != null && _publishedIsPreview) return null;
      return const Padding(
          key: ValueKey('transaction-feed-loading'),
          padding: EdgeInsets.all(16),
          child: Center(
              child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))));
    }
    return null;
  }
}
