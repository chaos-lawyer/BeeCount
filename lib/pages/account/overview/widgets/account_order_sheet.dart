import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/db.dart' as db;
import '../../../../l10n/app_localizations.dart';
import '../../../../providers/account_groups_provider.dart';
import '../../../../utils/account_type_utils.dart';
import 'account_group_views.dart';

/// Replace only the visible positions. Hidden accounts, other groups and
/// IDs not yet synced to this device keep their original positions.
List<String> _moveWithin(
    List<String> order, List<String> visible, int from, int to,
    {Iterable<String>? includingHidden}) {
  if (from == to || from + 1 == to) return order;
  final slots = {...order, ...?includingHidden, ...visible};
  final movable = visible.toSet();
  final moved = visible.removeAt(from);
  visible.insert(from < to ? to - 1 : to, moved);
  var i = 0;
  return [
    for (final id in slots) movable.contains(id) ? visible[i++] : id,
  ];
}

/// One draft for both tabs. Closing the sheet discards unsaved changes.
class AccountOrderSheet extends ConsumerStatefulWidget {
  const AccountOrderSheet({
    super.key,
    required this.layout,
    required this.profile,
    required this.byType,
  });

  final AccountGroupLayout layout;
  final String? profile;
  final Map<String, List<db.Account>> byType;

  @override
  ConsumerState<AccountOrderSheet> createState() => _AccountOrderSheetState();
}

class _AccountOrderSheetState extends ConsumerState<AccountOrderSheet> {
  late AccountGroupLayout _draft = widget.layout;
  bool _sortingGroups = true;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    final l = AppLocalizations.of(context);
    final current =
        latestAccountGroupLayout(ref, widget.layout, widget.profile);
    if (current == null) {
      setState(() => _error = l.accountGroupsStale);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(accountGroupsProvider.notifier).save(current.copyWith(
          groupOrder: _draft.groupOrder, accountOrder: _draft.accountOrder));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l.accountGroupsFailed;
        });
      }
    }
  }

  Widget _handle(int index) => ReorderableDragStartListener(
      index: index,
      child: Container(
          width: 44,
          height: 44,
          color: Colors.transparent,
          alignment: Alignment.center,
          child: Icon(Icons.drag_handle,
              size: 20, color: Theme.of(context).hintColor)));

  Widget _proxy(Widget child, int index, Animation<double> animation) =>
      Material(
          color: BeeCardTheme.of(context).overlay,
          borderRadius: BorderRadius.circular(12),
          elevation: 3,
          child: child);

  Widget _groupList(List<AccountGroupView> groups) => SliverReorderableList(
        key: const ValueKey('asset-sort-groups'),
        itemCount: groups.length,
        proxyDecorator: _proxy,
        itemBuilder: (context, index) {
          final group = groups[index];
          final count = group.accounts.where((a) => !a.hidden).length;
          return BeeMenuRow(
              key: ValueKey('asset-sort-group-${group.id}'),
              leading: accountGroupIcon(group.icon, group.builtIn),
              title: '${group.title(context)} ($count)',
              divider: index < groups.length - 1,
              trailing: groups.length > 1 ? _handle(index) : null);
        },
        onReorder: (from, to) {
          final order = _moveWithin(
              _draft.groupOrder, groups.map((g) => g.id).toList(), from, to);
          setState(() => _draft = _draft.copyWith(groupOrder: order));
        },
      );

  Iterable<Widget> _accountList(AccountGroupView group) sync* {
    final l = AppLocalizations.of(context);
    final visible = group.accounts.where((a) => !a.hidden);
    final accounts = visible.where(_hasId).toList();
    yield SliverToBoxAdapter(
        child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: BeeSectionLabel(group.title(context))));
    yield SliverReorderableList(
        key: ValueKey('asset-sort-accounts-${group.id}'),
        itemCount: accounts.length,
        proxyDecorator: _proxy,
        itemBuilder: (context, index) {
          final account = accounts[index];
          return BeeMenuRow(
              key: ValueKey('asset-sort-${account.id}'),
              leading: AccountTypeIcon.forAccount(account, size: 26),
              title: account.name,
              subtitle: [
                account.currency,
                if (account.excludeFromTotal) l.accountExcludedTag,
              ].join(' · '),
              divider: index < accounts.length - 1,
              trailing: accounts.length > 1 ? _handle(index) : null);
        },
        onReorder: (from, to) {
          final order = _moveWithin(_draft.accountOrder,
              accounts.map((a) => a.syncId!).toList(), from, to,
              includingHidden:
                  group.accounts.where(_hasId).map((a) => a.syncId!));
          setState(() => _draft = _draft.copyWith(accountOrder: order));
        });
    for (final account in visible.where((a) => !_hasId(a))) {
      yield SliverToBoxAdapter(
          child: BeeMenuRow(
              leading: AccountTypeIcon.forAccount(account, size: 26),
              title: account.name,
              subtitle: l.accountGroupsNoId));
    }
  }

  static bool _hasId(db.Account a) => a.syncId?.isNotEmpty == true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final groups = accountGroupViews(_draft, widget.byType, includeHidden: true)
      // Real groups can be positioned before their first account is assigned.
      // Never expose a fallback section that only contains hidden accounts.
      ..removeWhere(
          (g) => g.id == ungroupedId && g.accounts.every((a) => a.hidden));
    if (groups.isEmpty) return BeeStatus(label: l.widgetNoAccounts);
    final populated = groups.where((g) => g.accounts.any((a) => !a.hidden));
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BeeSegmented<bool>(
              dense: true,
              items: [
                BeeSegment(true, l.v4AssetsGroupOrder),
                BeeSegment(false, l.v4AssetsAccountOrder),
              ],
              value: _sortingGroups,
              onChanged: (value) => setState(() => _sortingGroups = value)),
          Padding(
              padding: const EdgeInsets.fromLTRB(3, 10, 3, 4),
              child: Text(l.v4AssetsOrderHint,
                  style: TextStyle(
                      fontSize: 12, color: Theme.of(context).hintColor))),
          Flexible(
              child: CustomScrollView(
                  key: ValueKey(_sortingGroups),
                  shrinkWrap: true,
                  slivers: [
                if (_sortingGroups)
                  _groupList(groups)
                else if (populated.isEmpty)
                  SliverToBoxAdapter(
                      child: BeeStatus(label: l.widgetNoAccounts))
                else
                  for (final group in populated) ..._accountList(group)
              ])),
          if (_error != null) BeeStatus(label: _error!, tone: BeeTone.error),
          const SizedBox(height: 12),
          BeeButton(
              label: l.commonSave,
              loading: _saving,
              onPressed: _draft.sameContent(widget.layout) ? null : _save),
        ]);
  }
}
