import 'dart:math' as math;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'transaction_fields.dart';
import 'transaction_presentation.dart';
import 'transaction_row_layout.dart';
import 'transaction_swipe.dart';
export 'transaction_fields.dart';
export 'transaction_swipe.dart' show BeeTransactionSwipeAction;

/// C3 transaction presentation: ordinary rows use two lines, complex rows at
/// most three. The host supplies original values, preferences and callbacks.
class BeeTransactionRow extends StatelessWidget {
  const BeeTransactionRow(
      {super.key,
      required this.title,
      required this.amount,
      required this.icon,
      required this.onCategoryTap,
      required this.onTap,
      this.subtitle,
      this.happenedAt,
      this.showTime = false,
      this.compact = false,
      this.journal = false,
      this.amountColor,
      this.horizontalInset,
      this.incomeIsRed = true,
      this.showFullDate = false,
      this.accountName,
      this.categoryLabel,
      this.categoryActionLabel,
      this.ledgerName,
      this.note,
      this.detailsNote,
      this.onTagTap,
      this.onMoreTagsTap,
      this.onAttachmentTap,
      this.converted,
      this.tags = const [],
      this.onMenu,
      this.onDeleteRequested,
      this.shortSwipeLeft,
      this.swipeLeft,
      this.shortSwipeRight,
      this.swipeRight,
      this.deleteLabel,
      this.selected,
      this.onSelected,
      this.hidden = false,
      this.hasAttachment = false,
      this.kind = BeeTransactionKind.expense,
      this.readOnly = false,
      this.statusLabels = const [],
      this.statusColors = const {},
      this.attachmentCount = 0,
      this.labels = const BeeTransactionRowLabels(),
      this.onMoreFieldsTap});
  final String title, amount;
  final String? subtitle,
      converted,
      deleteLabel,
      note,
      detailsNote,
      accountName,
      categoryLabel,
      categoryActionLabel,
      ledgerName;
  final DateTime? happenedAt;
  final Color? amountColor;

  /// Containers that already provide list gutters can align rows to headers.
  final double? horizontalInset;
  final bool showTime, showFullDate, incomeIsRed, compact, journal;
  final ValueChanged<BeeTagData>? onTagTap;
  final VoidCallback? onMoreTagsTap, onAttachmentTap, onMoreFieldsTap;
  final Widget icon;
  final List<BeeTagData> tags;
  final VoidCallback? onCategoryTap, onTap;
  final VoidCallback? onMenu;
  final Future<void> Function()? onDeleteRequested;
  final BeeTransactionSwipeAction? shortSwipeLeft,
      swipeLeft,
      shortSwipeRight,
      swipeRight;
  final bool? selected;
  final ValueChanged<bool>? onSelected;
  final bool hidden, hasAttachment, readOnly;
  final BeeTransactionKind kind;
  final List<String> statusLabels;
  final Map<String, Color> statusColors;
  final int attachmentCount;
  final BeeTransactionRowLabels labels;

  String? get _account => accountName ?? subtitle;
  bool get _hasAttachment => hasAttachment || attachmentCount > 0;
  String get _attachmentText => attachmentCount > 0 ? '$attachmentCount' : '';

  /// A real field disclosure, including values folded by density. Opening it
  /// never edits/selects the transaction, even in read-only or batch mode.
  void _showFields(BuildContext context) {
    if (onMoreFieldsTap != null) {
      onMoreFieldsTap!();
      return;
    }
    void follow(VoidCallback action) {
      Navigator.pop(context);
      action();
    }

    final time = happenedAt?.toIso8601String().replaceFirst('T', ' ');
    showBeeSheet<void>(context,
        title: labels.fieldsTitle,
        child: BeeTransactionFields(fields: [
          BeeTransactionField(
              label: labels.amount, value: hidden ? '••••' : amount),
          if (converted != null)
            BeeTransactionField(
                label: labels.converted, value: hidden ? '••••' : converted!),
          BeeTransactionField(
              label: labels.category,
              value: categoryLabel ?? categoryActionLabel ?? title),
          if (_account?.isNotEmpty == true)
            BeeTransactionField(label: labels.account, value: _account!),
          if (ledgerName?.isNotEmpty == true)
            BeeTransactionField(label: labels.ledger, value: ledgerName!),
          if (detailsNote?.isNotEmpty == true || note?.isNotEmpty == true)
            BeeTransactionField(
                label: labels.note, value: detailsNote ?? note!),
          if (time != null)
            BeeTransactionField(label: labels.time, value: time),
          if (statusLabels.isNotEmpty)
            BeeTransactionField(
                label: labels.rules, value: statusLabels.join(' · ')),
          if (readOnly)
            BeeTransactionField(label: labels.access, value: labels.readOnly),
          if (tags.isNotEmpty)
            BeeTransactionField(
                label: labels.tags,
                value: tags.map((t) => t.label).join(' · '),
                onTap: () => follow(() => _showTags(context))),
          if (_hasAttachment)
            BeeTransactionField(
                label: labels.attachments,
                value: _attachmentText.isEmpty
                    ? labels.attachments
                    : _attachmentText,
                onTap: onAttachmentTap == null
                    ? null
                    : () => follow(onAttachmentTap!)),
        ]));
  }

  void _showTags(BuildContext context) {
    if (onMoreTagsTap != null) {
      onMoreTagsTap!();
      return;
    }
    showBeeSheet<void>(context,
        title: labels.tags,
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final tag in tags)
            BeeInlineLabel(
                label: tag.label,
                foreground: tag.color,
                background: tag.color.withValues(alpha: .12),
                onTap: onTagTap == null
                    ? null
                    : () {
                        Navigator.pop(context);
                        onTagTap!(tag);
                      })
        ]));
  }

  InlineSpan _amountSpan(TextStyle style) {
    if (hidden) return TextSpan(text: '••••', style: style);
    final parts = RegExp(r'^([+−-]?)([^0-9]*)([0-9][0-9,]*(?:\.[0-9]+)?)$')
        .firstMatch(amount);
    if (parts == null) return TextSpan(text: amount, style: style);
    return TextSpan(style: style, children: [
      TextSpan(text: parts[1]),
      if (parts[2]!.isNotEmpty)
        TextSpan(
            text: parts[2],
            style: const TextStyle(fontSize: 12, letterSpacing: -.1)),
      TextSpan(text: parts[3]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = BeeCardTheme.of(context);
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final inherited = DefaultTextStyle.of(context).style;
    TextStyle style(double size,
            {Color? color, FontWeight? weight, double height = 1.3}) =>
        inherited.copyWith(
            fontSize: size,
            height: height,
            color: color ?? theme.hintColor,
            fontWeight: weight ?? FontWeight.w400,
            letterSpacing: 0);
    final daily = journal && !compact;
    final primaryStyle = style(daily ? 15 : 14,
        color: theme.colorScheme.onSurface,
        weight: daily ? FontWeight.w600 : FontWeight.w500);
    final secondaryStyle = style(daily ? 12 : 10.5);
    final smallStyle = style(10, height: 1.2);
    final timestampStyle = style(daily ? 12 : 9.5);
    final moneyStyle = style(daily ? 17 : 16,
            color: amountColor ??
                beeTransactionColor(context, kind, incomeIsRed: incomeIsRed),
            weight: FontWeight.w600,
            height: 1.25)
        .copyWith(
            letterSpacing: -.25,
            fontFeatures: const [FontFeature.tabularFigures()]);
    final moneySpan = _amountSpan(moneyStyle);
    InlineSpan titleSpan(bool wide) => TextSpan(
            text: title,
            style: wide ? primaryStyle.copyWith(fontSize: 13) : primaryStyle,
            children: [
              if (note?.isNotEmpty == true && note != title)
                TextSpan(
                    text: daily ? '  $note' : ' ($note)',
                    style: style(daily ? 13 : 11)),
            ]);
    double spanWidth(InlineSpan span) {
      final painter = TextPainter(
          text: span, textDirection: direction, textScaler: scaler, maxLines: 1)
        ..layout();
      return painter.width;
    }

    double measure(String text, TextStyle textStyle) =>
        spanWidth(TextSpan(text: text, style: textStyle));
    final timestamp = formatBeeTransactionTimestamp(happenedAt,
        showTime: showTime || compact, showFullDate: showFullDate);
    final time =
        daily && !showFullDate ? timestamp?.substring(0, 5) : timestamp;
    final account = _account?.isNotEmpty == true ? _account : null;
    double tagWidth(BeeTagData tag, {bool capped = true}) => capped
        ? math.min(84, measure(tag.label, smallStyle) + 10)
        : measure(tag.label, smallStyle) + 10;
    double tagsWidth(int limit, {bool capped = true}) {
      if (tags.isEmpty) return 0;
      final count = math.min(limit, tags.length);
      final tokens =
          tags.take(count).map((tag) => tagWidth(tag, capped: capped)).toList();
      if (tags.length > count) {
        tokens.add(measure('+${tags.length - count}', smallStyle) +
            (count == 0 ? 8 : 4));
      }
      return tokens.fold(0.0, (a, b) => a + b) +
          math.max(0, tokens.length - 1) * 5;
    }

    final metrics = TransactionRowMetrics(
      amount: spanWidth(moneySpan),
      minimumTitle: scaler.scale(45),
      account: account == null
          ? 0
          : measure(account, secondaryStyle) + (daily ? 4 : 15),
      attachment: !_hasAttachment
          ? 0
          : 12 +
              (_attachmentText.isEmpty
                  ? 0
                  : 2 + measure(_attachmentText, smallStyle)),
      ledger: ledgerName?.isNotEmpty == true
          ? measure(ledgerName!, smallStyle) + 10
          : 0,
      converted: converted == null
          ? 0
          : measure(hidden ? '••••' : converted!, secondaryStyle),
      timestamp: time == null ? 0 : measure(time, timestampStyle),
      readOnly: readOnly && !statusLabels.contains(labels.readOnly)
          ? measure(labels.readOnly, smallStyle)
          : 0,
      statuses: statusLabels.map((s) => measure(s, smallStyle)).toList(),
      tags: [for (var i = 0; i <= 2; i++) tagsWidth(i)],
      naturalTags: [for (var i = 0; i <= 2; i++) tagsWidth(i, capped: false)],
      moreLabelWidth: (count) => measure(labels.more(count), smallStyle),
    );
    final content = LayoutBuilder(builder: (context, constraints) {
      // The standard plan allocates 46 px to the leading icon and gap.
      // Give its entire width plus 2 px to the Android category target.
      final plan = planTransactionRow(
          constraints.maxWidth - (daily ? 2 : 0), metrics,
          horizontalInset: horizontalInset);
      Widget tap(Widget child, VoidCallback? action, {String? tooltip}) {
        Widget result = InkWell(
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            onTap: action,
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: child));
        if (tooltip != null) result = Tooltip(message: tooltip, child: result);
        return result;
      }

      Widget tagStrip() {
        final count = math.min(plan.visibleTags, tags.length);
        final extra = math.max(0.0,
            (plan.widths['tags'] ?? metrics.tags[count]) - metrics.tags[count]);
        final needed =
            math.max(0.0, metrics.naturalTags[count] - metrics.tags[count]);
        double tagLimit(BeeTagData tag) =>
            tagWidth(tag) +
            (needed == 0
                ? 0
                : extra *
                    math.max(0, tagWidth(tag, capped: false) - tagWidth(tag)) /
                    needed);
        return Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            BeeInlineLabel(
                key: ValueKey('transaction-tag-${tags[i].id}'),
                label: tags[i].label,
                maxWidth: tagLimit(tags[i]),
                foreground: tags[i].color,
                background: tags[i].color.withValues(alpha: .12),
                hitPadding: const EdgeInsets.symmetric(vertical: 3),
                onTap: selected != null || onTagTap == null
                    ? null
                    : () => onTagTap!(tags[i])),
          ],
          if (tags.length > count) ...[
            if (count > 0) const SizedBox(width: 5),
            tap(
                Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: count == 0 ? 4 : 2),
                    decoration: count == 0
                        ? BoxDecoration(
                            color: colors.soft,
                            borderRadius: BorderRadius.circular(5))
                        : null,
                    child: Text('+${tags.length - count}', style: smallStyle)),
                selected != null ? null : () => _showTags(context),
                tooltip: labels.tags),
          ],
        ]);
      }

      Widget status(String id) {
        final label = statusLabels[int.parse(id.substring(7))];
        return Text(label,
            key: ValueKey('transaction-$id'),
            maxLines: 1,
            softWrap: false,
            style: smallStyle.copyWith(color: statusColors[label]));
      }

      Widget token(String id) {
        final width = plan.widths[id];
        return switch (id) {
          'title' => Text.rich(titleSpan(plan.wide),
              key: const ValueKey('transaction-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: plan.wide
                  ? primaryStyle.copyWith(fontSize: 13)
                  : primaryStyle),
          'amount' => Text.rich(moneySpan,
              key: const ValueKey('transaction-amount'),
              maxLines: 1,
              softWrap: false,
              textDirection: TextDirection.ltr),
          'account' => SizedBox(
              width: width,
              child: tap(
                  Row(children: [
                    if (!daily)
                      BeeLineIcon(
                          kind == BeeTransactionKind.transfer
                              ? 'ArrowLeftRight'
                              : 'Wallet',
                          size: 12,
                          color: theme.hintColor),
                    const SizedBox(width: 3),
                    Expanded(
                        child: Text(account!,
                            key: const ValueKey('transaction-account'),
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: secondaryStyle))
                  ]),
                  () => _showFields(context),
                  tooltip: account)),
          'attachment' => tap(
              Row(mainAxisSize: MainAxisSize.min, children: [
                BeeLineIcon('Image', size: 12, color: theme.hintColor),
                if (_attachmentText.isNotEmpty) ...[
                  const SizedBox(width: 2),
                  Text(_attachmentText, style: smallStyle)
                ],
              ]),
              selected == null ? onAttachmentTap : null,
              tooltip: labels.attachments),
          'ledger' => SizedBox(
              width: width,
              child: BeeInlineLabel(
                  key: const ValueKey('transaction-ledger'),
                  label: ledgerName!,
                  foreground: theme.hintColor,
                  background: colors.soft,
                  maxWidth: width!,
                  hitPadding: const EdgeInsets.symmetric(vertical: 2),
                  onTap: () => _showFields(context))),
          'converted' => Text(hidden ? '••••' : converted!,
              key: const ValueKey('transaction-converted'),
              maxLines: 1,
              softWrap: false,
              style: secondaryStyle,
              textDirection: TextDirection.ltr),
          'time' => Text(time!,
              key: const ValueKey('transaction-timestamp'),
              maxLines: 1,
              softWrap: false,
              style: timestampStyle,
              textDirection: TextDirection.ltr),
          'readonly' => Text(labels.readOnly,
              key: const ValueKey('transaction-readonly'),
              maxLines: 1,
              softWrap: false,
              style: smallStyle),
          'tags' => tagStrip(),
          'more' => tap(
              Text(labels.more(plan.folded.length),
                  key: const ValueKey('transaction-more-fields'),
                  style: smallStyle.copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: theme.hintColor.withValues(alpha: .4))),
              () => _showFields(context),
              tooltip: labels.fieldsTitle),
          _ => status(id),
        };
      }

      Widget line(List<String> ids, int index) {
        if (daily && !plan.wide && ids.contains('time')) {
          ids = ['time', ...ids.where((id) => id != 'time')];
        }
        // Keep the payment account directly below the amount. Metadata stays
        // on the leading edge and can still expand into a third line.
        final hasAccount = ids.contains('account');
        if (hasAccount) {
          ids = [...ids.where((id) => id != 'account'), 'account'];
        }
        final alignRight = ids.contains('title')
            ? -1
            : hasAccount
                ? ids.length - 1
                : ids.indexWhere((id) =>
                    id == 'amount' ||
                    id == 'converted' ||
                    (!daily && id == 'time'));
        return Padding(
            key: ValueKey('transaction-line-${index + 1}'),
            // The overlaid category target is 20px. A fixed extra gap can
            // overflow a complete amount that otherwise fits beside it.
            padding: EdgeInsets.only(left: plan.wide && index == 0 ? 20 : 0),
            child: Row(children: [
              for (var i = 0; i < ids.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                if (i == alignRight) const Spacer(),
                if (ids[i] == 'title')
                  Expanded(child: token(ids[i]))
                else
                  token(ids[i]),
              ]
            ]));
      }

      Widget categoryTarget() {
        if (selected != null) {
          return SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                  value: selected,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: readOnly || onSelected == null
                      ? null
                      : (v) => onSelected!(v ?? false)));
        }
        return Semantics(
            container: true,
            button: true,
            label: categoryActionLabel ?? categoryLabel ?? title,
            excludeSemantics: true,
            onTap: onCategoryTap,
            onLongPress: readOnly ? null : onMenu,
            child: InkWell(
                splashFactory: NoSplash.splashFactory,
                highlightColor: Colors.transparent,
                onTap: onCategoryTap,
                onLongPress: readOnly ? null : onMenu,
                child: SizedBox(
                    width: plan.wide
                        ? 20
                        : daily
                            ? 48
                            : 36,
                    height: plan.wide
                        ? 24
                        : daily
                            ? 48
                            : 36,
                    child: Padding(
                        padding: EdgeInsetsDirectional.only(
                            end: daily && !plan.wide ? 12 : 0),
                        child: Center(
                            child: plan.wide
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown, child: icon))
                                : icon)))));
      }

      // In review mode reserve the same clock column even when the bill
      // has no time. Keep the amount and account flush right. When space runs
      // out use the normal measured plan with its existing field disclosure.
      final clockWidth = compact
          ? measure(showFullDate ? '8888-88-88 88:88' : '88:88:88',
                      timestampStyle)
                  .ceilToDouble() +
              6
          : 0.0;
      final available = constraints.maxWidth - plan.inset * 2 - 46;
      final statusWidth = metrics.statuses.fold(0.0, (s, w) => s + w + 5);
      final review = compact &&
          !plan.wide &&
          plan.folded.isEmpty &&
          clockWidth + metrics.minimumTitle + metrics.amount + 8 <= available &&
          statusWidth + (account == null ? 0 : 80) <= available;
      final extras = review
          ? plan.lines
              .expand((line) => line)
              .where((id) =>
                  !const {'title', 'time', 'account', 'amount'}.contains(id) &&
                  !id.startsWith('status-'))
              .toList()
          : const <String>[];
      final lines = review
          ? Column(
              key: const ValueKey('transaction-review'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                  Row(children: [
                    SizedBox(
                        width: clockWidth,
                        child: time == null ? null : token('time')),
                    Expanded(child: token('title')),
                    const SizedBox(width: 5),
                    token('amount'),
                  ]),
                  if (account != null || statusLabels.isNotEmpty)
                    Row(children: [
                      if (account == null) const Spacer(),
                      for (var i = 0; i < statusLabels.length; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        status('status-$i'),
                      ],
                      if (account != null)
                        Expanded(
                            child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: token('account'))),
                    ]),
                  if (extras.isNotEmpty)
                    Wrap(
                        spacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [for (final id in extras) token(id)]),
                ])
          : Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < plan.lines.length; i++)
                if (plan.lines[i].isNotEmpty) ...[
                  if (i > 0) SizedBox(height: compact ? 1 : 3),
                  line(plan.lines[i], i),
                ],
            ]);
      return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: plan.inset,
                  vertical: compact
                      ? 5
                      : daily
                          ? 7
                          : 9),
              child: plan.wide
                  ? Stack(children: [
                      lines,
                      PositionedDirectional(
                          start: 0, top: 0, child: categoryTarget())
                    ])
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                          SizedBox(
                              width: daily ? 48 : 36, child: categoryTarget()),
                          if (!daily) const SizedBox(width: 10),
                          Expanded(child: lines)
                        ])));
    });
    final row = Material(
        color: selected == true
            ? theme.colorScheme.primary.withValues(alpha: .1)
            : Colors.transparent,
        child: _TransactionPress(
            onTap: selected != null
                ? (readOnly || onSelected == null
                    ? null
                    : () => onSelected!(!selected!))
                : onTap,
            onLongPress: readOnly || selected != null ? null : onMenu,
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 65),
                child: content)));
    if (readOnly || selected != null) return row;
    final legacyDelete = onDeleteRequested == null
        ? null
        : (
            label: deleteLabel ??
                MaterialLocalizations.of(context).deleteButtonTooltip,
            icon: 'Trash2',
            destructive: true,
            onPressed: onDeleteRequested!,
          );
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final left = swipeLeft ?? (ltr ? legacyDelete : null);
    final right = swipeRight ?? (ltr ? null : legacyDelete);
    if (left == null &&
        right == null &&
        shortSwipeLeft == null &&
        shortSwipeRight == null) {
      return row;
    }
    return TransactionSwipeAction(
        key: ValueKey('swipe-${key ?? title}'),
        shortLeft: shortSwipeLeft,
        left: left,
        shortRight: shortSwipeRight,
        right: right,
        child: row);
  }
}

/// The pointer may become a scroll, a swipe, a long press or a nested tap.
/// Preview contact without competing for the gesture. A static overlay also
/// avoids pausing an ink animation while a pushed route covers the journal.
class _TransactionPress extends StatefulWidget {
  const _TransactionPress({
    required this.onTap,
    required this.onLongPress,
    required this.child,
  });
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  @override
  State<_TransactionPress> createState() => _TransactionPressState();
}

class _TransactionPressState extends State<_TransactionPress> {
  int? _pointer;
  Offset _origin = Offset.zero;

  void _clear([int? pointer]) {
    if (_pointer != null && (pointer == null || pointer == _pointer)) {
      setState(() => _pointer = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final theme = Theme.of(context);
    return Listener(
      onPointerDown: !enabled
          ? null
          : (event) {
              if (_pointer != null) return;
              _origin = event.position;
              setState(() => _pointer = event.pointer);
            },
      onPointerMove: (event) {
        if ((event.position - _origin).distance > kTouchSlop) {
          _clear(event.pointer);
        }
      },
      onPointerCancel: (event) => _clear(event.pointer),
      onPointerUp: (event) => _clear(event.pointer),
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        onTap: widget.onTap,
        onTapCancel: _clear,
        onLongPress: widget.onLongPress,
        child: DecoratedBox(
          key: const ValueKey('transaction-press'),
          decoration: BoxDecoration(
            color: enabled && _pointer != null
                ? theme.colorScheme.onSurface.withValues(
                    alpha: theme.brightness == Brightness.dark ? .12 : .065)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
