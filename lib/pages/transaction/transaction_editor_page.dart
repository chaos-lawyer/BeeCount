import 'dart:async';
import 'dart:io';

import '../shared/scaffold/widgets/page_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../data/db.dart';
import '../../data/repositories/local/local_repository.dart';
import '../../utils/shared_ledger_picker_filter.dart';
import 'recording/bindings/amount_editor_sheet.dart';
import 'recording/bindings/transfer_form.dart';
import 'recording/bindings/recording_category_section.dart';
import 'recording/bindings/recording_save.dart';
import 'recording/bindings/transfer_inline_accounts.dart';

/// 交易编辑器页面
/// 支持创建/编辑收入、支出和转账记录
class TransactionEditorPage extends ConsumerStatefulWidget {
  final bool isCopy;
  final String initialKind; // 'expense', 'income', or 'transfer'
  // Retained for existing callers; recording now opens the full editor.
  final bool quickAdd;

  /// Adding from a day header should keep that day in view after saving.
  final bool scrollHomeToTopOnSave;

  final int? initialCategoryId;
  final String? initialNote; // 用于金额输入弹窗回填备注
  final double? initialAmount;
  final DateTime? initialDate;
  final int? editingTransactionId;
  final int? initialAccountId;
  final int? initialToAccountId; // 转账时的目标账户
  final List<int>? initialTagIds; // 初始标签ID列表
  final bool initialExcludeFromStats; // 不计入收支，编辑模式回显
  final bool initialExcludeFromBudget; // 不计入预算，编辑模式回显
  // v30 多币种编辑回显(推隐含汇率用)
  final String? initialCurrencyCode;
  final String? initialFinancialDetailsJson;
  final double? initialNativeAmount;

  /// 新建交易时预填的待保存附件（如 AI 任务中心暂存的原图凭证）。
  final List<File>? initialAttachments;

  /// 顶部可选溯源提示条（如 AI 语音原文或原始凭证快捷预览条）。
  final Widget? topBanner;

  /// 新建/保存成功后的异步回执（供 AI 任务中心将草稿原子标记为已确认）。
  final Future<void> Function(
    int transactionId, {
    required String kind,
    required double amount,
    required String? categoryName,
    required int? accountId,
    required String? note,
    required int ledgerId,
  })? onTransactionSaved;

  const TransactionEditorPage({
    super.key,
    this.isCopy = false,
    required this.initialKind,
    this.quickAdd = false,
    this.scrollHomeToTopOnSave = true,
    this.initialCategoryId,
    this.initialNote,
    this.initialAmount,
    this.initialDate,
    this.editingTransactionId,
    this.initialAccountId,
    this.initialToAccountId,
    this.initialTagIds,
    this.initialExcludeFromStats = false,
    this.initialExcludeFromBudget = false,
    this.initialCurrencyCode,
    this.initialFinancialDetailsJson,
    this.initialNativeAmount,
    this.initialAttachments,
    this.topBanner,
    this.onTransactionSaved,
  });

  /// Reuse business fields only; saving takes the normal creation path.
  factory TransactionEditorPage.copy({
    required Transaction source,
    required List<int> tagIds,
    DateTime? now,
  }) =>
      TransactionEditorPage(
        isCopy: true,
        initialKind: source.type,
        quickAdd: true,
        initialCategoryId: source.categorySyncIdOverride == null
            ? source.categoryId
            : syntheticIdForSyncId(source.categorySyncIdOverride!),
        initialAccountId: source.accountSyncIdOverride == null
            ? source.accountId
            : syntheticIdForSyncId(source.accountSyncIdOverride!),
        initialToAccountId: source.toAccountSyncIdOverride == null
            ? source.toAccountId
            : syntheticIdForSyncId(source.toAccountSyncIdOverride!),
        initialAmount: source.amount,
        initialDate: now ?? DateTime.now(),
        initialNote: source.note,
        initialTagIds: List.unmodifiable(tagIds),
        initialExcludeFromStats: source.excludeFromStats,
        initialExcludeFromBudget: source.excludeFromBudget,
        initialCurrencyCode: source.currencyCode,
        initialNativeAmount: source.nativeAmount,
        initialFinancialDetailsJson: source.financialDetailsJson,
      );

  @override
  ConsumerState<TransactionEditorPage> createState() =>
      _TransactionEditorPageState();
}

class _TransactionEditorPageState extends ConsumerState<TransactionEditorPage> {
  late int _selectedType;
  // Only explicit choices and prefills count as user input. Derive the
  // default at render time so it follows the current ledger and sort order.
  Category? _cardCategory;

  bool get _useDefaultCategory =>
      Theme.of(context).platform == TargetPlatform.android &&
      widget.editingTransactionId == null &&
      !widget.isCopy;

  GlobalKey<AmountEditorSheetState> _cardEditorKey =
      GlobalKey<AmountEditorSheetState>();
  final _transferEditorKey = GlobalKey<TransferFormState>();
  final _moreCategoriesFallback = ValueNotifier<VoidCallback?>(null);
  bool _cardReset = false;
  int? _retryTransactionId;
  bool _cardDirty = false;
  double _typeDragDistance = 0;
  RecordingModeDraft? _carriedDraft;
  (int?, int?) _transferAccounts = (null, null);
  final _categoriesBeforeTransfer = <int, Category>{};
  bool _cardReady = false;
  bool _cardInitFailed = false;
  bool _cardSaving = false;
  bool _homeScrollScheduled = false;
  int? _cardInitialAccountId;
  late int _cardLedgerId;
  late DateTime _cardInitialDate;

  @override
  void dispose() {
    _moreCategoriesFallback.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _cardInitialDate = widget.initialDate ?? DateUtils.dateOnly(DateTime.now());
    _selectedType = widget.initialKind == 'income'
        ? 1
        : widget.initialKind == 'transfer'
            ? 2
            : 0;
    _cardLedgerId = ref.read(currentLedgerIdProvider);
    _initializeCardEditor();
  }

  Future<void> _initializeCardEditor() async {
    if (_cardInitFailed) setState(() => _cardInitFailed = false);
    try {
      final repo = ref.read(repositoryProvider);
      final initialId = widget.initialCategoryId;
      Category? category;
      if (initialId != null) {
        category = initialId < 0 && repo is LocalRepository
            ? await repo.db.findCategoryBySyntheticId(initialId)
            : await repo.getCategoryById(initialId);
      }
      final account = widget.initialAccountId ??
          (widget.editingTransactionId == null && !widget.isCopy
              ? await defaultRecordingAccount(
                  ref, widget.initialKind, _cardLedgerId)
              : null);
      if (!mounted) return;
      setState(() {
        _cardCategory = category;
        _cardInitialAccountId = account;
        _cardReady = true;
      });
    } catch (_) {
      if (mounted) setState(() => _cardInitFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cards = BeeCardTheme.fromBrightness(theme.brightness);
    final l10n = AppLocalizations.of(context);
    final onPrimary =
        ThemeData.estimateBrightnessForColor(theme.colorScheme.primary) ==
                Brightness.light
            ? const Color(0xff262829)
            : Colors.white;
    final kind = _selectedType == 1
        ? 'income'
        : _selectedType == 2
            ? 'transfer'
            : 'expense';
    final categoryDraft =
        (ledgerId: _cardLedgerId, kind: kind, session: _cardEditorKey);
    final category = _cardCategory ??
        (_cardReady && kind != 'transfer' && _useDefaultCategory
            ? ref.watch(firstRecordingCategoryProvider(categoryDraft))
            : null);
    final preferredColumns = kind == 'transfer'
        ? 4
        : ref.watch(recordingCategoryColumnsProvider
            .select((preference) => preference.valueOrNull ?? 4));
    final page = Theme(
      data: theme.copyWith(
          textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurfaceVariant)),
          filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                  foregroundColor: onPrimary,
                  backgroundColor: theme.colorScheme.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)))),
          outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)))),
          colorScheme: theme.colorScheme.copyWith(onPrimary: onPrimary),
          extensions: [
            ...theme.extensions.values
                .where((extension) => extension is! BeeCardTheme),
            cards
          ]),
      child: V4PageScaffold(
          backgroundColor: cards.canvas,
          body: SafeArea(
              child: AbsorbPointer(
            absorbing: _cardSaving,
            child: Column(children: [
              RecordingHeader(
                  height: MediaQuery.sizeOf(context).height -
                              MediaQuery.viewPaddingOf(context).vertical <
                          720
                      ? (MediaQuery.sizeOf(context).width <= 340 ? 44 : 46)
                      : 50,
                  labels: [
                    l10n.categoryExpense,
                    l10n.categoryIncome,
                    l10n.transferTitle
                  ],
                  selectedIndex: _selectedType,
                  backLabel: l10n.commonBack,
                  onBack: () => Navigator.maybePop(context),
                  moreLabel: l10n.txFlagMoreOptions,
                  onMore: kind == 'transfer'
                      ? null
                      : () =>
                          _cardEditorKey.currentState?.showRecordingOptions(),
                  onChanged: _changeType),
              if (widget.topBanner != null) widget.topBanner!,
              Expanded(
                child: _cardInitFailed
                    ? Center(
                        child: TextButton(
                            onPressed: _initializeCardEditor,
                            child: Text(l10n.v4RecordingRetry)))
                    : !_cardReady
                        ? const Center(child: CircularProgressIndicator())
                        : kind == 'transfer'
                            ? TransferForm(
                                key: _transferEditorKey,
                                carried: _carriedDraft == null
                                    ? null
                                    : (
                                        draft: _carriedDraft!,
                                        from: _transferAccounts.$1,
                                        to: _transferAccounts.$2
                                      ),
                                systemKeyboardVisible:
                                    MediaQuery.viewInsetsOf(context).bottom >
                                        kMinInteractiveDimension,
                                onSavingChanged: (saving) {
                                  if (mounted) {
                                    setState(() => _cardSaving = saving);
                                  }
                                },
                                onTransferComplete: () {
                                  _showLatestAfterRecording();
                                  Navigator.pop(context);
                                },
                                onTransferSaved:
                                    widget.onTransactionSaved == null
                                        ? null
                                        : (txId, amount, fromAccountId, note,
                                                ledgerId) =>
                                            widget.onTransactionSaved!(
                                              txId,
                                              kind: 'transfer',
                                              amount: amount,
                                              categoryName: l10n.transferTitle,
                                              accountId: fromAccountId,
                                              note: note,
                                              ledgerId: ledgerId,
                                            ),
                                initialFromAccountId: widget.initialAccountId,
                                initialToAccountId: widget.initialToAccountId,
                                editingTransactionId:
                                    widget.editingTransactionId,
                                initialAmount: widget.initialAmount,
                                initialNote: widget.initialNote,
                                initialDate: _cardInitialDate,
                                initialTagIds: widget.initialTagIds,
                                initialPendingAttachments:
                                    widget.initialAttachments,
                                initialExcludeFromStats:
                                    widget.initialExcludeFromStats,
                                initialExcludeFromBudget:
                                    widget.initialExcludeFromBudget,
                                initialCurrencyCode: widget.initialCurrencyCode,
                                initialNativeAmount: widget.initialNativeAmount,
                                initialFinancialDetailsJson:
                                    widget.initialFinancialDetailsJson,
                              )
                            : AmountEditorSheet(
                                key: _cardEditorKey,
                                carriedDraft: _carriedDraft,
                                cardLayout: true,
                                systemKeyboardVisible:
                                    // Some floating/minimized IMEs report a
                                    // 1px inset without covering the editor.
                                    MediaQuery.viewInsetsOf(context).bottom >
                                        kMinInteractiveDimension,
                                categoryName: category?.name ?? '',
                                categoryId: category?.id,
                                categorySyncId: (category?.id ?? 0) < 0
                                    ? category?.syncId
                                    : null,
                                categorySection: RecordingCategorySection(
                                    draft: categoryDraft,
                                    preferredColumns: preferredColumns,
                                    selectedId: category?.id,
                                    moreInDetails: _moreCategoriesFallback,
                                    onSelected: (category) => setState(() {
                                          _cardCategory = category;
                                          _cardDirty = true;
                                        })),
                                moreCategoriesFallback: _moreCategoriesFallback,
                                canSubmit: category != null,
                                onLedgerChanged:
                                    widget.editingTransactionId == null &&
                                            !widget.isCopy &&
                                            _retryTransactionId == null
                                        ? _changeCardLedger
                                        : null,
                                externalDraftChanged: _cardDirty,
                                initialDate: _cardInitialDate,
                                initialAmount:
                                    _cardReset ? null : widget.initialAmount,
                                initialNote:
                                    _cardReset ? null : widget.initialNote,
                                initialAccountId: _cardInitialAccountId,
                                initialTagIds:
                                    _cardReset ? null : widget.initialTagIds,
                                initialPendingAttachments: _cardReset
                                    ? null
                                    : widget.initialAttachments,
                                showAccountPicker: true,
                                ledgerId: _cardLedgerId,
                                editingTransactionId:
                                    widget.editingTransactionId,
                                transactionKind: kind,
                                initialExcludeFromStats:
                                    widget.initialExcludeFromStats,
                                initialExcludeFromBudget:
                                    widget.initialExcludeFromBudget,
                                initialCurrencyCode: _cardReset
                                    ? null
                                    : widget.initialCurrencyCode,
                                initialFinancialDetailsJson: _cardReset
                                    ? null
                                    : widget.initialFinancialDetailsJson,
                                initialNativeAmount: _cardReset
                                    ? null
                                    : widget.initialNativeAmount,
                                allowContinueAdding: !widget.isCopy &&
                                    widget.editingTransactionId == null &&
                                    widget.onTransactionSaved == null,
                                onSubmit: (result) async {
                                  if (category == null || _cardSaving) return;
                                  setState(() => _cardSaving = true);
                                  try {
                                    await _saveTransaction(
                                        category, kind, result,
                                        targetLedgerId: _cardLedgerId);
                                  } finally {
                                    if (mounted) {
                                      setState(() => _cardSaving = false);
                                    }
                                  }
                                }),
              ),
            ]),
          ))),
    );
    if (theme.platform != TargetPlatform.android) return page;
    return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _typeDragDistance = 0,
        onHorizontalDragUpdate: (details) =>
            _typeDragDistance += details.delta.dx,
        onHorizontalDragEnd: _finishTypeSwipe,
        child: page);
  }

  Future<void> _changeCardLedger(int ledgerId) async {
    final editor = _cardEditorKey.currentState;
    if (editor == null || _cardSaving || _retryTransactionId != null) return;
    final kind = _selectedType == 1 ? 'income' : 'expense';
    final l10n = AppLocalizations.of(context);
    final hasInput = _cardCategory != null || editor.hasContentToDiscard;
    setState(() => _cardSaving = true);
    try {
      final (ledger, categories, accounts, tags, defaultAccountId) = await (
        ref.read(ledgerByIdProvider(ledgerId).future),
        ref.read(recordingCategoriesProvider((ledgerId: ledgerId, kind: kind))
            .future),
        ref.read(transferInlineAccountsProvider(
            (ledgerId: ledgerId, fromPin: null, toPin: null)).future),
        ref.read(tagsForLedgerProvider(ledgerId).future),
        hasInput
            ? Future<int?>.value()
            : defaultRecordingAccount(ref, kind, ledgerId),
      ).wait;
      if (!mounted) return;
      if (ledger == null || (ledger.isShared && ledger.myRole == 'viewer')) {
        showBeeToast(context, l10n.recordingLedgerSwitchFailed,
            tone: BeeTone.warning);
        return;
      }

      final category =
          categories.where((item) => item.id == _cardCategory?.id).firstOrNull;
      final categoryRemoved = _cardCategory != null && category == null;
      final changes = editor.applyLedgerScope(
          currency: ledger.currency.toUpperCase(),
          accounts: accounts,
          tags: tags,
          defaultAccountId: defaultAccountId,
          hasInput: hasInput);
      ref.read(currentLedgerIdProvider.notifier).state = ledgerId;
      _moreCategoriesFallback.value = null;
      setState(() {
        _cardLedgerId = ledgerId;
        _categoriesBeforeTransfer.clear();
        _transferAccounts = (null, null);
        if (!hasInput) {
          _cardInitialAccountId =
              accounts.any((account) => account.id == defaultAccountId)
                  ? defaultAccountId
                  : null;
        }
        _cardCategory = category;
        _cardDirty = hasInput;
      });

      final notice = [
        if (changes.clearedAmount) l10n.recordingLedgerAmountReset,
        if (changes.clearedLinks || categoryRemoved)
          l10n.recordingLedgerCheckFields,
      ].join(' ');
      if (notice.isNotEmpty) {
        showBeeToast(context, notice, tone: BeeTone.warning);
      }
    } catch (_) {
      if (mounted) {
        showBeeToast(context, l10n.recordingLedgerSwitchFailed,
            tone: BeeTone.warning);
      }
    } finally {
      if (mounted) setState(() => _cardSaving = false);
    }
  }

  void _finishTypeSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final distance = _typeDragDistance;
    if (distance.abs() < 52 && (distance.abs() < 16 || velocity.abs() < 320)) {
      return;
    }
    final next = _selectedType + (distance < 0 ? 1 : -1);
    if (next >= 0 && next <= 2) unawaited(_changeType(next));
  }

  Future<void> _changeType(int index) async {
    if (!_cardReady ||
        _cardSaving ||
        _selectedType == index ||
        _retryTransactionId != null ||
        (_transferEditorKey.currentState?.hasPendingSave ?? false)) {
      return;
    }
    final previousIndex = _selectedType;
    final previousLedger = _cardLedgerId;
    if (previousIndex == 2 || index == 2) {
      _switchTransferMode(index);
      return;
    }
    var hadChanges = _cardCategory != null ||
        (_cardEditorKey.currentState?.hasDraftChanges ?? false);
    if (!hadChanges &&
        widget.editingTransactionId == null &&
        !widget.isCopy &&
        widget.initialAccountId == null &&
        widget.initialCurrencyCode == null) {
      final accountId = await defaultRecordingAccount(
          ref, index == 1 ? 'income' : 'expense', _cardLedgerId);
      if (!mounted ||
          _selectedType != previousIndex ||
          _cardLedgerId != previousLedger) {
        return;
      }
      // Input may have changed while the default account was loading.
      hadChanges = _cardCategory != null ||
          (_cardEditorKey.currentState?.hasDraftChanges ?? false);
      if (!hadChanges &&
          (_cardEditorKey.currentState
                  ?.applyDefaultAccountIfUntouched(accountId) ??
              false)) {
        _cardInitialAccountId = accountId;
      }
    }
    if (!mounted ||
        _selectedType != previousIndex ||
        _cardLedgerId != previousLedger) {
      return;
    }
    _moreCategoriesFallback.value = null;
    setState(() {
      _selectedType = index;
      _cardCategory = null;
      _cardDirty = hadChanges;
    });
  }

  void _switchTransferMode(int next) {
    FocusManager.instance.primaryFocus?.unfocus();
    final previous = _selectedType;
    final editor = _cardEditorKey.currentState;
    final transfer = _transferEditorKey.currentState?.modeDraft;
    final hasDraft = _cardCategory != null ||
        (editor?.hasContentToDiscard ?? false) ||
        _carriedDraft != null;
    final draft = previous == 2
        ? transfer?.draft
        : hasDraft
            ? editor?.modeDraft
            : null;
    _moreCategoriesFallback.value = null;

    setState(() {
      if (next == 2) {
        final category = _cardCategory;
        if (category != null) _categoriesBeforeTransfer[previous] = category;
        final accountId = draft?.accountId;
        if (previous == 0) {
          _transferAccounts = (
            accountId,
            _transferAccounts.$2 == accountId ? null : _transferAccounts.$2
          );
        } else {
          _transferAccounts = (
            _transferAccounts.$1 == accountId ? null : _transferAccounts.$1,
            accountId
          );
        }
      } else if (transfer != null) {
        _transferAccounts = (transfer.from, transfer.to);
        _cardInitialAccountId = next == 0 ? transfer.from : transfer.to;
      }
      _carriedDraft = draft;
      _cardCategory = next == 2 ? null : _categoriesBeforeTransfer.remove(next);
      _selectedType = next;
      _cardDirty = draft != null;
    });
  }

  void _showLatestAfterRecording() {
    if (!widget.scrollHomeToTopOnSave ||
        widget.editingTransactionId != null ||
        _homeScrollScheduled) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route == null) return;
    _homeScrollScheduled = true;
    final homeScroll = ref.read(homeScrollToTopProvider.notifier);
    // Wait for the editor to exit, including after a series of saves.
    unawaited(route.completed.then((_) {
      if (homeScroll.mounted) homeScroll.state++;
    }));
  }

  Future<void> _saveTransaction(
    Category c,
    String kind,
    AmountEditorResult res, {
    required int targetLedgerId,
  }) async {
    int? createdTxId;
    await persistRecordingDraft(ref,
        ledgerId: targetLedgerId,
        category: c,
        kind: kind,
        result: res,
        editingId: widget.editingTransactionId ?? _retryTransactionId,
        onCreated: (id) {
      _retryTransactionId = id;
      createdTxId = id;
    });
    final savedTxId =
        widget.editingTransactionId ?? createdTxId ?? _retryTransactionId;
    if (savedTxId != null && widget.onTransactionSaved != null) {
      await widget.onTransactionSaved!(
        savedTxId,
        kind: kind,
        amount: res.amount,
        categoryName: c.name,
        accountId: res.accountId,
        note: res.note,
        ledgerId: targetLedgerId,
      );
    }
    // 更新小组件数据（后台执行，不阻塞UI）
    if (mounted) {
      _showLatestAfterRecording();
      updateAppWidget(ref);
    }
    _retryTransactionId = null;
    if (res.continueAdding && mounted) {
      setState(() {
        _cardEditorKey = GlobalKey<AmountEditorSheetState>();
        _cardReset = true;
        _carriedDraft = null;
        _categoriesBeforeTransfer.clear();
        _transferAccounts = (null, null);
        _cardCategory = null;
        _cardDirty = false;
        _retryTransactionId = null;
        _cardInitialDate = DateUtils.dateOnly(res.date);
      });
    }
    if (!res.continueAdding && mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    if (res.continueAdding && mounted) {
      showBeeToast(
        context,
        _useDefaultCategory
            ? AppLocalizations.of(context).commonSaved
            : AppLocalizations.of(context).transactionSavedNextCategory,
        tone: BeeTone.success,
      );
    }
    // 反馈：轻微触感 + 系统点击音
    HapticFeedback.lightImpact();
    SystemSound.play(SystemSoundType.click);
  }
}
