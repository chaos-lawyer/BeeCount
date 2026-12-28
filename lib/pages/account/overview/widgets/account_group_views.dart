import 'package:beecount_ui/beecount_ui.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

import '../../../../data/db.dart' as db;
import '../../../../l10n/app_localizations.dart';
import '../../../../providers/account_groups_provider.dart';
import '../../../../services/currency/rate_math.dart';
import '../../../../utils/account_type_utils.dart';

String defaultGroupKey(AccountGroup group) =>
    group == AccountGroup.fixedReceivable ? 'fixed_receivable' : group.name;

Widget accountGroupIcon(String? icon, AccountGroup? group, {double size = 22}) {
  if (icon != null && icon.isNotEmpty) {
    return AccountTypeIcon(type: 'other', brandIcon: icon, size: size);
  }
  if (group == null) return BeeLineIcon('Layers', size: size);
  return Center(
    child: Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
          shape: BoxShape.circle, color: getAccountGroupColor(group)),
    ),
  );
}

// The @ prefix cannot occur in a custom group ID (including legacy "ungrouped").
const ungroupedId = '@ungrouped';

/// A group only changes presentation. If neither a custom group nor a
/// built-in group applies, its accounts share the virtual ungrouped section.
class AccountGroupView {
  AccountGroupView({this.custom, this.builtIn, this.icon});
  final CustomAccountGroup? custom;
  final AccountGroup? builtIn;
  final String? icon;
  final accounts = <db.Account>[];
  String get id =>
      custom?.id ?? (builtIn == null ? ungroupedId : defaultGroupKey(builtIn!));

  // Keep the original widget keys (fixedReceivable) separate from sync IDs.
  String get widgetId => builtIn?.name ?? id;
  Color get color => builtIn != null
      ? getAccountGroupColor(builtIn!)
      : HSLColor.fromAHSL(1, (id.hashCode % 360).toDouble(), .6, .48).toColor();
  String title(BuildContext context) =>
      custom?.name ??
      (builtIn == null
          ? AppLocalizations.of(context).accountGroupsUngrouped
          : getAccountGroupLabel(context, builtIn!));
}

List<AccountGroupView> accountGroupViews(
  AccountGroupLayout layout,
  Map<String, List<db.Account>> byType, {
  String filter = 'all',
  bool includeHidden = false,
}) {
  final custom = [
    for (final group in layout.groups)
      AccountGroupView(custom: group, icon: group.icon),
  ];
  final byAccount = {
    for (final view in custom)
      for (final id in view.custom!.accountIds) id: view,
  };
  final defaults = {
    for (final group in AccountGroup.values)
      if (!layout.removedDefaults.contains(defaultGroupKey(group)))
        group: AccountGroupView(
            builtIn: group, icon: layout.defaultIcons[defaultGroupKey(group)]),
  };
  final ungrouped = AccountGroupView();
  for (final type in {...accountTypeOrder, ...byType.keys}) {
    if ((filter == 'assets' && isLiabilityType(type)) ||
        (filter == 'liabilities' && isAssetType(type))) {
      continue;
    }
    for (final account in byType[type] ?? const <db.Account>[]) {
      if (account.hidden && !includeHidden) continue;
      final target = byAccount[account.syncId] ??
          defaults[getAccountGroup(type)] ??
          ungrouped;
      target.accounts.add(account);
    }
  }
  final groups = {
    for (final view in [...custom, ...defaults.values]) view.id: view,
    if (ungrouped.accounts.isNotEmpty) ungrouped.id: ungrouped,
  };
  if (layout.accountOrder.isNotEmpty) {
    final rank = layout.accountOrder.asMap().map((i, id) => MapEntry(id, i));
    int index(db.Account account) => rank[account.syncId] ?? rank.length;
    for (final group in groups.values) {
      // Stable sort keeps the previous type and sortOrder fallback for all
      // unranked accounts, including ones created on other devices.
      mergeSort(group.accounts,
          compare: (a, b) => index(a).compareTo(index(b)));
    }
  }
  return [
    for (final id in layout.groupOrder)
      if (groups.remove(id) case final view?) view,
    ...groups.values,
  ];
}

typedef AccountGroupAmount = ({
  AccountGroupView group,
  String type,
  double totalBalance
});

/// The composition chart counts hidden balances, excludes opt-outs and negative
/// positions, and keeps the original type count within each presentation group.
List<AccountGroupAmount> accountGroupComposition(
  AccountGroupLayout layout,
  Map<String, List<db.Account>> byType,
  Map<int, ({double balance, double expense, double income})> stats, {
  required String? base,
  required Map<String, EffectiveRate> rates,
}) {
  final items = <AccountGroupAmount>[];
  for (final group in accountGroupViews(layout, byType, includeHidden: true)) {
    final byCurrency = <String, Map<String, double>>{};
    for (final account in group.accounts) {
      if (account.excludeFromTotal) continue;
      final balance = stats[account.id]?.balance ?? account.initialBalance;
      final type = positiveAssetCompositionType(account.type, balance);
      if (type == null) continue;
      final amounts = byCurrency.putIfAbsent(type, () => {});
      amounts.update(account.currency.toUpperCase(), (v) => v + balance,
          ifAbsent: () => balance);
    }
    for (final e in byCurrency.entries) {
      final value = base == null
          ? e.value.values.reduce((a, b) => a + b)
          : convertAmountsToBase(amounts: e.value, rates: rates, base: base)
              .total;
      if (value > 0) {
        items.add((group: group, type: e.key, totalBalance: value));
      }
    }
  }
  return items;
}
