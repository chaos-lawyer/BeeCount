import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../data/db.dart';
import '../../../../providers.dart';
import '../../../../providers/credit_card_reminder_providers.dart';
import '../../../../providers/local_day_provider.dart';
import '../../../../utils/credit_card_statement.dart';

/// 一张卡只展示一条提醒。还款日可能跨月，确认还清必须使用原账单日。
typedef CreditCardNotice = ({
  Account card,
  DateTime statementDate,
  DateTime due,
  double amount,
  CreditBillingDayRule rule,
  CreditStatementAdjustment adjustment,
  bool isPrevious,
});

CreditCardNotice? creditCardNotice({
  required Account card,
  required CreditCardStatement? statement,
  required DateTime today,
  required int daysBefore,
  CreditBillingDayRule fallbackRule = CreditBillingDayRule.nextCycle,
}) {
  final billingDay = card.billingDay;
  final dueDay = card.paymentDueDay;
  if (billingDay == null ||
      dueDay == null ||
      card.hidden ||
      card.type != 'credit_card') {
    return null;
  }
  final rule = statement?.rule ?? fallbackRule;
  final cycle = statement?.cycle ??
      resolveLatestCreditBillingCycle(
          billingDay: billingDay,
          paymentDueDay: dueDay,
          rule: rule,
          now: today);
  final due = cycle.dueDate;
  if (due == null) return null;
  if (!today.isBefore(DateTime(due.year, due.month, due.day - daysBefore))) {
    // 无流水也未填写实际出账时，首次还款可使用初始欠款。
    final amount = statement?.remainingDue ?? -card.initialBalance;
    if (statement?.skipReminder == true || amount <= .005) return null;
    return (
      card: card,
      statementDate: cycle.statementDate,
      due: due,
      amount: amount,
      rule: rule,
      adjustment: statement?.adjustment ?? noStatementAdjustment,
      isPrevious: false,
    );
  }

  // 期初余额和退款无法证明上期逾期。只延续有实际出账额的上期提醒。
  if (statement == null || statement.hasRepaymentSinceStatement) return null;
  final unpaid = statement.previousUnpaid;
  if (unpaid == null) return null;
  final previous = resolveLatestCreditBillingCycle(
      billingDay: billingDay,
      paymentDueDay: dueDay,
      rule: rule,
      now: DateTime(cycle.statementDate.year, cycle.statementDate.month,
          cycle.statementDate.day - 1));
  return (
    card: card,
    statementDate: previous.statementDate,
    due: previous.dueDate!,
    amount: unpaid.remaining,
    rule: rule,
    adjustment: unpaid.adjustment,
    isPrevious: true,
  );
}

/// 个人信用卡跨自有账本汇总，不在他人的共享账本暴露卡名或发起转账。
final homeCreditCardRemindersProvider = Provider.autoDispose
    .family<List<CreditCardNotice>, SharedPreferences>((ref, prefs) {
  ref.watch(statsRefreshProvider);
  final enabled = CreditCardReminderService.enabledAccountIds(prefs);
  if (enabled.isEmpty) return const [];
  final ledger = ref.watch(currentLedgerProvider).valueOrNull;
  if (ledger == null ||
      ledger.id != ref.watch(currentLedgerIdProvider) ||
      (ledger.isShared && ledger.myRole != 'owner')) {
    return const [];
  }

  final accounts = ref.watch(allAccountsStreamProvider).valueOrNull;
  final statements = ref.watch(allCreditCardStatementsProvider).valueOrNull;
  if (accounts == null || statements == null) return const [];
  final today = ref.watch(localDayProvider);
  final notices = <CreditCardNotice>[];
  for (final card in accounts) {
    if (!enabled.contains(card.id)) continue;
    final notice = creditCardNotice(
      card: card,
      statement: statements[card.id],
      fallbackRule: CreditBillingDayRule.fromStorage(
          prefs.getString(CreditBillingDayRule.prefKey(card.id))),
      today: today,
      daysBefore: prefs.getInt('cc_reminder_days_${card.id}') ?? 3,
    );
    if (notice != null) notices.add(notice);
  }
  notices.sort((a, b) => a.due.compareTo(b.due));
  return notices;
});
