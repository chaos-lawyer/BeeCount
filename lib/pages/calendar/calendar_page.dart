import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import 'widgets/calendar_month_view.dart';
import '../main/analytics/widgets/spending_breakdown.dart';
import 'bindings/calendar_transactions.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import '../../providers.dart';
import '../../providers/calendar_providers.dart';
import '../../providers/local_day_provider.dart';
import '../shared/pickers/wheel_date_picker.dart';
import '../transaction/transaction_editor_page.dart';
part 'bindings/calendar_actions.dart';

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});
  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage>
    with _CalendarActions {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        ledgerId = ref.watch(currentLedgerIdProvider),
        hideAmounts = ref.watch(hideAmountsProvider),
        key = (ledgerId: ledgerId, month: _focusedMonth),
        totals = ref.watch(dailyTotalsByMonthProvider(key));
    final selected = _selectedDay;
    final day = selected == null
        ? null
        : totals.valueOrNull?[calendarDateKey(selected)];
    final reimbursements = hideAmounts || day == null || selected == null
        ? null
        : ref
            .watch(calendarReimbursementTotalsProvider(
                (ledgerId: ledgerId, date: selected)))
            .valueOrNull;
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: '${l.calendarTitle} · ${l.reportCalendarMonth}',
          leading: const BackButton(),
          actions: [
            TextButton(
                onPressed: _jumpToToday,
                style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface),
                child: Text(l.calendarToday))
          ]),
      Expanded(
          child: BeePageBody(eager: true, children: [
        totals.when(
            skipLoadingOnReload: true,
            loading: () => const BeeSurface(
                child: SizedBox(
                    height: 458,
                    child: Center(child: CircularProgressIndicator()))),
            error: (error, _) => BeeEmptyState(
                title: 'Error: $error',
                action: BeeButton(
                    label: l.v4RecordingRetry,
                    onPressed: () =>
                        ref.invalidate(dailyTotalsByMonthProvider(key)))),
            data: (values) => CalendarMonthView(
                hideAmounts: hideAmounts,
                incomeLabel: l.homeIncome,
                expenseLabel: l.homeExpense,
                incomeColor: beeTransactionColor(
                    context, BeeTransactionKind.income,
                    incomeIsRed: ref.watch(incomeExpenseColorSchemeProvider)),
                expenseColor: beeTransactionColor(
                    context, BeeTransactionKind.expense,
                    incomeIsRed: ref.watch(incomeExpenseColorSchemeProvider)),
                focusedMonth: _focusedMonth,
                firstDay: _CalendarActions._calFirstDay,
                lastDay: _calLastDay,
                selectedDay: _selectedDay,
                totals: values,
                onSelect: _onDaySelected,
                onPage: _onPageChanged,
                onMonth: _showMonthJumpPicker,
                onJump: _jumpToMonth)),
        if (selected != null && day != null)
          TextButton(
              onPressed: () => openSpendingReport(
                  context,
                  ledgerId,
                  DateUtils.dateOnly(selected),
                  DateTime(selected.year, selected.month, selected.day + 1),
                  cash: day.$2 == 0),
              child: Text(
                  [
                    '${l.reportNetExpense} ${hideAmounts ? '••••' : day.$2.toStringAsFixed(2)}',
                    if (reimbursements != null &&
                        reimbursements.advances >= 0.005)
                      '${l.reimbursementPending} ${reimbursements.advances.toStringAsFixed(2)}',
                    if (reimbursements != null &&
                        reimbursements.receipts >= 0.005)
                      '${l.recordingReimbursementReceipt} ${reimbursements.receipts.toStringAsFixed(2)}',
                    l.reportCashFlow,
                  ].join(' · '),
                  textAlign: TextAlign.center)),
        if (selected != null)
          CalendarTransactions(
              ledgerId: ledgerId,
              date: selected,
              onAdd: _addTransactionForSelectedDate)
      ]))
    ]));
  }
}
