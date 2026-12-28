import 'overview/widgets/account_sections.dart';
import 'overview/widgets/account_order_sheet.dart';
import 'overview/widgets/account_group_views.dart';
import 'widgets/account_group_manager.dart';
import '../../providers/account_groups_provider.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import '../../utils/format_money.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:collection/collection.dart';

import '../../providers.dart';
import '../../services/billing/post_processor.dart';
import '../../services/currency/rate_math.dart';
import '../../data/db.dart' as db;
import '../../l10n/app_localizations.dart';
import '../../styles/tokens.dart';
import '../../utils/ui_scale_extensions.dart';
import '../../utils/account_type_utils.dart';
import '../../utils/credit_card_statement.dart';
import '../../utils/currencies.dart';
import '../../utils/net_worth_trend_utils.dart';
import '../currency/exchange_rate_page.dart';
import 'account_edit_page.dart';
import 'account_detail_page.dart';
import 'net_worth_trend_page.dart';

part 'overview/bindings/account_overview.dart';
part 'overview/bindings/assets_card_actions.dart';

class AccountsPage extends ConsumerStatefulWidget {
  final bool asTab;
  const AccountsPage({super.key, this.asTab = false});

  @override
  ConsumerState<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends ConsumerState<AccountsPage>
    with _AccountsOverviewBindings {
  @override
  void initState() {
    super.initState();
    // 进页静默刷新汇率:内部自带多币种总闸(D6)+ 24h 节流,单币种零请求。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshExchangeRatesFromUi(ref);
    });
  }

  @override
  void dispose() {
    _assetListController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: widget.asTab ? l.tabAssets : l.accountsTitle,
          leading: widget.asTab ? null : const BackButton(),
          actions: [
            DecoratedBox(
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: .12)),
                child: BeeIconButton(
                    label: l.accountAddTooltip,
                    icon: const BeeLineIcon('Plus'),
                    onPressed: () => _addAccount(
                        context, ref, ref.read(currentLedgerIdProvider)))),
            BeeIconButton(
                label: l.commonSettings,
                icon: const BeeLineIcon('Ellipsis'),
                onPressed: _showAssetMore),
          ]),
      Expanded(child: _buildAccountsBody(context)),
    ]));
  }
}
