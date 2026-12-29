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
      final colors = Theme.of(sheet).colorScheme;
      final cards = BeeCardTheme.of(sheet);
      final presets = [
        for (final offset in [-2, -1, 0, 1])
          DateUtils.addDaysToDate(now, offset),
      ];
      final shortcuts = LayoutBuilder(builder: (context, constraints) {
        // Keep short labels together. Let longer translations use two rows.
        final columns = l.localeName.startsWith('zh') ||
                constraints.maxWidth >=
                    MediaQuery.textScalerOf(context).scale(420)
            ? 4
            : 2;
        const gap = 6.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final preset in presets)
            SizedBox(
              width: width,
              child: Semantics(
                selected: DateUtils.isSameDay(preset, day),
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, BeeUiTokens.touchTarget),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    backgroundColor: DateUtils.isSameDay(preset, day)
                        ? Color.alphaBlend(
                            colors.primary.withValues(alpha: .24), cards.soft)
                        : cards.soft,
                    foregroundColor: colors.onSurface,
                  ),
                  onPressed: preset.isBefore(DateUtils.dateOnly(firstDate)) ||
                          preset.isAfter(DateUtils.dateOnly(lastDate))
                      ? null
                      : () => update(() {
                            day = preset;
                            // CalendarDatePicker reads initialDate only on mount.
                            calendarRevision++;
                          }),
                  child: Text(relativeDateLabel(preset, now),
                      textAlign: TextAlign.center),
                ),
              ),
            ),
        ]);
      });
      final compactDate = MediaQuery.sizeOf(sheet).width <
          MediaQuery.textScalerOf(sheet).scale(360);
      final summary = Text(
        (compactDate
                ? DateFormat.MMMd(l.localeName)
                : DateFormat.yMMMd(l.localeName))
            .format(day),
        style: Theme.of(sheet).textTheme.titleSmall,
        textAlign: TextAlign.center,
      );
      final toggle = TextButton(
        key: const ValueKey('recording-datetime-toggle'),
        style: TextButton.styleFrom(
            foregroundColor: colors.onSurfaceVariant,
            padding: const EdgeInsets.symmetric(horizontal: 4)),
        onPressed: () => update(() => includeTime = !includeTime),
        child: Text(includeTime ? l.recordingDateOnly : l.recordingAddTime,
            textAlign: TextAlign.center),
      );
      // A moving wheel must not rebuild the calendar on each tick.
      final wheels = StatefulBuilder(builder: (context, updateClock) {
        return BeeTimeWheels(
          value: time,
          onChanged: (value) => updateClock(() => time = value),
        );
      });
      Widget calendarPane(double height) {
        final calendar = CalendarDatePicker(
          key: ValueKey(calendarRevision),
          initialDate: day,
          currentDate: now,
          firstDate: firstDate,
          lastDate: lastDate,
          onDateChanged: (value) => update(() => day = value),
        );
        // Keep the time and quick days in view. On the shortest screens only
        // the calendar needs extra room for the final week of the month.
        return SingleChildScrollView(
          child: SizedBox(
            height: height.clamp(212.0, 346.0),
            child: height >= 280
                ? calendar
                : DatePickerTheme(
                    data: DatePickerTheme.of(sheet).copyWith(
                      dayStyle: height < 228
                          ? Theme.of(sheet).textTheme.bodySmall
                          : Theme.of(sheet).textTheme.bodyMedium,
                    ),
                    child: calendar,
                  ),
          ),
        );
      }

      return LayoutBuilder(builder: (context, size) {
        final labels = Row(children: [
          Expanded(child: summary),
          Expanded(child: toggle),
        ]);
        if (size.maxWidth >= 510 && size.maxHeight < 440) {
          return Row(children: [
            Expanded(flex: 3, child: calendarPane(size.maxHeight)),
            const SizedBox(width: 12),
            Expanded(
                flex: 2,
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    labels,
                    if (includeTime) SizedBox(height: 100, child: wheels),
                    const SizedBox(height: 6),
                    shortcuts,
                  ]),
                )),
          ]);
        }
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: LayoutBuilder(builder: (context, body) {
            final wheelHeight = (body.maxHeight - 272).clamp(96.0, 132.0);
            final timeRow = !includeTime
                ? labels
                : Row(children: [
                    Expanded(
                        flex: 3,
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [summary, toggle])),
                    Expanded(
                        flex: 4,
                        child: SizedBox(height: wheelHeight, child: wheels)),
                  ]);
            if (body.maxHeight < 220) {
              return SingleChildScrollView(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [calendarPane(270), timeRow]),
              );
            }
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                  child: calendarPane(
                      body.maxHeight - (includeTime ? wheelHeight : 48) - 8)),
              const Divider(height: 8),
              timeRow,
            ]);
          })),
          const SizedBox(height: 6),
          shortcuts,
        ]);
      });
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
