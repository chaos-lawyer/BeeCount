import 'package:beecount_business_ui/share_posters.dart';
import 'package:flutter/material.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/export/share_poster_types.dart';
import 'poster_projection.dart';

class CustomRangePoster extends StatelessWidget {
  const CustomRangePoster(
      {super.key,
      required this.data,
      required this.primaryColor,
      this.hideIncome = false,
      this.currencyCode = 'CNY',
      this.communityMark});
  final CustomRangePosterData data;
  final Color primaryColor;
  final bool hideIncome;
  final String currencyCode;
  final Widget? communityMark;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String money(double n, {bool hidden = false}) =>
        posterMoney(n, l, currency: currencyCode, hidden: hidden);
    return MediaQuery.withNoTextScaling(
        child: BeeFinancialSharePoster(
            header: posterHeader(l, primaryColor, 'CUSTOM RANGE'),
            footer: posterFooter(l),
            communityMark: communityMark,
            title: data.customTitle,
            subtitle: l.v4InsightsCustomPosterSubtitle,
            titleIcon: const Icon(Icons.calendar_month_outlined),
            expenseLabel: '${l.sharePosterTotalExpense} · $currencyCode',
            expense: money(data.totalExpense),
            metrics: [
              BeePosterMetric(l.sharePosterTotalIncome,
                  money(data.totalIncome, hidden: hideIncome)),
              BeePosterMetric(
                  l.homeBalance, money(data.balance, hidden: hideIncome))
            ],
            facts: [
              BeePosterMetric(l.sharePosterRecordCount,
                  '${data.recordCount}${l.sharePosterUnitCount}'),
              BeePosterMetric(
                  l.sharePosterAvgDailyExpense, money(data.avgDailyExpense))
            ],
            accent: primaryColor,
            expenseRankingLabel: l.sharePosterTopExpense,
            incomeRankingLabel: l.v4SharePosterTopIncome,
            emptyLabel: l.commonEmpty,
            expenseCategories: posterCategories(
                context, data.topExpenseCategories, l, currency: currencyCode),
            incomeCategories: posterCategories(
                context, data.topIncomeCategories, l,
                currency: currencyCode, hidden: hideIncome, kind: 'income')));
  }
}
