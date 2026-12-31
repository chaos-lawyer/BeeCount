import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../styles/tokens.dart';
import '../../../../providers/local_day_provider.dart';
import '../../../../providers/theme_providers.dart';
import '../../../../utils/format_money.dart';
import '../../../shared/transactions/transaction_day_card_row.dart';
import '../../../transaction/transaction_editor_page.dart';

// 保留原有首页日期时钟入口，与信用卡账单共享自然日。
final homeTodayProvider = localDayProvider;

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
  final bool flatSurface, prominent;
  final double advances, receipts;
  final String? expenseLabel;
  final bool allowQuickAdd;
  final ValueChanged<DateTime>? onQuickAdd;
  final bool? hide; // 改为可选,null时使用全局状态
  const DaySectionHeader(
      {super.key,
      required this.dateText,
      required this.income,
      required this.expense,
      this.hide,
      this.expenseLabel,
      this.allowQuickAdd = true,
      this.onQuickAdd,
      this.advances = 0,
      this.receipts = 0,
      this.prominent = false,
      this.flatSurface = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shouldHide = hide ?? ref.watch(hideAmountsProvider);
    String fmt(double v) =>
        v.abs() < 0.005 ? '' : formatMoneyCompact(v, trimZeros: !prominent);
    final day = DateTime.tryParse(dateText);
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(homeTodayProvider);
    final totals = <(String, Color)>[
      if (shouldHide == false && fmt(expense).isNotEmpty)
        (
          '${expenseLabel ?? l10n.reportNetExpense} ${fmt(expense)}',
          BeeTokens.expenseColor(context, ref)
        ),
      if (shouldHide == false && fmt(income).isNotEmpty)
        (
          '${l10n.homeIncome} ${fmt(income)}',
          BeeTokens.incomeColor(context, ref)
        ),
      if (shouldHide == false && fmt(advances).isNotEmpty)
        (
          '${l10n.reimbursementPending} ${fmt(advances)}',
          beeAdvanceInk(BeeTokens.isDark(context))
        ),
      if (shouldHide == false && fmt(receipts).isNotEmpty)
        (
          '${l10n.recordingReimbursementReceipt} ${fmt(receipts)}',
          BeeTokens.reimbursementReceipt(context)
        ),
    ];
    final header = Padding(
        padding: EdgeInsets.symmetric(
            horizontal: prominent
                ? TransactionDayCardRow.horizontalInset
                : flatSurface
                    ? 0
                    : 21),
        child: BeeTransactionDayHeader(
            prominent: prominent,
            title: day == null ? '' : _dayTitle(l10n, day, today),
            date: prominent && day != null && day.year == today.year
                ? DateFormat.MMMd(l10n.localeName).format(day)
                : dateText,
            totals: [for (final entry in totals) entry.$1],
            totalColors: [for (final entry in totals) entry.$2]));
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: prominent ? 48 : 44),
      child: Align(alignment: Alignment.centerLeft, child: header),
    );
    if (day == null || !allowQuickAdd) return content;
    return Semantics(
      button: true,
      hint: l10n.widgetQuickAddLabel,
      child: BeeRowPress(
        key: ValueKey('add-transaction-$dateText'),
        feedbackKey: ValueKey('transaction-day-press-$dateText'),
        immediate: Theme.of(context).platform == TargetPlatform.android,
        borderRadius: prominent ? BorderRadius.zero : BorderRadius.circular(8),
        onTap: () {
          if (ModalRoute.isCurrentOf(context) == false) return;
          final initialDate = recordingTimeForDay(ref, day);
          if (onQuickAdd != null) {
            onQuickAdd!(initialDate);
            return;
          }
          Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => TransactionEditorPage(
              initialKind: 'expense',
              quickAdd: true,
              initialDate: initialDate,
              scrollHomeToTopOnSave: false,
            ),
          ));
        },
        child: content,
      ),
    );
  }
}
