import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db.dart';
import '../../../providers/account_groups_provider.dart';
import '../../account/overview/widgets/account_group_views.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/account_type_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_utils.dart';

bool useRecordingAccountGrid(BuildContext context) =>
    !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

/// Read the same local layout as the asset list, including offline edits.
final recordingAccountLayoutProvider = Provider<AccountGroupLayout>((ref) =>
    ref.watch(accountGroupsProvider).asData?.value ??
    const AccountGroupLayout());

/// Candidates already respect the ledger, currency and any explicit history
/// pins. Keep the pinned rows visible without changing their asset positions.
List<AccountGroupView> recordingAccountGroups(
  AccountGroupLayout layout,
  Iterable<Account> accounts,
) {
  // A joined ledger's synthetic accounts belong to its owner. Do not apply
  // personal group memberships to a different owner's account dictionary.
  return accountGroupViews(
    accounts.any((a) => a.id < 0) ? const AccountGroupLayout() : layout,
    groupBy(accounts, (account) => account.type),
    includeHidden: true,
  );
}

List<BeeAccountChoice> recordingAccountChoices(
  BuildContext context,
  List<AccountGroupView> groups, {
  required Map<int, double> balances,
  required bool hideAmounts,
  bool collapseSecondary = false,
  bool transfer = false,
}) {
  final l10n = AppLocalizations.of(context);
  final grid = useRecordingAccountGrid(context);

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
  for (final group in groups) {
    final items = group.accounts;
    if (items.isEmpty) continue;
    final expanded = grid ||
        !collapseSecondary ||
        group.builtIn == null ||
        group.builtIn == AccountGroup.daily ||
        (group.builtIn == AccountGroup.liability &&
            items.any((a) => isPrimaryRecordingType(a.type)));
    final title = group.title(context);
    final color = group.color;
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
        groupId: group.widgetId,
        groupTitle: title,
        groupColor: color,
        groupInitiallyExpanded: expanded,
        groupCollapsedHint: expanded ? null : l10n.accountGroupCollapsedHint,
      ));
    }
  }
  return choices;
}
