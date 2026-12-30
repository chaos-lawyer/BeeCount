import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../shared/appearance/bindings/page_skin_composition.dart';
import '../../../../data/db.dart' show Ledger;
import '../../../../providers/budget_providers.dart';
import '../../../../providers/ledger_cover.dart';
import '../../../../providers/ledger_icons_provider.dart';
import '../../../shared/selectors/ledger_icon.dart';
import '../../../../providers/reimbursement_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import '../../../../providers.dart';
import '../../../../styles/tokens.dart';
import '../../../../providers/transaction_gesture_preferences.dart';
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
    final customIcon = ledgerFirst &&
            ledger != null &&
            ledger.id == ref.watch(currentLedgerIdProvider)
        ? ledgerIconArtwork(ref.watch(ledgerIconProvider(ledger)), size: 28)
        : null;
    return V4HomeSkinHeader(
        child: BeeHomeIdentity(
            ledgerFirst: ledgerFirst,
            name: l.homeAppTitle,
            pageTitle: l.tabHome,
            ledger: ledger == null
                ? l.ledgersNew
                : translateLedgerName(context, ledger.name),
            logo: customIcon == null
                ? BeeIcon(
                    size: ledgerFirst ? 32 : 28,
                    color: Theme.of(context).colorScheme.primary)
                : Center(child: customIcon),
            onLedgerTap: onLedgerTap,
            actions: actions,
            showBrand:
                customIcon != null || ref.watch(homeBrandVisibleProvider)));
  }
}

/// Real monthly totals and cached reload values remain in the App adapter.
class HomeOverview extends ConsumerWidget {
  const HomeOverview(
      {super.key,
      required this.onLedgerTap,
      required this.onMonthTap,
      this.onMonthStep,
      required this.actions,
      this.jumping = false,
      this.showIdentity = true,
      this.coverPreview});

  /// A null image inside a preview explicitly requests the default artwork.
  final ({ImageProvider? image})? coverPreview;
  final VoidCallback onLedgerTap, onMonthTap;
  final ValueChanged<int>? onMonthStep;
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
    final current = ref.watch(currentLedgerProvider).valueOrNull;
    final ledger = current?.id == id ? current : null;
    final month = ref.watch(selectedMonthProvider);
    final startDay = ledger?.monthStartDay ?? 1;
    final range = periodForLabel(month.year, month.month, startDay);
    final rangeLabel = periodRangeText(month.year, month.month, startDay);
    final provider = monthlyTotalsProvider((ledgerId: id, month: month));
    final summary = ref.watch(provider);
    final totals = ledger == null ? null : summary.valueOrNull;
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
    ImageProvider? cover = coverPreview?.image;
    if (prominent &&
        coverPreview == null &&
        ledger != null &&
        ledger.id == id) {
      final file = ref.watch(ledgerCoverProvider(ledger)).valueOrNull;
      if (file != null) cover = FileImage(file);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (showIdentity) ...[
        SizedBox(
            height: 64,
            child: HomeIdentityBinding(
                onLedgerTap: onLedgerTap, actions: actions)),
        const SizedBox(height: 5),
      ],
      _SummarySurface(
          hasCover: cover != null,
          child: BeeSummaryCard(
            background: cover == null ? null : _CoverImage(cover),
            prominent: prominent,
            style: style,
            budgetIndicator: !fullSummary && budgetInScope
                ? HomeBudgetIndicator(
                    diameter: MediaQuery.sizeOf(context).width < 350 ? 72 : 86)
                : null,
            title:
                '${homeMonthLabel(l10n, month, android: prominent)}${rangeLabel == null ? '' : ' · $rangeLabel'}${jumping ? ' …' : ''}',
            amountLabel: l10n.reportNetExpense,
            onAmountTap: totals == null
                ? null
                : () => openSpendingReport(context, id, range.start, range.end),
            amount: totals == null ? '—' : amount(totals.$2),
            amountColor: cover == null && !hidden
                ? BeeTokens.expenseColor(context, ref)
                : null,
            incomeColor: cover == null && !hidden
                ? BeeTokens.incomeColor(context, ref)
                : null,
            prefix: totals == null ? null : getCurrencySymbol(currency),
            currencyLabel: fullSummary && !prominent
                ? '${getCurrencyName(currency, context)} · $currency'
                : currency,
            expenseLabel: l10n.v4HomeMonthBalance,
            expense: totals == null ? '—' : amount(totals.$1 - totals.$2),
            incomeLabel: l10n.v4HomeMonthIncome,
            income: totals == null ? '—' : amount(totals.$1),
            hidden: hidden,
            onContextTap: jumping ? null : onMonthTap,
            onMonthStep: onMonthStep,
            monthStepDistance: ref.watch(verticalSwipeDistanceProvider),
            monthStepHint: l10n.homeSwipeMonth,
            privacyLabel: hidden ? l10n.v4AmountsShow : l10n.v4AmountsHide,
            onPrivacyTap: () =>
                ref.read(hideAmountsProvider.notifier).state = !hidden,
            budget: fullSummary &&
                    budgetInScope &&
                    ref
                            .watch(budgetOverviewProvider)
                            .valueOrNull
                            ?.totalBudget !=
                        null
                ? const HomeBudgetSummary()
                : null,
          )),
      if (summary.hasError && !summary.isLoading)
        TextButton.icon(
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh, size: 16),
            label: Text('${l10n.commonError} · ${l10n.v4RecordingRetry}')),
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

/// Only the current ledger can reuse HomeOverview's totals and budget.
class LedgerCoverPreview extends ConsumerWidget {
  const LedgerCoverPreview(
      {super.key, required this.ledger, required this.image});
  final Ledger ledger;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(currentLedgerIdProvider) == ledger.id &&
        ref.watch(currentLedgerProvider).valueOrNull?.id == ledger.id) {
      return HomeOverview(
        showIdentity: false,
        coverPreview: (image: image),
        actions: const [],
        onLedgerTap: () {},
        onMonthTap: () {},
      );
    }
    final l = AppLocalizations.of(context);
    final prominent = Theme.of(context).platform == TargetPlatform.android;
    ref.watch(homeSummaryPreferenceInitProvider);
    return _SummarySurface(
      hasCover: image != null,
      child: BeeSummaryCard(
        background: image == null ? null : _CoverImage(image!),
        prominent: prominent,
        style: ref.watch(homeSummaryStyleProvider),
        title: homeMonthLabel(l, ref.watch(selectedMonthProvider),
            android: prominent),
        currencyLabel: ledger.currency,
        amountLabel: l.reportNetExpense,
        incomeLabel: l.v4HomeMonthIncome,
        expenseLabel: l.v4HomeMonthBalance,
        hidden: true,
        amount: '',
        income: '',
        expense: '',
      ),
    );
  }
}

/// Scope the high-contrast palette to the summary, including the budget strip.
class _SummarySurface extends StatelessWidget {
  const _SummarySurface({required this.hasCover, required this.child});
  final bool hasCover;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!hasCover) return child;
    final theme = Theme.of(context);
    const ink = Colors.white;
    const muted = Color(0xffeff5f6);
    return Theme(
      data: theme.copyWith(
        hintColor: muted,
        textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
        colorScheme: theme.colorScheme.copyWith(
          onSurface: ink,
          onSurfaceVariant: muted,
          primary: const Color(0xffffdf82),
          error: const Color(0xffffc5bd),
        ),
      ),
      child: child,
    );
  }
}

class _CoverImage extends StatelessWidget {
  const _CoverImage(this.image);
  final ImageProvider image;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0xff173843),
        child: Stack(fit: StackFit.expand, children: [
          Image(
            key: const ValueKey('ledger-cover-image'),
            image: image,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          // Keep a bright photo legible under both left and right columns.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: [Color(0xc0091723), Color(0x9505131c)],
              ),
            ),
          ),
        ]),
      );
}
