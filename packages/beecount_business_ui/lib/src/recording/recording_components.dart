import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

/// Recording navigation has no draft or repository ownership.
class RecordingHeader extends StatelessWidget {
  const RecordingHeader(
      {super.key,
      required this.labels,
      required this.selectedIndex,
      required this.onChanged,
      required this.backLabel,
      required this.onBack,
      this.position,
      this.moreLabel,
      this.onMore,
      this.height = 50})
      : assert(labels.length == 3);

  final List<String> labels;
  final int selectedIndex;
  final Animation<double>? position;
  final ValueChanged<int> onChanged;
  final String backLabel;
  final VoidCallback onBack;
  final String? moreLabel;
  final VoidCallback? onMore;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
      height: height,
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            BeeIconButton(
                label: backLabel,
                icon: Theme.of(context).platform == TargetPlatform.android
                    ? const Icon(Icons.arrow_back_rounded, size: 23)
                    : const BeeLineIcon('ChevronLeft', size: 22),
                onPressed: onBack),
            Expanded(
                child: Align(
                    alignment: Alignment.bottomCenter,
                    heightFactor: 1,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 240),
                        child: BeeSegmented<int>(
                            dense: true,
                            emphasize: Theme.of(context).platform ==
                                TargetPlatform.android,
                            position: position,
                            items: [
                              for (var i = 0; i < labels.length; i++)
                                BeeSegment(i, labels[i])
                            ],
                            value: selectedIndex,
                            onChanged: onChanged)))),
            Visibility(
                visible: onMore != null,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: BeeIconButton(
                    label: moreLabel ?? '',
                    icon: const BeeLineIcon('Ellipsis', size: 22),
                    onPressed: onMore)),
          ])));
}

/// Keep both columns tight so a short value cannot leave trailing empty space.
class RecordingConversionSummary extends StatelessWidget {
  const RecordingConversionSummary(
      {super.key,
      required this.label,
      required this.value,
      required this.onTap,
      this.isError = false});
  final String label, value;
  final VoidCallback onTap;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final compactValue = label.isEmpty;
    final valueText = Text(value,
        key: const ValueKey('recording-conversion-value'),
        maxLines: 1,
        overflow: compactValue ? TextOverflow.visible : TextOverflow.ellipsis,
        textAlign: TextAlign.right,
        style: TextStyle(
            fontSize: 12,
            height: 1.2,
            color: isError ? Theme.of(context).colorScheme.error : null));
    final valueRow = Row(
        mainAxisSize: label.isEmpty ? MainAxisSize.min : MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
              child: compactValue
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: valueText)
                  : valueText),
          const SizedBox(width: 4),
          BeeLineIcon('ChevronRight',
              key: const ValueKey('recording-conversion-chevron'),
              size: 13,
              color: Theme.of(context).hintColor),
        ]);
    return InkWell(
        onTap: onTap,
        child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 18),
            child: label.isEmpty
                ? valueRow
                : Row(children: [
                    Expanded(
                        child: Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11,
                                height: 1.2,
                                color: Theme.of(context).hintColor))),
                    const SizedBox(width: 8),
                    Expanded(flex: 2, child: valueRow),
                  ])));
  }
}

class _AmountHint extends StatelessWidget {
  const _AmountHint(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final hintStyle = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(fontSize: 11, color: Theme.of(context).hintColor);
    // 常规提示直接缩放一屏完整可见；超长精确展开串（如 1e308）改用横向滚动避免缩到无法辨认。
    final child = Text(text, maxLines: 1, style: hintStyle);
    return text.length > 40
        ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: child)
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: child);
  }
}

/// Inline note, right-aligned amount and a single strip of recording controls.
/// Extra space is used only for active calculations and currency conversion.
class RecordingCompactBar extends StatelessWidget {
  static const _dividerHeight = 1.0;
  static const _inputHeight = 48.0;
  static const _toolbarHeight = 48.0;
  static const inputExtent = _dividerHeight + _inputHeight;
  static const baseHeight = inputExtent + _toolbarHeight;

  const RecordingCompactBar({
    super.key,
    required this.note,
    required this.amount,
    this.amountColor,
    required this.symbol,
    required this.date,
    required this.tools,
    this.categoryLabel,
    required this.attachment,
    this.currency,
    this.compact = false,
    this.account,
    this.hint,
    this.conversion,
    this.categoryAction,
  });

  final String amount, symbol;
  final Color? amountColor;
  final String? categoryLabel;
  final bool compact;
  final String? hint;
  final Widget note, date, tools, attachment;
  final Widget? currency, account, conversion, categoryAction;

  Widget _input(BuildContext context, BoxConstraints constraints) {
    final style = Theme.of(context).textTheme.titleLarge?.copyWith(color: amountColor);
    return Row(children: [
      Expanded(child: note),
      const SizedBox(width: 6),
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: constraints.maxWidth * .68),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (currency != null) ...[currency!, const SizedBox(width: 6)],
          Flexible(
              child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (categoryLabel != null &&
                    Theme.of(context).platform != TargetPlatform.android)
                  _SelectedCategory(categoryLabel!),
                if (currency == null) ...[
                  Text(symbol, style: style?.copyWith(fontSize: 16)),
                  const SizedBox(width: 4),
                ],
                Text(amount,
                    key: const ValueKey('recording-amount'),
                    maxLines: 1,
                    style: style?.copyWith(
                        fontSize: 30,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontWeight: FontWeight.w600)),
              ],
            ),
          )),
        ]),
      ),
    ]);
  }

  Widget _toolbar(BuildContext context, BoxConstraints constraints) {
    // Keep More reachable even when every tool is pinned. Only the
    // contents to its left scroll, with free space between metadata and tools.
    return Row(key: const ValueKey('recording-toolbar'), children: [
      Expanded(
        child: LayoutBuilder(
            builder: (context, viewport) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: viewport.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          if (account != null) ...[
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * .34),
                              child: account!,
                            ),
                            const SizedBox(width: 6),
                          ],
                          date,
                          const SizedBox(width: 4),
                        ]),
                        tools,
                      ],
                    ),
                  ),
                )),
      ),
      SizedBox(width: 48, child: attachment),
    ]);
  }

  @override
  Widget build(BuildContext context) => Material(
        key: const ValueKey('recording-details'),
        type: MaterialType.transparency,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Divider(
              key: const ValueKey('recording-input-divider'),
              height: _dividerHeight,
              thickness: .6,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: .14)),
          SizedBox(height: _inputHeight, child: LayoutBuilder(builder: _input)),
          if (hint != null || conversion != null)
            SizedBox(
              height: conversion == null ? 20 : (compact ? 22 : 30),
              child: Row(children: [
                if (hint != null)
                  Expanded(
                      child: Align(
                    alignment: conversion == null
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: _AmountHint(hint!),
                  )),
                if (hint != null && conversion != null)
                  const SizedBox(width: 8),
                if (conversion != null)
                  Expanded(
                      child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: conversion!,
                  )),
              ]),
            ),
          SizedBox(
              height: _toolbarHeight,
              child: Row(children: [
                Expanded(child: LayoutBuilder(builder: _toolbar)),
                if (categoryAction != null) categoryAction!,
              ])),
        ]),
      );
}

class _SelectedCategory extends StatelessWidget {
  const _SelectedCategory(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 78),
        child: Tooltip(
            message: label,
            child: Text('$label · ',
                key: const ValueKey('recording-final-category'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall)),
      );
}

class RecordingAmountCard extends StatelessWidget {
  const RecordingAmountCard(
      {super.key,
      required this.currency,
      required this.ledger,
      required this.amount,
      this.amountColor,
      this.categoryLabel,
      this.hint,
      required this.symbol,
      this.recordedAmountHint,
      this.conversion,
      this.compact = false,
      this.singleAuxiliaryRow = false});
  final Widget currency;
  final Widget ledger;
  final String amount;
  final Color? amountColor;
  final String? categoryLabel;
  final String? hint;
  final String symbol;
  final String? recordedAmountHint;
  final Widget? conversion;
  final bool compact;
  final bool singleAuxiliaryRow;

  @override
  Widget build(BuildContext context) {
    final amountLine = FittedBox(
        alignment: Alignment.centerLeft,
        fit: BoxFit.scaleDown,
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              if (categoryLabel != null &&
                  Theme.of(context).platform != TargetPlatform.android)
                _SelectedCategory(categoryLabel!),
              if (!compact) ...[
                Text(symbol, style: TextStyle(fontSize: 21, color: amountColor)),
                const SizedBox(width: 6),
              ],
              Text(amount,
                  key: const ValueKey('recording-amount'),
                  maxLines: 1,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: amountColor,
                      fontSize: compact ? 28 : 33,
                      fontWeight: FontWeight.w600)),
            ]));
    final hintText =
        recordedAmountHint ?? (!compact && conversion == null ? hint : null);
    return BeeSurface(
        padding: EdgeInsets.fromLTRB(compact ? 12 : 16, compact ? 0 : 9,
            compact ? 12 : 16, compact ? 0 : 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (compact)
              SizedBox(
                  height: 44,
                  child: Row(children: [
                    currency,
                    const SizedBox(width: 8),
                    Expanded(child: amountLine),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 92),
                        child: ledger),
                  ]))
            else ...[
              SizedBox(
                  height: 32,
                  child: Row(children: [
                    currency,
                    const SizedBox(width: 12),
                    Expanded(child: ledger)
                  ])),
              SizedBox(height: 44, child: amountLine),
            ],
            if (singleAuxiliaryRow &&
                recordedAmountHint != null &&
                conversion != null)
              SizedBox(
                height: compact ? 18 : 30,
                child: Row(children: [
                  Expanded(
                      child: Align(
                          alignment: Alignment.centerLeft,
                          child: _AmountHint(recordedAmountHint!))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Align(
                          alignment: Alignment.centerRight,
                          child: conversion!)),
                ]),
              )
            else ...[
              if (hintText != null)
                SizedBox(
                  height: compact || conversion != null ? 18 : 30,
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: _AmountHint(hintText)),
                ),
              if (conversion != null)
                SizedBox(height: compact ? 18 : 30, child: conversion),
            ],
          ],
        ));
  }
}

/// Fixed form above the keypad. Slots keep data and editing in the host app.
class RecordingDetailsCard extends StatelessWidget {
  const RecordingDetailsCard(
      {super.key,
      required this.note,
      required this.date,
      required this.tags,
      required this.attachment,
      this.account,
      this.time,
      this.noteToggle,
      this.categoryAction,
      this.tagsOnSeparateRow = false,
      this.noteExpanded = true});
  final Widget note, date, tags, attachment;
  final Widget? account, noteToggle, time;
  final Widget? categoryAction;
  final bool noteExpanded;
  final bool tagsOnSeparateRow;

  @override
  Widget build(BuildContext context) => BeeSurface(
      key: const ValueKey('recording-details'),
      borderRadius: BorderRadius.circular(noteExpanded ? 18 : 15),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (noteExpanded) ...[
          SizedBox(
              height: 44,
              child: Row(children: [
                Expanded(child: note),
                if (time != null) time!,
                if (noteToggle != null) noteToggle!,
                attachment,
              ])),
          Divider(
              height: 1,
              thickness: .6,
              color: Theme.of(context).dividerColor.withValues(alpha: .2)),
        ],
        SizedBox(
            height: 44,
            child: Row(children: [
              if (!noteExpanded && noteToggle != null) noteToggle!,
              if (account != null) Expanded(child: account!),
              if (account != null || (!noteExpanded && noteToggle != null))
                const SizedBox(width: 4),
              if (categoryAction == null) date else Flexible(child: date),
              const SizedBox(width: 4),
              if (!tagsOnSeparateRow)
                if (noteExpanded || account == null || categoryAction != null)
                  Expanded(child: tags)
                else
                  Flexible(child: tags),
              if (!noteExpanded) attachment,
              if (categoryAction != null) categoryAction!,
            ])),
        if (tagsOnSeparateRow)
          Align(alignment: Alignment.centerRight, child: tags),
      ]));
}

/// The app resolves built-in/custom images; this tile only handles presentation.
class RecordingCategoryTile extends StatefulWidget {
  const RecordingCategoryTile(
      {super.key,
      required this.label,
      required this.icon,
      required this.onTap,
      this.selected = false,
      this.automatic = false,
      this.expanded = false,
      this.hasChildren = false,
      this.imageIcon = false,
      this.compact = false});
  final bool compact;
  final String label;
  final Widget icon;
  final VoidCallback? onTap;
  final bool selected;
  final bool automatic;
  final bool expanded;
  final bool hasChildren;
  final bool imageIcon;

  static Duration expansionDuration(BuildContext context, bool opening) =>
      BeeMotion.duration(context, opening ? BeeMotion.expand : BeeMotion.fade);

  static const _iconExtent = 34.0;
  static const _labelGap = 4.0;
  static double _minimumHeight(bool compact) => compact ? 61 : 64;
  static double _verticalPadding(bool compact) => compact ? 3 : 6;
  static TextStyle? _labelStyle(
          BuildContext context, bool compact, bool selected) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: Theme.of(context).platform == TargetPlatform.android
              ? 12
              : (compact ? 10 : 11),
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400);

  static double heightFor(
    BuildContext context,
    String label, {
    required double width,
    required bool compact,
    bool selected = false,
  }) {
    final defaults = DefaultTextStyle.of(context);
    var style = defaults.style.merge(_labelStyle(context, compact, selected));
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      textHeightBehavior: defaults.textHeightBehavior ??
          DefaultTextHeightBehavior.maybeOf(context),
      maxLines: 1,
      ellipsis: '\u2026',
    )..layout(maxWidth: width);
    final height = _verticalPadding(compact) * 2 +
        _iconExtent +
        _labelGap +
        painter.height;
    painter.dispose();
    return height > _minimumHeight(compact) ? height : _minimumHeight(compact);
  }

  @override
  State<RecordingCategoryTile> createState() => _RecordingCategoryTileState();
}

class _RecordingCategoryTileState extends State<RecordingCategoryTile> {
  int? _pointer;
  Offset _origin = Offset.zero;

  void _release(int pointer) {
    if (pointer == _pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final android = Theme.of(context).platform == TargetPlatform.android;
    final base = android ? Colors.transparent : BeeCardTheme.of(context).soft;
    final fill = android ? colors.primaryContainer : colors.primary;
    final activeInk = android ? colors.onPrimaryContainer : colors.onPrimary;
    final reduced = BeeMotion.reduced(context);
    final enabled = widget.onTap != null;
    final pressed = enabled && _pointer != null && !reduced;
    final compact = widget.compact;
    final radius = BorderRadius.circular(12);
    // The pointer may begin a scroll, before InkWell has won the tap gesture.
    // Preview the press immediately without changing the hit box or selection.
    return Semantics(
      selected: widget.selected,
      enabled: enabled,
      button: true,
      child: Listener(
        onPointerDown: !enabled || reduced
            ? null
            : (event) {
                if (_pointer != null) return;
                _origin = event.position;
                setState(() => _pointer = event.pointer);
              },
        onPointerMove: (event) {
          if ((event.position - _origin).distance > kTouchSlop) {
            _release(event.pointer);
          }
        },
        onPointerUp: (event) => _release(event.pointer),
        onPointerCancel: (event) => _release(event.pointer),
        child: InkWell(
          onTap: widget.onTap,
          onTapCancel: () {
            if (_pointer != null) _release(_pointer!);
          },
          borderRadius: BorderRadius.circular(14),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: RecordingCategoryTile._minimumHeight(compact),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: RecordingCategoryTile._verticalPadding(compact),
              ),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(reduced),
                duration: BeeMotion.duration(context, BeeMotion.color),
                curve: BeeMotion.curve,
                tween: Tween(
                    end: widget.selected && (android || !widget.automatic)
                        ? 1.0
                        : 0.0),
                child: widget.icon,
                builder: (context, t, icon) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: pressed ? .96 : 1,
                      duration: pressed
                          ? Duration.zero
                          : BeeMotion.duration(context, BeeMotion.release),
                      curve: BeeMotion.curve,
                      child: Container(
                        width: android && !widget.imageIcon
                            ? 43
                            : RecordingCategoryTile._iconExtent,
                        height: RecordingCategoryTile._iconExtent,
                        decoration: BoxDecoration(
                          color: Color.lerp(base, fill, t),
                          borderRadius: radius,
                        ),
                        // Keep the same render structure while changing from the
                        // outlined default to a user selection. Replacing this
                        // wrapper would remount the animated expansion arrow.
                        foregroundDecoration: BoxDecoration(
                          border: Border.all(
                            width: 2,
                            color: colors.primary.withValues(
                                alpha: !android && widget.automatic
                                    ? .55
                                    : widget.imageIcon
                                        ? t
                                        : 0),
                          ),
                          borderRadius: radius,
                        ),
                        child: Stack(children: [
                          Center(
                            child: IconTheme.merge(
                              data: IconThemeData(
                                color: Color.lerp(
                                    android
                                        ? colors.onSurfaceVariant
                                        : colors.onSurface,
                                    activeInk,
                                    t),
                              ),
                              child: icon!,
                            ),
                          ),
                          if (widget.hasChildren)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: AnimatedRotation(
                                turns: widget.expanded ? .5 : 0,
                                duration:
                                    RecordingCategoryTile.expansionDuration(
                                        context, widget.expanded),
                                curve: BeeMotion.curve,
                                child: Icon(Icons.keyboard_arrow_down,
                                    size: 13,
                                    color: Color.lerp(
                                        colors.onSurfaceVariant, activeInk, t)),
                              ),
                            ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: RecordingCategoryTile._labelGap),
                    Text(widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RecordingCategoryTile._labelStyle(
                                context, compact, widget.selected)
                            ?.copyWith(
                                color: android
                                    ? Color.lerp(colors.onSurface, activeInk, t)
                                    : null,
                                fontWeight: FontWeight.lerp(
                                    FontWeight.w400, FontWeight.w600, t))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RecordingSubcategoryChip extends StatelessWidget {
  const RecordingSubcategoryChip(
      {super.key,
      required this.label,
      required this.icon,
      required this.selected,
      required this.onTap,
      this.detail,
      this.selectedAnchorKey,
      this.inlineDetail,
      this.wrapLabel = false});
  final String label;
  final Widget icon;
  final bool selected;
  final String? detail;
  final String? inlineDetail;
  final Key? selectedAnchorKey;
  final bool wrapLabel;
  final VoidCallback? onTap;

  static TextStyle? _labelStyle(BuildContext context, bool selected) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400);

  static TextSpan _labelText(
          BuildContext context, String label, String? inlineDetail,
          {TextStyle? style}) =>
      TextSpan(
        text: label,
        style: style,
        children: [
          if (inlineDetail != null)
            TextSpan(
              text: '\u00a0$inlineDetail',
              style:
                  TextStyle(fontSize: 10, color: Theme.of(context).hintColor),
            ),
        ],
      );

  /// Measures the same caption shown by the chip, including an inline detail.
  static TextPainter labelPainter(BuildContext context, String label,
      {String? inlineDetail, bool selected = false, int? maxLines}) {
    final defaults = DefaultTextStyle.of(context);
    var style = defaults.style.merge(_labelStyle(context, selected));
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    return TextPainter(
      text: _labelText(context, label, inlineDetail, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      textHeightBehavior: defaults.textHeightBehavior ??
          DefaultTextHeightBehavior.maybeOf(context),
      maxLines: maxLines,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detailText = detail;
    final labelRow = Row(mainAxisSize: MainAxisSize.min, children: [
      icon,
      const SizedBox(width: 5),
      Flexible(
          child: Text.rich(_labelText(context, label, inlineDetail),
              maxLines: wrapLabel ? null : 1,
              overflow:
                  wrapLabel ? TextOverflow.visible : TextOverflow.ellipsis,
              style: _labelStyle(context, selected))),
    ]);
    final content = detailText == null
        ? labelRow
        : Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              labelRow,
              const SizedBox(height: 2),
              Text(detailText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 10, height: 1.2, color: theme.hintColor)),
            ],
          );
    final surface = BeeCardTheme.of(context).surface;
    final radius = BorderRadius.circular(12);
    return Semantics(
      selected: selected,
      enabled: onTap != null,
      button: true,
      child: AnimatedContainer(
        key: ValueKey(BeeMotion.reduced(context)),
        duration: BeeMotion.duration(context, BeeMotion.color),
        curve: BeeMotion.curve,
        decoration: BoxDecoration(
          color: selected ? surface : surface.withValues(alpha: 0),
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
                // Keep the animated background mounted when the anchor moves.
                key: selected ? selectedAnchorKey : null,
                padding: EdgeInsets.symmetric(
                    horizontal: wrapLabel ? 6 : 7, vertical: 7),
                child: content),
          ),
        ),
      ),
    );
  }
}

/// Passing both action slots folds the actions into the bottom row. Calculations
/// and submission stay with the host so the same keys can edit adjustments.
class RecordingKeypad extends StatelessWidget {
  static const _rowGap = 5.0;

  static double heightFor({required bool compact, double scale = 1.0}) =>
      4 * (compact ? 48.0 : 52.0) * scale + 3 * _rowGap;

  const RecordingKeypad(
      {super.key,
      required this.onDigit,
      required this.onOperator,
      required this.onBackspace,
      required this.onClear,
      required this.deleteLabel,
      this.bottomLeft,
      this.bottomRight,
      this.keyPrefix = 'recording-key-',
      this.heightScale = 1.0,
      this.compact = false})
      : assert((bottomLeft == null) == (bottomRight == null));
  final bool compact;
  final ValueChanged<String> onDigit;
  final ValueChanged<String> onOperator;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final double heightScale;
  final String deleteLabel, keyPrefix;
  final Widget? bottomLeft, bottomRight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = BeeCardTheme.of(context);
    final integrated = bottomLeft != null;

    Widget key(String value) {
      final op = '+-÷×'.contains(value);
      final alternate = integrated
          ? switch (value) {
              '+' => '×',
              '-' => '÷',
              _ => null,
            }
          : null;
      void tap() {
        if (value == '⌫') {
          onBackspace();
        } else if (op) {
          onOperator(value);
        } else {
          onDigit(value);
        }
      }

      final VoidCallback? hold = value == '⌫'
          ? onClear
          : alternate == null
              ? null
              : () => onOperator(alternate);
      final radius = BorderRadius.circular(12);
      final tinted = op && !integrated;
      return Semantics(
        label: value == '⌫' ? deleteLabel : value,
        excludeSemantics: true,
        onTap: tap,
        onLongPress: hold,
        onLongPressHint: alternate,
        button: true,
        child: Material(
          color: tinted
              ? Color.alphaBlend(
                  theme.colorScheme.primary.withValues(alpha: .12),
                  colors.surface)
              : colors.surface,
          elevation: integrated ? 0 : .3,
          shadowColor: Colors.black.withValues(alpha: .08),
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: BeePressable(
            key: ValueKey('$keyPrefix$value'),
            borderRadius: radius,
            pressedScale: 0.97,
            releaseDuration: const Duration(milliseconds: 80),
            overlayColor: theme.colorScheme.onSurface.withValues(
                alpha: theme.brightness == Brightness.dark ? .14 : .08),
            onLongPress: hold,
            onTap: tap,
            child: Stack(alignment: Alignment.center, children: [
              if (value == '⌫')
                const BeeLineIcon('Delete', size: 20)
              else
                Text(value == '-' ? '−' : value,
                    style: TextStyle(
                        color: tinted
                            ? Color.lerp(theme.colorScheme.primary,
                                theme.colorScheme.onSurface, .42)
                            : theme.colorScheme.onSurface,
                        fontSize: op
                            ? 25
                            : compact
                                ? 23
                                : 24,
                        fontWeight: FontWeight.w500)),
              if (alternate != null)
                PositionedDirectional(
                  top: 3,
                  end: 8,
                  child: Text(alternate,
                      style: TextStyle(
                          fontSize: 12, height: 1.1, color: theme.hintColor)),
                ),
            ]),
          ),
        ),
      );
    }

    final rows = integrated
        ? [
            [key('1'), key('2'), key('3'), key('⌫')],
            [key('4'), key('5'), key('6'), key('-')],
            [key('7'), key('8'), key('9'), key('+')],
            [bottomLeft!, key('0'), key('.'), bottomRight!],
          ]
        : [
            [key('7'), key('8'), key('9'), key('÷')],
            [key('4'), key('5'), key('6'), key('×')],
            [key('1'), key('2'), key('3'), key('-')],
            [key('.'), key('0'), key('⌫'), key('+')],
          ];
    // When a short viewport caps the pad, share the remaining height equally.
    return SizedBox(
        height: integrated
            ? heightFor(compact: compact, scale: heightScale)
            : 4 * (compact ? 44.0 : 46.0) * heightScale + 3 * _rowGap,
        child: Column(children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const SizedBox(height: _rowGap),
            Expanded(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (column, button) in row.indexed) ...[
                      if (column > 0) const SizedBox(width: 5),
                      Expanded(child: button),
                    ],
                  ]),
            ),
          ],
        ]));
  }
}

/// Same size as a digit key, including for translated labels and large fonts.
class RecordingKeypadAction extends StatelessWidget {
  const RecordingKeypadAction({
    super.key,
    this.buttonKey,
    required this.label,
    required this.onPressed,
    this.onLongPress,
    this.primary = false,
    this.saving = false,
  });
  final Key? buttonKey;
  final String label;
  final VoidCallback? onPressed, onLongPress;
  final bool primary, saving;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = BeeCardTheme.of(context).surface;
    final enabled = onPressed != null;
    final foreground = enabled
        ? (primary ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface)
        : theme.hintColor;
    final background = enabled
        ? (primary ? theme.colorScheme.primary : surface)
        : (primary
            ? Color.alphaBlend(
                theme.colorScheme.primary.withValues(alpha: .4), surface)
            : surface);
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: background,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: BeePressable(
          key: buttonKey,
          borderRadius: radius,
          pressedScale: 0.97,
          releaseDuration: const Duration(milliseconds: 80),
          overlayColor: foreground.withValues(alpha: primary ? .14 : .08),
          onTap: onPressed,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: saving
                  ? SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                          color: foreground, strokeWidth: 2))
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label,
                          maxLines: 1,
                          style: TextStyle(
                            color: foreground,
                            fontSize: label == '=' ? 24 : 16,
                            fontWeight:
                                primary ? FontWeight.w600 : FontWeight.w500,
                          ))),
            ),
          ),
        ),
      ),
    );
  }
}
