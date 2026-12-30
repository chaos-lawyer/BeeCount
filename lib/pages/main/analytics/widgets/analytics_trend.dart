import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import '../../../../l10n/app_localizations.dart';
import '../bindings/analytics_data.dart';

class AnalyticsTrend extends StatefulWidget {
  const AnalyticsTrend(
      {super.key,
      required this.data,
      required this.scope,
      required this.title,
      required this.unit,
      required this.averageLabel,
      required this.formatValue,
      required this.onAverage,
      this.seriesColor,
      this.onPrevious,
      this.onNext});
  final AnalyticsResult data;
  final Color? seriesColor;
  final String scope, title, unit, averageLabel;
  final String Function(double) formatValue;
  final VoidCallback onAverage;
  final VoidCallback? onPrevious, onNext;
  @override
  State<AnalyticsTrend> createState() => _AnalyticsTrendState();
}

class _AnalyticsTrendState extends State<AnalyticsTrend> {
  int? selected;

  @override
  void didUpdateWidget(AnalyticsTrend oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 日、月序列按固定账期补齐，全部年份的起点则可能随补录或删除移动。
    final index = selected;
    final before = oldWidget.data.series;
    final after = widget.data.series;
    if (index != null &&
        before is List<({int year, double total})> &&
        after is List<({int year, double total})>) {
      final year = before[index].year;
      final next = after.indexWhere((point) => point.year == year);
      selected = next < 0 ? null : next;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    final android = theme.platform == TargetPlatform.android;
    final muted =
        android ? theme.colorScheme.onSurfaceVariant : theme.hintColor;
    final raw = widget.data.series;
    final labels = raw is List<({DateTime day, double total})>
        ? raw
            .map((e) =>
                '${e.day.month.toString().padLeft(2, '0')}.${e.day.day.toString().padLeft(2, '0')}')
            .toList()
        : raw is List<({DateTime month, double total})>
            ? () {
                final multiYear = raw.length > 1 &&
                    raw.first.month.year != raw.last.month.year;
                return raw
                    .map((e) => multiYear
                        ? '${(e.month.year % 100).toString().padLeft(2, '0')}.${e.month.month.toString().padLeft(2, '0')}'
                        : l.homeMonth('${e.month.month}'))
                    .toList();
              }()
            : raw is List<({int year, double total})>
                ? raw.map((e) => '${e.year}').toList()
                : <String>[];
    final today = DateUtils.dateOnly(DateTime.now());
    final active = raw is List<({DateTime day, double total})>
        ? raw.indexWhere((e) => DateUtils.isSameDay(e.day, today))
        : -1;
    Widget move(String label, String icon, VoidCallback? action,
        {bool back = false}) {
      final arrow = BeeLineIcon(icon,
          size: 12,
          color: android
              ? (action != null
                  ? theme.colorScheme.secondary
                  : theme.disabledColor)
              : null);
      final labelStyle = theme.textTheme.labelLarge!.copyWith(
          fontSize: android ? 12 : 10,
          fontWeight: FontWeight.w400,
          color: android
              ? (action != null
                  ? theme.colorScheme.secondary
                  : theme.disabledColor)
              : null);
      final painter = TextPainter(
          text: TextSpan(text: label, style: labelStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context))
        ..layout();
      final showText = painter.width <= 70;
      final width = showText ? painter.width.ceilToDouble() + 16 : 36.0;
      painter.dispose();
      return Tooltip(
          message: label,
          child: SizedBox(
              width: android && width < 48 ? 48 : width,
              child: TextButton(
                  onPressed: action,
                  style: TextButton.styleFrom(
                      foregroundColor:
                          android ? theme.colorScheme.secondary : muted,
                      minimumSize: Size(0, android ? 48 : 32),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (back || !showText) arrow,
                        if (showText) Text(label, style: labelStyle),
                        if (!back && showText) arrow
                      ]))));
    }

    return LayoutBuilder(builder: (context, bounds) {
      final compact = bounds.maxWidth < 330;
      return BeeSurface(
          padding: EdgeInsets.fromLTRB(17, 18, 17, android ? 4 : 9),
          borderRadius: BorderRadius.circular(android
              ? 16
              : compact
                  ? 21
                  : 23),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                  child: Text(widget.title,
                      style: TextStyle(
                          fontSize: android ? 16 : 14,
                          fontWeight: FontWeight.w600))),
              Flexible(
                  child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(widget.unit,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                              fontSize: android ? 12 : 10, color: muted))))
            ]),
            const SizedBox(height: 15),
            BeeChartLayer(
                child: BeeColumnChart(
                    seriesColor: widget.seriesColor,
                    values: widget.data.values,
                    labels: labels,
                    valueLabels:
                        widget.data.values.map(widget.formatValue).toList(),
                    average: widget.data.chartAverage,
                    averageLabel: widget.averageLabel,
                    selected: selected,
                    highlightIndex: active < 0 ? null : active,
                    onSelected: (i) =>
                        setState(() => selected = selected == i ? null : i),
                    onAverage: widget.onAverage,
                    plotHeight: compact ? 132 : 145)),
            const SizedBox(height: 5),
            Row(children: [
              if (widget.scope != 'all' && widget.scope != 'custom')
                move(l.v4InsightsPreviousPeriod, 'ChevronLeft',
                    widget.onPrevious,
                    back: true),
              Expanded(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(l.v4InsightsTapBar,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                              fontSize: android ? 11 : 9, color: muted)))),
              if (widget.scope != 'all' && widget.scope != 'custom')
                move(l.v4InsightsNextPeriod, 'ChevronRight', widget.onNext)
            ])
          ]));
    });
  }
}
