import 'dart:async';
import 'dart:io';
import 'package:intl/intl.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb, listEquals;
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:beecount/pages/shared/pickers/wheel_date_picker.dart';
import 'recording_amount_calculator.dart';
import 'recording_batch.dart';
import 'recording_accounts.dart';
import 'transfer_inline_accounts.dart';
import '../../../../providers/recording_toolbar.dart';
import '../../../../providers/reimbursement_provider.dart';
import '../../../settings/recording_toolbar_settings.dart';
import '../../../../utils/category_utils.dart';
import 'recording_input_sheets.dart';
import 'expense_allocation.dart';
import 'recording_category_section.dart';
import '../../../../data/db.dart';
import '../../../../data/recording_category_usage.dart';
import '../../../../providers/recording_category_sort_provider.dart';
import '../../../../providers/shared_ledger_providers.dart';
import '../../../../styles/tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/data/note_history_service.dart';
import '../../../../models/note_history.dart';
import '../../../../models/financial_amounts.dart';
import '../../../../services/attachment_service.dart';
import '../../../../providers.dart';
import '../../../../providers/transaction_gesture_preferences.dart';
import '../../../../providers/recording_preferences.dart';
import '../../../../utils/ui_scale_extensions.dart';
import '../../../../utils/currencies.dart';
import '../../../../utils/account_type_utils.dart';
import '../../../../data/repositories/local/local_repository.dart';
import '../../../../utils/shared_ledger_picker_filter.dart';
import '../../../tag/widgets/tag_selector.dart';
import '../../../tag/detail/bindings/tag_detail.dart' show tagDetailColor;
import 'note_picker_dialog.dart';
import '../../../shared/selectors/account_selector.dart';
import '../../../shared/selectors/recording_account_choices.dart';
import '../../../shared/selectors/currency_picker_sheet.dart';
import '../../../shared/currency/currency_flag.dart';
import '../../../shared/appearance/page_skin_scope.dart';
import '../../../attachment/attachment_preview_page.dart';
import '../../../attachment/bindings/attachment_source.dart';

final _recordingAccountProvider =
    FutureProvider.autoDispose.family<Account?, int>((ref, id) async {
  final repo = ref.watch(repositoryProvider);
  ref.watch(syncGenerationProvider);
  if (id < 0 && repo is LocalRepository) {
    return repo.db.findAccountBySyntheticId(id);
  }
  return repo.getAccount(id);
});

/// 共享账本 tx 作者信息(创建人 + 最后编辑人)— 编辑器底部 sheet 用。
/// editingTransactionId=null(新建 tx)或非共享账本 → 返 null,widget 不渲染。
class _TxAuthorInfo {
  const _TxAuthorInfo({
    required this.creatorUserId,
    required this.lastEditedByUserId,
    required this.currentUserId,
    required this.members,
  });

  final String? creatorUserId;
  final String? lastEditedByUserId;
  final String? currentUserId;
  final List<BeeCountCloudLedgerMember> members;

  BeeCountCloudLedgerMember? memberOf(String? userId) {
    if (userId == null || userId.isEmpty) return null;
    for (final m in members) {
      if (m.userId == userId) return m;
    }
    return null;
  }
}

final _txAuthorInfoProvider =
    FutureProvider.autoDispose.family<_TxAuthorInfo?, int>((ref, txId) async {
  final repo = ref.watch(repositoryProvider);
  final tx = await repo.getTransactionById(txId);
  if (tx == null) return null;
  final ledger = await repo.getLedgerById(tx.ledgerId);
  if (ledger == null || !ledger.isShared) return null;
  final ledgerSyncId = ledger.syncId;
  if (ledgerSyncId == null || ledgerSyncId.isEmpty) return null;
  if (tx.createdByUserId == null && tx.lastEditedByUserId == null) return null;

  final cloud = await ref.watch(beecountCloudProviderInstance.future);
  if (cloud == null) return null;
  ref.watch(sharedResourceRefreshProvider);
  final me = await cloud.auth.currentUser;
  final members = await cloud.listMembers(ledgerId: ledgerSyncId);
  return _TxAuthorInfo(
    creatorUserId: tx.createdByUserId,
    lastEditedByUserId: tx.lastEditedByUserId,
    currentUserId: me?.id,
    members: members,
  );
});

/// 紧凑头像组 — UX 规则(用户指定):
///   - 创建人 != 编辑人:展示两个头像(long-press tooltip 区分"创建" / "最后编辑")
///   - 创建人 == 编辑人 == 自己:不展示(自己的 tx 看自己头像无意义)
///   - 创建人 == 编辑人 != 自己:展示一个头像(long-press tooltip "X 创建并编辑")
class _TxAuthorAvatars extends ConsumerWidget {
  const _TxAuthorAvatars({required this.editingTransactionId});

  final int editingTransactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final infoAsync = ref.watch(_txAuthorInfoProvider(editingTransactionId));
    final info = infoAsync.valueOrNull;
    if (info == null) return const SizedBox.shrink();

    final creatorId = info.creatorUserId;
    final editorId = info.lastEditedByUserId;
    final meId = info.currentUserId;
    final sameUser = creatorId != null && creatorId == editorId;

    // 单人(创建 == 编辑)且就是自己 → 整体不显示
    if (sameUser && creatorId == meId) return const SizedBox.shrink();

    final cloud = ref.watch(beecountCloudProviderInstance).valueOrNull;
    final baseUrl = cloud?.baseUrl;

    final authors = <RecordingAuthor>[];
    if (sameUser) {
      // 同一人(非自己):展示一个头像,tooltip 提示"创建并编辑"
      authors.add(_author(
        member: info.memberOf(creatorId),
        userIdFallback: creatorId,
        baseUrl: baseUrl,
        tooltipBuilder: (name) => l10n.sharedTxCreatedAndEditedBy(name),
      ));
    } else {
      // 创建人 + 编辑人是两个人:两个头像都展示
      if (creatorId != null) {
        authors.add(_author(
          member: info.memberOf(creatorId),
          userIdFallback: creatorId,
          baseUrl: baseUrl,
          tooltipBuilder: (name) => l10n.sharedTxCreatedBy(name),
        ));
      }
      if (editorId != null && editorId != creatorId) {
        authors.add(_author(
          member: info.memberOf(editorId),
          userIdFallback: editorId,
          baseUrl: baseUrl,
          tooltipBuilder: (name) => l10n.sharedTxEditedBy(name),
        ));
      }
    }
    if (authors.isEmpty) return const SizedBox.shrink();
    return RecordingAuthors(authors: authors);
  }
}

// Resolve membership and URL semantics in the host; the package draws the avatars.
RecordingAuthor _author(
    {required BeeCountCloudLedgerMember? member,
    required String userIdFallback,
    required String? baseUrl,
    required String Function(String) tooltipBuilder}) {
  final name = member != null
      ? (member.displayName?.isNotEmpty == true
          ? member.displayName!
          : member.email.split('@').first)
      : userIdFallback;
  final relative = member?.avatarUrl;
  final absolute = relative != null && relative.isNotEmpty
      ? (relative.startsWith('http')
          ? relative
          : baseUrl == null
              ? null
              : '$baseUrl$relative')
      : null;
  return RecordingAuthor(
      name: name,
      tooltip: tooltipBuilder(name),
      image: absolute == null ? null : NetworkImage(absolute));
}

class _RecordingCategoryPreferenceControl<T> extends ConsumerStatefulWidget {
  const _RecordingCategoryPreferenceControl({
    required this.heading,
    required this.headingStyle,
    required this.hint,
    required this.items,
    required this.preference,
    required this.defaultValue,
    this.resolve,
    required this.save,
  });

  final String heading;
  final TextStyle headingStyle;
  final String hint;
  final List<BeeSegment<T>> items;
  final ProviderListenable<AsyncValue<T>> preference;
  final T defaultValue;
  final T Function(BuildContext, T?)? resolve;
  final Future<void> Function(WidgetRef, T) save;

  @override
  ConsumerState<_RecordingCategoryPreferenceControl<T>> createState() =>
      _RecordingCategoryPreferenceControlState<T>();
}

class _RecordingCategoryPreferenceControlState<T>
    extends ConsumerState<_RecordingCategoryPreferenceControl<T>> {
  bool _saving = false;
  bool _saveFailed = false;

  Future<void> _select(T value) async {
    if (_saving || ref.read(widget.preference).valueOrNull == value) {
      return;
    }
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    var failed = false;
    try {
      await widget.save(ref, value);
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveFailed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preference = ref.watch(widget.preference);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.heading, style: widget.headingStyle),
        const SizedBox(height: 8),
        BeeSegmented<T>(
          items: widget.items,
          value: widget.resolve?.call(context, preference.valueOrNull) ??
              preference.valueOrNull ??
              widget.defaultValue,
          onChanged: _saving || preference.isLoading ? null : _select,
        ),
        const SizedBox(height: 6),
        Text(widget.hint),
        if (_saveFailed) ...[
          const SizedBox(height: 8),
          BeeStatus(label: l10n.v4RecordingSaveFailed, tone: BeeTone.error),
        ],
      ],
    );
  }
}

/// Only call this after the local write and its metadata have succeeded.
void recordingSaveFeedback() {
  HapticFeedback.lightImpact();
  SystemSound.play(SystemSoundType.click);
}

typedef AmountEditorResult = ({
  double amount,
  bool continueAdding,
  String? note,
  DateTime date,
  int? accountId,
  List<int> tagIds,
  List<File> pendingAttachments,
  bool excludeFromStats,
  bool excludeFromBudget,
  String? financialDetailsJson,
  // v30 交易级多币种:交易币种(有账户=账户币种;无账户=手选,默认本位币)
  // 与折本位币快照(同币种 == amount;外币 = amount × 汇率,缺汇率已在提交前阻断)。
  String? currencyCode,
  double? nativeAmount,
});

typedef RecordingModeDraft = ({
  RecordingAmountCalculator calculator,
  String note,
  DateTime date,
  List<int> tagIds,
  List<File> attachments,
  bool excludeFromStats,
  bool excludeFromBudget,
  int discount,
  ({int targetId, bool value})? repayment,
  int? accountId,
  String currency,
  String? manualRate,
});

class AmountEditorSheet extends ConsumerStatefulWidget {
  final String? initialFinancialDetailsJson;
  final RecordingModeDraft? carriedDraft;
  final String categoryName; // 仅用于上层提交，不在UI展示
  final int? categoryId; // 当前本地分类ID，用于筛选历史备注
  final String? categorySyncId; // 共享账本分类同步ID，用于筛选历史备注
  final DateTime initialDate;
  final double? initialAmount;
  final String? initialNote;
  final int? initialAccountId;
  final bool useCategoryAccount;
  final List<int>? initialTagIds; // 初始标签ID列表
  final List<File>? initialPendingAttachments; // 新建交易时预填的待保存附件（如 AI 任务暂存原图）
  final bool showAccountPicker; // 是否显示账户选择
  final bool allowContinueAdding; // 双击完成后回到分类选择继续新建
  final FutureOr<void> Function(AmountEditorResult) onSubmit;
  final bool cardLayout;
  // The page reads this above Scaffold, which removes handled keyboard insets.
  final double systemKeyboardInset;
  final Widget? categorySection;
  final RecordingBatch? batch;
  final PairScope? pairScope;
  final ValueListenable<VoidCallback?>? moreCategoriesFallback;
  final bool canSubmit;
  final bool externalDraftChanged;
  final Future<void> Function(int ledgerId)? onLedgerChanged;
  final int ledgerId;
  final int? editingTransactionId; // 编辑模式时的交易ID，用于显示已有附件
  final String transactionKind; // 'expense' / 'income' / 'transfer'，决定标记开关可见性
  final bool initialExcludeFromStats; // 不计入收支，编辑模式回显
  final bool initialExcludeFromBudget; // 不计入预算，编辑模式回显
  // v30 编辑模式回显:该笔的原币种与折算快照(用于推隐含汇率,只改备注时
  // 折算基准不漂移,.docs/multi-currency-ledger 01 §4.2)。
  final String? initialCurrencyCode;
  final double? initialNativeAmount;
  // Controlled transfer currency. Changing it preserves all draft fields while
  // invalidating only the previous currency's rate / conversion snapshot.
  final String? fixedCurrencyCode;
  final ({int id, bool? toCreditCard})? transferTarget;
  final String? blockedSubmitLabel;

  const AmountEditorSheet({
    super.key,
    required this.categoryName,
    this.categoryId,
    this.categorySyncId,
    required this.initialDate,
    this.initialAmount,
    this.initialNote,
    this.initialAccountId,
    this.useCategoryAccount = false,
    this.initialTagIds,
    this.initialPendingAttachments,
    this.showAccountPicker = false,
    this.allowContinueAdding = false,
    required this.onSubmit,
    this.cardLayout = false,
    this.systemKeyboardInset = 0,
    this.categorySection,
    this.batch,
    this.pairScope,
    this.moreCategoriesFallback,
    this.canSubmit = true,
    this.externalDraftChanged = false,
    this.onLedgerChanged,
    required this.ledgerId,
    this.editingTransactionId,
    this.transactionKind = 'expense',
    this.initialExcludeFromStats = false,
    this.initialExcludeFromBudget = false,
    this.initialCurrencyCode,
    this.initialNativeAmount,
    this.initialFinancialDetailsJson,
    this.carriedDraft,
    this.fixedCurrencyCode,
    this.transferTarget,
    this.blockedSubmitLabel,
  });

  @override
  ConsumerState<AmountEditorSheet> createState() => AmountEditorSheetState();
}

class AmountEditorSheetState extends ConsumerState<AmountEditorSheet> {
  late FinancialDetails _financial;
  bool get requiresCurrentKind => _financial.hasAllocations ||
      _financial.settlementKind != null || _financial.debtKind != null ||
      _financial.reimbursable;
  late double _initialDisplayAmount;
  late final RecordingAmountCalculator _calc;
  late DateTime _date;
  String? _switchedLedgerCurrency;

  String get _ledgerCurrency =>
      _switchedLedgerCurrency ?? ref.read(currentLedgerCurrencyProvider);

  bool get _hasTime =>
      _date.hour != 0 || _date.minute != 0 || _date.second != 0;

  bool _resetsAmount(String currency) =>
      _ledgerCurrency != currency &&
      (_calc.currentInputValue != 0 ||
          _calc.hasOperator ||
          _financial.hasDetails);

  Future<bool> confirmLedgerCurrencyChange(String currency) async {
    if (!_resetsAmount(currency)) return true;
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _editorDialog(
        title: Text(l.recordingSwitchLedger),
        content: Text(l.recordingLedgerCurrencyChange),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('recording-ledger-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.commonConfirm),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  ({bool clearedAmount, bool clearedLinks}) applyLedgerScope({
    required String currency,
    required List<Account> accounts,
    required List<Tag> tags,
    required int? defaultAccountId,
    required bool hasInput,
  }) {
    final previousCurrency = _txCurrency();
    final currencyChanged = _ledgerCurrency != currency;
    final clearedAmount = _resetsAmount(currency);
    final availableTags = tags.map((tag) => tag.id).toSet();
    final selectedTags = _selectedTagIds.where(availableTags.contains).toList();
    final oldAccountId = _selectedAccountId;
    final accountId = hasInput ? oldAccountId : defaultAccountId;
    final account =
        accounts.where((account) => account.id == accountId).firstOrNull;
    final retainedAccount = account != null &&
            (!currencyChanged || account.currency.toUpperCase() == currency)
        ? account
        : null;
    final clearedLinks =
        (hasInput && oldAccountId != null && retainedAccount == null) ||
            selectedTags.length != _selectedTagIds.length;

    setState(() {
      _switchedLedgerCurrency = currency;
      _selectedAccountId = retainedAccount?.id;
      _selectedAccountCurrency = retainedAccount?.currency.toUpperCase();
      _selectedTagIds = selectedTags;
      _pickedCurrency =
          !hasInput || currencyChanged || previousCurrency == currency
              ? null
              : previousCurrency;
      if (currencyChanged || previousCurrency != _txCurrency()) {
        _rateStr = null;
        _rateManuallySet = false;
        _rateFetchAttemptedFor = null;
      }
      if (clearedAmount) {
        _calc.clear();
        _financial = const FinancialDetails();
      }
    });
    return (clearedAmount: clearedAmount, clearedLinks: clearedLinks);
  }

  int? _selectedAccountId;
  bool _accountChoiceTouched = false;

  bool get _androidCompact =>
      !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

  String get ledgerCurrency => _ledgerCurrency;
  bool get hasAccountOrCurrencyChoice =>
      _accountChoiceTouched || _rateManuallySet;

  bool get hasDraftChanges => _hasCardDraft;

  bool get hasContentToDiscard =>
      _hasCardDraft ||
      _calc.effectiveTotal != 0 ||
      _noteCtrl.text.trim().isNotEmpty ||
      _selectedTagIds.isNotEmpty ||
      _financial.hasDetails ||
      _excludeFromStats ||
      _excludeFromBudget;

  // A brief visit to income/expense should not reset an explicit choice
  // or include it in the income/expense saved there.
  ({int targetId, bool value})? get _repaymentDraft {
    if (widget.transactionKind != 'transfer') {
      return widget.carriedDraft?.repayment;
    }
    final choice = _financial.isRepayment;
    final target = widget.transferTarget;
    if (choice == null || target == null) return null;
    return (targetId: target.id, value: choice);
  }

  RecordingModeDraft get modeDraft => (
        calculator: RecordingAmountCalculator.copy(_calc),
        note: _noteCtrl.text,
        date: _date,
        tagIds: List<int>.of(_selectedTagIds),
        attachments: List<File>.of(_pendingAttachments),
        excludeFromStats: _excludeFromStats,
        excludeFromBudget: _excludeFromBudget,
        discount: _financial.discount,
        repayment: _repaymentDraft,
        accountId: _selectedAccountId,
        currency: _txCurrency(),
        manualRate: _rateManuallySet ? _rateStr : null,
      );

  /// A blank new editor can follow the income/expense default. User choices,
  /// including explicitly choosing no account, remain part of the draft.
  bool applyDefaultAccountIfUntouched(int? accountId) {
    if (widget.batch?.account == true) return false;
    if (_isSubmitting || _accountChoiceTouched || !mounted) return false;
    if (_selectedAccountId == accountId) return true;
    setState(() {
      _selectedAccountId = accountId;
      _selectedAccountCurrency = null;
    });
    if (accountId != null) _loadAccountCurrency(accountId);
    return true;
  }

  final TextEditingController _noteCtrl = TextEditingController();
  // 两个运算符键各自独立的模式(false=加/减,true=乘/除),长按各自切换,互不影响。
  bool _mulKey1 = false; // 键1:+ ↔ ×
  bool _mulKey2 = false; // 键2:− ↔ ÷

  // 高频备注列表（包含使用次数）
  List<NoteHistoryEntry> _frequentNotes = [];

  // 备注框焦点节点
  final FocusNode _noteFocusNode = FocusNode();
  bool _noteFieldHasFocus = false;
  bool _noteImeOpen = false;
  bool _cardNoteExpanded = false;
  bool _suppressKeypadAfterNoteSubmit = false;

  // 防重复提交标志
  bool _isSubmitting = false;
  Timer? _finishTapTimer;
  bool _discardConfirmed = false;

  // 已选标签ID列表
  late List<int> _selectedTagIds;

  // 待上传的附件列表（新建交易时）
  List<File> _pendingAttachments = [];

  // 交易标记（旗标弹窗）
  bool _excludeFromStats = false;
  bool _excludeFromBudget = false;

  // v30 交易级多币种(L7 自动探测 + L12 无账户手选)
  String? _pickedCurrency; // 无账户时手选的币种;null = 本位币
  String? _selectedAccountCurrency; // 所选账户的币种(异步查,null = 未选/未知)
  String? _rateStr; // 本笔汇率(字符串);编辑模式初值=隐含汇率,用户可改
  bool _rateManuallySet = false; // 手改/隐含汇率后不再被有效汇率覆盖
  bool _fetchingRate = false; // 正在自动拉取汇率(汇率行显示获取中)
  String? _rateFetchAttemptedFor; // 已自动拉过的币种(防循环重试)

  @override
  void initState() {
    super.initState();
    final draft = widget.carriedDraft;
    _date = draft?.date ?? widget.initialDate;
    _financial = draft == null
        ? FinancialDetails.fromStorage(widget.initialFinancialDetailsJson)
        : FinancialDetails(
            discount: draft.discount,
            isRepayment: widget.transferTarget?.id == draft.repayment?.targetId
                ? draft.repayment?.value
                : null);
    _excludeFromStats =
        draft?.excludeFromStats ?? widget.initialExcludeFromStats;
    _excludeFromBudget =
        draft?.excludeFromBudget ?? widget.initialExcludeFromBudget;
    _selectedAccountId = widget.initialAccountId;
    _selectedTagIds = List.of(draft?.tagIds ?? widget.initialTagIds ?? []);
    _pendingAttachments =
        List.of(draft?.attachments ?? widget.initialPendingAttachments ?? []);
    _pickedCurrency =
        draft?.currency ?? widget.initialCurrencyCode?.toUpperCase();
    final initAmount = widget.initialAmount ?? 0;
    final initNative = widget.initialNativeAmount;
    if (draft != null) {
      if (widget.fixedCurrencyCode == null ||
          widget.fixedCurrencyCode == draft.currency) {
        _rateStr = draft.manualRate;
        _rateManuallySet = _rateStr != null;
      }
    } else if (initNative != null && initAmount > 0) {
      // Keep full precision when only metadata changes on an existing transaction.
      _rateStr = (initNative / initAmount).toString();
      _rateManuallySet = true;
    }
    if (widget.initialAccountId != null) {
      _loadAccountCurrency(widget.initialAccountId!);
    }
    _initialDisplayAmount = _financial.hasDetails
        ? _financial.inputAmount(
                widget.transactionKind, (initAmount * 100).round()) /
            100
        : initAmount;
    _calc = draft?.calculator ??
        RecordingAmountCalculator(initialAmount: _initialDisplayAmount);
    _noteCtrl.text = draft?.note ?? widget.initialNote ?? '';

    // 监听焦点变化
    _noteFocusNode.addListener(() {
      setState(() {
        _noteFieldHasFocus = _noteFocusNode.hasFocus;
        if (_noteFieldHasFocus && _suppressKeypadAfterNoteSubmit) {
          _suppressKeypadAfterNoteSubmit = false;
        }
      });
    });

    // 加载最近使用的备注
    _loadRecentNotes();
  }

  @override
  void dispose() {
    _finishTapTimer?.cancel();
    _noteFocusNode.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AmountEditorSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transferTarget?.id != widget.transferTarget?.id) {
      _financial = _financial.copyWith(clearRepayment: true);
    }
    if (widget.useCategoryAccount &&
        oldWidget.initialAccountId != widget.initialAccountId &&
        !_isSubmitting && !hasAccountOrCurrencyChoice &&
        widget.batch?.account != true) {
      _selectedAccountId = widget.initialAccountId;
      _selectedAccountCurrency = null;
      if (_selectedAccountId != null) _loadAccountCurrency(_selectedAccountId!);
    }
    // Keep tracking the IME while it animates out, even if Done already
    // released focus. Android Back can also hide the IME without a route pop.
    if (widget.cardLayout && _androidCompact) {
      if (widget.systemKeyboardInset > 0) {
        _noteImeOpen = _noteImeOpen || _noteFieldHasFocus;
      } else if (_noteImeOpen) {
        _noteImeOpen = false;
        if (_noteFieldHasFocus) _noteFocusNode.unfocus();
      }
    }
    if (widget.transactionKind == 'transfer' &&
        oldWidget.fixedCurrencyCode?.toUpperCase() !=
            widget.fixedCurrencyCode?.toUpperCase()) {
      _rateStr = null;
      _rateManuallySet = false;
      _rateFetchAttemptedFor = null;
    }
    if (oldWidget.ledgerId != widget.ledgerId ||
        oldWidget.categoryId != widget.categoryId ||
        oldWidget.transactionKind != widget.transactionKind) {
      _loadRecentNotes();
    }
  }

  Future<void> _loadRecentNotes() async {
    // The card opens its own history picker and has no inline suggestions.
    if (widget.cardLayout) return;
    final requestedCategory = widget.categoryId;
    final requestedKind = widget.transactionKind;
    final requestedLedger = widget.ledgerId;
    final repo = ref.read(repositoryProvider);
    final notes = await NoteHistoryService.getHistoryNotes(
      repository: repo,
      ledgerId: widget.ledgerId,
      scope: ref.read(noteHistoryScopeProvider),
      sort: ref.read(noteHistorySortProvider),
      categoryId: widget.categoryId,
      categorySyncId: widget.categorySyncId,
      limit: ref.read(noteHistoryLimitProvider),
    ).catchError((_) => <NoteHistoryEntry>[]);
    if (!mounted ||
        requestedLedger != widget.ledgerId ||
        requestedCategory != widget.categoryId ||
        requestedKind != widget.transactionKind) {
      return;
    }
    setState(() {
      _frequentNotes = notes;
    });
  }

  Future<void> _loadAccountCurrency(int accountId) async {
    final repo = ref.read(repositoryProvider);
    // getAccountCurrencyByAnyId:正数查主表;负数是共享账本 Owner 资源的
    // synthetic id(§7),查镜像表 —— 否则成员选 Owner 外币账户会被静默
    // 解析成本位币(审查发现)。
    final currency =
        await repo.getAccountCurrencyByAnyId(accountId).catchError((_) => null);
    if (!mounted || _selectedAccountId != accountId) return;
    setState(() {
      _selectedAccountCurrency = currency;
    });
  }

  /// 交易币种(币种优先联动,第 6 条):手选币种 → 账户列表按它过滤,所选账户
  /// 币种必然一致。有账户但其币种尚在异步加载时,fallback 手选币种(而非本位
  /// 币,避免加载窗口内汇率行闪没)。
  String _txCurrency() {
    if (widget.transactionKind == 'transfer' &&
        widget.fixedCurrencyCode != null) {
      return widget.fixedCurrencyCode!.toUpperCase();
    }
    if (_selectedAccountId != null) {
      return _selectedAccountCurrency ?? _pickedCurrency ?? _ledgerCurrency;
    }
    return _pickedCurrency ?? _ledgerCurrency;
  }

  /// 本笔汇率:手改/隐含 > 有效汇率(effectiveRatesForLedgerProvider)。
  double? _currentRate() {
    if (_rateManuallySet) {
      final rate = double.tryParse(_rateStr ?? '');
      return rate != null && rate.isFinite && rate > 0 ? rate : null;
    }
    if (_ledgerCurrency != ref.read(currentLedgerCurrencyProvider)) return null;
    final rates =
        ref.read(effectiveRatesForLedgerProvider).unwrapPrevious().valueOrNull;
    final er = rates?[_txCurrency()];
    final rate = er == null ? null : double.tryParse(er.rate);
    return rate != null && rate.isFinite && rate > 0 ? rate : null;
  }

  /// 外币且本地无该币种汇率时,自动拉一次(v30:记账页是汇率的新消费场景,
  /// 用户可能从没进过资产页/汇率页 → exchange_rates 表为空;且手选币种不在
  //// usedCurrencies 里,常规 refresh 不会带上它 → extraQuotes 显式传入)。
  /// 同一币种只自动试一次,失败后由用户手填(L8 缺失阻断仍兜底)。
  void _maybeAutoFetchRate() {
    final base = _ledgerCurrency;
    final txCurrency = _txCurrency();
    if (txCurrency == base || _rateManuallySet || _fetchingRate) return;
    if (_rateFetchAttemptedFor == txCurrency) return;
    final ratesAsync = ref.read(effectiveRatesForLedgerProvider);
    final rates = ratesAsync.valueOrNull;
    if (rates == null) return; // provider 尚未解析,等它先出结果
    if (rates.containsKey(txCurrency)) return; // 已有汇率
    _rateFetchAttemptedFor = txCurrency;
    setState(() => _fetchingRate = true);
    refreshExchangeRatesFromUi(ref, force: true, extraQuotes: {txCurrency})
        .whenComplete(() {
      if (mounted) setState(() => _fetchingRate = false);
    });
  }

  Future<void> _pickCurrency() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final l10n = AppLocalizations.of(context);
    final base = _ledgerCurrency;
    final picked = await showCurrencyPickerSheet(
      context,
      selected: _txCurrency(),
      primaryColor: Theme.of(context).colorScheme.primary,
      title: l10n.txCurrencyPickerTitle,
      rateBase: base, // 展示各币种对账本主币种的汇率
    );
    if (picked == null || !mounted) return;
    setState(() {
      _accountChoiceTouched = true;
      _pickedCurrency =
          picked.toUpperCase() == base ? null : picked.toUpperCase();
      // 换币种后隐含/手改汇率作废,重新带有效汇率
      _rateStr = null;
      _rateManuallySet = false;
      // 币种优先联动(第 6 条):切币种 → 账户重置为不选,账户列表按新币种刷新
      // (AccountSelector.filterCurrency 变化触发重载)
      _selectedAccountId = null;
      _selectedAccountCurrency = null;
    });
  }

  Widget _editorDialog(
          {required Widget title,
          required Widget content,
          required List<Widget> actions,
          Color? backgroundColor}) =>
      widget.cardLayout
          ? BeeDialog(title: title, content: content, actions: actions)
          : AlertDialog(
              title: title,
              content: content,
              actions: actions,
              backgroundColor: backgroundColor);

  Future<void> _editRate() async {
    final l10n = AppLocalizations.of(context);
    if (widget.cardLayout) {
      final entered = await showBeeDialog<String>(context,
          title: l10n.txRateLabel,
          child: BeeValidatedInput(
              label: l10n.txRateLabel,
              initial: _rateStr ?? _currentRate()?.toStringAsPrecision(6) ?? '',
              helper: '1 ${_txCurrency()} = ? $_ledgerCurrency',
              confirmLabel: l10n.commonConfirm,
              cancelLabel: l10n.commonCancel,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validate: (text) {
                final value = double.tryParse(text);
                return value != null && value.isFinite && value > 0
                    ? null
                    : l10n.v4RateInvalid;
              },
              onCancel: () => Navigator.pop(context),
              onConfirm: (value) => Navigator.pop(context, value)));
      if (entered != null && mounted) {
        setState(() {
          _rateStr = entered;
          _rateManuallySet = true;
        });
      }
      return;
    }
    final ctrl = TextEditingController(
        text: _rateStr ?? _currentRate()?.toStringAsPrecision(6) ?? '');
    final entered = await showDialog<String>(
      context: context,
      builder: (dctx) => _editorDialog(
        title: Text(l10n.txRateLabel),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: '1 ${_txCurrency()} = ? $_ledgerCurrency',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx),
            child: Text(AppLocalizations.of(dctx).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dctx, ctrl.text.trim()),
            child: Text(AppLocalizations.of(dctx).commonConfirm),
          ),
        ],
      ),
    );
    if (entered == null || !mounted) return;
    final v = double.tryParse(entered);
    if (v == null || !v.isFinite || v <= 0) return;
    setState(() {
      _rateStr = entered;
      _rateManuallySet = true;
    });
  }

  /// 币种标(金额表达式最左):点开即选(币种优先联动:选后账户重置、账户
  /// 列表按新币种过滤)。转账不显示:转账币种恒=账户币种,选了也会被忽略。
  Widget _buildCurrencyChip(BuildContext context) {
    final transfer = widget.transactionKind == 'transfer';
    if (transfer && !widget.cardLayout) return const SizedBox.shrink();
    ref.watch(currentLedgerCurrencyProvider);
    final currency = _txCurrency();
    return RecordingCurrencyControl(
        currency: currency,
        onTap: transfer ? null : _pickCurrency,
        legacy: !widget.cardLayout,
        leading: widget.cardLayout
            ? null
            : currencyFlag(context, currency,
                width: 19, height: 14, radius: 4));
  }

  /// 折算预览(仅外币时出现,金额下方右对齐一行,反馈9):`≈ 86.40 CNY`。
  /// 汇率数字不展示(自动拉取内部使用);获取失败时本行变错误提示,可点手填(L8)。
  Widget _buildCurrencySection(BuildContext context,
      {bool compactInline = false}) {
    if (widget.transactionKind == 'transfer' && !widget.cardLayout) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final ledgerBase = _ledgerCurrency;
    ref.watch(effectiveRatesForLedgerProvider);
    final txCurrency = _txCurrency();
    final isForeign = txCurrency != ledgerBase;
    if (!isForeign) return const SizedBox.shrink();

    final rate = _currentRate();
    if (rate == null && !_fetchingRate) {
      // 外币无汇率 → 自动拉一次(post-frame 防 build 中副作用;方法内幂等防重)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeAutoFetchRate();
      });
    }
    final amount = _calc.effectiveTotal.abs();
    final preview =
        (rate != null && rate > 0 && amount.isFinite) ? (amount * rate) : null;
    final rateMissing = rate == null && !_fetchingRate;

    if (widget.cardLayout) {
      return RecordingConversionSummary(
          key: const ValueKey('recording-conversion'),
          label:
              compactInline ? '' : l10n.v4RecordingConvertedLabel(ledgerBase),
          value: preview != null
              ? (compactInline
                  ? l10n.txConvertedPreview(
                      preview.toStringAsFixed(2), ledgerBase)
                  : '≈ ${getCurrencySymbol(ledgerBase)}${preview.toStringAsFixed(2)}')
              : _fetchingRate
                  ? '…'
                  : (compactInline
                      ? '${l10n.txRateLabel} $ledgerBase'
                      : l10n.txRateMissingHint),
          isError: rateMissing,
          onTap: _editRate);
    }

    return RecordingConversionHint(
        text: preview != null
            ? l10n.txConvertedPreview(preview.toStringAsFixed(2), ledgerBase)
            : _fetchingRate
                ? '≈ … $ledgerBase'
                : l10n.txRateMissingHint,
        error: rateMissing,
        onTap: rateMissing ? _editRate : null);
  }

  String? _recordedAmountHint(double total) {
    if (!total.isFinite || total == 0) return null;
    if (_financial.discount != 0 || _financial.fee != 0) {
      final l = AppLocalizations.of(context);
      final symbol = getDistinctCurrencySymbol(_txCurrency());
      try {
        final amount = _financial.storedAmount(
            widget.transactionKind, (total.abs() * 100).round());
        final debit = widget.transactionKind == 'transfer'
            ? transferAmounts(amount,
                    fee: _financial.fee, discount: _financial.discount)
                .debit
            : amount;
        final paid = l.v4RecordingActualAmount(
            '$symbol${(debit / 100).toStringAsFixed(2)}');
        return widget.transactionKind == 'transfer'
            ? '$paid · ${l.transferToAccount} $symbol${(amount / 100).toStringAsFixed(2)}'
            : paid;
      } on ArgumentError {
        return l.recordingInvalidAdjustment;
      }
    }
    if (total > 0 && !_calc.recordedAmountDiffersFromInput) return null;
    final symbol = getDistinctCurrencySymbol(_txCurrency());
    final amount = RecordingAmountCalculator.formatRecordedAmount(total);
    return AppLocalizations.of(context)
        .v4RecordingActualAmount('$symbol$amount');
  }

  void _append(String s) {
    setState(() => _calc.append(s));
    SystemSound.play(SystemSoundType.click);
  }

  void _backspace() {
    setState(() => _calc.backspace());
    SystemSound.play(SystemSoundType.click);
  }

  bool _canSubmitNow() {
    if (_isSubmitting || !mounted || !widget.canSubmit) return false;
    if (widget.cardLayout &&
        _selectedAccountId != null &&
        _selectedAccountCurrency == null) {
      return false;
    }
    final entered = _calc.effectiveTotal.abs();
    return entered.isFinite && entered > 0;
  }

  Future<void> _handleNoteSubmitted(String _) async {
    if (!_canSubmitNow()) return;
    setState(() => _suppressKeypadAfterNoteSubmit = true);
    final saved = await _submit(continueAdding: false);
    if (!saved && mounted) {
      setState(() => _suppressKeypadAfterNoteSubmit = false);
    }
  }

  Future<bool> _submit({required bool continueAdding}) async {
    if (_isSubmitting || !mounted || !widget.canSubmit) return false;
    if (widget.cardLayout &&
        _selectedAccountId != null &&
        _selectedAccountCurrency == null) {
      return false;
    }

    final entered = _calc.effectiveTotal.abs();
    if (!entered.isFinite || entered <= 0) return false;
    var total = entered;
    if (_financial.hasDetails) {
      try {
        total = _financial.storedAmount(
                widget.transactionKind, (entered * 100).round()) /
            100;
      } on ArgumentError {
        showBeeToast(
            context, AppLocalizations.of(context).recordingInvalidAdjustment,
            tone: BeeTone.warning);
        return false;
      }
    }

    if (_financial.hasAllocations) {
      try {
        _financial.validateAllocations(widget.transactionKind, (total * 100).round());
      } on ArgumentError {
        showBeeToast(context, AppLocalizations.of(context).allocationInvalid,
            tone: BeeTone.warning);
        return false;
      }
    }
    setState(() => _isSubmitting = true);

    // v30:折本位币快照。外币且汇率无效 → 阻断(L8)。
    final txCurrency = _txCurrency();
    final ledgerBase = _ledgerCurrency;
    double? nativeAmount;
    if (txCurrency == ledgerBase) {
      nativeAmount = total.abs();
    } else {
      final rate = _currentRate();
      if (rate == null || rate <= 0) {
        if (mounted) {
          setState(() => _isSubmitting = false);
          showBeeToast(context, AppLocalizations.of(context).txRateMissingHint,
              tone: BeeTone.warning);
        }
        return false;
      }
      nativeAmount = total.abs() * rate;
    }
    if (!nativeAmount.isFinite) {
      setState(() => _isSubmitting = false);
      showBeeToast(context, AppLocalizations.of(context).v4RecordingSaveFailed,
          tone: BeeTone.error);
      return false;
    }

    try {
      await widget.onSubmit((
        amount: total.abs(), // 始终正数
        continueAdding: continueAdding,
        note: _noteCtrl.text.isEmpty ? null : _noteCtrl.text,
        date: _date,
        accountId: _selectedAccountId,
        tagIds: _selectedTagIds,
        pendingAttachments: _pendingAttachments,
        financialDetailsJson: _financial.toStorage(),
        excludeFromStats: _excludeFromStats,
        excludeFromBudget: (widget.transactionKind == 'expense' ||
                widget.transactionKind == 'transfer') &&
            _excludeFromBudget,
        currencyCode: txCurrency,
        nativeAmount: nativeAmount,
      ));
      if (!widget.cardLayout) recordingSaveFeedback();
      return true;
    } catch (_) {
      if (mounted) {
        showBeeToast(
            context, AppLocalizations.of(context).v4RecordingSaveFailed,
            tone: BeeTone.error);
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // 旧 _toggleSign 已废弃，符号由类别含义决定

  // _setToday 移除，改为点击日历按钮选择日期

  String _relativeDateLabel(DateTime date, DateTime now) {
    final l10n = AppLocalizations.of(context);
    return switch (date) {
      _ when DateUtils.isSameDay(date, now) => l10n.calendarToday,
      _ when DateUtils.isSameDay(date, DateUtils.addDaysToDate(now, 1)) =>
        l10n.v4RecurringPreviewTomorrow,
      _ when DateUtils.isSameDay(date, DateUtils.addDaysToDate(now, -1)) =>
        l10n.commonYesterday,
      _ when DateUtils.isSameDay(date, DateUtils.addDaysToDate(now, -2)) =>
        l10n.recordingDayBeforeYesterday,
      _ => DateFormat.MMMd(l10n.localeName).format(date),
    };
  }

  DateTime _lastRecordingDay(DateTime today) {
    final limit = DateUtils.addDaysToDate(today, 365);
    final original = widget.initialDate;
    return original.isAfter(limit) ? DateUtils.dateOnly(original) : limit;
  }

  void _stepDate(int step) {
    final next = _date.copyWith(day: _date.day + step);
    final first = widget.initialDate.year < 2000 ? widget.initialDate.year : 2000;
    if (_isSubmitting || next.year < first ||
        DateUtils.dateOnly(next).isAfter(_lastRecordingDay(DateTime.now()))) {
      return;
    }
    setState(() => _date = next);
    HapticFeedback.selectionClick();
  }

  void _stepAccount(int step, List<Account> available) {
    if (_isSubmitting || available.isEmpty) return;
    final index = available.indexWhere((account) => account.id == _selectedAccountId);
    final next = index < 0
        ? (step > 0 ? available.first : available.last)
        : available[(index + step) % available.length];
    if (next.id != _selectedAccountId && applyPinnedAccount(next)) {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _pickCardDate({required bool showTimeAction}) async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final firstDate = _date.year < 2000 ? DateTime(_date.year) : DateTime(2000);
    final lastDate = _date.isAfter(today) ? DateUtils.dateOnly(_date) : today;
    if (showTimeAction && _androidCompact) {
      final result = await showRecordingDateTimeSheet(context,
          original: _date,
          now: now,
          hadTime: _hasTime,
          firstDate: firstDate,
          lastDate: _lastRecordingDay(today),
          relativeDateLabel: _relativeDateLabel);
      if (mounted && result != null) setState(() => _date = result);
      return;
    }
    var day = DateUtils.dateOnly(_date);
    var openTime = false;
    final l10n = AppLocalizations.of(context);
    final chosen = await showBeeSheet<DateTime>(context,
        title: l10n.homeSelectDate, child: SingleChildScrollView(
            child: StatefulBuilder(builder: (context, update) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: 8, children: [
          for (final offset in [0, -1, -2])
            Builder(builder: (context) {
              final preset = DateUtils.addDaysToDate(today, offset);
              return OutlinedButton(
                  onPressed: () => Navigator.pop(context, preset),
                  child: Text(_relativeDateLabel(preset, now)));
            }),
        ]),
        if (showTimeAction)
          TextButton.icon(
              icon: const Icon(Icons.schedule, size: 16),
              label: Text(_hasTime
                  ? DateFormat.Hm(l10n.localeName).format(_date)
                  : l10n.recordingAddTime),
              onPressed: () {
                openTime = true;
                Navigator.pop(context);
              }),
        CalendarDatePicker(
            initialDate: day,
            firstDate: firstDate,
            lastDate: lastDate,
            onDateChanged: (value) => update(() => day = value)),
        SizedBox(
            width: double.infinity,
            child: BeeButton(
                label: l10n.commonConfirm,
                onPressed: () => Navigator.pop(context, day))),
      ]);
    })));
    if (!mounted) return;
    if (openTime) {
      await _pickCardTime();
      return;
    }
    if (chosen == null) return;
    setState(() => _date = DateTime(chosen.year, chosen.month, chosen.day,
        _date.hour, _date.minute, _date.second));
  }

  Future<void> _pickCardTime() async {
    final l10n = AppLocalizations.of(context);
    final initial = TimeOfDay.fromDateTime(_hasTime ? _date : DateTime.now());
    var time = initial;
    final result =
        await showBeeSheet<DateTime>(context, title: l10n.commonSelectTime,
            child: StatefulBuilder(builder: (context, update) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        BeeTimeWheels(
            value: time, onChanged: (value) => update(() => time = value)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
              child: OutlinedButton(
                  onPressed: () =>
                      Navigator.pop(context, DateUtils.dateOnly(_date)),
                  child: Text(l10n.recordingDateOnly))),
          const SizedBox(width: 8),
          Expanded(
              child: BeeButton(
                  label: l10n.commonConfirm,
                  onPressed: () => Navigator.pop(
                      context,
                      DateTime(_date.year, _date.month, _date.day, time.hour,
                          time.minute, time == initial ? _date.second : 0)))),
        ]),
      ]);
    }));
    if (result != null && mounted) setState(() => _date = result);
  }

  void _pickDate() async {
    // 关闭键盘，避免选择日期后键盘重新弹出
    FocusManager.instance.primaryFocus?.unfocus();

    // 等待键盘完全关闭
    await Future.delayed(const Duration(milliseconds: 100));

    if (!mounted) return;

    final showTime = ref.read(showTransactionTimeProvider);

    if (showTime) {
      // 显示时间功能开启时，使用两步选择器（先日期后时间）
      final res = await showWheelDateTimePicker(
        context,
        initial: _date,
        maxDate: DateTime.now(),
      );
      if (res != null && mounted) setState(() => _date = res);
    } else {
      // 普通模式，只选择日期
      final res = await showWheelDatePicker(
        context,
        initial: _date,
        mode: WheelDatePickerMode.ymd,
        maxDate: DateTime.now(),
      );
      if (res != null && mounted) setState(() => _date = res);
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    // 如果备注框有焦点且键盘弹出，固定增加100的padding
    final extraPadding =
        (_noteFieldHasFocus && keyboardHeight > 0) ? 100.0 : 0.0;

    void applyOp(String op) {
      _calc.applyOperator(op);
      HapticFeedback.selectionClick();
      SystemSound.play(SystemSoundType.click);
      setState(() {});
    }

    // 计算等号：完成当前运算，将结果存入输入串，清空运算状态
    void applyEquals() {
      if (!_calc.applyEquals()) return; // 没有运算符，不执行
      HapticFeedback.selectionClick();
      SystemSound.play(SystemSoundType.click);
      setState(() {});
    }

    String fmtDate(DateTime d) => '${d.year}/${d.month}/${d.day}';
    String fmtTime(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
    final showTime = ref.watch(showTransactionTimeProvider);

    if (widget.cardLayout) {
      return _buildCardLayout(context, applyOp, applyEquals);
    }

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 100),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + extraPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RecordingLegacyAmount(
                amount: _calc.legacyAmountText,
                currency: _buildCurrencyChip(context),
                authors: widget.editingTransactionId == null
                    ? null
                    : _TxAuthorAvatars(
                        editingTransactionId: widget.editingTransactionId!),
                accumulated: _calc.legacyAccumulatedText,
                operator: _calc.hasOperator
                    ? RecordingAmountCalculator.operatorGlyph(_calc.operator!)
                    : null,
                result: _calc.legacyResultText,
                recordedAmountHint: _recordedAmountHint(_calc.effectiveTotal),
                conversion: _buildCurrencySection(context)),
            const SizedBox(height: 10),
            RecordingNoteField(
                focusNode: _noteFocusNode,
                controller: _noteCtrl,
                hint: AppLocalizations.of(context).commonNoteHint,
                textInputAction: TextInputAction.done,
                onSubmitted: _handleNoteSubmitted,
                inline: false,
                historyLabel:
                    AppLocalizations.of(context).appearanceNoteHistory,
                onHistory: _frequentNotes.isEmpty
                    ? null
                    : () async {
                        await showDialog(
                            context: context,
                            builder: (context) => NotePickerDialog(
                                ledgerId: widget.ledgerId,
                                categoryId: widget.categoryId,
                                categorySyncId: widget.categorySyncId,
                                onNotePicked: (note) => setState(() {
                                      _noteCtrl.text = note;
                                      _noteCtrl.selection =
                                          TextSelection.collapsed(
                                              offset: note.length);
                                    })));
                      }),
            // 账户选择（仅在启用时显示）
            if (widget.showAccountPicker) ...[
              const SizedBox(height: 8),
              Consumer(
                builder: (context, ref, child) {
                  // 检查账户功能是否启用
                  final accountFeatureAsync =
                      ref.watch(accountFeatureEnabledProvider);
                  return accountFeatureAsync.when(
                    data: (enabled) {
                      if (!enabled) return const SizedBox.shrink();

                      // 使用新的横滑账户选择器
                      return AccountSelector(
                        selectedAccountId: _selectedAccountId,
                        ledgerId: widget.ledgerId,
                        // 币种优先联动:账户列表只显示当前所选币种的账户
                        filterCurrency: _txCurrency(),
                        // 无条件钉住预填账户:同时覆盖历史隐藏账户(#240 E1)与 #757 AI 任务中心
                        // 待确认草稿预选的非日常账户(deposit/investment/loan 等,即使新建态)。
                        pinnedAccountId: widget.initialAccountId,
                        onAccountSelected: (accountId) {
                          setState(() {
                            _accountChoiceTouched = true;
                            _selectedAccountId = accountId;
                            _selectedAccountCurrency = null; // 异步刷新
                          });
                          if (accountId != null) {
                            _loadAccountCurrency(accountId);
                          }
                        },
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  );
                },
              ),
            ],
            // 标签和附件选择区域（一行）
            const SizedBox(height: 8),
            _buildTagAndAttachmentRow(),
            if (!_suppressKeypadAfterNoteSubmit) ...[
              const SizedBox(height: 10),
              RecordingLegacyKeypad(
                onDigit: _append,
                onBackspace: _backspace,
                onOperator: applyOp,
                firstMultiplies: _mulKey1,
                secondDivides: _mulKey2,
                onToggleFirst: () => setState(() => _mulKey1 = !_mulKey1),
                onToggleSecond: () => setState(() => _mulKey2 = !_mulKey2),
                onDate: () {
                  SystemSound.play(SystemSoundType.click);
                  _pickDate();
                },
                dateLabel: fmtDate(_date),
                timeLabel: showTime ? fmtTime(_date) : null,
                calculating: _calc.hasOperator,
                saving: _isSubmitting,
                enabled:
                    (_calc.hasOperator || _calc.currentInputValue.abs() > 0) &&
                        !_isSubmitting,
                continueAdding: widget.allowContinueAdding,
                finishLabel: AppLocalizations.of(context).commonFinish,
                doubleTapLabel:
                    AppLocalizations.of(context).transactionDoubleTapHint,
                onFinish: () {
                  if (_calc.hasOperator) {
                    applyEquals();
                    return;
                  }
                  if (!widget.allowContinueAdding) {
                    _submit(continueAdding: false);
                    return;
                  }
                  if (_finishTapTimer != null) {
                    _finishTapTimer!.cancel();
                    _finishTapTimer = null;
                    _submit(continueAdding: true);
                    return;
                  }
                    _finishTapTimer =
                        Timer(const Duration(milliseconds: 300), () {
                      _finishTapTimer = null;
                      _submit(continueAdding: false);
                    });
                  }),
            ],
          ],
        ),
      ),
    );
  }

  bool get _hasCardDraft =>
      widget.externalDraftChanged ||
      _calc.hasOperator ||
      _calc.currentInputValue != _initialDisplayAmount ||
      _noteCtrl.text != (widget.initialNote ?? '') ||
      _selectedAccountId != widget.initialAccountId ||
      _pickedCurrency != widget.initialCurrencyCode?.toUpperCase() ||
      _date != widget.initialDate ||
      _pendingAttachments.isNotEmpty ||
      _excludeFromStats != widget.initialExcludeFromStats ||
      _excludeFromBudget != widget.initialExcludeFromBudget ||
      _financial.toStorage() !=
          FinancialDetails.fromStorage(widget.initialFinancialDetailsJson)
              .toStorage() ||
      _selectedTagIds.length != (widget.initialTagIds?.length ?? 0) ||
      !_selectedTagIds.toSet().containsAll(widget.initialTagIds ?? []);

  Future<void> _confirmCardDiscard() async {
    if (_isSubmitting || _discardConfirmed) return;
    // Android may deliver the same back action after hiding the IME. Dismiss
    // inline editing first, keeping the draft and custom keypad in place.
    if (_noteFocusNode.hasFocus) {
      _noteFocusNode.unfocus();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
        context: context,
        builder: (context) => _editorDialog(
              title: Text(l10n.v4RecordingDiscardTitle),
              content: Text(l10n.v4RecordingDiscardMessage),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l10n.commonCancel)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.commonConfirm)),
              ],
            ));
    if (discard != true || !mounted) return;
    setState(() => _discardConfirmed = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  void _clearCardAmount() => setState(_calc.clear);

  Future<void> showRecordingOptions() =>
      _showFlagsDialog(showCategoryPreferences: true);

  bool applyPinnedAccount(Account account) {
    if (_isSubmitting || !mounted) return false;
    final changed = account.currency.toUpperCase() != _txCurrency().toUpperCase();
    if (changed && (_calc.effectiveTotal != 0 || _calc.hasOperator || _financial.hasDetails)) {
      showBeeToast(context, AppLocalizations.of(context).recordingLedgerCheckFields,
          tone: BeeTone.warning);
      return false;
    }
    setState(() {
      _accountChoiceTouched = true;
      _selectedAccountId = account.id;
      _selectedAccountCurrency = account.currency.toUpperCase();
      if (changed) {
        _pickedCurrency = null;
        _rateManuallySet = false;
        _rateStr = null;
      }
    });
    return true;
  }

  Future<void> _configureBatch() async {
    final batch = widget.batch;
    final scope = widget.pairScope;
    if (batch == null || scope == null || _isSubmitting) return;
    final l = AppLocalizations.of(context);
    try {
      final enabled = ref.read(accountFeatureEnabledProvider).valueOrNull ?? false;
      final pairs = enabled ? await ref.read(recordingPairsProvider(scope).future) : const <RecordingPair>[];
      if (!mounted || widget.pairScope != scope) return;
      final cat = ref.read(recordingCategoriesProvider((ledgerId:scope.ledger, kind:scope.kind)))
          .valueOrNull?.where((c) => c.id == widget.categoryId).firstOrNull;
      final account = _selectedAccountId == null ? null :
          ref.read(_recordingAccountProvider(_selectedAccountId!)).valueOrNull;
      final tags = ref.read(tagsForCurrentLedgerProvider).valueOrNull
          ?.where((tag) => _selectedTagIds.contains(tag.id)).toList() ?? const <Tag>[];
      final choice = await chooseBatchFields(context, batch, pairs,
          cat == null || account == null ? null : (account:account,category:cat),
          enabled, account?.name, tags);
      if (choice == null || !mounted || widget.pairScope != scope) return;
      if (enabled && !listEquals(choice.pairs, pairs)) {
        await saveRecordingPairs(scope, choice.pairs);
        if (!mounted || widget.pairScope != scope) return;
        ref.invalidate(recordingPairsProvider(scope));
      }
      setState(() {
        batch..configured = true..date = choice.date..account = enabled && choice.account..tags = choice.tags;
      });
    } catch (_) {
      if (mounted) showBeeToast(context, l.commonError, tone: BeeTone.error);
    }
  }

  Future<void> _pickCardAccount() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await showBeeSheet<void>(
      context,
      title: AppLocalizations.of(context).accountSelectTitle,
      child: SizedBox(
          height:
              _androidCompact ? null : MediaQuery.sizeOf(context).height * .55,
          child: AccountSelector(
              expandedPicker: true,
              selectedAccountId: _selectedAccountId,
              ledgerId: widget.ledgerId,
              filterCurrency: _txCurrency(),
              // 无条件钉住预填账户:同时覆盖编辑态与 #757 AI 待确认草稿。
              pinnedAccountId: widget.initialAccountId,
              onAccountSelected: (id) {
                setState(() {
                  _accountChoiceTouched = true;
                  _selectedAccountId = id;
                  _selectedAccountCurrency = null;
                });
                if (id != null) _loadAccountCurrency(id);
                Navigator.pop(context);
              })),
    );
  }

  Future<void> _pickCardHistory() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await showDialog<void>(
        context: context,
        builder: (_) => NotePickerDialog(
            useV4: true,
            ledgerId: widget.ledgerId,
            categoryId: widget.categoryId,
            categorySyncId: widget.categorySyncId,
            onNotePicked: (note) => setState(() {
                  _noteCtrl.text = note;
                  _noteCtrl.selection =
                      TextSelection.collapsed(offset: note.length);
                })));
  }

  Future<void> _pickCardTags() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result =
        await TagSelector.show(context, selectedTagIds: _selectedTagIds);
    if (result != null && mounted) setState(() => _selectedTagIds = result);
  }

  Future<void> pickRecordingLedger() async {
    if (widget.onLedgerChanged == null) return;
    final writableOnly = _androidCompact;
    FocusManager.instance.primaryFocus?.unfocus();
    final l10n = AppLocalizations.of(context);
    final selected = await showBeeSheet<int>(
      context,
      title: l10n.homeSwitchLedger,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .55,
        child: Consumer(
            builder: (context, ref, _) => ref.watch(ledgersStreamProvider).when(
                  skipLoadingOnReload: true,
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => Center(child: Text(l10n.commonFailed)),
                  data: (ledgers) => BeeLedgerPicker(
                      ledgers: ledgers
                          .where((ledger) =>
                              !writableOnly || canRecordInLedger(ledger))
                          .map((ledger) => BeeLedgerChoice(
                              id: '${ledger.id}',
                              name: ledger.name,
                              currency: ledger.currency))
                          .toList(),
                      currentId: '${widget.ledgerId}',
                      searchLabel: l10n.commonSearch,
                      emptyLabel: l10n.ledgersEmpty,
                      currentLabel: l10n.commonCurrent,
                      onSelected: (id) =>
                          Navigator.pop(context, int.parse(id))),
                )),
      ),
    );
    if (!mounted || selected == null || selected == widget.ledgerId) return;
    await widget.onLedgerChanged?.call(selected);
  }

  Widget _buildCardLayout(BuildContext context, ValueChanged<String> applyOp,
      VoidCallback applyEquals) {
    final l10n = AppLocalizations.of(context);
    final total = _calc.effectiveTotal;
    final valid = widget.canSubmit &&
        total.isFinite &&
        total.abs() > 0 &&
        !_isSubmitting &&
        (_selectedAccountId == null || _selectedAccountCurrency != null);
    final inlineAmount = _androidCompact;
    final showCurrency = inlineAmount &&
        widget.transactionKind != 'transfer' &&
        (ref.watch(recordingMultiCurrencyEnabledProvider).valueOrNull ?? false);
    final ledger = ref.watch(ledgerByIdProvider(widget.ledgerId)).valueOrNull;
    final accountsEnabled = widget.showAccountPicker &&
        (ref.watch(accountFeatureEnabledProvider).valueOrNull ?? false);
    final swipeAccounts = inlineAmount && accountsEnabled
        ? ref.watch(transferInlineAccountsProvider((
            ledgerId: widget.ledgerId, fromPin: null, toPin: null,
          ))).asData?.value ?? const <Account>[]
        : const <Account>[];
    // The selected account is already in the swipe list. Paint it in the
    // first frame, including the icon, without flashing the no-account label
    // while looking up a newly selected ID. Historical accounts may be hidden.
    final account = _selectedAccountId == null
        ? null
        : ref.watch(_recordingAccountProvider(_selectedAccountId!)).valueOrNull ??
            swipeAccounts.where((a) => a.id == _selectedAccountId).firstOrNull;
    final tags =
        (ref.watch(tagsForCurrentLedgerProvider).valueOrNull ?? <Tag>[])
            .where((tag) => _selectedTagIds.contains(tag.id))
            .toList();
    final savedAttachments = widget.editingTransactionId == null
        ? <TransactionAttachment>[]
        : ref
                .watch(transactionAttachmentsProvider(
                    widget.editingTransactionId!))
                .valueOrNull ??
            <TransactionAttachment>[];
    final attachmentCount =
        savedAttachments.length + _pendingAttachments.length;
    final amount = _calc.cardDisplayText;
    final advance = widget.transactionKind == 'expense' && _financial.reimbursable;
    final closed = advance && widget.editingTransactionId != null
        ? ref.watch(reimbursementActivityProvider(widget.ledgerId).select(
            (activity) => activity.valueOrNull
                ?.balances[widget.editingTransactionId]?.closed))
        : null;
    final amountColor = BeeTokens.settlementColor(context,
            refund: _financial.settlementKind == 'refund',
            receipt: _financial.settlementKind == 'reimbursement_receipt',
            advance: advance,
            closed: closed ?? _financial.reimbursementClosed) ??
        switch (widget.transactionKind) {
          'expense' => BeeTokens.expenseColor(context, ref),
          'income' => BeeTokens.incomeColor(context, ref),
          _ => null,
        };
    final categoryLabel = widget.categoryName.isEmpty || widget.transactionKind == 'transfer'
        ? null : CategoryUtils.getDisplayName(widget.categoryName, context, kind: widget.transactionKind);
    final batch = widget.batch;
    final configure = batch == null ? null : _configureBatch;
    Widget meta(String key, String icon, String label, VoidCallback onTap,
            {Widget? child}) =>
        RecordingMetaControl(
            key: ValueKey(key),
            pill: inlineAmount,
            label: label,
            icon: icon,
            onTap: onTap,
            fontSize: MediaQuery.sizeOf(context).width <= 340 ? 11 : 12,
            child: child);
    // Non-inline layouts still swap the keypad for the action row. Android
    // keeps the whole panel mounted while the system keyboard covers it.
    final editingText =
        !inlineAmount && widget.systemKeyboardInset > kMinInteractiveDimension;
    final keypadScale =
        inlineAmount ? ref.watch(recordingKeypadScaleProvider) : 1.0;
    final saveLabel = widget.canSubmit
        ? l10n.commonSave
        : widget.blockedSubmitLabel ?? l10n.v4RecordingSelectCategory;
    final onSave = valid ? () => _submit(continueAdding: false) : null;
    final onSaveNext = valid ? () => _submit(continueAdding: true) : null;
    Widget secondaryKey() {
      if (_calc.hasOperator) {
        return RecordingKeypadAction(
          buttonKey: const ValueKey('recording-equals'),
          label: '=',
          onPressed: applyEquals,
        );
      }
      if (widget.allowContinueAdding) {
        return RecordingKeypadAction(
          buttonKey: const ValueKey('recording-save-next'),
          label: l10n.recordingSaveNextShort,
          onLongPress: configure,
          onPressed: onSaveNext,
        );
      }
      return RecordingKeypadAction(
        buttonKey: const ValueKey('recording-clear'),
        label: l10n.recordingClearAdjustment,
        onPressed: _clearCardAmount,
      );
    }

    // Use the full safe viewport, so opening the IME never switches density and
    // removes a focused inline field on a tall phone.
    final compact = MediaQuery.sizeOf(context).height -
            MediaQuery.viewPaddingOf(context).vertical <
        720;
    final noteExpanded = !compact || _cardNoteExpanded;
    final recordedAmountHint = _recordedAmountHint(total);
    ref.watch(currentLedgerCurrencyProvider);
    final isForeign = _txCurrency() != _ledgerCurrency;
    final narrow = MediaQuery.sizeOf(context).width <= 340;
    final dateLabel = _relativeDateLabel(_date, DateTime.now());
    final timeLabel = _hasTime
        ? DateFormat.Hm(l10n.localeName).format(_date)
        : l10n.recordingAddTime;
    final note = RecordingNoteField(
        fieldKey: const ValueKey('recording-note'),
        focusNode: _noteFocusNode,
        controller: _noteCtrl,
        hint: l10n.commonNoteHint,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onSubmitted: _handleNoteSubmitted,
        historyLabel: l10n.appearanceNoteHistory,
        historyKey: const ValueKey('recording-note-history'),
        onHistory: _pickCardHistory);
    final attachment = RecordingAttachmentControl(
        key: const ValueKey('recording-attachments'),
        label:
            '${l10n.attachmentAdd}${attachmentCount == 0 ? '' : ' · $attachmentCount'}',
        count: attachmentCount,
        onTap: () => _handleAttachmentTap(savedAttachments));
    final financialEnabled =
        ref.watch(recordingFinancialDetailsAvailableProvider).valueOrNull ??
            false;
    final isExpense = widget.transactionKind == 'expense';
    final transfer = widget.transactionKind == 'transfer';
    final toCreditCard = widget.transferTarget?.toCreditCard;
    final showRepayment = transfer &&
        ref.watch(transferRepaymentAvailableProvider).valueOrNull == true &&
        _financial.debtKind == null &&
        toCreditCard != null;
    final toolbar = inlineAmount
        ? ref.watch(recordingToolbarProvider).valueOrNull ?? const RecordingToolbar()
        : const RecordingToolbar();
    final actions = <RecordingTool, VoidCallback>{
      RecordingTool.tags: _pickCardTags,
      if (financialEnabled && (transfer || isExpense))
        RecordingTool.discount: () => _editAdjustment(fee: false),
      if (financialEnabled && isExpense) ...{
        RecordingTool.reimburse: () {
          setState(() => _financial = _financial.copyWith(
              reimbursable: !_financial.reimbursable, reimbursementClosed: false));
        },
        RecordingTool.allocate: _editAllocations,
      },
      RecordingTool.attachments: attachment.onTap,
      if (configure != null) RecordingTool.batch: configure,
      if (financialEnabled && transfer) ...{
        RecordingTool.fee: () => _editAdjustment(fee: true),
        if (_financial.debtOriginId == null) RecordingTool.debt: _chooseDebtType,
      },
    };
    final active = {
      if (tags.isNotEmpty) RecordingTool.tags,
      if (_financial.discount > 0) RecordingTool.discount,
      if (_financial.reimbursable) RecordingTool.reimburse,
      if (_financial.hasAllocations) RecordingTool.allocate,
      if (attachmentCount > 0) RecordingTool.attachments,
      if (batch?.configured == true) RecordingTool.batch,
      if (_financial.fee > 0) RecordingTool.fee,
      if (_financial.debtKind != null) RecordingTool.debt,
    };
    final available = toolbar.order.where(actions.containsKey);
    final pinned = available.where(toolbar.visible.contains);
    final hidden = available.where((tool) => !toolbar.visible.contains(tool));
    final activeCount = hidden.where(active.contains).length;

    String? summary(RecordingTool tool) {
      if (!active.contains(tool)) return null;
      switch (tool) {
        case RecordingTool.tags:
          return tags.map((tag) => tag.name).join(' · ');
        case RecordingTool.batch:
          return [
            l10n.recordingPinned,
            if (batch?.account == true) account?.name ?? l10n.accountNone,
            if (batch?.tags == true)
              ...tags.isEmpty ? [l10n.exportCsvHeaderTags] : tags.map((t) => t.name),
            if (batch?.date == true) dateLabel,
          ].join(' · ');
        default:
          return null;
      }
    }

    String actionKey(RecordingTool tool) =>
        'recording-${tool == RecordingTool.batch ? 'lock-batch' : tool.name}';
    Widget shortcut(RecordingTool tool) {
      final selected = active.contains(tool);
      final count = tool == RecordingTool.attachments ? attachmentCount : 0;
      final colors = Theme.of(context).colorScheme;
      if (tool == RecordingTool.tags && tags.isNotEmpty) {
        return InkWell(
          key: ValueKey(actionKey(tool)),
          onTap: actions[tool],
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, maxWidth: 96),
            height: 48,
            alignment: Alignment.center,
            child: RecordingTagSummary(
              count: tags.length,
              first: BeeTag(
                compact: true,
                tag: BeeTagData('${tags.first.id}', tags.first.name,
                    tagDetailColor(tags.first.color, colors.primary)),
              ),
            ),
          ),
        );
      }
      return IconButton(
        key: ValueKey(actionKey(tool)),
        tooltip: summary(tool) ?? tool.label(l10n),
        onPressed: actions[tool],
        isSelected: selected,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        style: IconButton.styleFrom(
            foregroundColor: selected ? colors.onPrimaryContainer : colors.onSurfaceVariant,
            backgroundColor: selected ? colors.primaryContainer : null),
        icon: Badge(
            isLabelVisible: count > 0,
            label: Text('$count'),
            child: BeeLineIcon(tool.icon, size: 18)),
      );
    }

    Future<void> more() async {
      final action = await showBeeSheet<VoidCallback>(
        context,
        title: l10n.commonMore,
        child: Builder(builder: (sheetContext) => ListView(
          shrinkWrap: true,
          children: [
            for (final tool in hidden)
              BeeMenuRow(
                key: ValueKey(actionKey(tool)),
                title: tool == RecordingTool.attachments
                    ? attachment.label : tool.label(l10n),
                subtitle: summary(tool),
                leading: BeeLineIcon(tool.icon),
                selected: active.contains(tool),
                onTap: () => Navigator.pop(sheetContext, actions[tool]),
              ),
            BeeMenuRow(
              key: const ValueKey('recording-customize-toolbar'),
              title: l10n.recordingToolbarTitle,
              leading: const BeeLineIcon('SlidersHorizontal'),
              divider: hidden.isNotEmpty,
              onTap: () => Navigator.pop<VoidCallback>(
                  sheetContext, () => showRecordingToolbarSettings(context)),
            ),
          ],
        )),
      );
      if (mounted && action != null) action();
    }

    final swipeLayout = ref.watch(recordingAccountLayoutProvider);
    final swipeDistance = ref.watch(verticalSwipeDistanceProvider);
    final accountControl = accountsEnabled
        ? RecordingAccountControl(
            key: const ValueKey('recording-account'),
            pill: inlineAmount,
            label: account?.name ?? l10n.accountNone,
            onTap: _pickCardAccount,
            fontSize: narrow ? 11 : 12,
            icon: account == null
                ? null
                : AccountTypeIcon.forAccount(account, size: 18))
        : null;
    final symbol =
        _txCurrency() == 'USD' ? 'US\$' : getCurrencySymbol(_txCurrency());
    final calculationHint = _calc.hasOperator && total.isFinite
        ? '= ${total.abs().toStringAsFixed(2)}'
        : null;
    Widget metadata(Widget? categoryAction) {
      if (inlineAmount) {
        final label = _hasTime ? '$dateLabel $timeLabel' : dateLabel;
        return RecordingCompactBar(
          categoryLabel: categoryLabel,
          note: note,
          amount: amount,
          amountColor: amountColor,
          compact: compact,
          symbol: isForeign ? _txCurrency() : symbol,
          currency: showCurrency ? _buildCurrencyChip(context) : null,
          hint: recordedAmountHint ?? calculationHint,
          conversion: isForeign
              ? _buildCurrencySection(context,
                  compactInline:
                      recordedAmountHint != null || calculationHint != null)
              : null,
          account: accountControl == null ? null : BeeVerticalStepper(
            value: _selectedAccountId,
            contentOnly: true,
            threshold: swipeDistance,
            hint: l10n.recordingSwipeAccount,
            onStep: (step) => _stepAccount(step,
                recordingSwipeAccounts(swipeAccounts, _txCurrency(), swipeLayout)),
            child: accountControl,
          ),
          date: BeeVerticalStepper(
            value: _date,
            contentOnly: true,
            threshold: swipeDistance,
            hint: l10n.recordingSwipeDay,
            onStep: _stepDate,
            child: Semantics(
              label: l10n.recordingDateTime,
              child: meta('recording-date', 'CalendarDays', label,
                  () => _pickCardDate(showTimeAction: true)),
            ),
          ),
          tools: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final tool in pinned) shortcut(tool),
          ]),
          attachment: BeeIconButton(
              key: const ValueKey('recording-more-tools'),
              label: l10n.commonMore,
              icon: Badge(
                  isLabelVisible: activeCount > 0,
                  label: Text('$activeCount'),
                  child: const BeeLineIcon('Ellipsis', size: 21)),
              onPressed: more),
          categoryAction: categoryAction,
        );
      }
      return RecordingDetailsCard(
        categoryAction: categoryAction,
        noteExpanded: noteExpanded,
        noteToggle: compact
            ? RecordingNoteToggle(
                key: const ValueKey('recording-note-compact'),
                label: l10n.commonNoteHint,
                expanded: noteExpanded,
                onTap: () {
                  if (noteExpanded) _noteFocusNode.unfocus();
                  setState(() => _cardNoteExpanded = !noteExpanded);
                  if (!noteExpanded) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _noteFocusNode.requestFocus();
                    });
                  }
                })
            : null,
        note: note,
        attachment: attachment,
        account: accountControl,
        time: noteExpanded
            ? Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Tooltip(
                    message: timeLabel,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 96),
                        child: meta('recording-time', 'Clock', timeLabel,
                            _pickCardTime))))
            : null,
        date: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: narrow ? 83 : 115),
            child: meta('recording-date', narrow ? '' : 'CalendarDays',
                dateLabel, () => _pickCardDate(showTimeAction: !noteExpanded))),
        tags: _recordingTools(tags),
        tagsOnSeparateRow: narrow &&
            MediaQuery.sizeOf(context).height >= 650 &&
            widget.transactionKind != 'income',
      );
    }

    final fallback = widget.moreCategoriesFallback;
    final details = fallback == null
        ? metadata(null)
        : ValueListenableBuilder<VoidCallback?>(
            valueListenable: fallback,
            builder: (context, action, child) => metadata(action == null
                ? null
                : RecordingMoreCategoriesButton(onPressed: action)));
    final confirmExit = !inlineAmount ||
        (ref.watch(confirmRecordingExitProvider).valueOrNull ?? true);
    return PopScope(
      canPop: !_isSubmitting &&
          (_discardConfirmed ||
              ((!confirmExit || !_hasCardDraft) &&
                  !(inlineAmount && _noteFieldHasFocus))),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmCardDiscard();
      },
      child: AbsorbPointer(
        absorbing: _isSubmitting,
        child: LayoutBuilder(builder: (context, constraints) {
          // SafeArea 已消费外层 padding，直接按当前剩余高度判断是否合并辅助行，
          // 同时覆盖系统键盘弹出与短屏叠加安全区且备注展开的场景。
          final mergeThreshold = noteExpanded ? 464.0 : 415.0;
          final singleAuxiliaryRow = editingText ||
              (compact &&
                  constraints.hasBoundedHeight &&
                  constraints.maxHeight < mergeThreshold);
          final compactConversion =
              singleAuxiliaryRow && recordedAmountHint != null && isForeign;
          final amountCard = inlineAmount
              ? null
              : RecordingAmountCard(
                  categoryLabel: categoryLabel,
                  compact: compact,
                  singleAuxiliaryRow: singleAuxiliaryRow,
                  currency: _buildCurrencyChip(context),
                  symbol: symbol,
                  ledger: RecordingLedgerControl(
                      key: const ValueKey('recording-ledger'),
                      name: ledger?.name ?? '',
                      onTap: widget.onLedgerChanged == null
                          ? null
                          : pickRecordingLedger),
                  amount: amount,
                  amountColor: amountColor,
                  recordedAmountHint: recordedAmountHint,
                  hint: calculationHint,
                  conversion: isForeign
                      ? _buildCurrencySection(context,
                          compactInline: compactConversion)
                      : null);
          return RecordingFrame(
              amount: amountCard,
              details: details,
              category: TweenAnimationBuilder<double>(
                  key: ValueKey(widget.transactionKind),
                  duration: BeeMotion.duration(context, BeeMotion.fade),
                  curve: BeeMotion.curve,
                  tween: Tween(begin: .25, end: 1),
                  builder: (_, opacity, child) =>
                      Opacity(opacity: opacity, child: child),
                  child: showRepayment
                      ? Column(mainAxisSize: MainAxisSize.min, children: [
                          if (widget.categorySection != null)
                            widget.categorySection!,
                          BeeCheckTile(
                            key: const ValueKey('transfer-repayment'),
                            label: l10n.markAsRepayment,
                            subtitle: l10n.markAsRepaymentHint,
                            value: _financial.repaymentFor(
                                toCreditCard: toCreditCard),
                            onChanged: (value) => setState(() => _financial =
                                _financial.copyWith(isRepayment: value)),
                          ),
                        ])
                      : widget.categorySection ?? const SizedBox.shrink()),
              fitCategory: fallback != null,
              authors: widget.editingTransactionId == null
                  ? null
                  : _TxAuthorAvatars(
                      editingTransactionId: widget.editingTransactionId!),
              compact: compact,
              narrow: narrow,
              transfer: widget.transactionKind == 'transfer',
              keyboardVisible: editingText || _suppressKeypadAfterNoteSubmit,
              noteKeyboardInset:
                  inlineAmount && _noteImeOpen ? widget.systemKeyboardInset : 0,
              compactSpacing: recordedAmountHint != null,
              transparentDock: inlineAmount
                  ? PageSkinBackdropScope.hasSkinOf(context)
                  : PageSkinBackdropScope.contains(context),
              keypad: RecordingKeypad(
                  heightScale: keypadScale,
                  compact: compact,
                  onDigit: _append,
                  onOperator: applyOp,
                  onBackspace: _backspace,
                  onClear: _clearCardAmount,
                  deleteLabel: l10n.commonDelete,
                  bottomLeft: inlineAmount ? secondaryKey() : null,
                  bottomRight: inlineAmount
                      ? RecordingKeypadAction(
                          buttonKey: const ValueKey('recording-save'),
                          label: saveLabel,
                          primary: true,
                          saving: _isSubmitting,
                          onPressed: onSave)
                      : null),
              actions: inlineAmount
                  ? null
                  : RecordingActions(
                      showSaveNext: widget.allowContinueAdding,
                      saveNextLabel: l10n.v4RecordingSaveNext,
                      onSaveNext: onSaveNext,
                      onConfigure: configure,
                      onEquals: applyEquals,
                      saving: _isSubmitting,
                      saveLabel: saveLabel,
                      onSave: onSave));
        }),
      ),
    );
  }

  /// 构建标签和附件选择行（一行显示）
  Widget _buildTagAndAttachmentRow() {
    // §7 共享账本:用按当前 ledger 过滤后的 tags(Editor 视角下走 SharedLedgerTags,
    // synthetic id 跟 tag picker 一致),否则编辑模式 tx 已选的 synthetic id 在
    // 主表里找不到,显示"无标签"。
    final allTagsAsync = ref.watch(tagsForCurrentLedgerProvider);
    final allTags = allTagsAsync.valueOrNull ?? [];

    // 获取已选中的标签详情
    final selectedTags =
        allTags.where((t) => _selectedTagIds.contains(t.id)).toList();

    // 获取附件数量
    if (widget.editingTransactionId != null) {
      final attachmentsAsync = ref
          .watch(transactionAttachmentsProvider(widget.editingTransactionId!));
      // 同样使用 valueOrNull 避免闪烁
      final attachments = attachmentsAsync.valueOrNull ?? [];
      final totalCount = attachments.length + _pendingAttachments.length;
      return _buildRowContent(selectedTags, totalCount, attachments);
    }
    return _buildRowContent(selectedTags, _pendingAttachments.length, []);
  }

  Future<void> _showFlagsDialog({bool showCategoryPreferences = false}) async {
    if (widget.transactionKind == 'transfer') return;
    final l10n = AppLocalizations.of(context);
    final primary = ref.read(displaySkinPrimaryColorProvider);
    final showBudget = widget.transactionKind == 'expense';

    bool stats = _excludeFromStats;
    bool budget = _excludeFromBudget;

    final canSwitchLedger = showCategoryPreferences &&
        _androidCompact &&
        widget.onLedgerChanged != null &&
        !_isSubmitting;
    final ledger = canSwitchLedger
        ? ref.read(ledgerByIdProvider(widget.ledgerId)).valueOrNull
        : null;
    final switchLedger = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final titleSize = 15.0.scaled(context, ref);
            final headingStyle = TextStyle(
              color: BeeTokens.textPrimary(context),
              fontSize: titleSize,
              fontWeight: FontWeight.w600,
            );
            final flags = RecordingFlagsForm(
              titleSize: titleSize,
              hintSize: 12.0.scaled(context, ref),
              options: [
                RecordingFlagOption(
                  title: l10n.txFlagExcludeFromStats,
                  hint: l10n.txFlagExcludeFromStatsHint,
                  value: stats,
                  onChanged: (value) {
                    setDialogState(() => stats = value);
                    setState(() => _excludeFromStats = value);
                  },
                ),
                if (showBudget)
                  RecordingFlagOption(
                    title: l10n.txFlagExcludeFromBudget,
                    hint: l10n.txFlagExcludeFromBudgetHint,
                    value: budget,
                    onChanged: (value) {
                      setDialogState(() => budget = value);
                      setState(() => _excludeFromBudget = value);
                    },
                  ),
              ],
            );
            return _editorDialog(
              backgroundColor: BeeTokens.surface(context),
              title: Text(
                showCategoryPreferences
                    ? l10n.txFlagMoreOptions
                    : l10n.txFlagDialogTitle,
                style:
                    headingStyle.copyWith(fontSize: 17.0.scaled(context, ref)),
              ),
              content: showCategoryPreferences
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (canSwitchLedger) ...[
                          BeeMenuRow(
                            key: const ValueKey('recording-ledger'),
                            title: l10n.recordingSwitchLedger,
                            subtitle: ledger?.name,
                            leading: const BeeLineIcon('BookOpen'),
                            onTap: () => Navigator.pop(dialogContext, true),
                          ),
                          const Divider(height: 16),
                        ],
                        _RecordingCategoryPreferenceControl<int>(
                          heading: l10n.v4RecordingCategoryColumns,
                          headingStyle: headingStyle,
                          hint: l10n.v4RecordingCategoryColumnsScope,
                          items: [
                            BeeSegment(4, l10n.v4RecordingCategoryColumnsFour),
                            BeeSegment(5, l10n.v4RecordingCategoryColumnsFive),
                          ],
                          preference: recordingCategoryColumnsProvider,
                          resolve: RecordingCategoryColumns.resolve,
                          defaultValue: 4,
                          save: (ref, value) => ref
                              .read(recordingCategoryColumnsProvider.notifier)
                              .setColumns(value),
                        ),
                        const SizedBox(height: 14),
                        _RecordingCategoryPreferenceControl<
                            RecordingCategorySort>(
                          heading: l10n.v4RecordingCategorySort,
                          headingStyle: headingStyle,
                          hint: l10n.v4RecordingCategorySortHint,
                          items: [
                            BeeSegment(RecordingCategorySort.custom,
                                l10n.v4RecordingCategorySortCustom),
                            BeeSegment(RecordingCategorySort.count,
                                l10n.v4RecordingCategorySortCount),
                            BeeSegment(RecordingCategorySort.recent,
                                l10n.v4RecordingCategorySortRecent),
                          ],
                          preference: recordingCategorySortProvider,
                          defaultValue: RecordingCategorySort.custom,
                          save: (ref, value) => ref
                              .read(recordingCategorySortProvider.notifier)
                              .setSort(value),
                        ),
                        const Divider(height: 24),
                        Text(l10n.txFlagDialogTitle, style: headingStyle),
                        flags,
                      ],
                    )
                  : flags,
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    l10n.commonConfirm,
                    style: TextStyle(color: primary),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    if (mounted && switchLedger == true) await pickRecordingLedger();
  }

  Widget _buildRowContent(List<Tag> selectedTags, int attachmentCount,
      List<TransactionAttachment> savedAttachments) {
    return Row(
      children: [
        Expanded(child: _recordingTools(selectedTags)),
        RecordingAttachmentControl(
          label: AppLocalizations.of(context).attachmentAdd,
          count: attachmentCount,
          onTap: () => _handleAttachmentTap(savedAttachments),
        ),
        ..._buildFlagIcon(),
      ],
    );
  }

  Widget _recordingTools(List<Tag> tags) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final toolWidth =
        MediaQuery.sizeOf(context).width <= 340 ? 34.0 : 42.0;
    final hideTags = ref.watch(hideRecordingTagsProvider).valueOrNull ?? false;
    final financialEnabled =
        ref.watch(recordingFinancialDetailsAvailableProvider).valueOrNull ??
            false;
    Widget tool(String key, String label, String icon, bool selected,
            VoidCallback onPressed) =>
        IconButton(
          key: ValueKey(key),
          tooltip: label,
          isSelected: selected,
          constraints: BoxConstraints.tightFor(
              width: toolWidth, height: 44),
          padding: EdgeInsets.zero,
          onPressed: onPressed,
          icon: BeeLineIcon(icon,
              size: 18,
              color: selected
                  ? colors.onPrimaryContainer
                  : colors.onSurfaceVariant),
        );
    final batch = widget.batch;
    final account = _selectedAccountId == null
        ? null
        : ref.watch(_recordingAccountProvider(_selectedAccountId!)).valueOrNull;
    final fixed = [
      if (batch?.account == true) account?.name ?? l.accountNone,
      if (batch?.tags == true) ...tags.isEmpty ? [l.exportCsvHeaderTags] : tags.map((t) => t.name),
      if (batch?.date == true) _relativeDateLabel(_date, DateTime.now()),
    ];
    final tools = Row(mainAxisSize: MainAxisSize.min, children: [
      if (batch != null && batch.configured && fixed.isNotEmpty)
        TextButton(key:const ValueKey('recording-lock-batch'),onPressed:_configureBatch,
            child:Text([l.recordingPinned, ...fixed].join(' · '), style:const TextStyle(fontSize:12))),
      if (!hideTags)
        if (tags.isEmpty)
          tool('recording-tags', l.tagSelectTitle, 'Tag', false, _pickCardTags)
        else
          InkWell(
              key: const ValueKey('recording-tags'),
              onTap: _pickCardTags,
              child: Container(
                  constraints: BoxConstraints(
                      minWidth: toolWidth, maxWidth: toolWidth * 2),
                  height: 44,
                  alignment: Alignment.center,
                  child: RecordingTagSummary(
                      count: tags.length,
                      first: BeeTag(
                          compact: true,
                          tag: BeeTagData(
                              '${tags.first.id}',
                              tags.first.name,
                              tagDetailColor(
                                  tags.first.color, colors.primary)))))),
      if (financialEnabled && widget.transactionKind == 'expense')
        tool('recording-reimburse', l.recordingReimbursement, 'ReceiptText',
            _financial.reimbursable, () {
          setState(() => _financial = _financial.copyWith(
              reimbursable: !_financial.reimbursable,
              reimbursementClosed: false));
        }),
      if (financialEnabled && widget.transactionKind == 'transfer')
        tool('recording-fee', l.recordingTransferFee, 'Coins',
            _financial.fee > 0, () => _editAdjustment(fee: true)),
      if (financialEnabled && widget.transactionKind != 'income')
        tool('recording-discount', l.recordingDiscount, 'BadgePercent',
            _financial.discount > 0, () => _editAdjustment(fee: false)),
      if (financialEnabled &&
          widget.transactionKind == 'transfer' &&
          _financial.debtOriginId == null)
        tool('recording-debt', l.recordingDebtType, 'ArrowLeftRight',
            _financial.debtKind != null, _chooseDebtType),
      if (financialEnabled && widget.transactionKind == 'expense')
        tool('recording-allocate', l.allocationTitle, 'Network',
            _financial.hasAllocations, _editAllocations),
      if (batch != null && (!batch.configured || fixed.isEmpty))
        IconButton(
            key: const ValueKey('recording-lock-batch'),
            tooltip: l.recordingLockBatch,
            onPressed: _configureBatch,
            icon: const Icon(Icons.lock_outline, size: 18)),
    ]);
    return Align(
        alignment: AlignmentDirectional.centerEnd,
        widthFactor: 1,
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal, child: tools));
  }

  Future<void> _chooseDebtType() async {
    final l = AppLocalizations.of(context);
    final choices = {
      '': l.exportTypeTransfer,
      'borrow': l.recordingDebtBorrow,
      'lend': l.recordingDebtLend,
      'repay': l.recordingDebtRepay,
      'collect': l.recordingDebtCollect,
    };
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l.recordingDebtType),
        children: [
          for (final entry in choices.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, entry.key),
              child: Text(entry.value),
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      setState(() => _financial = _financial.copyWith(debtKind: picked));
    }
  }

  Future<void> _editAllocations() async {
    final paid = (_calc.effectiveTotal.abs() * 100).round() - _financial.discount;
    if (paid <= 0) {
      showBeeToast(context, AppLocalizations.of(context).allocationInvalid,
          tone: BeeTone.warning);
      return;
    }
    final ledger = widget.ledgerId;
    final db = ref.read(databaseProvider);
    final categories = await db.filterCategoriesForLedger(
        await ref.read(categoriesProvider.future),
        await db.loadLedgerPickerContext(ledger),
        kind: 'expense', topLevelOnly: false, forRecording: true);
    if (!mounted || widget.ledgerId != ledger) return;
    final result = await showDialog<FinancialDetails>(
        context: context,
        builder: (_) => ExpenseAllocationDialog(
            paid: paid, currency: _txCurrency(),
            categories: categories, original: _financial));
    if (mounted && result != null && widget.ledgerId == ledger) {
      setState(() => _financial = result);
    }
  }

  Future<void> _editAdjustment({required bool fee}) async {
    if (_androidCompact) {
      final result = await showRecordingAdjustmentSheet(context,
          keypadScale: ref.read(recordingKeypadScaleProvider),
          original: _financial,
          fee: fee,
          currency: getDistinctCurrencySymbol(_txCurrency()));
      if (result != null && mounted) setState(() => _financial = result);
      return;
    }
    final l = AppLocalizations.of(context);
    var value =
        ((fee ? _financial.fee : _financial.discount) / 100).toStringAsFixed(2);
    var deducted = _financial.feeDeducted;
    final result = await showDialog<FinancialDetails>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) {
        final amount = double.tryParse(value.replaceAll(',', '.'));
        final valid = RegExp(r'^\d+(?:[.,]\d{0,2})?$').hasMatch(value) &&
            amount != null &&
            amount.isFinite &&
            amount <= 90071992547409;
        return _editorDialog(
          title: Text(fee ? l.recordingTransferFee : l.recordingDiscount),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              initialValue: value,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l.importFieldAmount),
              onChanged: (newValue) => update(() => value = newValue.trim()),
            ),
            if (fee)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.recordingFeeDeducted),
                value: deducted,
                onChanged: (selected) =>
                    update(() => deducted = selected ?? false),
              ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l.commonCancel)),
            TextButton(
              onPressed: () => Navigator.pop(
                  context,
                  fee
                      ? _financial.copyWith(fee: 0)
                      : _financial.copyWith(discount: 0)),
              child: Text(l.recordingClearAdjustment),
            ),
            FilledButton(
              onPressed: valid
                  ? () {
                      final minor = (amount * 100).round();
                      Navigator.pop(
                          context,
                          fee
                              ? _financial.copyWith(
                                  fee: minor, feeDeducted: deducted)
                              : _financial.copyWith(discount: minor));
                    }
                  : null,
              child: Text(l.commonConfirm),
            ),
          ],
        );
      }),
    );
    if (result != null && mounted) setState(() => _financial = result);
  }

  /// 账单标记旗标图标:点击打开标记弹窗。
  /// 可见性:转账(income/expense 均不适用)时整体不渲染。
  /// active 态(任一标记为真)用主题色 + 实心旗;否则与附件图标一致的次级灰 + 空心旗。
  List<Widget> _buildFlagIcon() {
    final kind = widget.transactionKind;
    final showStats = kind != 'transfer';
    final showBudget = kind == 'expense';
    // 两个开关都不适用(转账)→ 不显示旗标触发器
    if (!showStats && !showBudget) return const [];

    final active = _excludeFromStats || _excludeFromBudget;
    return [
      const SizedBox(width: 16),
      RecordingFlagControl(
          active: active,
          label: AppLocalizations.of(context).txFlagDialogTitle,
          onTap: _showFlagsDialog),
    ];
  }

  Future<void> _handleAttachmentTap(
      List<TransactionAttachment> savedAttachments) async {
    final totalCount = savedAttachments.length + _pendingAttachments.length;

    if (totalCount == 0) {
      // 没有附件，直接添加
      await _showAddAttachmentOptions();
    } else {
      // 有附件，打开预览页（支持添加和删除）
      final result = await Navigator.push<List<File>?>(
        context,
        MaterialPageRoute(
          builder: (_) => AttachmentPreviewPage(
            attachments: savedAttachments,
            initialIndex: 0,
            allowDelete: true,
            allowAdd: totalCount < AttachmentService.maxAttachments,
            pendingFiles: _pendingAttachments,
            onPendingFilesChanged: (files) {
              if (mounted) setState(() => _pendingAttachments = files);
            },
            transactionId: widget.editingTransactionId,
          ),
        ),
      );
      // 如果返回了新的待上传文件列表，更新状态
      if (result != null) {
        setState(() {
          _pendingAttachments = result;
        });
      }
    }
  }

  Future<void> _showAddAttachmentOptions() async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(attachmentServiceProvider);
    if (widget.cardLayout) {
      final savedCount = widget.editingTransactionId == null
          ? 0
          : await ref.read(
              attachmentCountProvider(widget.editingTransactionId!).future);
      if (!mounted) return;
      final files = await pickAttachmentFiles(context, ref,
          remaining: AttachmentService.maxAttachments -
              savedCount -
              _pendingAttachments.length);
      if (files.isEmpty || !mounted) return;
      if (widget.editingTransactionId != null) {
        await service.saveAttachments(
            transactionId: widget.editingTransactionId!,
            sourceFiles: files,
            startIndex: savedCount);
        ref.read(attachmentListRefreshProvider.notifier).state++;
      } else {
        setState(
            () => _pendingAttachments = [..._pendingAttachments, ...files]);
      }
      return;
    }
    Future<void> camera() async {
      Navigator.pop(context);
      final file = await service.takePhoto();
      if (file != null && mounted) {
        if (widget.editingTransactionId != null) {
          await service.saveAttachment(
              transactionId: widget.editingTransactionId!,
              sourceFile: file,
              index: 0);
          ref.read(attachmentListRefreshProvider.notifier).state++;
        } else {
          setState(() => _pendingAttachments = [..._pendingAttachments, file]);
        }
      }
    }

    Future<void> gallery() async {
      Navigator.pop(context);
      final files = await service.pickFromGallery(
          maxCount: 9 - _pendingAttachments.length);
      if (files.isNotEmpty && mounted) {
        if (widget.editingTransactionId != null) {
          await service.saveAttachments(
              transactionId: widget.editingTransactionId!,
              sourceFiles: files,
              startIndex: 0);
          ref.read(attachmentListRefreshProvider.notifier).state++;
        } else {
          setState(
              () => _pendingAttachments = [..._pendingAttachments, ...files]);
        }
      }
    }

    await showModalBottomSheet<void>(
        context: context,
        builder: (_) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: const Icon(Icons.camera_alt),
                  title: Text(l10n.attachmentTakePhoto),
                  onTap: camera),
              ListTile(
                  leading: const Icon(Icons.photo_library),
                  title: Text(l10n.attachmentChooseFromGallery),
                  onTap: gallery),
            ])));
  }
}
