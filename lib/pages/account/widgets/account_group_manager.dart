import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db.dart' as db;
import '../../../l10n/app_localizations.dart';
import '../../../providers.dart';
import '../../../providers/account_groups_provider.dart';
import '../../../utils/account_type_utils.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';
import '../overview/widgets/account_group_views.dart';
import 'account_icon_picker.dart';

/// Reassign only explicitly selected IDs. Unavailable accounts in other groups
/// survive edits, including accounts that haven't synced to this device yet.
AccountGroupLayout putAccountGroup(
    AccountGroupLayout layout, CustomAccountGroup updated) {
  final selected = updated.accountIds.toSet();
  final groups = [
    for (final group in layout.groups)
      if (group.id == updated.id)
        updated
      else
        group.copyWith(
            accountIds: group.accountIds
                .where((id) => !selected.contains(id))
                .toList()),
    if (!layout.groups.any((g) => g.id == updated.id)) updated,
  ];
  return layout.copyWith(groups: groups);
}

class AccountGroupManager extends ConsumerStatefulWidget {
  const AccountGroupManager({super.key});

  @override
  ConsumerState<AccountGroupManager> createState() =>
      _AccountGroupManagerState();
}

class _AccountGroupManagerState extends ConsumerState<AccountGroupManager> {
  bool busy = false;
  String? error;

  Future<void> _run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (_) {
      if (mounted) {
        setState(
            () => error = AppLocalizations.of(context).accountGroupsFailed);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pickDefault(
      AccountGroupLayout layout, AccountGroup group) async {
    final profile = ref.read(accountGroupSessionProvider)?.key;
    final key = defaultGroupKey(group);
    final chosen = await showAccountIconPicker(context,
        selected: layout.defaultIcons[key],
        automaticIcon: accountGroupIcon(null, group));
    if (!mounted ||
        chosen == null ||
        chosen == (layout.defaultIcons[key] ?? '')) {
      return;
    }
    final latest = latestAccountGroupLayout(ref, layout, profile);
    if (latest == null) {
      setState(() => error = AppLocalizations.of(context).accountGroupsStale);
      return;
    }
    final icons = {...layout.defaultIcons};
    if (chosen.isEmpty) {
      icons.remove(key);
    } else {
      icons[key] = chosen;
    }
    await _run(() async {
      await ref
          .read(accountGroupsProvider.notifier)
          .save(latest.copyWith(defaultIcons: icons));
    });
  }

  Future<void> _changeDefault(AccountGroupLayout layout,
      {AccountGroup? remove}) async {
    final l = AppLocalizations.of(context);
    final profile = ref.read(accountGroupSessionProvider)?.key;
    final removed = layout.removedDefaults.toList();
    if (remove != null) {
      final approved = await showBeeConfirm(context,
          title: l.accountGroupsRemoveDefault(
              getAccountGroupLabel(context, remove)),
          message: l.accountGroupsRemoveDefaultHint,
          confirmLabel: l.commonDelete,
          cancelLabel: l.commonCancel,
          danger: true);
      if (!mounted || !approved) return;
      removed.add(defaultGroupKey(remove));
    } else {
      final restore = await showBeeSheet<String>(context,
          title: l.accountGroupsRestoreDefaults,
          child: Builder(
              builder: (sheet) => SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    BeeSectionLabel(l.accountGroupsRestoreHint),
                    for (final group in AccountGroup.values)
                      if (removed.contains(defaultGroupKey(group)))
                        BeeMenuRow(
                          key: ValueKey(
                              'restore-default-${defaultGroupKey(group)}'),
                          leading: accountGroupIcon(
                              layout.defaultIcons[defaultGroupKey(group)],
                              group,
                              size: 26),
                          title: getAccountGroupLabel(sheet, group),
                          trailing: Text(l.accountRestore),
                          onTap: () =>
                              Navigator.pop(sheet, defaultGroupKey(group)),
                        ),
                  ]))));
      if (!mounted || restore == null) return;
      removed.remove(restore);
    }
    final latest = latestAccountGroupLayout(ref, layout, profile);
    if (latest == null) {
      setState(() => error = l.accountGroupsStale);
      return;
    }
    // Only the default assignment rule changes. Explicit memberships and
    // account IDs survive, as does the icon if the user restores the group.
    await _run(() => ref.read(accountGroupsProvider.notifier).save(
        latest.copyWith(
            removedDefaults: removed,
            groupOrder: latest.groupOrder
                .where((id) => !removed.contains(id))
                .toList())));
  }

  void _edit(AccountGroupLayout layout, [CustomAccountGroup? group]) {
    setState(() => error = null);
    final profile = ref.read(accountGroupSessionProvider)?.key;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            _GroupEditor(layout: layout, group: group, profile: profile)));
  }

  Future<void> _resolve(bool local) async {
    final l = AppLocalizations.of(context);
    final profile = ref.read(accountGroupSessionProvider)?.key;
    final before = ref.read(accountGroupsProvider).asData?.value;
    if (before == null) return;
    final approved = await showBeeConfirm(context,
        title: local ? l.accountGroupsUseLocal : l.accountGroupsUseCloud,
        message: l.accountGroupsConflict,
        confirmLabel: l.commonConfirm,
        cancelLabel: l.commonCancel);
    if (!mounted || !approved || !ref.read(accountGroupsConflictProvider)) {
      return;
    }
    if (profile != ref.read(accountGroupSessionProvider)?.key ||
        !identical(before, ref.read(accountGroupsProvider).asData?.value)) {
      setState(() => error = l.accountGroupsStale);
      return;
    }
    await _run(() async {
      await ref
          .read(accountGroupsProvider.notifier)
          .resolveConflict(useLocal: local);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = ref.watch(accountGroupsProvider);
    final conflict = ref.watch(accountGroupsConflictProvider);
    final pending = ref.watch(accountGroupsPendingProvider);
    final names = {
      for (final a in ref.watch(allAccountsStreamProvider).valueOrNull ??
          const <db.Account>[])
        if (!a.hidden && a.syncId != null) a.syncId!: a.name,
    };
    final layout = state.asData?.value;
    final defaults = AccountGroup.values
        .where((g) =>
            !(layout?.removedDefaults.contains(defaultGroupKey(g)) ?? false))
        .toList();
    final locked = conflict || busy || state.hasError || state.isLoading;
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(title: l.accountGroupsTitle, leading: const BackButton()),
      Expanded(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(17, 4, 17, 36),
              children: [
            if (error != null) BeeStatus(label: error!, tone: BeeTone.error),
            if (state.hasError)
              BeeStatus(
                  label: l.accountGroupsFailed,
                  tone: BeeTone.error,
                  action: BeeButton(
                      label: l.helpCenterRetry,
                      onPressed: () => ref.invalidate(accountGroupsProvider)))
            else if (layout == null)
              const Center(child: CircularProgressIndicator()),
            if (conflict)
              BeeSurface(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    BeeStatus(
                        label: l.accountGroupsConflict, tone: BeeTone.warning),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      BeeButton(
                          label: l.accountGroupsUseLocal,
                          onPressed: busy ? null : () => _resolve(true)),
                      BeeButton(
                          key: const ValueKey('account-groups-use-cloud'),
                          label: l.accountGroupsUseCloud,
                          kind: BeeButtonKind.secondary,
                          onPressed: busy ? null : () => _resolve(false)),
                    ]),
                  ]))
            else if (pending)
              BeeStatus(label: l.accountGroupsPending),
            if (layout != null) ...[
              BeeSection(
                  title: l.accountGroupsCustom,
                  child: BeeSurface(
                      padding: EdgeInsets.zero,
                      child: Column(children: [
                        for (final group in layout.groups)
                          BeeMenuRow(
                            key: ValueKey('manage-group-${group.id}'),
                            title: group.name,
                            leading:
                                accountGroupIcon(group.icon, null, size: 26),
                            subtitle: _members(group, names),
                            divider: true,
                            onTap: locked ? null : () => _edit(layout, group),
                          ),
                        BeeMenuRow(
                          key: const ValueKey('create-account-group'),
                          title: layout.groups.length >= 100
                              ? l.accountGroupsLimit
                              : l.accountGroupsNew,
                          leading: const BeeLineIcon('Plus'),
                          onTap: locked || layout.groups.length >= 100
                              ? null
                              : () => _edit(layout),
                        ),
                      ]))),
              BeeSection(
                  title: l.accountGroupsDefault,
                  child: BeeSurface(
                      padding: EdgeInsets.zero,
                      child: Column(children: [
                        for (final group in defaults)
                          BeeMenuRow(
                            key: ValueKey('default-group-${group.name}'),
                            title: getAccountGroupLabel(context, group),
                            divider: group != defaults.last ||
                                layout.removedDefaults.isNotEmpty,
                            leading: accountGroupIcon(
                                layout.defaultIcons[defaultGroupKey(group)],
                                group,
                                size: 26),
                            trailing: BeeIconButton(
                                key: ValueKey(
                                    'remove-default-${defaultGroupKey(group)}'),
                                label: l.accountGroupsRemove,
                                icon: const BeeLineIcon('Trash2', size: 18),
                                onPressed: locked
                                    ? null
                                    : () =>
                                        _changeDefault(layout, remove: group)),
                            onTap: locked
                                ? null
                                : () => _pickDefault(layout, group),
                          ),
                        if (layout.removedDefaults.isNotEmpty)
                          BeeMenuRow(
                            key: const ValueKey('restore-defaults'),
                            title: l.accountGroupsRestoreDefaults,
                            leading:
                                const Icon(Icons.restore_rounded, size: 20),
                            onTap: locked ? null : () => _changeDefault(layout),
                          ),
                      ]))),
              const SizedBox(height: 8),
              BeeSectionLabel(l.accountGroupsDefaultHint),
            ],
          ])),
    ]));
  }

  String? _members(CustomAccountGroup group, Map<String, String> names) {
    final visible =
        group.accountIds.map((id) => names[id]).whereType<String>().toList();
    if (visible.isEmpty) return null;
    return [
      ...visible.take(3),
      if (visible.length > 3) '+${visible.length - 3}'
    ].join(' · ');
  }
}

class _GroupEditor extends ConsumerStatefulWidget {
  const _GroupEditor({required this.layout, this.group, required this.profile});
  final String? profile;
  final AccountGroupLayout layout;
  final CustomAccountGroup? group;

  @override
  ConsumerState<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends ConsumerState<_GroupEditor> {
  late final name = TextEditingController(text: widget.group?.name);
  late final selected = {...?widget.group?.accountIds};
  late String? icon = widget.group?.icon;
  bool busy = false;
  String? error;
  String? nameError;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    final next = await showAccountIconPicker(context,
        selected: icon, automaticIcon: accountGroupIcon(null, null));
    if (mounted && next != null) {
      setState(() => icon = next.isEmpty ? null : next);
    }
  }

  Future<void> _save({bool delete = false}) async {
    if (busy) return;
    final l = AppLocalizations.of(context);
    final layout = widget.layout;
    final label = name.text.trim();
    final current = widget.group;
    if (delete) {
      if (current == null) return;
      final approved = await showBeeConfirm(context,
          title: l.accountGroupsRemove,
          message: l.accountGroupsRemoveHint,
          confirmLabel: l.commonDelete,
          cancelLabel: l.commonCancel,
          danger: true);
      if (!mounted || !approved) return;
    } else {
      if (label.isEmpty || label.runes.length > 32) {
        setState(() => nameError = l.accountGroupsInvalid);
        return;
      }
      final normalized = label.toLowerCase();
      final reserved = normalized == l.accountGroupsUngrouped.toLowerCase() ||
          AccountGroup.values.any((g) =>
              getAccountGroupLabel(context, g).toLowerCase() == normalized);
      // Older custom group names may overlap localized default names. Keep
      // membership and icon editing available until the name changes.
      if (current?.name.toLowerCase() != normalized &&
          (reserved ||
              layout.groups.any((g) => g.name.toLowerCase() == normalized))) {
        setState(() => nameError = l.accountGroupsDuplicate);
        return;
      }
    }
    final latest = latestAccountGroupLayout(ref, layout, widget.profile);
    if (latest == null) {
      setState(() => error = l.accountGroupsStale);
      return;
    }
    final updated = delete
        ? latest.copyWith(
            groupOrder:
                latest.groupOrder.where((id) => id != current!.id).toList(),
            groups: layout.groups.where((g) => g.id != current!.id).toList())
        : putAccountGroup(
            latest,
            CustomAccountGroup(
                id: current?.id ?? const Uuid().v4(),
                name: label,
                icon: icon,
                accountIds: selected.toList()));
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(accountGroupsProvider.notifier).save(updated);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = l.accountGroupsFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accounts = ref.watch(allAccountsStreamProvider);
    final stale = ref.watch(accountGroupsConflictProvider) ||
        ref.watch(accountGroupSessionProvider)?.key != widget.profile;
    final assigned = {
      for (final group in widget.layout.groups)
        for (final id in group.accountIds) id: group.name,
    };
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
        leading: const BackButton(),
        title: widget.group == null ? l.accountGroupsNew : l.accountGroupsEdit,
        actions: [
          if (widget.group != null)
            BeeIconButton(
                label: l.accountGroupsRemove,
                icon: const BeeLineIcon('Trash2'),
                danger: true,
                onPressed: busy || stale ? null : () => _save(delete: true)),
          BeeButton(
              label: l.commonSave,
              loading: busy,
              onPressed: stale ? null : _save),
        ],
      ),
      Expanded(
          child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(17, 8, 17, 36),
        children: [
          if (stale || error != null)
            BeeStatus(
                label: stale ? l.accountGroupsStale : error!,
                tone: BeeTone.error),
          BeeSurface(
              child: Column(children: [
            BeeField(
                key: const ValueKey('account-group-name'),
                label: l.accountGroupsName,
                controller: name,
                error: nameError,
                enabled: !busy,
                maxLength: 32,
                onChanged: (_) {
                  if (nameError != null) setState(() => nameError = null);
                }),
            BeeMenuRow(
                title: l.accountGroupsIcon,
                leading: accountGroupIcon(icon, null, size: 28),
                onTap: busy ? null : _pick),
          ])),
          BeeSection(
              title: '${l.accountGroupsMembers} (${selected.length})',
              child: BeeSectionLabel(l.accountGroupsHint)),
          const SizedBox(height: 10),
          accounts.when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => BeeStatus(
                label: l.commonError,
                tone: BeeTone.error,
                action: BeeButton(
                    label: l.helpCenterRetry,
                    onPressed: () =>
                        ref.invalidate(allAccountsStreamProvider))),
            data: (items) => BeeSurface(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  if (items.isEmpty)
                    Padding(
                        padding: const EdgeInsets.all(16),
                        child: BeeStatus(label: l.widgetNoAccounts)),
                  for (final account in items)
                    _accountRow(context, account, assigned[account.syncId]),
                ])),
          ),
        ],
      )),
    ]));
  }

  Widget _accountRow(
      BuildContext context, db.Account account, String? assigned) {
    final l = AppLocalizations.of(context);
    final id = account.syncId;
    final checked = selected.contains(id);
    final enabled = !busy && id != null && id.isNotEmpty;
    void toggle() {
      if (id == null || !enabled) return;
      setState(() {
        if (checked) {
          selected.remove(id);
        } else {
          selected.add(id);
        }
      });
    }

    return MergeSemantics(
        child: BeeMenuRow(
      key: ValueKey('assign-account-${account.id}'),
      title: account.name,
      subtitle: [
        getAccountTypeLabel(context, account.type),
        account.currency,
        if (id == null || id.isEmpty)
          l.accountGroupsNoId
        else
          assigned ??
              (widget.layout.removedDefaults
                      .contains(defaultGroupKey(getAccountGroup(account.type)))
                  ? l.accountGroupsUngrouped
                  : getAccountGroupLabel(
                      context, getAccountGroup(account.type))),
        if (account.hidden) l.accountHiddenTag,
      ].join(' · '),
      leading: AccountTypeIcon.forAccount(account, size: 26),
      selected: checked,
      trailing:
          Checkbox(value: checked, onChanged: enabled ? (_) => toggle() : null),
      onTap: enabled ? toggle : null,
    ));
  }
}
