import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';

import '../../../../data/db.dart' as db;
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

/// A custom group only changes presentation. Membership follows sync IDs
/// while ordering and asset/liability filters continue to use account types.
class AccountGroupView {
  AccountGroupView({this.custom, this.builtIn, this.icon});
  final CustomAccountGroup? custom;
  final AccountGroup? builtIn;
  final String? icon;
  final accounts = <db.Account>[];
  String get id => custom?.id ?? builtIn!.name;
  Color get color => builtIn != null
      ? getAccountGroupColor(builtIn!)
      : HSLColor.fromAHSL(1, (id.hashCode % 360).toDouble(), .6, .48).toColor();
  String title(BuildContext context) =>
      custom?.name ?? getAccountGroupLabel(context, builtIn!);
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
      group: AccountGroupView(
          builtIn: group, icon: layout.defaultIcons[defaultGroupKey(group)]),
  };
  for (final type in {...accountTypeOrder, ...byType.keys}) {
    if ((filter == 'assets' && isLiabilityType(type)) ||
        (filter == 'liabilities' && isAssetType(type))) {
      continue;
    }
    for (final account in byType[type] ?? const <db.Account>[]) {
      if (account.hidden && !includeHidden) continue;
      final target =
          byAccount[account.syncId] ?? defaults[getAccountGroup(type)]!;
      target.accounts.add(account);
    }
  }
  return [...custom, ...defaults.values];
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
