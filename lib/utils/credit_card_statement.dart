import 'dart:math' as math;

/// 账单日当天消费归属规则。
///
/// - [nextCycle]（默认）：账单日当天消费计入下一账期（符合多数银行规则）。
///   对应半开时间戳区间 `[上个账单日 00:00, 本账单日 00:00)`。
/// - [currentCycle]：账单日当天消费计入当期账单。
///   对应半开时间戳区间 `[上个账单日次日 00:00, 本账单日次日 00:00)`（等价自然日 `(上个账单日, 本账单日]`）。
enum CreditBillingDayRule {
  nextCycle('next_cycle'),
  currentCycle('current_cycle');

  const CreditBillingDayRule(this.storageValue);
  final String storageValue;

  static CreditBillingDayRule fromStorage(String? raw) {
    if (raw == currentCycle.storageValue) return currentCycle;
    return nextCycle;
  }

  /// 仅当 [raw] 为合法已落盘枚举值（`next_cycle` / `current_cycle`）时返回对应规则，
  /// 缺失或非法值返回 `null`，供 Cloud 同步缺键保护与防御性解析使用。
  static CreditBillingDayRule? tryFromStorage(String? raw) {
    if (raw == currentCycle.storageValue) return currentCycle;
    if (raw == nextCycle.storageValue) return nextCycle;
    return null;
  }

  /// SharedPreferences key，与 `cc_reminder_enabled_<id>` / `cc_reminder_days_<id>` 保持同一命名规范。
  static String prefKey(int accountId) => 'cc_billing_day_rule_$accountId';
}

/// 信用卡单期账单周期边界。
class CreditBillingCycle {
  const CreditBillingCycle({
    required this.start,
    required this.endExclusive,
    required this.statementDate,
    this.dueDate,
    this.daysUntilDue,
  });

  /// 周期起始时刻（含，本地日历 00:00:00）。
  final DateTime start;

  /// 周期截止时刻（不含，本地日历 00:00:00）。
  final DateTime endExclusive;

  /// 本期出账日（如 2026-12-05）。
  final DateTime statementDate;

  /// 这期已出账账单的还款日（未设还款日时为 null）。
  final DateTime? dueDate;

  /// 距本期还款日天数（负值表示已过还款日）。
  final int? daysUntilDue;

  /// UI 展示的周期结束自然日（含，等于 `endExclusive - 1 天`）。
  DateTime get displayEndDate =>
      DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1);
}

/// 本期银行出账金额和手动还清状态独立于流水，也可分别撤销。
typedef CreditStatementAdjustment = ({int? amountMinor, bool confirmedPaid});
const CreditStatementAdjustment noStatementAdjustment =
    (amountMinor: null, confirmedPaid: false);

/// 信用卡本期账单派生摘要（纯派生，无 DB Schema 变更）。
class CreditCardStatement {
  const CreditCardStatement({
    required this.accountId,
    required this.cycle,
    required this.rule,
    required this.openingBalance,
    required this.normalExpense,
    required this.cashOutExpense,
    required this.refund,
    required this.repayment,
    required this.unbilledExpense,
    required this.totalTransactionCount,
    this.payments = const [],
    this.lastRepaymentAt,
    this.adjustment = noStatementAdjustment,
    this.previousUnpaid,
  });

  final int accountId;
  final CreditBillingCycle cycle;
  final CreditBillingDayRule rule;

  /// 周期起始时刻 [cycle.start] 之前的账户有符号余额（欠款为负，溢缴为正）。
  final double openingBalance;

  /// 本期普通消费（`type == 'expense'`）。
  final double normalExpense;

  /// 本期取现/转出（`type == 'transfer' && accountId == card && toAccountId != card`）。
  final double cashOutExpense;

  /// 本期退款（`type == 'income'`）。
  final double refund;

  /// 周期内转入本卡且标记为还款的本金，未标记的旧转入沿用还款口径。
  final double repayment;

  /// 出账日之后截至今日末的新增未出账消费（含取现/转出），作辅助参考。
  final double unbilledExpense;

  /// 该卡历史有效流水总数（不含同卡自转）。为 0 时 UI 应回退仅显示总欠款。
  final int totalTransactionCount;

  /// 带符号的上期结转：正值表示上期结转欠款，负值表示期初溢缴款。
  double get carryoverSigned => _cleanZero(-openingBalance);

  /// 上期结转欠款（非负）。
  double get carryoverDebt => carryoverSigned > 0 ? carryoverSigned : 0.0;

  /// 期初溢缴款（非负，正向抵减本期应还）。
  double get openingOverpayment => carryoverSigned < 0 ? -carryoverSigned : 0.0;

  /// 本期消费总额 = 普通消费 + 取现/转出。
  double get cycleExpense => _cleanZero(normalExpense + cashOutExpense);

  /// 流水估算 = max(0, 上期结转 + 本期消费 − 本期退款 − 周期内还款)。
  double get estimatedDue {
    final raw = carryoverSigned + cycleExpense - refund - repayment;
    if (raw <= 1e-9) return 0.0;
    return _cleanZero(raw);
  }

  final CreditStatementAdjustment adjustment;
  bool get hasActualAmount => adjustment.amountMinor != null;
  bool get confirmedPaid => adjustment.confirmedPaid;
  bool get hasStatement => hasHistory || adjustment != noStatementAdjustment;
  double get statementDue =>
      hasActualAmount ? adjustment.amountMinor! / 100 : estimatedDue;

  /// 仅保留手填且仍有待还的上期。确认还清时须保留原出账额，不能用剩余金额覆盖。
  final ({
    CreditStatementAdjustment adjustment,
    double remaining
  })? previousUnpaid;

  /// Kept separate from statementDue: repayments never rewrite the
  /// closing snapshot or the next cycle's opening balance.
  final List<StatementPayment> payments;

  /// 最近一笔已发生的转入还款。提醒按记账事实判断，不改变实际应还金额。
  final DateTime? lastRepaymentAt;

  bool get hasRepaymentSinceStatement =>
      lastRepaymentAt != null &&
      !lastRepaymentAt!.isBefore(cycle.statementDate);

  int get _appliedMinor => payments.fold<int>(0, (n, p) => n + p.appliedMinor);
  double get paidAfterStatement => math.min(statementDue, _appliedMinor / 100);
  double get remainingDue {
    if (confirmedPaid) return 0;
    final amount = adjustment.amountMinor;
    if (amount != null) return math.max(0, amount - _appliedMinor) / 100;
    return _cleanZero(statementDue - paidAfterStatement);
  }

  bool get isPaidOff => remainingDue <= 0.005;

  /// 已录入银行金额时，部分还款后仍按实际剩余提醒。
  bool get skipReminder =>
      isPaidOff || (!hasActualAmount && hasRepaymentSinceStatement);

  /// 是否包含需要单独标注的取现/转出。
  bool get hasCashOut => cashOutExpense > 0.005;

  /// 是否存在历史交易记录。
  bool get hasHistory => totalTransactionCount > 0;

  static double _cleanZero(double value) => value.abs() < 1e-9 ? 0.0 : value;
}

/// A local, per-statement attribution. The key includes the financial
/// identity of the posting, so editing it invalidates old decisions.
class StatementPayment {
  const StatementPayment(
      {required this.entry, required this.key, required this.appliedMinor});
  final CreditCardTxEntry entry;
  final String key;
  final int appliedMinor;
  int get maximumMinor => (entry.amount * 100).round();
  int get automaticMinor => entry.isRepayment ? maximumMinor : 0;
}

/// 轻量流水投影，供批量聚合复用同一纯函数口径。
class CreditCardTxEntry {
  const CreditCardTxEntry({
    required this.type,
    required this.amount,
    required this.accountId,
    required this.toAccountId,
    required this.happenedAt,
    this.transferDebit,
    this.countsAsRepayment = true,
    this.id,
    this.syncId,
    this.ledgerId,
  });

  final String type;
  final double amount;
  final int? accountId;
  final int? toAccountId;
  final DateTime happenedAt;
  final double? transferDebit;
  final bool countsAsRepayment;
  bool get isRepayment => type == 'transfer' && countsAsRepayment;
  final int? id, ledgerId;
  final String? syncId;
  double get debit => type == 'transfer' ? (transferDebit ?? amount) : amount;
}

/// 将 `(year, month, day)` 对齐到合法的本地日期：
/// 支持 `month` 跨年溢出/下溢，且对 29/30/31 遇小月/闰年按当月最后一天夹紧。
DateTime clampCreditCalendarDay(int year, int month, int day) {
  final firstOfMonth = DateTime(year, month, 1);
  final daysInMonth =
      DateTime(firstOfMonth.year, firstOfMonth.month + 1, 0).day;
  final clamped = day.clamp(1, daysInMonth);
  return DateTime(firstOfMonth.year, firstOfMonth.month, clamped);
}

/// 计算指定参考日期 [now] 对应的最近一期已出账单周期边界。
CreditBillingCycle resolveLatestCreditBillingCycle({
  required int billingDay,
  int? paymentDueDay,
  required CreditBillingDayRule rule,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final thisMonthBilling = clampCreditCalendarDay(
    today.year,
    today.month,
    billingDay,
  );

  final DateTime statementDate;
  final DateTime prevBilling;
  if (!today.isBefore(thisMonthBilling)) {
    statementDate = thisMonthBilling;
    prevBilling =
        clampCreditCalendarDay(today.year, today.month - 1, billingDay);
  } else {
    statementDate =
        clampCreditCalendarDay(today.year, today.month - 1, billingDay);
    prevBilling =
        clampCreditCalendarDay(today.year, today.month - 2, billingDay);
  }

  final DateTime start;
  final DateTime endExclusive;
  switch (rule) {
    case CreditBillingDayRule.nextCycle:
      // 账单日当天计入下期：半开区间 [上个账单日 00:00, 本账单日 00:00)
      start = prevBilling;
      endExclusive = statementDate;
    case CreditBillingDayRule.currentCycle:
      // 账单日当天计入本期：等价自然日 (上个账单日, 本账单日]
      start =
          DateTime(prevBilling.year, prevBilling.month, prevBilling.day + 1);
      endExclusive = DateTime(
          statementDate.year, statementDate.month, statementDate.day + 1);
  }

  DateTime? dueDate;
  int? daysUntilDue;
  if (paymentDueDay != null) {
    final sameMonth = clampCreditCalendarDay(
        statementDate.year, statementDate.month, paymentDueDay);
    dueDate = sameMonth.isBefore(statementDate)
        ? clampCreditCalendarDay(
            statementDate.year, statementDate.month + 1, paymentDueDay)
        : sameMonth;
    daysUntilDue = DateTime.utc(dueDate.year, dueDate.month, dueDate.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;
  }

  return CreditBillingCycle(
    start: start,
    endExclusive: endExclusive,
    statementDate: statementDate,
    dueDate: dueDate,
    daysUntilDue: daysUntilDue,
  );
}

/// 纯函数：根据期初余额与流水列表计算单卡本期账单摘要。
///
/// 当账户无有效历史流水且无本期或上期校准时返回 `null`。
CreditCardStatement? computeCreditCardStatementFromRows({
  required int accountId,
  required double initialBalance,
  required int billingDay,
  int? paymentDueDay,
  required CreditBillingDayRule rule,
  required Iterable<CreditCardTxEntry> transactions,
  String? accountSyncId,
  int? Function(String key)? readAppliedMinor,
  CreditStatementAdjustment Function(DateTime statementDate)? readAdjustment,
  required DateTime now,
}) {
  final cycle = resolveLatestCreditBillingCycle(
    billingDay: billingDay,
    paymentDueDay: paymentDueDay,
    rule: rule,
    now: now,
  );
  final todayEndExclusive = DateTime(now.year, now.month, now.day + 1);
  final adjustment =
      readAdjustment?.call(cycle.statementDate) ?? noStatementAdjustment;
  final previousDate = clampCreditCalendarDay(
      cycle.statementDate.year, cycle.statementDate.month - 1, billingDay);
  final previous = readAdjustment?.call(previousDate) ?? noStatementAdjustment;
  int? previousMinor = previous.confirmedPaid ? 0 : previous.amountMinor;

  StatementPayment? paymentFor(CreditCardTxEntry tx, DateTime date) {
    final maximum = (tx.amount * 100).round();
    if (maximum <= 0) return null;
    final key = [
      'cc_applied',
      accountSyncId ?? accountId,
      date.toIso8601String(),
      rule.storageValue,
      tx.ledgerId,
      tx.syncId ?? tx.id,
      tx.type,
      tx.accountId,
      tx.toAccountId,
      tx.happenedAt.millisecondsSinceEpoch,
      maximum
    ].join('/');
    final custom = readAppliedMinor?.call(key);
    return StatementPayment(
        entry: tx,
        key: key,
        appliedMinor: custom != null && custom >= 0 && custom <= maximum
            ? custom
            : tx.isRepayment
                ? maximum
                : 0);
  }

  final payments = <StatementPayment>[];
  DateTime? lastRepaymentAt;
  var totalCount = 0;
  var openingDelta = 0.0;
  var normalExpense = 0.0;
  var cashOutExpense = 0.0;
  var refund = 0.0;
  var repayment = 0.0;
  var unbilledExpense = 0.0;

  for (final tx in transactions) {
    final isFrom = tx.accountId == accountId;
    final isTo = tx.toAccountId == accountId;
    if (!isFrom && !isTo) continue;
    // 同卡自转净变动为 0，消费与还款两侧均忽略。
    if (tx.type == 'transfer' && isFrom && isTo) continue;

    totalCount++;
    final at = tx.happenedAt;
    if (isTo &&
        tx.isRepayment &&
        tx.amount > 0 &&
        at.isBefore(todayEndExclusive) &&
        (lastRepaymentAt == null || at.isAfter(lastRepaymentAt))) {
      lastRepaymentAt = at;
    }

    if (at.isBefore(cycle.start)) {
      if (isFrom) {
        if (tx.type == 'income') {
          openingDelta += tx.amount;
        } else if (tx.type == 'expense' || tx.type == 'transfer') {
          openingDelta -= tx.debit;
        }
      }
      // All transfers affect the real opening balance, even when the
      // user opted out of applying a payment to a statement.
      if (isTo && tx.type == 'transfer') {
        openingDelta += tx.amount;
      }
    } else if (at.isBefore(cycle.endExclusive)) {
      if (previousMinor != null &&
          previousMinor > 0 &&
          ((isTo && tx.isRepayment) || (isFrom && tx.type == 'income'))) {
        final applied = paymentFor(tx, previousDate)?.appliedMinor ?? 0;
        previousMinor = math.max(0, previousMinor - applied);
      }
      if (isFrom) {
        if (tx.type == 'expense') {
          normalExpense += tx.amount;
        } else if (tx.type == 'transfer') {
          cashOutExpense += tx.debit;
        } else if (tx.type == 'income') {
          refund += tx.amount;
        }
      } else if (isTo && tx.isRepayment) {
        repayment += tx.amount;
      }
    } else if (at.isBefore(todayEndExclusive)) {
      if (isFrom && (tx.type == 'expense' || tx.type == 'transfer')) {
        unbilledExpense += tx.debit;
      } else if ((isTo && tx.isRepayment) || (isFrom && tx.type == 'income')) {
        final payment = paymentFor(tx, cycle.statementDate);
        if (payment != null) payments.add(payment);
      }
    }
  }

  if (totalCount == 0 &&
      adjustment == noStatementAdjustment &&
      previousMinor == null) {
    return null;
  }
  payments.sort((a, b) => b.entry.happenedAt.compareTo(a.entry.happenedAt));

  return CreditCardStatement(
    accountId: accountId,
    cycle: cycle,
    rule: rule,
    openingBalance: initialBalance + openingDelta,
    normalExpense: normalExpense,
    cashOutExpense: cashOutExpense,
    refund: refund,
    repayment: repayment,
    unbilledExpense: unbilledExpense,
    totalTransactionCount: totalCount,
    lastRepaymentAt: lastRepaymentAt,
    adjustment: adjustment,
    previousUnpaid: previousMinor != null && previousMinor > 0
        ? (adjustment: previous, remaining: previousMinor / 100)
        : null,
    payments: List.unmodifiable(payments),
  );
}
