import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';
import '../shared/money.dart';

class BeeBudgetCard extends StatelessWidget {
  const BeeBudgetCard(
      {super.key,
      required this.title,
      required this.spentLabel,
      required this.spent,
      required this.remainingLabel,
      required this.remaining,
      required this.progress,
      required this.onTap,
      this.overBudget = false,
      this.warning});
  final String title, spentLabel, spent, remainingLabel, remaining;
  final double progress;
  final VoidCallback onTap;
  final bool overBudget;
  final String? warning;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = BeeCardTheme.of(context);
    final clamped = progress.isFinite ? progress.clamp(0.0, 1.0) : 0.0;
    final pct = progress.isFinite ? (progress * 100).round() : 0;
    final accent =
        overBudget ? theme.colorScheme.error : theme.colorScheme.primary;
    return BeeSurface(
        padding: EdgeInsets.zero,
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
                                    accent.withValues(alpha: .10),
                                    accent.withValues(alpha: .02),
                                    Colors.transparent,
                                  ]))))),
              InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(22),
                  child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Text(title,
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600))),
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                      color: accent.withValues(alpha: .12),
                                      borderRadius: BorderRadius.circular(999)),
                                  child: Text('$pct%',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: accent)))
                            ]),
                            const SizedBox(height: 14),
                            Row(children: [
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(spentLabel,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: theme.hintColor)),
                                    const SizedBox(height: 2),
                                    BeeMoney(amount: spent, size: 23)
                                  ])),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                    Text(remainingLabel,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: theme.hintColor)),
                                    const SizedBox(height: 2),
                                    BeeMoney(amount: remaining, size: 23)
                                  ]))
                            ]),
                            const SizedBox(height: 14),
                            ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                    minHeight: 8,
                                    value: clamped,
                                    backgroundColor: colors.soft,
                                    color: accent)),
                            if (warning != null) ...[
                              const SizedBox(height: 12),
                              BeeStatus(
                                  label: warning!,
                                  tone: overBudget
                                      ? BeeTone.error
                                      : BeeTone.warning)
                            ]
                          ])))
            ])));
  }
}
