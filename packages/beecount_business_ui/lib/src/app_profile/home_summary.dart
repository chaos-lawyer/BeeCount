import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';
import '../shared/money.dart';
import '../shared/summary_metric.dart';

enum BeeHomeSummaryStyle { full, compact, sliding }

class BeeSummaryCard extends StatelessWidget {
  const BeeSummaryCard(
      {super.key,
      required this.title,
      required this.amount,
      required this.incomeLabel,
      required this.income,
      required this.expenseLabel,
      required this.expense,
      this.amountLabel,
      this.amountColor,
      this.incomeColor,
      this.currencyLabel,
      this.prefix,
      this.budget,
      this.style = BeeHomeSummaryStyle.full,
      this.budgetIndicator,
      this.background,
      this.prominent = false,
      this.hidden = false,
      this.onContextTap,
      this.onMonthStep,
      this.monthStepHint = '',
      this.monthStepDistance = BeeVerticalStepper.defaultThreshold,
      this.onAmountTap,
      this.onPrivacyTap,
      this.privacyLabel});
  final String title, amount, incomeLabel, income, expenseLabel, expense;
  final Color? amountColor, incomeColor;
  final String? amountLabel, currencyLabel, prefix, privacyLabel;
  final Widget? budget, background, budgetIndicator;
  final BeeHomeSummaryStyle style;
  final bool hidden, prominent;
  final ValueChanged<int>? onMonthStep;
  final String monthStepHint;
  final double monthStepDistance;

  Widget _monthControl(Widget child) => onMonthStep == null
      ? child
      : Align(
          alignment: AlignmentDirectional.centerStart,
          child: BeeVerticalStepper(
            key: const ValueKey('home-month-stepper'),
            value: title,
            threshold: monthStepDistance,
            onStep: onMonthStep!,
            hint: monthStepHint,
            child: child,
          ),
        );
  final VoidCallback? onContextTap, onPrivacyTap, onAmountTap;
  @override
  Widget build(BuildContext context) => switch (style) {
        BeeHomeSummaryStyle.full =>
          prominent ? _ledgerSummary(context) : _full(context),
        BeeHomeSummaryStyle.compact => _compact(context),
        BeeHomeSummaryStyle.sliding => BeeSurface(
            background: background,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 3),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _compactContext(context, sliding: true),
                  _SlidingSummary(card: this),
                ])),
      };

  /// A translucent skin already supplies its own artwork and foreground
  /// palette. Keep the measurements stable when switching between skins.
  Widget _ledgerSummary(BuildContext context) {
    final theme = Theme.of(context);
    final cards = BeeCardTheme.of(context);
    final ink = cards.surface.a == 1 && background == null;
    final foreground =
        ink ? const Color(0xfff7fbfc) : theme.colorScheme.onSurface;
    final muted =
        ink ? const Color(0xffc3d4d9) : theme.colorScheme.onSurfaceVariant;
    final caption = TextStyle(fontSize: 12, height: 1.35, color: muted);
    Widget metric(String label, String value) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: caption),
            const SizedBox(height: 3),
            BeeMoney(
                amount: value,
                hidden: hidden,
                size: 18,
                lineHeight: 1.25,
                color: foreground,
                alignment: Alignment.centerLeft),
          ],
        );
    return BeeSurface(
      background: ink
          ? DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                  colors: theme.brightness == Brightness.light
                      ? const [
                          Color(0xff142f3e),
                          Color(0xff21525a),
                          Color(0xff36766e)
                        ]
                      : const [
                          Color(0xff102733),
                          Color(0xff193e49),
                          Color(0xff265c5a)
                        ],
                ),
              ),
              child: const CustomPaint(painter: _Honeycomb()),
            )
          : background,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(19, 0, 19, 15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: _monthControl(InkWell(
            onTap: onContextTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                    child: Text(title,
                        style: TextStyle(
                            fontSize: 14,
                            color: foreground,
                            fontWeight: FontWeight.w600))),
                if (onContextTap != null) ...[
                  const SizedBox(width: 6),
                  BeeLineIcon('ChevronDown', size: 15, color: foreground),
                ],
              ]),
            ),
          ))),
          if (currencyLabel != null) Text(currencyLabel!, style: caption),
        ]),
        if (amountLabel != null)
          Row(children: [
            Flexible(child: Text(amountLabel!, style: caption)),
            if (onPrivacyTap != null)
              IconButton(
                  tooltip: privacyLabel,
                  style:
                      IconButton.styleFrom(minimumSize: const Size.square(48)),
                  onPressed: onPrivacyTap,
                  icon: BeeLineIcon(hidden ? 'EyeOff' : 'Eye',
                      size: 17, color: muted)),
          ]),
        InkWell(
          onTap: onAmountTap,
          child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: BeeMoney(
                  amount: amount,
                  prefix: prefix,
                  hidden: hidden,
                  size: 37,
                  lineHeight: 1.16,
                  color: foreground,
                  alignment: Alignment.centerLeft)),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: metric(incomeLabel, income)),
          const SizedBox(width: 8),
          Container(
              width: 1, height: 38, color: foreground.withValues(alpha: .2)),
          const SizedBox(width: 20),
          Expanded(child: metric(expenseLabel, expense)),
        ]),
        if (budget != null) ...[
          const SizedBox(height: 12),
          Divider(height: 1, color: foreground.withValues(alpha: .2)),
          const SizedBox(height: 8),
          if (ink)
            Theme(
                data: theme.copyWith(
                  hintColor: muted,
                  colorScheme: theme.colorScheme.copyWith(
                      onSurface: foreground, error: const Color(0xffffb4a9)),
                  extensions: [
                    ...theme.extensions.values.where((e) => e is! BeeCardTheme),
                    cards.copyWith(soft: foreground.withValues(alpha: .18)),
                  ],
                ),
                child: budget!)
          else
            budget!,
        ],
      ]),
    );
  }

  Widget _full(BuildContext context) => BeeSurface(
      background: background,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 27),
            child: Row(children: [
              Expanded(
                  child: InkWell(
                      onTap: onContextTap,
                      child: Row(children: [
                        Flexible(
                            child: Text(title,
                                style: const TextStyle(fontSize: 13))),
                        if (onContextTap != null) ...[
                          const SizedBox(width: 5),
                          const BeeLineIcon('ChevronDown', size: 14)
                        ]
                      ]))),
              if (currencyLabel != null)
                Text(currencyLabel!,
                    style: TextStyle(
                        fontSize: 11, color: Theme.of(context).hintColor))
            ])),
        const SizedBox(height: 13),
        if (amountLabel != null)
          Row(children: [
            Text(amountLabel!,
                style: TextStyle(
                    fontSize: 12, color: Theme.of(context).hintColor)),
            if (onPrivacyTap != null)
              SizedBox(
                  width: 30,
                  height: 26,
                  child: Semantics(
                      button: true,
                      label: privacyLabel,
                      excludeSemantics: true,
                      onTap: onPrivacyTap,
                      child: IconButton(
                          tooltip: privacyLabel,
                          style: IconButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: onPrivacyTap,
                          icon: BeeLineIcon(hidden ? 'EyeOff' : 'Eye',
                              size: 14, color: Theme.of(context).hintColor))))
          ]),
        const SizedBox(height: 6),
        Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
                onTap: onAmountTap,
                child: BeeMoney(
                    amount: amount,
                    prefix: prefix,
                    hidden: hidden,
                    color: amountColor,
                    size: 36,
                    lineHeight: 1.3))),
        const SizedBox(height: 17),
        Row(children: [
          Expanded(
              child: SummaryMetric(incomeLabel, hidden ? '••••' : income,
                  color: incomeColor,
                  size: 15,
                  labelSize: 11,
                  gap: 4,
                  lineHeight: 1.5)),
          const SizedBox(width: 10),
          Expanded(
              child: SummaryMetric(expenseLabel, hidden ? '••••' : expense,
                  size: 15,
                  labelSize: 11,
                  gap: 4,
                  lineHeight: 1.5,
                  alignEnd: true))
        ]),
        if (budget != null) ...[
          const SizedBox(height: 17),
          Divider(
              height: 1, color: Theme.of(context).dividerColor, thickness: .6),
          const SizedBox(height: 15),
          budget!
        ],
      ]));

  Widget _compactContext(BuildContext context, {bool sliding = false}) =>
      ConstrainedBox(
          constraints: BoxConstraints(minHeight: sliding ? 44 : 32),
          child: Row(children: [
            Expanded(
                child: _monthControl(InkWell(
                    onTap: onContextTap,
                    child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: sliding ? 44 : 32),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                              child: Text(title,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context).hintColor))),
                          if (onContextTap != null) ...[
                            const SizedBox(width: 5),
                            BeeLineIcon('ChevronDown',
                                size: 13, color: Theme.of(context).hintColor)
                          ]
                        ]))))),
            if (currencyLabel != null)
              Text(currencyLabel!,
                  style: TextStyle(
                      fontSize: 10, color: Theme.of(context).hintColor)),
            if (onPrivacyTap != null)
              SizedBox(
                  width: sliding ? 44 : 30,
                  height: sliding ? 44 : 30,
                  child: Semantics(
                      button: true,
                      label: privacyLabel,
                      excludeSemantics: true,
                      onTap: onPrivacyTap,
                      child: IconButton(
                          tooltip: privacyLabel,
                          style: IconButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: onPrivacyTap,
                          icon: BeeLineIcon(hidden ? 'EyeOff' : 'Eye',
                              size: 15, color: Theme.of(context).hintColor))))
          ]));

  Widget _compact(BuildContext context) => BeeSurface(
      background: background,
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 17),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _compactContext(context),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                if (amountLabel != null)
                  Text(amountLabel!,
                      style: TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: Theme.of(context).hintColor)),
                const SizedBox(height: 5),
                InkWell(
                    onTap: onAmountTap,
                    child: BeeMoney(
                        amount: amount,
                        prefix: prefix,
                        hidden: hidden,
                        color: amountColor,
                        size: 34,
                        prefixSize: 16,
                        lineHeight: 1.3,
                        alignment: Alignment.centerLeft))
              ])),
          if (budgetIndicator != null) ...[
            const SizedBox(width: 13),
            budgetIndicator!
          ]
        ]),
        // Keep the approved spacing after removing the visual divider.
        const SizedBox(height: 29),
        Row(children: [
          Expanded(
              child: SummaryMetric(incomeLabel, hidden ? '••••' : income,
                  color: incomeColor,
                  size: 18,
                  labelSize: 11,
                  gap: 5,
                  lineHeight: 1.35,
                  fitValue: true)),
          const SizedBox(width: 18),
          Expanded(
              child: SummaryMetric(expenseLabel, hidden ? '••••' : expense,
                  size: 18,
                  labelSize: 11,
                  gap: 5,
                  lineHeight: 1.35,
                  fitValue: true,
                  alignEnd: true))
        ])
      ]));
}

class _SlidingSummary extends StatefulWidget {
  const _SlidingSummary({required this.card});

  final BeeSummaryCard card;

  @override
  State<_SlidingSummary> createState() => _SlidingSummaryState();
}

class _SlidingSummaryState extends State<_SlidingSummary> {
  final _controller = PageController(keepPage: false);
  int _selected = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(index);
    } else {
      _controller.animateToPage(index,
          duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final metrics = [
      (
        label: card.amountLabel ?? '',
        amount: card.amount,
        color: card.amountColor
      ),
      (label: card.incomeLabel, amount: card.income, color: card.incomeColor),
      (label: card.expenseLabel, amount: card.expense, color: null),
    ];
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context);
    final size = MediaQuery.sizeOf(context).width < 350 ? 26.0 : 30.0;
    final height = scale.scale(12) * 1.4 + scale.scale(size) * 1.2 + 4;
    final accent = theme.colorScheme.primary;
    return Row(children: [
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            height: height,
            child: PageView(
                controller: _controller,
                onPageChanged: (index) => setState(() => _selected = index),
                children: [
                  for (final metric in metrics)
                    Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(metric.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: theme.hintColor)),
                          const SizedBox(height: 2),
                          InkWell(
                              onTap: metric == metrics.first
                                  ? card.onAmountTap
                                  : null,
                              child: BeeMoney(
                                  amount: metric.amount,
                                  color: metric.color,
                                  prefix: card.prefix,
                                  hidden: card.hidden,
                                  size: size,
                                  lineHeight: 1.2,
                                  alignment: Alignment.centerLeft)),
                        ]),
                ])),
        ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 132),
            child: Row(children: [
              for (var index = 0; index < metrics.length; index++)
                Expanded(
                    child: Semantics(
                        button: true,
                        selected: index == _selected,
                        label: metrics[index].label,
                        child: InkWell(
                            onTap: () => _select(index),
                            borderRadius: BorderRadius.circular(9),
                            child: SizedBox(
                                height: 44,
                                child: Center(
                                    child: Container(
                                        width: index == _selected ? 16 : 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                            color: index == _selected
                                                ? accent
                                                : accent.withValues(alpha: .5),
                                            borderRadius:
                                                BorderRadius.circular(9)))))))),
            ])),
      ])),
      if (card.budgetIndicator != null) ...[
        const SizedBox(width: 12),
        card.budgetIndicator!,
      ],
    ]);
  }
}

/// Decorative outlines fade out well before the amount. The parent surface
/// clips the pattern, no extra compositing or image resources are needed.
class _Honeycomb extends CustomPainter {
  const _Honeycomb();

  @override
  void paint(Canvas canvas, Size size) {
    const halfHeight = 20.785;
    final honeycomb = Path();
    for (int col = 0; col < 5; col++) {
      final x = size.width - col * 36;
      for (double y = col.isOdd ? halfHeight : 0;
          y < size.height + halfHeight;
          y += 2 * halfHeight) {
        honeycomb.moveTo(x - 24, y);
        honeycomb.relativeLineTo(12, -halfHeight);
        honeycomb.relativeLineTo(24, 0);
        honeycomb.relativeLineTo(12, halfHeight);
      }
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0x26d5f0ec), Color(0x00b2dce0)],
        stops: [0, .8],
      ).createShader(Rect.fromLTWH(size.width - 168, 0, 168, size.height));
    canvas.drawPath(honeycomb, stroke);
  }

  @override
  bool shouldRepaint(_Honeycomb oldDelegate) => false;
}
