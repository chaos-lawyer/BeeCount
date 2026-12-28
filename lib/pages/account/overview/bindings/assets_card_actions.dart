part of '../../accounts_page.dart';

extension _AssetsCardActions on _AccountsOverviewBindings {
  Future<void> _scrollToAssetHidden() async {
    if (_assetLocatingHidden || !_assetListController.hasClients) return;
    final reduced = BeeMotion.reduced(context);
    _assetLocatingHidden = true;
    try {
      // The final section may not be mounted by ListView yet. Bring its end
      // into the viewport before resolving the key; lazy estimates can grow
      // once another group is laid out, so allow a few bounded frame updates.
      for (var attempt = 0;
          mounted &&
              _assetListController.hasClients &&
              _assetHiddenKey.currentContext == null &&
              attempt < 3;
          attempt++) {
        final position = _assetListController.position;
        if (reduced || position.extentAfter > position.viewportDimension) {
          _assetListController.jumpTo(position.maxScrollExtent);
        } else {
          await _assetListController.animateTo(position.maxScrollExtent,
              duration: BeeMotion.standard, curve: BeeMotion.curve);
        }
        if (!mounted) return;
        await WidgetsBinding.instance.endOfFrame;
      }
      final target = _assetHiddenKey.currentContext;
      if (mounted && target != null && target.mounted) {
        await BeePageMotion.reveal(target, const Duration(milliseconds: 220));
      }
    } finally {
      _assetLocatingHidden = false;
    }
  }

  Future<void> _showAssetMore() async {
    final l = AppLocalizations.of(context);
    final accounts =
        ref.read(allAccountsStreamProvider).valueOrNull ?? const <db.Account>[];
    void next(BuildContext sheet, VoidCallback callback) {
      Navigator.pop(sheet);
      callback();
    }

    await showBeeSheet<void>(context,
        title: l.commonMore,
        child: SingleChildScrollView(
            child: Builder(
                builder: (sheet) =>
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      BeeMenuRow(
                          title: l.accountAddTooltip,
                          leading: const BeeLineIcon('Plus'),
                          onTap: () => next(
                              sheet,
                              () => _addAccount(context, ref,
                                  ref.read(currentLedgerIdProvider)))),
                      BeeMenuRow(
                          title: l.commonSearch,
                          leading: const BeeLineIcon('Search'),
                          onTap: () =>
                              next(sheet, () => _showAssetSearch(accounts))),
                      BeeMenuRow(
                          key: const ValueKey('manage-account-groups'),
                          title: l.accountGroupsTitle,
                          leading: const BeeLineIcon('Layers'),
                          onTap: () => next(
                              sheet,
                              () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const AccountGroupManager())))),
                      BeeMenuRow(
                          title: l.v4AssetsOrder,
                          subtitle: l.v4AssetsOrderHint,
                          leading: const RotatedBox(
                              quarterTurns: 1,
                              child: BeeLineIcon('ArrowRightLeft')),
                          onTap: () => next(sheet, _showAssetOrder)),
                      BeeMenuRow(
                          title: l.commonSettings,
                          leading: const BeeLineIcon('Settings2'),
                          onTap: () => next(sheet, _showSettingsSheet)),
                      BeeMenuRow(
                          title: l.v4AssetsCurrencyView,
                          leading: const BeeLineIcon('RefreshCw'),
                          onTap: () => next(
                              sheet,
                              () => _showAssetCurrency(accounts
                                  .map((a) => a.currency)
                                  .toSet()
                                  .toList()))),
                      BeeMenuRow(
                          title: l.netWorthTrendTitle,
                          leading: const BeeLineIcon('ChartNoAxesCombined'),
                          onTap: () => next(
                              sheet,
                              () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          const NetWorthTrendPage())))),
                      BeeMenuRow(
                          title: l.assetAccounts,
                          subtitle: l.conversionDetailTitle,
                          leading: const BeeLineIcon('Wallet'),
                          onTap: () => next(
                              sheet, () => _showAssetGroupSubtotal(false))),
                      BeeMenuRow(
                          title: l.liabilityAccounts,
                          subtitle: l.conversionDetailTitle,
                          leading: const BeeLineIcon('CreditCard'),
                          onTap: () =>
                              next(sheet, () => _showAssetGroupSubtotal(true))),
                      BeeMenuRow(
                          title: l.accountHiddenSection,
                          subtitle: l.v4AssetsHiddenIncluded,
                          leading: const BeeLineIcon('EyeOff'),
                          onTap: () => next(sheet, _scrollToAssetHidden)),
                    ]))));
  }

  Future<void> _showAssetCurrency(List<String> currencies) async {
    final l = AppLocalizations.of(context),
        base = ref.read(baseCurrencyProvider);
    await showBeeSheet<void>(context,
        title: l.v4AssetsCurrencyView,
        child: SingleChildScrollView(
            child: Builder(
                builder: (sheet) =>
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      BeeMenuRow(
                          title: l.v4AssetsUnifiedConversion,
                          subtitle: l.v4RecordingConvertedLabel(base),
                          leading: const BeeLineIcon('RefreshCw'),
                          trailing: !_assetOriginalCurrency
                              ? const BeeLineIcon('Check')
                              : null,
                          onTap: () {
                            _updateAssetView(
                                () => _assetOriginalCurrency = false);
                            Navigator.pop(sheet);
                          }),
                      BeeMenuRow(
                          title: l.v4AssetsByCurrency,
                          subtitle: l.v4AssetsSeparateCurrencyHint,
                          leading: const BeeLineIcon('Wallet'),
                          trailing: _assetOriginalCurrency
                              ? const BeeLineIcon('Check')
                              : null,
                          onTap: () {
                            _updateAssetView(() {
                              _assetOriginalCurrency = true;
                              if (!currencies.contains(_assetCurrency)) {
                                _assetCurrency = currencies.firstOrNull;
                              }
                            });
                            Navigator.pop(sheet);
                          }),
                      BeeMenuRow(
                          title: l.exchangeRatePageTitle,
                          subtitle: base,
                          leading: const BeeLineIcon('RefreshCw'),
                          onTap: () {
                            Navigator.pop(sheet);
                            Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => const ExchangeRatePage()));
                          }),
                    ]))));
  }

  Future<void> _showAssetSearch(List<db.Account> accounts) async {
    final l = AppLocalizations.of(context);
    await showBeeDialog<void>(context,
        title: l.commonSearch,
        child: Builder(
            builder: (dialog) => BeeAccountPicker(
                    accounts: [
                      for (final a in accounts)
                        BeeAccountChoice(
                            id: '${a.id}',
                            name: a.name,
                            currency: a.currency,
                            detail: [
                              getAccountTypeLabel(context, a.type),
                              if (a.hidden) l.accountHiddenTag,
                              if (a.excludeFromTotal) l.accountExcludedTag,
                            ].join(' · '),
                            icon: AccountTypeIcon.forAccount(a, size: 21))
                    ],
                    currency: ref.read(baseCurrencyProvider),
                    selected: null,
                    unsetLabel: l.commonCancel,
                    filterByCurrency: false,
                    searchLabel: l.commonSearch,
                    emptyLabel: l.widgetNoAccounts,
                    onSelected: (id) {
                      final account =
                          accounts.firstWhereOrNull((a) => '${a.id}' == id);
                      if (account == null) {
                        Navigator.pop(dialog);
                        return;
                      }
                      Navigator.pop(dialog);
                      _viewAccountDetail(context, ref, account);
                    })));
  }

  Future<void> _showAssetOrder() async {
    final layout = ref.read(accountGroupsProvider).asData?.value;
    if (layout == null || ref.read(accountGroupsConflictProvider)) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const AccountGroupManager()));
      return;
    }
    final accounts =
        ref.read(allAccountsStreamProvider).valueOrNull ?? const <db.Account>[];
    await showBeeSheet<void>(context,
        title: AppLocalizations.of(context).v4AssetsOrder,
        child: AccountOrderSheet(
          layout: layout,
          profile: ref.read(accountGroupSessionProvider)?.key,
          byType: groupBy(accounts, (a) => a.type),
        ));
  }

  void _showAssetGroupSubtotal(bool liability) {
    final l = AppLocalizations.of(context),
        base = ref.read(baseCurrencyProvider).toUpperCase();
    final accounts =
        ref.read(allAccountsStreamProvider).valueOrNull ?? const <db.Account>[];
    final stats = ref.read(allAccountStatsProvider).valueOrNull;
    final amounts = <String, double>{};
    for (final a in accounts.where((a) => !a.hidden && !a.excludeFromTotal)) {
      final balance = stats?[a.id]?.balance ?? 0;
      final matchesSide = liability
          ? (isLiabilityType(a.type) && balance <= 0)
          : isAssetBalance(a.type, balance);
      if (!matchesSide) continue;
      amounts.update(a.currency, (v) => v + balance, ifAbsent: () => balance);
    }
    final result = convertAmountsToBase(
        amounts: amounts,
        rates: ref.read(effectiveRatesProvider).valueOrNull ?? const {},
        base: base);
    _showGroupConversionDetail(context, ref,
        groupTitle: liability ? l.liabilityAccounts : l.assetAccounts,
        subtotalByCurrency: amounts,
        result: result,
        baseSymbol: getCurrencySymbol(base),
        base: base,
        useCompact: ref.read(compactAmountProvider));
  }
}
