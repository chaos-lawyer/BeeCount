import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'recording_account_choices.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:collection/collection.dart';
import '../../../data/db.dart';
import '../../../data/repositories/base_repository.dart';
import '../../../data/repositories/local/local_repository.dart';
import '../../account/overview/widgets/account_group_views.dart';
import '../../../utils/account_type_utils.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../../providers.dart';
import '../../../providers/shared_ledger_providers.dart';
import '../../../l10n/app_localizations.dart';

/// 账户选择器组件
/// 横滑标签形式（支持日常高频置顶 + 「更多账户 +N」）与完整分组选择器
class AccountSelector extends ConsumerStatefulWidget {
  final int? selectedAccountId;
  final ValueChanged<int?> onAccountSelected;
  final int ledgerId;

  /// Full searchable V4 picker; the original chip consumers keep their layout.
  final bool expandedPicker;

  /// v30 多币种:按币种过滤可选账户(记账币种优先联动,选 JPY → 只显示 JPY
  /// 账户)。null = 账本本位币(旧行为)。变更时列表自动重载。
  final String? filterCurrency;

  /// 钉住账户 id:编辑历史交易(含已隐藏账户 #240 E1)或从 #757 AI 任务中心
  /// 待确认草稿预选非日常账户(deposit/investment/loan 等)时无条件补回并钉入候选。
  final int? pinnedAccountId;

  /// Keep a preselected account visible in a narrow strip without changing
  /// the full picker order or moving chips on subsequent taps.
  final int? leadingAccountId;

  const AccountSelector({
    super.key,
    required this.selectedAccountId,
    required this.onAccountSelected,
    required this.ledgerId,
    this.filterCurrency,
    this.pinnedAccountId,
    this.leadingAccountId,
    this.expandedPicker = false,
  });

  @override
  ConsumerState<AccountSelector> createState() => _AccountSelectorState();
}

class _AccountSelectorState extends ConsumerState<AccountSelector> {
  static const _unsetSentinel = '__unset__';

  List<Account> _accounts = [];
  final Map<int, double> _balances = {};
  bool _isLoading = true;

  // 编辑或回填时仍可显示原账户，选中状态不影响完整列表的顺序。
  int? _initialSelectedAccountId;

  @override
  void initState() {
    super.initState();
    _initialSelectedAccountId = widget.selectedAccountId;
    _loadAccounts();
  }

  @override
  void didUpdateWidget(covariant AccountSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    final needsReload = oldWidget.filterCurrency != widget.filterCurrency ||
        oldWidget.ledgerId != widget.ledgerId ||
        oldWidget.pinnedAccountId != widget.pinnedAccountId ||
        (oldWidget.selectedAccountId != widget.selectedAccountId &&
            widget.selectedAccountId != null &&
            !_accounts.any((a) => a.id == widget.selectedAccountId));
    if (needsReload) {
      _loadAccounts();
    }
  }

  Future<Account?> _lookupPinnedAccount(
    BaseRepository repo,
    int id, {
    required bool isEditorInShared,
    required String? ledgerSyncId,
  }) async {
    if (isEditorInShared) {
      if (id >= 0) return null;
      if (repo is! LocalRepository ||
          ledgerSyncId == null ||
          ledgerSyncId.isEmpty) {
        return null;
      }
      return repo.db.findAccountBySyntheticId(id, ledgerSyncId: ledgerSyncId);
    }
    if (id < 0) return null;
    return repo.getAccount(id);
  }

  Future<void> _loadAccounts() async {
    try {
      final repo = ref.read(repositoryProvider);

      // 使用 provider 查询账本信息
      final ledger = await ref.read(ledgerByIdProvider(widget.ledgerId).future);
      if (ledger == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
        return;
      }

      // 获取所有账户（全 14 类统一开放，不再按 isTradableType 拦截）
      var allAccounts = await repo.getAllAccounts();

      // §7 共享账本 picker 过滤:Editor + 共享账本 → 只看 Owner mirror 账户;
      // 单人账本 / Owner 视角 → 排除 mirror 账户(只看自己 user-global)
      LedgerPickerContext? ctx;
      if (repo is LocalRepository) {
        ctx = await repo.db.loadLedgerPickerContext(widget.ledgerId);
        allAccounts = await repo.db.filterAccountsForLedger(allAccounts, ctx);
      }
      final isEditorInShared = ctx?.isEditorInShared ??
          (ledger.isShared && ledger.myRole != 'owner');
      final ledgerSyncId = ctx?.ledgerSyncId ?? ledger.syncId;

      // v30:过滤币种 = 显式传入(记账所选币种)?? 账本本位币(旧行为)
      final wanted = (widget.filterCurrency ?? ledger.currency).toUpperCase();
      var accounts =
          allAccounts.where((a) => a.currency.toUpperCase() == wanted).toList();

      // 无条件钉住:同时覆盖编辑历史交易(含已隐藏账户 #240 E1)、共享历史账单
      // 以及 #757 AI 任务中心待确认草稿预选的任意账户。
      // 严格隔离共享账本作用域：Editor 视角绝不钉回个人账户(id >= 0)或其他共享
      // 账本的 synthetic 账户；非 Editor 视角绝不钉回 synthetic 账户(id < 0)。
      // 仅对「已隐藏」或「匹配当前币种」的缺失账户补回,避免切换币种后把旧币种
      // 非隐藏账户误塞回新币种列表。
      final pinCandidates = <int>{
        if (widget.pinnedAccountId != null) widget.pinnedAccountId!,
        if (widget.selectedAccountId != null) widget.selectedAccountId!,
        if (_initialSelectedAccountId != null) _initialSelectedAccountId!,
      };
      for (final pinId in pinCandidates) {
        if (accounts.any((a) => a.id == pinId)) continue;
        final pinned = await _lookupPinnedAccount(
          repo,
          pinId,
          isEditorInShared: isEditorInShared,
          ledgerSyncId: ledgerSyncId,
        );
        if (pinned != null &&
            (pinned.hidden || pinned.currency.toUpperCase() == wanted)) {
          accounts = [...accounts, pinned];
        }
      }

      // 单次 SQL GROUP BY 批量算余额（零 N+1）；共享账本 synthetic 账户(id < 0)
      // 不查不展示余额，保护 Owner 资产隐私。
      final localIds =
          accounts.where((a) => a.id >= 0).map((a) => a.id).toList();
      final batchBalances = localIds.isEmpty
          ? const <int, double>{}
          : await repo.getAccountBalancesBatch(accountIds: localIds);

      if (mounted) {
        setState(() {
          _accounts = accounts;
          _balances
            ..clear()
            ..addAll(batchBalances);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildGroupedPicker(
    BuildContext context,
    List<AccountGroupView> groups, {
    required bool hideAmounts,
    required ValueChanged<String?> onSelected,
  }) {
    final l10n = AppLocalizations.of(context);
    return BeeAccountPicker(
      grid: useRecordingAccountGrid(context),
      accounts: recordingAccountChoices(
        context,
        groups,
        balances: _balances,
        hideAmounts: hideAmounts,
        collapseSecondary: true,
      ),
      currency: widget.filterCurrency ?? '',
      // All filtering and historical/AI draft pinning has already happened above.
      filterByCurrency: false,
      selected: widget.selectedAccountId?.toString(),
      searchLabel: l10n.commonSearch,
      emptyLabel: l10n.accountsEmptyMessage,
      unsetLabel: l10n.accountNone,
      onSelected: onSelected,
    );
  }

  Future<void> _openMoreAccountsSheet(List<AccountGroupView> groups) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final l10n = AppLocalizations.of(context);
    final hideAmounts = ref.read(hideAmountsProvider);
    final result = await showBeeSheet<String?>(
      context,
      title: l10n.accountSelectTitle,
      child: SizedBox(
        height: useRecordingAccountGrid(context)
            ? null
            : MediaQuery.sizeOf(context).height * .55,
        child: _buildGroupedPicker(
          context,
          groups,
          hideAmounts: hideAmounts,
          onSelected: (id) => Navigator.pop(context, id ?? _unsetSentinel),
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result == _unsetSentinel) {
      widget.onAccountSelected(null);
    } else {
      widget.onAccountSelected(int.parse(result));
    }
  }

  @override
  Widget build(BuildContext context) {
    // §7 共享账本:WS shared_resource_change 推送后 tick bump,触发 _loadAccounts
    // 重查 SharedLedgerAccounts。否则 A 在 web/mobile 改账户名,B 的 picker
    // 永远显示旧名,要重启 app。
    ref.listen<int>(sharedResourceRefreshProvider, (prev, next) {
      if (prev != next) _loadAccounts();
    });
    final hideAmounts = ref.watch(hideAmountsProvider);
    final layout = ref.watch(recordingAccountLayoutProvider);
    if (_isLoading) {
      final l10n = AppLocalizations.of(context);
      return BeeAccountStrip(
          items: const [],
          selected: null,
          loading: true,
          unsetLabel: l10n.accountNone,
          emptyLabel: l10n.accountsEmptyMessage,
          hiddenLabel: l10n.accountHiddenTag,
          onSelected: (_) {});
    }

    final groups = recordingAccountGroups(layout, _accounts);
    if (widget.expandedPicker) {
      return _buildGroupedPicker(
        context,
        groups,
        hideAmounts: hideAmounts,
        onSelected: (id) =>
            widget.onAccountSelected(id == null ? null : int.parse(id)),
      );
    }

    final l10n = AppLocalizations.of(context);
    final sortedAccounts = groups.expand((group) => group.accounts).toList();
    // 横滑条分层：
    // 1. 指定的首位账户，以及当前选中 / 初始预选 / 历史钉住的非日常账户
    // 2. 所有高频日常账户（daily + credit_card）按资产页顺序展示
    // 3. 其余未露出非日常账户折叠到末尾「更多账户 +N」胶囊
    final pinnedStripIds = <int>[
      if (widget.leadingAccountId != null) widget.leadingAccountId!,
      if (widget.selectedAccountId != null) widget.selectedAccountId!,
      if (_initialSelectedAccountId != null) _initialSelectedAccountId!,
      if (widget.pinnedAccountId != null) widget.pinnedAccountId!,
    ];
    final stripAccounts = <Account>[];
    final stripIdSet = <int>{};
    for (final pinId in pinnedStripIds) {
      if (stripIdSet.contains(pinId)) continue;
      final acc = sortedAccounts.where((a) => a.id == pinId).firstOrNull;
      if (acc != null &&
          (acc.id == widget.leadingAccountId ||
              !isPrimaryRecordingType(acc.type))) {
        stripAccounts.add(acc);
        stripIdSet.add(acc.id);
      }
    }
    for (final a in sortedAccounts) {
      if (isPrimaryRecordingType(a.type) && stripIdSet.add(a.id)) {
        stripAccounts.add(a);
      }
    }
    final foldedCount = sortedAccounts.length - stripAccounts.length;

    return BeeAccountStrip(
      items: stripAccounts
          .map((a) => BeeAccountStripItem(
              id: '${a.id}',
              label: a.name,
              hidden: a.hidden,
              icon: AccountTypeIcon.forAccount(a, size: 18)))
          .toList(),
      selected: widget.selectedAccountId?.toString(),
      unsetLabel: l10n.accountNone,
      emptyLabel: l10n.accountsEmptyMessage,
      hiddenLabel: l10n.accountHiddenTag,
      moreLabel:
          foldedCount > 0 ? l10n.accountMoreAccountsCount(foldedCount) : null,
      onMorePressed:
          foldedCount > 0 ? () => _openMoreAccountsSheet(groups) : null,
      onSelected: (id) =>
          widget.onAccountSelected(id == null ? null : int.parse(id)),
    );
  }
}
