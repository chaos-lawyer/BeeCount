import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';
import '../../shared/summary_metric.dart';

class BeeLedgerCard extends StatelessWidget {
  const BeeLedgerCard(
      {super.key,
      required this.name,
      required this.subtitle,
      required this.icon,
      required this.income,
      required this.expense,
      required this.incomeLabel,
      required this.expenseLabel,
      required this.currentLabel,
      required this.onSelect,
      required this.onMenu,
      this.expenseColor,
      this.incomeColor,
      this.current = false,
      this.status,
      this.footer,
      this.actions = const []});
  final String name,
      subtitle,
      income,
      expense,
      incomeLabel,
      expenseLabel,
      currentLabel;
  final Color? expenseColor, incomeColor;
  final Widget icon;
  final Widget? status, footer;
  final bool current;
  final VoidCallback onSelect, onMenu;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = BeeCardTheme.of(context);
    final initial = name.trim().isNotEmpty ? name.trim().substring(0, 1).toUpperCase() : '';
    return Semantics(
        selected: current,
        child: Material(
            color: current
                ? Color.alphaBlend(
                    theme.colorScheme.primary.withValues(alpha: .04),
                    colors.surface)
                : colors.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(
                    color: current
                        ? theme.colorScheme.primary
                        : colors.divider.withValues(alpha: .6),
                    width: current ? 2 : 1)),
            child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Stack(children: [
                  Positioned.fill(
                      child: IgnorePointer(
                          child: DecoratedBox(
                              decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        theme.colorScheme.primary.withValues(
                                            alpha: current ? .11 : .05),
                                        Colors.transparent,
                                      ]))))),
                  if (initial.isNotEmpty)
                    Positioned(
                        right: -4,
                        bottom: -14,
                        child: IgnorePointer(
                            child: ExcludeSemantics(
                                child: Text(initial,
                                    style: TextStyle(
                                        fontSize: 78,
                                        fontWeight: FontWeight.w900,
                                        height: 1,
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: .055)))))),
                  InkWell(
                      onTap: onSelect,
                      onLongPress: onMenu,
                      borderRadius: BorderRadius.circular(22),
                      child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(children: [
                            ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 47),
                                child: Row(children: [
                                  Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                          color: theme.colorScheme.primary
                                              .withValues(alpha: .12),
                                          borderRadius:
                                              BorderRadius.circular(14)),
                                      child: Center(
                                          child:
                                              ExcludeSemantics(child: icon))),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 3),
                                        Text(subtitle,
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: theme.hintColor))
                                      ])),
                                  if (status != null) ...[
                                    status!,
                                    const SizedBox(width: 8)
                                  ],
                                  if (current)
                                    Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                            color: theme.colorScheme.primary
                                                .withValues(alpha: .15),
                                            borderRadius:
                                                BorderRadius.circular(999)),
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              BeeLineIcon('Check',
                                                  size: 12,
                                                  color: theme
                                                      .colorScheme.primary),
                                              const SizedBox(width: 3),
                                              Text(currentLabel,
                                                  style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: theme
                                                          .colorScheme.primary))
                                            ]))
                                ])),
                            const SizedBox(height: 14),
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                    color: colors.soft.withValues(alpha: .7),
                                    borderRadius: BorderRadius.circular(14)),
                                child: Row(children: [
                                  Expanded(
                                      child: SummaryMetric(
                                          expenseLabel, expense,
                                          color: expenseColor,
                                          size: 15, labelSize: 11)),
                                  Container(
                                      width: 1,
                                      height: 26,
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                      color: colors.divider),
                                  Expanded(
                                      child: SummaryMetric(incomeLabel, income,
                                          color: incomeColor,
                                          size: 15, labelSize: 11))
                                ])),
                            if (footer != null) ...[
                              const SizedBox(height: 12),
                              footer!
                            ],
                            const SizedBox(height: 14),
                            Row(children: [
                              for (var i = 0; i < actions.length; i++) ...[
                                if (i > 0) const SizedBox(width: 7),
                                Expanded(child: actions[i])
                              ],
                              const SizedBox(width: 7),
                              SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: DecoratedBox(
                                      decoration: BoxDecoration(
                                          color: colors.soft,
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                      child: BeeIconButton(
                                          onPressed: onMenu,
                                          label: MaterialLocalizations.of(
                                                  context)
                                              .showMenuTooltip,
                                          icon: const BeeLineIcon('Ellipsis',
                                              size: 19))))
                            ]),
                          ])))
                ]))));
  }
}
