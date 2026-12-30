import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../data/db.dart';
import '../../../../providers.dart';
import '../../../../providers/credit_card_reminder_providers.dart';
import '../../../../providers/local_day_provider.dart';
import '../../../../utils/credit_card_statement.dart';

/// 同一张卡只展示一条提醒，按本期待还预填还款金额。
typedef CreditCardNotice = ({Account card, DateTime due, double amount});

CreditCardNotice? creditCardNotice({
  required Account card,
  required CreditCardStatement? statement,
  required DateTime today,
  required int daysBefore,
}) {
  final billingDay = card.billingDay;
  final dueDay = card.paymentDueDay;
  if (billingDay == null ||
      dueDay == null ||
      card.hidden ||
      card.type != 'credit_card') {
    return null;
  }
  // 既无流水也未填写实际出账的卡，首次还款仍可用初始欠款。
  final amount = statement?.remainingDue ?? -card.initialBalance;
  final skipCurrent = statement?.skipReminder == true || amount <= .005;
  final cycle = statement?.cycle ??
      resolveLatestCreditBillingCycle(
          billingDay: billingDay,
          paymentDueDay: dueDay,
          rule: CreditBillingDayRule.nextCycle,
          now: today);
  final due = cycle.dueDate;
  if (due == null) return null;
  if (!today.isBefore(DateTime(due.year, due.month, due.day - daysBefore))) {
    if (skipCurrent) return null;
    return (card: card, due: due, amount: amount);
  }

  // 新一期尚未到提醒时间，上期有银行金额或还清标记时优先使用。
  final adjusted = statement?.previousAdjustedRemaining;
  if (adjusted == null && skipCurrent) return null;
  final previous = resolveLatestCreditBillingCycle(
      billingDay: billingDay,
      paymentDueDay: dueDay,
      rule: statement?.rule ?? CreditBillingDayRule.nextCycle,
      now: DateTime(cycle.statementDate.year, cycle.statementDate.month,
          cycle.statementDate.day - 1));
  final lastPayment = statement?.lastRepaymentAt;
  final previousDue = previous.dueDate!;
  if (adjusted != null) {
    if (adjusted <= .005 || statement!.hasRepaymentSinceStatement) return null;
    return (card: card, due: previousDue, amount: adjusted);
  }
  if ((lastPayment != null && !lastPayment.isBefore(previous.statementDate)) ||
      (card.createdAt != null &&
          !card.createdAt!.isBefore(DateTime(
              previousDue.year, previousDue.month, previousDue.day + 1)))) {
    return null;
  }
  final unpaid =
      statement == null ? amount : statement.carryoverDebt - statement.refund;
  if (unpaid <= .005) return null;
  return (card: card, due: previousDue, amount: unpaid);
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
      today: today,
      daysBefore: prefs.getInt('cc_reminder_days_${card.id}') ?? 3,
    );
    if (notice != null) notices.add(notice);
  }
  notices.sort((a, b) => a.due.compareTo(b.due));
  return notices;
});
