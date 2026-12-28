import 'dart:async';

import 'package:flutter/material.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers/theme_providers.dart';
import '../../../../utils/format_money.dart';
import '../../../transaction/transaction_editor_page.dart';

/// One local-day clock shared by visible groups, including after app resume.
final homeTodayProvider = Provider.autoDispose<DateTime>((ref) {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(tomorrow.difference(now), ref.invalidateSelf);
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onCancel(timer.cancel);
  ref.onResume(ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  ref.onDispose(lifecycle.dispose);
  return DateUtils.dateOnly(now);
});

String _dayTitle(AppLocalizations l, DateTime day, DateTime today) {
  // Compare calendar dates independently of 23- and 25-hour local days.
  DateTime civil(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  return switch (civil(day).difference(civil(today)).inDays) {
    -2 => l.commonDayBeforeYesterday,
    -1 => l.commonYesterday,
    0 => l.calendarToday,
    1 => l.v4RecurringPreviewTomorrow,
    2 => l.commonDayAfterTomorrow,
    _ => switch (day.weekday) {
        DateTime.monday => l.commonWeekdayMonday,
        DateTime.tuesday => l.commonWeekdayTuesday,
        DateTime.wednesday => l.commonWeekdayWednesday,
        DateTime.thursday => l.commonWeekdayThursday,
        DateTime.friday => l.commonWeekdayFriday,
        DateTime.saturday => l.commonWeekdaySaturday,
        _ => l.commonWeekdaySunday,
      },
  };
}

class DaySectionHeader extends ConsumerWidget {
  final String dateText; // yyyy-MM-dd
  final double income;
  final double expense;
  final bool flatSurface;
  final double advances, receipts;
  final bool? hide; // 改为可选,null时使用全局状态
  const DaySectionHeader(
      {super.key,
      required this.dateText,
      required this.income,
      required this.expense,
      this.hide,
      this.advances = 0,
      this.receipts = 0,
      this.flatSurface = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shouldHide = hide ?? ref.watch(hideAmountsProvider);
    String fmt(double v) =>
        v.abs() < 0.005 ? '' : formatMoneyCompact(v, maxDecimals: 2);
    final day = DateTime.tryParse(dateText);
    final l10n = AppLocalizations.of(context);
    final header = Padding(
        padding: EdgeInsets.symmetric(horizontal: flatSurface ? 0 : 21),
        child: BeeTransactionDayHeader(
            title: day == null
                ? ''
                : _dayTitle(l10n, day, ref.watch(homeTodayProvider)),
            date: dateText,
            totals: [
              if (shouldHide == false && fmt(expense).isNotEmpty)
                '${l10n.reportNetExpense} ${fmt(expense)}',
              if (shouldHide == false && fmt(income).isNotEmpty)
                '${l10n.homeIncome} ${fmt(income)}',
              if (shouldHide == false && fmt(advances).isNotEmpty)
                '${l10n.reimbursementAdvance} ${fmt(advances)}',
              if (shouldHide == false && fmt(receipts).isNotEmpty)
                '${l10n.recordingReimbursementReceipt} ${fmt(receipts)}',
            ]));
    if (day == null) return header;
    return Semantics(
      button: true,
      hint: l10n.widgetQuickAddLabel,
      child: InkWell(
        key: ValueKey('add-transaction-$dateText'),
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          if (ModalRoute.isCurrentOf(context) == false) return;
          Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => TransactionEditorPage(
              initialKind: 'expense',
              quickAdd: true,
              initialDate: day,
              scrollHomeToTopOnSave: false,
            ),
          ));
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(alignment: Alignment.centerLeft, child: header),
        ),
      ),
    );
  }
}
