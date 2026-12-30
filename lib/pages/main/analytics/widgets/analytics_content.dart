import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../category/category_manage_page.dart';
import '../../../../providers.dart';
import '../../../../styles/tokens.dart';
import '../../../../providers/transaction_gesture_preferences.dart';
import '../../../../utils/format_money.dart';
import '../../../../utils/currencies.dart';
import '../bindings/analytics_data.dart';
import 'analytics_ranking.dart';
import 'category_changes_panel.dart';
import 'analytics_trend.dart';
import 'spending_breakdown.dart';

class AnalyticsContent extends ConsumerWidget {
  const AnalyticsContent(
      {super.key,
      required this.data,
      required this.scope,
      required this.type,
      required this.month,
      required this.onTypeChanged,
      this.changingPeriod = false,
      required this.onRecalculate,
      this.onPeriod,
      this.onPrevious,
      this.onNext});
  final AnalyticsResult data;
  final String scope, type;
  final DateTime month;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<int> onRecalculate;
  final bool changingPeriod;
  final VoidCallback? onPeriod, onPrevious, onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context),
        theme = Theme.of(context),
        hide = ref.watch(hideAmountsProvider),
        base = ref.watch(currentLedgerCurrencyProvider),
        ledger = ref.watch(currentLedgerProvider).valueOrNull,
        unconverted =
            ref.watch(ledgerUnconvertedForeignTxCountProvider).valueOrNull ?? 0,
        foreign = ref.watch(ledgerForeignTxCountProvider).valueOrNull ?? 0;
    final android = theme.platform == TargetPlatform.android;
    final incomeColor = BeeTokens.incomeColor(context, ref);
    final expenseColor = BeeTokens.expenseColor(context, ref);
    final amountColor = hide || changingPeriod
        ? null
        : switch (type) {
            'expense' => expenseColor,
            'income' => incomeColor,
            _ => null,
          };
    final customEndInclusive =
        DateTime(data.end.year, data.end.month, data.end.day - 1);
    final period = scope == 'all'
        ? l.analyticsAllYears
        : scope == 'year'
            ? l.homeYear(month.year)
            : scope == 'custom'
                ? formatCustomRangeLabel(data.start, customEndInclusive)
                : DateFormat.yMMM(l.localeName).format(month);
    final rangeLabel = scope == 'month' || scope == 'year'
        ? formatCustomRangeLabel(data.start, customEndInclusive)
        : null;
    final label = type == 'expense'
        ? l.reportNetExpense
        : type == 'income'
            ? l.homeIncome
            : l.homeBalance;
    String money(double v) => hide
        ? '****'
        : formatDisplayAmount(v,
            signed: false, showCurrency: true, currencyCode: base);
    String summaryMoney(double value) => android && !hide
        ? '${getCurrencySymbol(base)}${formatMoneyCompact(value, trimZeros: false)}'
        : money(value);
    final averageLabel = scope == 'year'
        ? l.analyticsMonthlyAvg
        : scope == 'all'
            ? l.analyticsOverallAvg
            : l.analyticsDailyAvg;
    final chartSeriesIsMonth =
        data.series is List<({DateTime month, double total})>;
    final chartSeriesIsYear = data.series is List<({int year, double total})>;
    final chartAverageLabel = scope == 'custom'
        ? (chartSeriesIsMonth
            ? l.analyticsMonthlyAvg
            : chartSeriesIsYear
                ? l.analyticsOverallAvg
                : l.analyticsDailyAvg)
        : averageLabel;
    final customBucketLabel = chartSeriesIsMonth
        ? l.v4InsightsBucketMonth
        : chartSeriesIsYear
            ? l.v4InsightsBucketYear
            : l.v4InsightsBucketDay;
    final avgDenom = scope == 'custom' ? data.elapsedDays : data.values.length;
    final avgTotal = scope == 'custom'
        ? data.total
        : data.values.fold<double>(0, (sum, value) => sum + value);
    final avgUnit = scope == 'year'
        ? l.v4InsightsMonthsUnit
        : scope == 'all'
            ? l.v4InsightsYearsUnit
            : l.v4InsightsDaysUnit;
    void average() => showDialog<void>(
        context: context,
        builder: (ctx) => BeeDialog(
                title: Text(l.v4InsightsAverageTitle),
                content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BeeSurface(
                          child: Text(
                              '${money(avgTotal)} ÷ $avgDenom '
                              '$avgUnit'
                              ' = ${money(data.average)}',
                              style:
                                  TextStyle(fontSize: 14, color: amountColor))),
                      const SizedBox(height: 14),
                      Text(
                          scope == 'custom'
                              ? l.v4InsightsAverageCustomDays
                              : scope == 'month'
                                  ? l.v4InsightsAverageDays
                                  : scope == 'year'
                                      ? l.v4InsightsAverageMonths
                                      : l.v4InsightsAverageYears,
                          style: const TextStyle(fontSize: 12))
                    ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(l.commonKnow))
                ]));
    Widget card(String title, Widget child, {Widget? action}) => BeeSurface(
        padding: const EdgeInsets.all(18),
        borderRadius: BorderRadius.circular(android ? 16 : 23),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontSize: android ? 16 : 14,
                        fontWeight: FontWeight.w600))),
            if (action != null)
              Flexible(
                  child: Align(alignment: Alignment.centerRight, child: action))
          ]),
          const SizedBox(height: 16),
          child
        ]));
    final ranking = AnalyticsRanking(
        amountColor: amountColor,
        key: ValueKey((scope, month, type, data.total)),
        data: data,
        scope: scope,
        month: month);
    final pie = AnalyticsPie(
        amountColor: amountColor,
        key: ValueKey((scope, month, type, data)),
        data: data);
    final manage = TextButton(
        style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size(0, android ? 48 : 24),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor:
                android ? theme.colorScheme.onSurfaceVariant : theme.hintColor),
        onPressed: () async {
          await Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => CategoryManagePage(
                      initialTabIndex: type == 'income' ? 1 : 0)));
          if (context.mounted) {
            ref.read(statsRefreshProvider.notifier).state++;
          }
        },
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
              child: Text(l.categoryTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: android ? 12 : 10))),
          BeeLineIcon('ChevronRight',
              size: 12,
              color: android ? theme.colorScheme.onSurfaceVariant : null)
        ]));
    final children = <Widget>[
      if (unconverted > 0)
        BeeSurface(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              const BeeLineIcon('ArrowLeftRight', size: 16),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(l.recalcForeignTxBanner,
                      style: const TextStyle(fontSize: 11))),
              TextButton(
                  onPressed: () => onRecalculate(unconverted),
                  style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(44, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(fontSize: 11)),
                  child: Text(l.v4AnalyticsRecalculate))
            ])),
      BeeAnalyticsSummary(
          amountColor: amountColor,
          period: period,
          onPeriodStep: android && (scope == 'month' || scope == 'year')
              ? (step) => (step > 0 ? onNext : onPrevious)?.call()
              : null,
          periodStepHint:
              scope == 'year' ? l.insightsSwipeYear : l.homeSwipeMonth,
          periodStepDistance: ref.watch(verticalSwipeDistanceProvider),
          viewLabel: label,
          onPeriod: onPeriod,
          onTotal: !changingPeriod && type != 'balance'
              ? () => openSpendingReport(context,
                  ref.read(currentLedgerIdProvider), data.start, data.end,
                  income: type == 'income')
              : null,
          views: [
            BeeSegment('expense', l.homeExpense),
            BeeSegment('income', l.homeIncome),
            BeeSegment('balance', l.homeBalance)
          ],
          selectedView: type,
          onViewChanged: onTypeChanged,
          totalLabel: l
              .analyticsTotal(label)
              .trim()
              .replaceAll(RegExp(r'[:：]\s*$'), ''),
          ledgerLabel: changingPeriod
              ? ledger?.name
              : scope == 'custom' && data.elapsedDays > 0
                  ? [
                      if (ledger?.name.isNotEmpty ?? false) ledger!.name,
                      l.v4InsightsCustomSpanDays(data.elapsedDays),
                    ].join(' · ')
                  : rangeLabel == null
                      ? ledger?.name
                      : [
                          rangeLabel,
                          if (ledger?.name.isNotEmpty == true) ledger!.name
                        ].join(' · '),
          total: changingPeriod ? '—' : summaryMoney(data.total),
          countLabel: l.sharePosterRecordCount,
          count: changingPeriod ? '—' : '${data.count}',
          averageLabel: Localizations.localeOf(context).languageCode == 'zh'
              ? '$averageLabel$label'
              : averageLabel,
          average: changingPeriod ? '—' : summaryMoney(data.average),
          onAverage: changingPeriod ? null : average),
      if (foreign > 0)
        Text(l.statsConvertedFootnote(base),
            style: TextStyle(fontSize: 10, color: theme.hintColor)),
      if (changingPeriod)
        Semantics(
            label: l.sharedMembersStatsLoading,
            child: const Center(child: BeeActivityIndicator(size: 20)))
      else if (data.empty)
        BeeSurface(
            child: BeeEmptyState(
                title: l.commonEmpty,
                message: l.v4InsightsNoData,
                action: BeeButton(
                    label: l.analyticsSwitchTo(type == 'expense'
                        ? l.homeIncome
                        : type == 'income'
                            ? l.homeBalance
                            : l.homeExpense),
                    onPressed: () => onTypeChanged(type == 'expense'
                        ? 'income'
                        : type == 'income'
                            ? 'balance'
                            : 'expense'))))
      else ...[
        AnalyticsTrend(
            seriesColor: amountColor ?? theme.colorScheme.onSurfaceVariant,
            // 后台统计会创建新结果，同一视角和账期内保留图表及选中状态。
            key: ValueKey((scope, type, data.start, data.end)),
            data: data,
            scope: scope,
            title: l.v4InsightsTrendTitle(label),
            unit: scope == 'custom'
                ? '$customBucketLabel · ${l.v4InsightsAmountUnit(base)}'
                : l.v4InsightsAmountUnit(base),
            averageLabel: '$chartAverageLabel ${money(data.chartAverage)}',
            formatValue: money,
            onAverage: average,
            onPrevious: onPrevious,
            onNext: onNext),
        if (!android)
          CategoryChangesPanel(type: type, scope: scope, data: data),
        if (type == 'balance')
          card(
              l.v4InsightsBalanceComposition,
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                BeeAnalyticsComposition(
                    incomeColor: hide ? null : incomeColor,
                    expenseColor: hide ? null : expenseColor,
                    incomeLabel: l.homeIncome,
                    expenseLabel: l.homeExpense,
                    income: money(data.incomeTotal),
                    expense: money(data.expenseTotal),
                    onIncome: () => onTypeChanged('income'),
                    onExpense: () => onTypeChanged('expense')),
                const SizedBox(height: 11),
                Text(l.v4InsightsBalanceEquation,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: theme.hintColor))
              ]))
        else if (android)
          _CategoryBreakdown(
              ranking: ranking,
              pie: data.total > 0 ? pie : null,
              manage: manage)
        else ...[
          if (data.total > 0)
            card(l.v4InsightsCategoryShare, pie, action: manage),
          card(l.analyticsCategoryRanking, ranking,
              action: Text(l.v4InsightsSortedByAmount,
                  style: TextStyle(fontSize: 10, color: theme.hintColor)))
        ],
        if (android) CategoryChangesPanel(type: type, scope: scope, data: data),
      ],
    ];
    return LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                bounds.maxWidth < 350 ? 12 : 16,
                1,
                bounds.maxWidth < 350 ? 12 : 16,
                84 + MediaQuery.paddingOf(context).bottom),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    children[i]
                  ]
                ])));
  }
}

/// Keep the expanded rows mounted while comparing their shares in the chart.
class _CategoryBreakdown extends StatefulWidget {
  const _CategoryBreakdown(
      {required this.ranking, required this.pie, required this.manage});
  final Widget ranking, manage;
  final Widget? pie;

  @override
  State<_CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<_CategoryBreakdown> {
  bool _showChart = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final chart = _showChart && widget.pie != null;
    return BeeSurface(
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
                flex: 3,
                child: Row(children: [
                  Flexible(
                    child: Text(
                        chart
                            ? l.v4InsightsCategoryShare
                            : l.analyticsCategoryRanking,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                  if (widget.pie != null)
                    IconButton(
                      key: const ValueKey('analytics-category-view'),
                      tooltip: chart
                          ? l.analyticsCategoryRanking
                          : l.v4InsightsCategoryShare,
                      icon: BeeLineIcon(chart ? 'List' : 'ChartPie',
                          size: 20, color: colors.secondary),
                      onPressed: () => setState(() => _showChart = !chart),
                    ),
                ])),
            Flexible(
                flex: 2,
                child: Align(
                    alignment: Alignment.centerRight, child: widget.manage))
          ]),
          Visibility(
              visible: !chart, maintainState: true, child: widget.ranking),
          if (chart)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: widget.pie),
        ]));
  }
}
