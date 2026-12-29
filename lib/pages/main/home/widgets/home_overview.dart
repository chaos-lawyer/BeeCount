import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../shared/appearance/bindings/page_skin_composition.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../providers/budget_providers.dart';
import '../../../../providers/reimbursement_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import '../../../../providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../shared/branding/bee_artwork.dart';
import '../../../../utils/format_money.dart';
import 'home_budget_summary.dart';
import '../../analytics/widgets/spending_breakdown.dart';
import '../../../../utils/month_range.dart';
import 'home_budget_indicator.dart';
import '../../../../utils/format_utils.dart';
import '../../../../utils/currencies.dart';

String homeMonthLabel(AppLocalizations l, DateTime month,
        {required bool android}) =>
    android
        ? DateFormat.yMMM(l.localeName).format(month)
        : '${l.homeYear(month.year)} ${l.homeMonth('${month.month}')}';

final homeBrandVisibleProvider = StateProvider<bool>((ref) => true);
final homeBrandPreferenceInitProvider = FutureProvider<void>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  ref.read(homeBrandVisibleProvider.notifier).state =
      prefs.getBool('v4_home_show_brand') ?? true;
});
Future<void> setHomeBrandVisible(WidgetRef ref, bool value) async {
  await ref.read(homeBrandPreferenceInitProvider.future);
  if (!ref.context.mounted) return;
  ref.read(homeBrandVisibleProvider.notifier).state = value;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('v4_home_show_brand', value);
}

class HomeIdentityBinding extends ConsumerWidget {
  const HomeIdentityBinding(
      {super.key,
      required this.onLedgerTap,
      required this.actions,
      this.ledgerFirst = false});
  final bool ledgerFirst;
  final VoidCallback onLedgerTap;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    ref.watch(homeBrandPreferenceInitProvider);
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    return V4HomeSkinHeader(
        child: BeeHomeIdentity(
            ledgerFirst: ledgerFirst,
            name: l.homeAppTitle,
            pageTitle: l.tabHome,
            ledger: ledger == null
                ? l.ledgersNew
                : translateLedgerName(context, ledger.name),
            logo: BeeIcon(
                size: ledgerFirst ? 32 : 28,
                color: Theme.of(context).colorScheme.primary),
            onLedgerTap: onLedgerTap,
            actions: actions,
            showBrand: ref.watch(homeBrandVisibleProvider)));
  }
}

/// Real monthly totals and cached reload values remain in the App adapter.
class HomeOverview extends ConsumerWidget {
  const HomeOverview(
      {super.key,
      required this.onLedgerTap,
      required this.onMonthTap,
      required this.actions,
      this.jumping = false,
      this.showIdentity = true});
  final VoidCallback onLedgerTap, onMonthTap;
  final List<Widget> actions;
  final bool jumping, showIdentity;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.watch(homeSummaryPreferenceInitProvider);
    final style = ref.watch(homeSummaryStyleProvider);
    final fullSummary = style == BeeHomeSummaryStyle.full;
    // The Android home has a separate, pinned ledger toolbar. Embedded
    // summaries keep the original presentation and their own identity.
    final prominent =
        !showIdentity && Theme.of(context).platform == TargetPlatform.android;
    final showBudget = ref.watch(homeBudgetCardEnabledProvider);
    final budgetInScope = showBudget && ref.watch(homeBudgetInScopeProvider);
    final id = ref.watch(currentLedgerIdProvider);
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    final month = ref.watch(selectedMonthProvider);
    final startDay = ref.watch(currentMonthStartDayProvider);
    final range = periodForLabel(month.year, month.month, startDay);
    final rangeLabel = periodRangeText(month.year, month.month, startDay);
    final params = (ledgerId: id, month: month);
    ref.watch(monthlyTotalsProvider(params));
    final (income, expense) =
        ref.watch(lastMonthlyTotalsProvider(params)) ?? (0.0, 0.0);
    final hidden = ref.watch(hideAmountsProvider);
    final currency = ledger?.currency ?? 'CNY';
    final compact = ref.watch(compactAmountProvider);
    String amount(double value) => compact
        ? formatDisplayAmount(value,
            currencyCode: currency,
            useCompactFormat: true,
            isChineseLocale:
                Localizations.localeOf(context).languageCode == 'zh',
            signed: false)
        : formatMoneyCompact(value, trimZeros: false);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (showIdentity) ...[
        SizedBox(
            height: 64,
            child: HomeIdentityBinding(
                onLedgerTap: onLedgerTap, actions: actions)),
        const SizedBox(height: 5),
      ],
      BeeSummaryCard(
        prominent: prominent,
        style: style,
        budgetIndicator: !fullSummary && budgetInScope
            ? HomeBudgetIndicator(
                diameter: MediaQuery.sizeOf(context).width < 350 ? 72 : 86)
            : null,
        title:
            '${homeMonthLabel(l10n, month, android: prominent)}${rangeLabel == null ? '' : ' · $rangeLabel'}${jumping ? ' …' : ''}',
        amountLabel: l10n.reportNetExpense,
        onAmountTap: () =>
            openSpendingReport(context, id, range.start, range.end),
        amount: amount(expense),
        prefix: getCurrencySymbol(currency),
        currencyLabel: fullSummary && !prominent
            ? '${getCurrencyName(currency, context)} · $currency'
            : currency,
        expenseLabel: l10n.v4HomeMonthBalance,
        expense: amount(income - expense),
        incomeLabel: l10n.v4HomeMonthIncome,
        income: amount(income),
        hidden: hidden,
        onContextTap: jumping ? null : onMonthTap,
        privacyLabel: hidden ? l10n.v4AmountsShow : l10n.v4AmountsHide,
        onPrivacyTap: () =>
            ref.read(hideAmountsProvider.notifier).state = !hidden,
        budget: fullSummary &&
                budgetInScope &&
                ref.watch(budgetOverviewProvider).valueOrNull?.totalBudget !=
                    null
            ? const HomeBudgetSummary()
            : null,
      ),
      if (showBudget &&
          !budgetInScope &&
          ref.watch(budgetOverviewProvider).asData?.value?.totalBudget != null)
        Text(l10n.budgetPeriodUnavailable,
            style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}

/// Share the journal's settlement stream. Summary-only surfaces must not
/// subscribe to a full journal of related transactions.
class HomeSubsequentRefunds extends ConsumerWidget {
  const HomeSubsequentRefunds({super.key, required this.ledgerId});
  final int ledgerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    if (ledger == null || ledger.id != ledgerId) return const SizedBox.shrink();
    final month = ref.watch(selectedMonthProvider);
    final range = periodForLabel(month.year, month.month, ledger.monthStartDay);
    final later = ref.watch(reimbursementActivityProvider(ledgerId).select(
        (activity) =>
            activity.valueOrNull?.subsequentRefunds(range.start, range.end) ??
            0));
    if (later == 0) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17),
        child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  openSpendingReport(context, ledgerId, range.start, range.end),
              icon: const Icon(Icons.undo, size: 16),
              label: Text(
                  '${l.reportSubsequentRefunds} · ${l.tagTransactionCount(later)}'),
            )));
  }
}
