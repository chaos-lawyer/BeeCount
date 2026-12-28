import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../models/financial_amounts.dart';
import 'recording_amount_calculator.dart';

/// Date and optional time are one draft. Only the sheet's confirmation
/// changes the transaction. The clock is not added by simply opening it.
Future<DateTime?> showRecordingDateTimeSheet(
  BuildContext context, {
  required DateTime original,
  required DateTime now,
  required DateTime firstDate,
  required DateTime lastDate,
  required bool hadTime,
  required String Function(DateTime, DateTime) relativeDateLabel,
}) {
  final l = AppLocalizations.of(context);
  final initialTime = TimeOfDay.fromDateTime(hadTime ? original : now);
  var day = DateUtils.dateOnly(original);
  var time = initialTime;
  var includeTime = hadTime;
  var clock = false;
  var calendarRevision = 0;

  DateTime result() {
    if (includeTime == hadTime && (!includeTime || time == initialTime)) {
      // Keep untouched seconds and sub-second precision on existing entries.
      if (DateUtils.isSameDay(day, original)) return original;
      if (includeTime) {
        return original.copyWith(
            year: day.year, month: day.month, day: day.day);
      }
    }
    return includeTime
        ? day.copyWith(hour: time.hour, minute: time.minute)
        : day;
  }

  return showBeeSheet<DateTime>(
    context,
    title: l.recordingDateTime,
    footer: Builder(
        builder: (sheet) => Row(children: [
              Expanded(
                  child: BeeButton(
                key: const ValueKey('recording-datetime-cancel'),
                label: l.commonCancel,
                kind: BeeButtonKind.secondary,
                onPressed: () => Navigator.pop(sheet),
              )),
              const SizedBox(width: 10),
              Expanded(
                  child: BeeButton(
                key: const ValueKey('recording-datetime-confirm'),
                label: l.commonConfirm,
                onPressed: () => Navigator.pop(sheet, result()),
              )),
            ])),
    child: StatefulBuilder(builder: (sheet, update) {
      final dateLabel = DateFormat.Md(l.localeName).format(day);
      final timeLabel = includeTime
          ? DateFormat.Hm(l.localeName)
              .format(day.copyWith(hour: time.hour, minute: time.minute))
          : l.recordingAddTime;
      final content = clock
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              BeeTimeWheels(
                value: time,
                onChanged: (value) => update(() => time = value),
              ),
              TextButton(
                onPressed: () => update(() {
                  includeTime = false;
                  clock = false;
                }),
                child: Text(l.recordingDateOnly),
              ),
            ])
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                for (final offset in [0, -1, -2])
                  Builder(builder: (context) {
                    final preset = DateUtils.addDaysToDate(now, offset);
                    return OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => update(() {
                        day = preset;
                        // CalendarDatePicker only reads initialDate on mount.
                        calendarRevision++;
                      }),
                      child: Text(relativeDateLabel(preset, now)),
                    );
                  }),
              ]),
              CalendarDatePicker(
                key: ValueKey(calendarRevision),
                initialDate: day,
                firstDate: firstDate,
                lastDate: lastDate,
                onDateChanged: (value) => update(() => day = value),
              ),
            ]);
      final pane = SingleChildScrollView(
        key: ValueKey(clock),
        child: content,
      );
      return Column(mainAxisSize: MainAxisSize.min, children: [
        BeeSegmented<bool>(
          key: const ValueKey('recording-datetime-tabs'),
          dense: true,
          items: [BeeSegment(false, dateLabel), BeeSegment(true, timeLabel)],
          value: clock,
          onChanged: (value) => update(() {
            clock = value;
            if (clock) includeTime = true;
          }),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: BeeMotion.reduced(sheet)
              ? pane
              : AnimatedSize(
                  alignment: Alignment.topCenter,
                  duration: BeeMotion.standard,
                  curve: BeeMotion.curve,
                  child: pane,
                ),
        ),
      ]);
    }),
  );
}

/// Edits a separate amount so cancelling never touches the main calculator.
Future<FinancialDetails?> showRecordingAdjustmentSheet(
  BuildContext context, {
  required FinancialDetails original,
  required double keypadScale,
  required bool fee,
  required String currency,
}) {
  final l = AppLocalizations.of(context);
  final compact = MediaQuery.sizeOf(context).height -
          MediaQuery.viewPaddingOf(context).vertical <
      720;
  final initial = fee ? original.fee : original.discount;
  final calc = RecordingAmountCalculator();
  // Keep existing cents intact even where a double cannot represent them.
  if (initial > 0) {
    final digits =
        '${initial ~/ 100}.${(initial % 100).toString().padLeft(2, '0')}';
    digits.split('').forEach(calc.append);
  }
  var deducted = original.feeDeducted;
  var replaceOnDigit = initial != 0;

  int? minorValue() {
    const maxMinor = 9007199254740900;
    if (!calc.hasOperator) {
      if (replaceOnDigit && initial < 0) return null;
      final parts = calc.input.split('.');
      final fraction = parts.length == 1 ? '' : parts.last;
      final minor = int.tryParse('${parts.first}${fraction.padRight(2, '0')}');
      return minor != null && minor >= 0 && minor <= maxMinor ? minor : null;
    }
    // The main calculator retains the dividend on division by zero and
    // takes the absolute value on '='. Reject both before committing.
    if (!calc.hasRightOperand ||
        (calc.operator == '÷' && calc.currentInputValue == 0)) {
      return null;
    }
    final total = calc.effectiveTotal;
    if (!total.isFinite ||
        total < 0 ||
        total > maxMinor ~/ 100 ||
        calc.recordedAmountDiffersFromInput) {
      return null;
    }
    return int.parse(total.toStringAsFixed(2).replaceFirst('.', ''));
  }

  return showBeeSheet<FinancialDetails>(
    context,
    title: fee ? l.recordingTransferFee : l.recordingDiscount,
    child: StatefulBuilder(builder: (sheet, update) {
      final theme = Theme.of(sheet);
      final cards = BeeCardTheme.of(sheet);
      final pending = calc.hasOperator && !calc.hasRightOperand;
      final valid = minorValue() != null;
      final invalid = !pending && !valid;

      void edit(VoidCallback change, {bool haptic = false}) {
        update(() {
          change();
          replaceOnDigit = false;
        });
        if (haptic) HapticFeedback.selectionClick();
        SystemSound.play(SystemSoundType.click);
      }

      void finish({bool clear = false}) {
        final minor = clear ? 0 : minorValue();
        if (minor == null || ModalRoute.of(sheet)?.isCurrent != true) return;
        Navigator.pop(
            sheet,
            fee
                ? original.copyWith(
                    fee: minor, feeDeducted: clear ? null : deducted)
                : original.copyWith(discount: minor));
      }

      return SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(currency, style: theme.textTheme.titleMedium),
                  const SizedBox(width: 4),
                  Text(calc.cardDisplayText,
                      key: const ValueKey('adjustment-amount'),
                      maxLines: 1,
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              invalid
                  ? l.recordingInvalidAdjustment
                  : valid && calc.hasOperator
                      ? '= ${calc.effectiveTotal.toStringAsFixed(2)}'
                      : '',
              key: const ValueKey('adjustment-hint'),
              style: theme.textTheme.bodySmall?.copyWith(
                  color: invalid ? theme.colorScheme.error : theme.hintColor),
            ),
          ),
          if (fee)
            CheckboxListTile(
              key: const ValueKey('adjustment-fee-deducted'),
              contentPadding: EdgeInsets.zero,
              title: Text(l.recordingFeeDeducted),
              value: deducted,
              onChanged: (selected) =>
                  update(() => deducted = selected ?? false),
            ),
          const SizedBox(height: 10),
          // The sheet already uses the surface color. Give the keys
          // contrast against it without adding a second panel.
          Theme(
            data: theme.copyWith(extensions: [
              ...theme.extensions.values.where((e) => e is! BeeCardTheme),
              cards.copyWith(surface: cards.soft),
            ]),
            child: RecordingKeypad(
              keyPrefix: 'adjustment-key-',
              heightScale: keypadScale,
              compact: compact,
              deleteLabel: l.commonDelete,
              onDigit: (token) => edit(() {
                if (replaceOnDigit) calc.clear();
                calc.append(token);
              }),
              onOperator: (op) {
                if (invalid) return;
                if (calc.recordedAmountDiffersFromInput) {
                  showBeeToast(sheet, l.recordingInvalidAdjustment,
                      tone: BeeTone.warning);
                  return;
                }
                edit(() => calc.applyOperator(op), haptic: true);
              },
              onBackspace: () => edit(calc.backspace),
              onClear: () => edit(calc.clear),
              bottomLeft: calc.hasOperator
                  ? RecordingKeypadAction(
                      buttonKey: const ValueKey('adjustment-equals'),
                      label: '=',
                      onPressed: valid
                          ? () => edit(calc.applyEquals, haptic: true)
                          : null,
                    )
                  : RecordingKeypadAction(
                      buttonKey: const ValueKey('adjustment-clear'),
                      label: l.recordingClearAdjustment,
                      onPressed: () => finish(clear: true),
                    ),
              bottomRight: RecordingKeypadAction(
                buttonKey: const ValueKey('adjustment-confirm'),
                label: l.commonConfirm,
                primary: true,
                onPressed: valid ? finish : null,
              ),
            ),
          ),
        ]),
      );
    }),
  );
}
