import 'dart:async';
import 'dart:io';

import '../shared/scaffold/widgets/page_scaffold.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../providers/recording_preferences.dart';
import 'recording/bindings/recording_accounts.dart';
import '../../data/db.dart';
import '../../models/financial_amounts.dart';
import '../../data/repositories/local/local_repository.dart';
import '../../utils/shared_ledger_picker_filter.dart';
import 'recording/bindings/amount_editor_sheet.dart';
import 'recording/bindings/transfer_form.dart';
import 'recording/bindings/recording_category_section.dart';
import 'recording/bindings/recording_save.dart';
import 'recording/bindings/recording_batch.dart';
import 'recording/bindings/transfer_inline_accounts.dart';

/// 交易编辑器页面
/// 支持创建/编辑收入、支出和转账记录
class TransactionEditorPage extends ConsumerStatefulWidget {
  // Include manually opened editors and drafts with a picker on top.
  static final _routes = <ModalRoute<dynamic>>{};
  static bool isOpenIn(NavigatorState navigator) =>
      _routes.any((route) => route.navigator == navigator && route.isActive);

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

class _TransactionEditorPageState extends ConsumerState<TransactionEditorPage>
    with SingleTickerProviderStateMixin {
  ModalRoute<dynamic>? _editorRoute;
  late final AnimationController _typePosition;
  bool _typeDragging = false;
  bool _edgeDrag = false;
  int _typeRequest = 0;
  bool _updatingAccount = false;

  late int _selectedType;
  // Only explicit choices and prefills count as user input. Derive the
  // default at render time so it follows the current ledger and sort order.
  Category? _cardCategory;
  RecordingBatch _batch = RecordingBatch();
  RecordingCategoryMemory? _categoryMemory;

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
  double _typeDragOrigin = 0;
  RecordingModeDraft? _carriedDraft;
  (int?, int?) _transferAccounts = (null, null);
  final _categoriesBeforeTransfer = <int, Category>{};
  bool _cardReady = false;
  bool _hasLinkedReceipts = false;
  bool _cardStarted = false;
  bool _cardInitFailed = false;
  bool _cardSaving = false;
  bool _homeScrollScheduled = false;
  int? _cardInitialAccountId;
  late int _cardLedgerId;
  late DateTime _cardInitialDate;

  @override
  void dispose() {
    TransactionEditorPage._routes.remove(_editorRoute);
    _typePosition.dispose();
    _moreCategoriesFallback.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    _selectedType = widget.initialKind == 'income'
        ? 1
        : widget.initialKind == 'transfer'
            ? 2
            : 0;
    _typePosition = AnimationController(
        vsync: this, upperBound: 2, value: _selectedType.toDouble());
    _cardLedgerId = ref.read(currentLedgerIdProvider);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cardStarted) {
      _editorRoute = ModalRoute.of(context);
      if (_editorRoute != null) TransactionEditorPage._routes.add(_editorRoute!);
      _cardStarted = true;
      final now = DateTime.now();
      _cardInitialDate = widget.initialDate ??
          (_androidRecording ? now : DateUtils.dateOnly(now));
      _initializeCardEditor();
    }
    if (BeeMotion.reduced(context)) {
      _typePosition.value = _selectedType.toDouble();
    }
  }

  bool get _androidRecording =>
      !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

  bool get _canChangeLedger =>
      widget.editingTransactionId == null &&
      !widget.isCopy &&
      _retryTransactionId == null;

  bool get _canChangeTransferLedger =>
      _androidRecording &&
      _canChangeLedger &&
      widget.onTransactionSaved == null &&
      !(_transferEditorKey.currentState?.hasPendingSave ?? false);

  bool get _resetTransferPrefill => _cardReset && _androidRecording;

  bool _hasExplicitChoice(AmountEditorSheetState editor) =>
      _androidRecording &&
      _canChangeLedger &&
      (editor.hasAccountOrCurrencyChoice ||
          (!_cardReset &&
              (widget.initialAccountId != null ||
                  widget.initialCurrencyCode != null)));

  bool get _useDefaultAccount =>
      widget.editingTransactionId == null &&
      !widget.isCopy &&
      (_resetTransferPrefill ||
          (widget.initialAccountId == null &&
              widget.initialCurrencyCode == null));

  // Keep the two sort snapshots scoped to the current draft. Listening here
  // warms the other mode without rebuilding the form on its data changes.
  void _prepareModes() {
    for (final kind in ['expense', 'income']) {
      ref.listen(
          orderedRecordingCategoriesProvider(
              (ledgerId: _cardLedgerId, kind: kind, session: _cardEditorKey)),
          (_, __) {});
    }
    ref.listen(
        transferInlineAccountsProvider((
          ledgerId: _cardLedgerId,
          fromPin: _resetTransferPrefill ? null : widget.initialAccountId,
          toPin: _resetTransferPrefill ? null : widget.initialToAccountId
        )),
        (_, __) {});
    if (_useDefaultAccount) {
      for (final preference in [
        defaultExpenseAccountIdProvider,
        defaultIncomeAccountIdProvider
      ]) {
        final id = ref.watch(preference.select((value) => value.valueOrNull));
        if (id != null) ref.listen(accountByIdProvider(id), (_, __) {});
      }
    }
  }

  Future<void> _initializeCardEditor() async {
    if (_cardInitFailed) setState(() => _cardInitFailed = false);
    try {
      final useDefault = widget.editingTransactionId == null &&
          !widget.isCopy &&
          (!_androidRecording || widget.initialCurrencyCode == null);
      final memory = _androidRecording && _useDefaultCategory &&
              widget.onTransactionSaved == null
          ? RecordingCategoryMemory.load()
          : null;
      final repo = ref.read(repositoryProvider);
      final initialId = widget.initialCategoryId;
      final editingId = widget.editingTransactionId;
      if (editingId != null &&
          widget.initialKind == 'expense' &&
          repo is LocalRepository) {
        final original = await repo.getTransactionById(editingId);
        _hasLinkedReceipts = original != null &&
            (await repo.getSettlementReceipts(original)).isNotEmpty;
        if (!mounted) return;
      }
      Category? category;
      if (initialId != null) {
        category = initialId < 0 && repo is LocalRepository
            ? await repo.db.findCategoryBySyntheticId(initialId)
            : await repo.getCategoryById(initialId);
      }
      final account = widget.initialAccountId ??
          (useDefault
              ? await defaultRecordingAccount(
                  ref, widget.initialKind, _cardLedgerId)
              : null);
      _categoryMemory = await memory;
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

  Category? _defaultCategory(RecordingCategoryDraft draft, Ledger? ledger) {
    final ordered = ref.watch(orderedRecordingCategoriesProvider(draft));
    if (ordered.hasError) return null;
    final choices = ordered.valueOrNull ?? const <Category>[];
    final last = ledger == null ? null : _categoryMemory?.read(ledger, draft.kind, choices);
    return last ?? choices.where((c) => c.level == 1).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cards = _androidRecording
        ? BeeCardTheme.of(context).copyWith(surfaceBlur: 0)
        : BeeCardTheme.fromBrightness(theme.brightness);
    final l10n = AppLocalizations.of(context);
    final onPrimary = _androidRecording
        ? theme.colorScheme.onPrimary
        : ThemeData.estimateBrightnessForColor(theme.colorScheme.primary) ==
                Brightness.light
            ? const Color(0xff262829)
            : Colors.white;
    final kind = _selectedType == 1
        ? 'income'
        : _selectedType == 2
            ? 'transfer'
            : 'expense';
    _prepareModes();
    final typeRequest = _typeRequest;
    final transferLedger = kind == 'transfer' && _canChangeTransferLedger;
    final transferPrefill = _resetTransferPrefill ? null : widget;
    final categoryDraft =
        (ledgerId: _cardLedgerId, kind: kind, session: _cardEditorKey);
    final allowBatch = kind != 'transfer' &&
        !widget.isCopy &&
        widget.editingTransactionId == null &&
        widget.onTransactionSaved == null;
    final ledger = allowBatch
        ? ref.watch(ledgerByIdProvider(_cardLedgerId)).valueOrNull
        : null;
    final initial = _cardCategory;
    // An existing transaction keeps its original category even if the owner
    // later disabled it. Copies, shortcuts and new drafts must use live choices.
    final keepOriginal = widget.editingTransactionId != null &&
        initial?.id == widget.initialCategoryId && kind == widget.initialKind;
    final category = initial != null && !keepOriginal
        ? ref.watch(recordingCategoriesProvider((ledgerId: _cardLedgerId, kind: kind))
            .select((value) => value.valueOrNull
                ?.where((entry) => entry.id == initial.id).firstOrNull))
        : initial ??
        (_cardReady && kind != 'transfer' && _useDefaultCategory
            ? _defaultCategory(categoryDraft, ledger)
            : null);
    // Only suggest an account for a new, unpinned draft. Existing entries,
    // AI prefills, explicit "no account" and transfer drafts keep their choice.
    final suggestAccount = _androidRecording &&
        !_updatingAccount &&
        allowBatch &&
        _useDefaultAccount &&
        !_batch.account &&
        _carriedDraft == null &&
        _retryTransactionId == null &&
        ref.watch(accountFeatureEnabledProvider).valueOrNull == true &&
        (ref.watch(preferCategoryAccountProvider).valueOrNull ?? true);
    final suggestion = suggestAccount && category != null
        ? ref.watch(recordingCategoryAccountProvider((
            ledgerId: _cardLedgerId,
            kind: kind,
            categoryId: category.id,
            categorySyncId: category.syncId,
            draft: _cardEditorKey,
          )))
        : null;
    final resolvingAccount = _updatingAccount ||
        (suggestion?.isLoading == true && suggestion?.hasValue != true);
    final pairScope = ledger == null
        ? null
        : (ledger: ledger.id, syncId: ledger.syncId, kind: kind);
    final pairs = pairScope == null ||
            ref.watch(accountFeatureEnabledProvider).valueOrNull != true
        ? const <RecordingPair>[]
        : ref.watch(recordingPairsProvider(pairScope)).valueOrNull ??
            const <RecordingPair>[];
    // Settlement receipts are intentionally created without a category.
    // Editing their note or tags must not require classifying them as income.
    final linkedReceipt = widget.editingTransactionId != null &&
        kind == 'income' &&
        widget.initialCategoryId == null &&
        FinancialDetails.fromStorage(widget.initialFinancialDetailsJson)
                .settlementKind !=
            null;
    final pendingCategory = kind != 'transfer' &&
        category == null &&
        ref.watch(orderedRecordingCategoriesProvider(categoryDraft)
            .select((value) => value.isLoading && !value.hasValue));
    final preferredColumns = kind == 'transfer'
        ? 4
        : RecordingCategoryColumns.resolve(
            context, ref.watch(recordingCategoryColumnsProvider).valueOrNull);
    // Android draws the keypad under the IME. The bottom safe area remains
    // reserved, so only the part above it overlaps the recording frame.
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardInset = _androidRecording
        ? (inset - MediaQuery.viewPaddingOf(context).bottom).clamp(0.0, inset)
        : inset;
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
        resizeToAvoidBottomInset: !_androidRecording,
        backgroundColor: _androidRecording ? cards.surface : cards.canvas,
        body: SafeArea(
          maintainBottomViewPadding: _androidRecording,
          child: AbsorbPointer(
            absorbing: _cardSaving,
            child: Column(children: [
              RecordingHeader(
                  height: _androidRecording
                      ? 52
                      : MediaQuery.sizeOf(context).height -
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
                  position: _typePosition,
                  backLabel: l10n.commonBack,
                  onBack: () => Navigator.maybePop(context),
                  moreLabel: l10n.txFlagMoreOptions,
                  onMore: kind == 'transfer'
                      ? transferLedger
                          ? () => _transferEditorKey.currentState?.amountEditor
                              ?.pickRecordingLedger()
                          : null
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
                        ? const RecordingDelayedProgress()
                        : kind == 'transfer'
                            ? TransferForm(
                                key: _transferEditorKey,
                                ledgerId:
                                    _androidRecording ? _cardLedgerId : null,
                                onLedgerChanged:
                                    transferLedger ? _changeCardLedger : null,
                                carried: _carriedDraft == null
                                    ? null
                                    : (
                                        draft: _carriedDraft!,
                                        from: _transferAccounts.$1,
                                        to: _transferAccounts.$2
                                      ),
                                systemKeyboardInset: keyboardInset,
                                onSavingChanged: (saving) {
                                  if (mounted) {
                                    setState(() => _cardSaving = saving);
                                  }
                                },
                                isCurrentMode: () =>
                                    mounted && typeRequest == _typeRequest,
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
                                initialFromAccountId:
                                    transferPrefill?.initialAccountId,
                                initialToAccountId:
                                    transferPrefill?.initialToAccountId,
                                editingTransactionId:
                                    widget.editingTransactionId,
                                initialAmount: transferPrefill?.initialAmount,
                                initialNote: transferPrefill?.initialNote,
                                initialDate: _cardInitialDate,
                                initialTagIds: transferPrefill?.initialTagIds,
                                initialPendingAttachments:
                                    transferPrefill?.initialAttachments,
                                initialExcludeFromStats:
                                    widget.initialExcludeFromStats,
                                initialExcludeFromBudget:
                                    widget.initialExcludeFromBudget,
                                initialCurrencyCode:
                                    transferPrefill?.initialCurrencyCode,
                                initialNativeAmount:
                                    transferPrefill?.initialNativeAmount,
                                initialFinancialDetailsJson: transferPrefill
                                    ?.initialFinancialDetailsJson,
                              )
                            : AmountEditorSheet(
                                key: _cardEditorKey,
                                carriedDraft: _carriedDraft,
                                cardLayout: true,
                                systemKeyboardInset: keyboardInset,
                                categoryName: category?.name ?? '',
                                categoryId: category?.id,
                                categorySyncId: (category?.id ?? 0) < 0
                                    ? category?.syncId
                                    : null,
                                batch: allowBatch ? _batch : null,
                                pairScope: pairScope,
                                categorySection: RecordingCategorySection(
                                    automatic: _cardCategory == null &&
                                        category != null,
                                    shortcuts: pairs.isEmpty
                                        ? null
                                        : Row(children: [
                                            for (final pair in pairs)
                                              Expanded(
                                                  child: TextButton(
                                                key: ValueKey(
                                                    'recording-pair-${pair.category.id}-${pair.account.id}'),
                                                onPressed: () {
                                                  if (_cardSaving ||
                                                      _updatingAccount ||
                                                      _cardLedgerId !=
                                                          pairScope?.ledger ||
                                                      _cardEditorKey
                                                              .currentState
                                                              ?.applyPinnedAccount(
                                                                  pair.account) !=
                                                          true) {
                                                    return;
                                                  }
                                                  setState(() {
                                                    _cardCategory =
                                                        pair.category;
                                                    _cardDirty = true;
                                                  });
                                                },
                                                child: Text(
                                                    pairLabel(context, pair),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis),
                                              )),
                                          ]),
                                    draft: categoryDraft,
                                    preferredColumns: preferredColumns,
                                    selectedId: category?.id,
                                    moreInDetails: _moreCategoriesFallback,
                                    onSelected: (category) => setState(() {
                                          _cardCategory = category;
                                          _cardDirty = true;
                                        })),
                                moreCategoriesFallback: _moreCategoriesFallback,
                                canSubmit:
                                    (category != null || linkedReceipt) &&
                                        !resolvingAccount,
                                blockedSubmitLabel:
                                    pendingCategory || resolvingAccount
                                        ? l10n.commonSave
                                        : null,
                                onLedgerChanged:
                                    _canChangeLedger ? _changeCardLedger : null,
                                externalDraftChanged: _cardDirty,
                                initialDate: _cardInitialDate,
                                initialAmount:
                                    _cardReset ? null : widget.initialAmount,
                                initialNote:
                                    _cardReset ? null : widget.initialNote,
                                useCategoryAccount: suggestAccount,
                                initialAccountId: suggestion?.valueOrNull ??
                                    _cardInitialAccountId,
                                initialTagIds: _cardReset
                                    ? _batch.retained
                                    : widget.initialTagIds,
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
                                  if (typeRequest != _typeRequest ||
                                      categoryDraft.ledgerId != _cardLedgerId ||
                                      (category == null && !linkedReceipt) ||
                                      _cardSaving ||
                                      resolvingAccount) {
                                    return;
                                  }
                                  setState(() => _cardSaving = true);
                                  try {
                                    await _saveTransaction(
                                        category, kind, result,
                                        targetLedgerId: _cardLedgerId,
                                        rememberIn: ledger);
                                  } finally {
                                    if (mounted) {
                                      setState(() => _cardSaving = false);
                                    }
                                  }
                                }),
              ),
            ]),
          ),
        ),
      ),
    );
    if (theme.platform != TargetPlatform.android) return page;
    // A recognised drag can receive onEnd even on a system cancellation.
    return Listener(
        onPointerCancel: (_) => _cancelTypeSwipe(),
        child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragDown: (details) {
              final width = MediaQuery.sizeOf(context).width;
              _edgeDrag = details.globalPosition.dx < 20 ||
                  details.globalPosition.dx > width - 20;
            },
            onHorizontalDragStart: (_) {
              _typeDragging = !_edgeDrag && _canChangeType;
              _typeDragDistance = 0;
              if (_typeDragging) {
                _typePosition.stop();
                _typeDragOrigin = _typePosition.value;
              }
            },
            onHorizontalDragUpdate: _previewTypeSwipe,
            onHorizontalDragCancel: _cancelTypeSwipe,
            onHorizontalDragEnd: _finishTypeSwipe,
            child: page));
  }

  Future<void> _changeCardLedger(int ledgerId) async {
    final transfer =
        _selectedType == 2 ? _transferEditorKey.currentState : null;
    final editor = transfer?.amountEditor ?? _cardEditorKey.currentState;
    if (editor == null ||
        _cardSaving ||
        !_canChangeLedger ||
        (_selectedType == 2 && !_canChangeTransferLedger) ||
        _cardLedgerId == ledgerId) {
      return;
    }
    final android = _androidRecording;
    final kind = _selectedType == 1 ? 'income' : 'expense';
    final l10n = AppLocalizations.of(context);
    final hasInput = _cardCategory != null ||
        editor.hasContentToDiscard ||
        _hasExplicitChoice(editor);
    setState(() => _cardSaving = true);
    try {
      final (ledger, categories, accounts, tags, defaultAccountId) = await (
        android
            ? ref.refresh(ledgerByIdProvider(ledgerId).future)
            : ref.read(ledgerByIdProvider(ledgerId).future),
        transfer == null
            ? ref.read(
                recordingCategoriesProvider((ledgerId: ledgerId, kind: kind))
                    .future)
            : Future.value(const <Category>[]),
        ref.read(transferInlineAccountsProvider(
            (ledgerId: ledgerId, fromPin: null, toPin: null)).future),
        ref.read(tagsForLedgerProvider(ledgerId).future),
        hasInput || transfer != null
            ? Future<int?>.value()
            : defaultRecordingAccount(ref, kind, ledgerId),
      ).wait;
      if (!mounted || !editor.mounted) return;
      if (ledger == null ||
          (android
              ? !canRecordInLedger(ledger)
              : ledger.isShared && ledger.myRole == 'viewer')) {
        showBeeToast(context, l10n.recordingLedgerSwitchFailed,
            tone: BeeTone.warning);
        return;
      }

      final category =
          categories.where((item) => item.id == _cardCategory?.id).firstOrNull;
      final categoryRemoved = _cardCategory != null && category == null;
      final currency = ledger.currency.toUpperCase();
      final currencyChanged = editor.ledgerCurrency != currency;
      if (android && !await editor.confirmLedgerCurrencyChange(currency)) {
        return;
      }
      if (!mounted || !editor.mounted) return;
      final changes = editor.applyLedgerScope(
          currency: currency,
          accounts: accounts,
          tags: tags,
          defaultAccountId: defaultAccountId,
          hasInput: hasInput);
      final pairChanged = transfer?.retainEligibleAccounts(accounts,
              currency: currencyChanged ? currency : null) ??
          false;
      ref.read(currentLedgerIdProvider.notifier).state = ledgerId;
      _moreCategoriesFallback.value = null;
      setState(() {
        _cardLedgerId = ledgerId;
        _batch = RecordingBatch();
        _categoriesBeforeTransfer.clear();
        _transferAccounts = (null, null);
        if (android) {
          // From now on the mounted editor is authoritative. Never reapply
          // pins, tags or converted amounts supplied by the original route.
          _cardReset = true;
          _carriedDraft = null;
          _cardInitialAccountId = editor.modeDraft.accountId;
        } else if (!hasInput) {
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
        if (changes.clearedLinks || categoryRemoved || pairChanged)
          l10n.recordingLedgerCheckFields,
      ].join(' ');
      if (notice.isNotEmpty) {
        showBeeToast(context, notice, tone: BeeTone.warning);
      } else if (android) {
        showBeeToast(context, l10n.ledgersSwitched(ledger.name));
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

  bool get _canChangeType =>
      _cardReady &&
      !_cardSaving &&
      _retryTransactionId == null &&
      !(_transferEditorKey.currentState?.hasPendingSave ?? false);

  void _previewTypeSwipe(DragUpdateDetails details) {
    if (!_typeDragging) return;
    final sign = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    _typeDragDistance += sign * details.delta.dx;
    if (BeeMotion.reduced(context)) return;
    final extent = MediaQuery.sizeOf(context).width * .6;
    _typePosition.value =
        _typeDragOrigin - (_typeDragDistance / extent).clamp(-1.0, 1.0);
  }

  void _settleType(int index, {bool swipe = true}) {
    final target = index.toDouble();
    if (BeeMotion.reduced(context)) {
      _typePosition.value = target;
    } else {
      _typePosition.animateTo(target,
          duration: swipe ? BeeMotion.release : BeeMotion.expand,
          curve: BeeMotion.curve);
    }
  }

  void _cancelTypeSwipe() {
    if (!_typeDragging) return;
    _typeDragging = false;
    _settleType(_selectedType);
  }

  void _finishTypeSwipe(DragEndDetails details) {
    if (!_typeDragging) return;
    _typeDragging = false;
    final velocity = details.primaryVelocity ?? 0;
    final distance = _typeDragDistance;
    final next = _selectedType + (distance < 0 ? 1 : -1);
    if (next < 0 ||
        next > 2 ||
        (distance.abs() < 52 &&
            (distance.abs() < 16 || velocity.abs() < 320))) {
      _settleType(_selectedType);
      return;
    }
    unawaited(_changeType(next, swipe: true));
  }

  Future<void> _changeType(int index, {bool swipe = false}) async {
    if (!_canChangeType || _selectedType == index) {
      _settleType(_selectedType);
      return;
    }
    final active = _selectedType == 2
        ? _transferEditorKey.currentState?.amountEditor
        : _cardEditorKey.currentState;
    if (_hasLinkedReceipts || active?.requiresCurrentKind == true) {
      _typeDragging = false;
      _settleType(_selectedType);
      showBeeToast(
          context, AppLocalizations.of(context).recordingKeepLinkedKind,
          tone: BeeTone.warning);
      return;
    }
    _typeDragging = false;
    final request = ++_typeRequest;
    _settleType(index, swipe: swipe);
    if (_selectedType == 2 || index == 2) {
      _updatingAccount = false;
      _switchTransferMode(index);
      return;
    }
    final hadChanges = _cardCategory != null ||
        (_cardEditorKey.currentState?.hasDraftChanges ?? false);
    _moreCategoriesFallback.value = null;
    setState(() {
      _selectedType = index;
      _cardCategory = null;
      _cardDirty = hadChanges;
      _updatingAccount = !hadChanges && _useDefaultAccount;
    });
    if (!_updatingAccount) return;

    // Retire the previous mode's default immediately. Typing an amount while
    // the lookup runs belongs to the new mode. Explicit account/currency edits
    // and further changes of mode or ledger still supersede this read.
    final editor = _cardEditorKey.currentState;
    if (editor?.applyDefaultAccountIfUntouched(null) ?? false) {
      _cardInitialAccountId = null;
    }
    final ledger = _cardLedgerId;
    final accountId = await defaultRecordingAccount(
        ref, index == 1 ? 'income' : 'expense', ledger);
    if (!mounted || request != _typeRequest) return;
    if (ledger == _cardLedgerId &&
        !_cardSaving &&
        (editor?.applyDefaultAccountIfUntouched(accountId) ?? false)) {
      _cardInitialAccountId = accountId;
    }
    setState(() => _updatingAccount = false);
  }

  void _switchTransferMode(int next) {
    FocusManager.instance.primaryFocus?.unfocus();
    final previous = _selectedType;
    final editor = _cardEditorKey.currentState;
    final transfer = _transferEditorKey.currentState?.modeDraft;
    final hasDraft = _cardCategory != null ||
        (editor != null &&
            (editor.hasContentToDiscard || _hasExplicitChoice(editor))) ||
        _carriedDraft != null;
    final draft = previous == 2
        ? (_transferEditorKey.currentState == null
            ? _carriedDraft
            : transfer?.draft)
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
    Category? c,
    String kind,
    AmountEditorResult res, {
    required int targetLedgerId,
    required Ledger? rememberIn,
  }) async {
    int? createdTxId;
    await persistRecordingDraft(ref,
        ledgerId: targetLedgerId,
        category: c,
        kind: kind,
        result: res,
        editingId: widget.editingTransactionId ?? _retryTransactionId,
        expectedFinancialDetails: widget.editingTransactionId == null
            ? null
            : (original: widget.initialFinancialDetailsJson,), onCreated: (id) {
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
        categoryName: c?.name,
        accountId: res.accountId,
        note: res.note,
        ledgerId: targetLedgerId,
      );
    }
    if (c != null && rememberIn != null && rememberIn.id == targetLedgerId &&
        (_cardReset || widget.initialCategoryId == null)) {
      unawaited(_categoryMemory?.remember(rememberIn, c));
    }
    // 更新小组件数据（后台执行，不阻塞UI）
    if (mounted) {
      _showLatestAfterRecording();
      updateAppWidget(ref);
    }
    _retryTransactionId = null;
    recordingSaveFeedback();
    if (res.continueAdding && mounted) {
      _batch.carry(res.tagIds);
      if (_batch.account) {
        _cardInitialAccountId = res.accountId;
      } else if (_androidRecording || _batch.configured) {
        _cardInitialAccountId =
            await defaultRecordingAccount(ref, kind, targetLedgerId);
      }
    }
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
        final now = DateTime.now();
        final retainedDay = _batch.date ? res.date : now;
        _cardInitialDate = _androidRecording &&
                (!_batch.date ||
                    (DateUtils.isSameDay(now, retainedDay) &&
                        retainedDay != DateUtils.dateOnly(retainedDay)))
            ? now
            : DateUtils.dateOnly(retainedDay);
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
  }
}
