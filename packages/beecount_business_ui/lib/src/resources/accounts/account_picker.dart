import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';

class BeeAccountChoice {
  const BeeAccountChoice(
      {required this.id,
      required this.name,
      required this.currency,
      this.balance = '',
      this.detail,
      this.status,
      this.icon,
      this.groupId,
      this.groupTitle,
      this.groupColor,
      this.groupInitiallyExpanded = true,
      this.groupCollapsedHint});
  final String id, name, currency, balance;
  final String? detail;

  /// Important flags to keep visible when the grid omits the full detail.
  final String? status;
  final Widget? icon;
  final String? groupId;
  final String? groupTitle;
  final Color? groupColor;
  final bool groupInitiallyExpanded;
  final String? groupCollapsedHint;
}

/// The host supplies permission-filtered resources and balances. No requests here.
class BeeAccountPicker extends StatefulWidget {
  const BeeAccountPicker(
      {super.key,
      required this.accounts,
      required this.currency,
      required this.selected,
      required this.searchLabel,
      required this.emptyLabel,
      required this.unsetLabel,
      required this.onSelected,
      this.filterByCurrency = true,
      this.grid = false,
      this.allowUnset = true});
  final List<BeeAccountChoice> accounts;
  final bool filterByCurrency, allowUnset;

  /// Show all groups as tiles, including groups collapsed in the list layout.
  final bool grid;
  final String currency, searchLabel, emptyLabel, unsetLabel;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  State<BeeAccountPicker> createState() => _BeeAccountPickerState();
}

class _AccountPickerGroup {
  _AccountPickerGroup({
    required this.id,
    required this.title,
    required this.color,
    required this.initiallyExpanded,
    required this.collapsedHint,
  });

  final String id;
  final String title;
  final Color? color;
  bool initiallyExpanded;
  String? collapsedHint;
  final List<BeeAccountChoice> items = [];
}

class _BeeAccountPickerState extends State<BeeAccountPicker> {
  String _query = '';
  double? _searchHeight;

  void _search(String value) {
    // Keep the search field in place while the filtered grid changes height.
    if (widget.grid && _query.isEmpty) _searchHeight = context.size?.height;
    setState(() => _query = value);
  }

  final Map<String, bool> _expanded = {};

  bool get _hasGroups => widget.accounts.any((a) => a.groupId != null);

  @override
  Widget build(BuildContext context) {
    if (!widget.grid && !_hasGroups) {
      return BeeChoicePicker<String?>(
          items: [
            if (widget.allowUnset)
              BeeChoice<String?>(value: null, title: widget.unsetLabel),
            ...widget.accounts
                .where((a) =>
                    !widget.filterByCurrency || a.currency == widget.currency)
                .map((a) => BeeChoice<String?>(
                    value: a.id,
                    title: a.name,
                    subtitle: [
                      a.currency,
                      if (a.balance.isNotEmpty) a.balance,
                      if (a.detail != null) a.detail!
                    ].join(' · '),
                    leading: a.icon ?? const BeeLineIcon('Wallet'),
                    searchText: a.currency))
          ],
          selected: widget.selected,
          searchLabel: widget.searchLabel,
          emptyLabel: widget.emptyLabel,
          onSelected: widget.onSelected);
    }

    final trimmed = _query.trim().toLowerCase();
    final isSearching = trimmed.isNotEmpty;
    final filtered = widget.accounts.where((a) {
      if (widget.filterByCurrency && a.currency != widget.currency) {
        return false;
      }
      if (!isSearching) return true;
      final haystack =
          '${a.name} ${a.currency} ${a.detail ?? ''} ${a.groupTitle ?? ''}'
              .toLowerCase();
      return haystack.contains(trimmed);
    });

    final groupsById = <String, _AccountPickerGroup>{};
    for (final a in filtered) {
      final gid = a.groupId ?? '';
      final group = groupsById.putIfAbsent(
        gid,
        () => _AccountPickerGroup(
          id: gid,
          title: a.groupTitle ?? gid,
          color: a.groupColor,
          initiallyExpanded: a.groupInitiallyExpanded,
          collapsedHint: a.groupCollapsedHint,
        ),
      );
      if (a.groupInitiallyExpanded) group.initiallyExpanded = true;
      group.collapsedHint ??= a.groupCollapsedHint;
      group.items.add(a);
    }
    final groups = groupsById.values.toList();
    final showUnset = widget.allowUnset &&
        (!isSearching || widget.unsetLabel.toLowerCase().contains(trimmed));
    final isEmpty = groups.isEmpty && !showUnset;

    final picker = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BeeSearchField(
          hint: widget.searchLabel,
          onChanged: _search,
        ),
        const SizedBox(height: 8),
        Flexible(
          child: isEmpty
              ? BeeEmptyState(title: widget.emptyLabel)
              : widget.grid
                  ? _buildGrid(context, groups, showUnset)
                  : ListView(
                      primary: false,
                      shrinkWrap: true,
                      children: [
                        if (showUnset)
                          BeeMenuRow(
                            title: widget.unsetLabel,
                            selected: widget.selected == null,
                            onTap: () => widget.onSelected(null),
                            divider: true,
                          ),
                        for (final group in groups)
                          ..._buildGroupSection(context, group,
                              isSearching: isSearching),
                      ],
                    ),
        ),
      ],
    );
    if (!widget.grid) return picker;
    return SizedBox(height: isSearching ? _searchHeight : null, child: picker);
  }

  Widget _buildGrid(
      BuildContext context, List<_AccountPickerGroup> groups, bool showUnset) {
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final divider = BeeCardTheme.of(context).soft;
    final mixedCurrencies = !widget.filterByCurrency &&
        widget.accounts.map((a) => a.currency).toSet().length > 1;
    return LayoutBuilder(builder: (context, constraints) {
      // Five columns at 360 dp, with room for five Chinese characters per name.
      final width = constraints.maxWidth;
      final columns = (width / (64 * scale)).floor().clamp(1, 5);
      final tileWidth = width / columns;
      return ListView.separated(
        primary: false,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: groups.length + (showUnset ? 1 : 0),
        separatorBuilder: (_, __) => ColoredBox(
          color: divider,
          child: const SizedBox(height: 4),
        ),
        itemBuilder: (context, index) {
          if (showUnset && index == 0) {
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox(
                width: tileWidth,
                child: _AccountTile(
                  key: const ValueKey('account-grid-unset'),
                  name: widget.unsetLabel,
                  selected: widget.selected == null,
                  onTap: () => widget.onSelected(null),
                ),
              ),
            );
          }
          final group = groups[index - (showUnset ? 1 : 0)];
          return Wrap(
            key: ValueKey('account-grid-group-${group.id}'),
            children: [
              for (final account in group.items)
                SizedBox(
                  width: tileWidth,
                  child: _AccountTile(
                    key: ValueKey('account-grid-item-${account.id}'),
                    account: account,
                    showCurrency: mixedCurrencies,
                    name: account.name,
                    selected: account.id == widget.selected,
                    onTap: () => widget.onSelected(account.id),
                  ),
                ),
            ],
          );
        },
      );
    });
  }

  List<Widget> _buildGroupSection(
    BuildContext context,
    _AccountPickerGroup group, {
    required bool isSearching,
  }) {
    final containsSelected = widget.selected != null &&
        group.items.any((a) => a.id == widget.selected);
    final defaultOpen = group.initiallyExpanded || containsSelected;
    final isOpen = isSearching || (_expanded[group.id] ?? defaultOpen);

    return [
      if (group.title.isNotEmpty)
        _AccountPickerGroupHeader(
          key: ValueKey('account-picker-group-${group.id}'),
          title: group.title,
          count: group.items.length,
          color: group.color,
          expanded: isOpen,
          collapsedHint: isOpen ? null : group.collapsedHint,
          onTap: isSearching
              ? null
              : () => setState(() => _expanded[group.id] = !isOpen),
        ),
      if (isOpen || group.title.isEmpty)
        for (final a in group.items) _buildAccountRow(context, a),
    ];
  }

  Widget _buildAccountRow(BuildContext context, BeeAccountChoice a) {
    final isSelected = a.id == widget.selected;
    final subtitleParts = <String>[
      a.currency,
      if (a.detail != null && a.detail!.isNotEmpty) a.detail!,
    ];
    final scheme = Theme.of(context).colorScheme;
    final isNegative = a.balance.startsWith('-') || a.balance.startsWith('−');
    return BeeMenuRow(
      title: a.name,
      subtitle: subtitleParts.join(' · '),
      leading: a.icon ?? const BeeLineIcon('Wallet'),
      selected: isSelected,
      divider: true,
      trailing: a.balance.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(
                    a.balance,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isNegative
                          ? scheme.error
                          : scheme.onSurface.withValues(alpha: .85),
                    ),
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(width: 6),
                  const BeeLineIcon('Check', size: 18),
                ],
              ],
            ),
      onTap: () => widget.onSelected(a.id),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required super.key,
    required this.name,
    required this.selected,
    required this.onTap,
    this.account,
    this.showCurrency = false,
  });

  final String name;
  final BeeAccountChoice? account;
  final bool showCurrency;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final balance = account?.balance ?? '';
    final status = [
      if (showCurrency && account != null) account!.currency,
      if (account?.status != null) account!.status!,
    ].join(' · ');
    final label = [
      name,
      if (account != null) account!.currency,
      if (balance.isNotEmpty) balance,
      if (account?.detail != null) account!.detail!,
    ].join(' · ');
    final secondary = TextStyle(
      fontSize: 11,
      color: scheme.onSurface.withValues(alpha: .62),
      fontWeight: FontWeight.w400,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    account?.icon ??
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: scheme.outline,
                          foregroundColor: scheme.surface,
                          child: const Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 18),
                        ),
                    if (selected)
                      PositionedDirectional(
                        end: -5,
                        bottom: -2,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: scheme.primary,
                            border:
                                Border.all(color: scheme.surface, width: 1.5),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(Icons.check_rounded,
                                size: 12, color: scheme.onPrimary),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  name,
                  maxLines: account == null ? 2 : 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
                ),
                if (balance.isNotEmpty)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(balance, maxLines: 1, style: secondary),
                  ),
                if (status.isNotEmpty)
                  Text(
                    status,
                    textAlign: TextAlign.center,
                    style: secondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountPickerGroupHeader extends StatelessWidget {
  const _AccountPickerGroupHeader({
    super.key,
    required this.title,
    required this.count,
    required this.color,
    required this.expanded,
    required this.collapsedHint,
    required this.onTap,
  });

  final String title;
  final int count;
  final Color? color;
  final bool expanded;
  final String? collapsedHint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cards = BeeCardTheme.of(context);
    return Semantics(
      button: onTap != null,
      expanded: expanded,
      label: '$title ($count)',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (color != null) ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: Text(
                        '$title ($count)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface.withValues(alpha: .72),
                        ),
                      ),
                    ),
                    if (collapsedHint != null && collapsedHint!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: cards.soft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          collapsedHint!,
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                expanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 18,
                color: Theme.of(context).hintColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
