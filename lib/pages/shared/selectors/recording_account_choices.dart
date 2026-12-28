import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../data/db.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/account_type_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_utils.dart';

bool useRecordingAccountGrid(BuildContext context) =>
    !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

/// 调用方负责权限、币种、历史账户回填及余额批量查询。这里只处理展示，
/// 按固定分组顺序排列，各组内保留原有顺序。
List<BeeAccountChoice> recordingAccountChoices(
  BuildContext context,
  List<Account> accounts, {
  required Map<int, double> balances,
  required bool hideAmounts,
  bool collapseSecondary = false,
  bool transfer = false,
}) {
  final l10n = AppLocalizations.of(context);
  final grid = useRecordingAccountGrid(context);
  final byGroup = groupBy(accounts, (a) => getAccountGroup(a.type));

  String balanceText(Account account) {
    if (account.id < 0) return '';
    if (hideAmounts) return '••••';
    final balance = balances[account.id];
    if (balance == null) return '';
    if (grid) return formatBalanceFull(balance, account.currency);
    final sign = balance < 0 ? '-' : '';
    return '$sign${getCurrencySymbol(account.currency)}${balance.abs().toStringAsFixed(2)}';
  }

  final choices = <BeeAccountChoice>[];
  for (final group in AccountGroup.values) {
    final items = byGroup[group];
    if (items == null) continue;
    final expanded = grid ||
        !collapseSecondary ||
        group == AccountGroup.daily ||
        (group == AccountGroup.liability &&
            items.any((a) => isPrimaryRecordingType(a.type)));
    final title = getAccountGroupLabel(context, group);
    final color = getAccountGroupColor(group);
    for (final account in items) {
      final status = [
        if (account.hidden) l10n.accountHiddenTag,
        if (account.excludeFromTotal) l10n.accountExcludedTag,
        if (account.id < 0) l10n.accountSharedBalanceHidden,
      ].join(' · ');
      choices.add(BeeAccountChoice(
        id: '${account.id}',
        name: account.name,
        currency: account.currency,
        balance: balanceText(account),
        detail: [
          if (!transfer || grid || !account.hidden)
            getAccountTypeLabel(context, account.type),
          if (status.isNotEmpty) status,
        ].join(' · '),
        status: status.isEmpty ? null : status,
        icon: AccountTypeIcon.forAccount(account, size: grid ? 30 : 24),
        groupId: group.name,
        groupTitle: title,
        groupColor: color,
        groupInitiallyExpanded: expanded,
        groupCollapsedHint: expanded ? null : l10n.accountGroupCollapsedHint,
      ));
    }
  }
  return choices;
}
