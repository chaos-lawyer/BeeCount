import 'dart:convert';

class ExpenseSplit {
  final String categoryId;
  final String categoryName;
  final int amountMinor;
  const ExpenseSplit(this.categoryId, this.categoryName, this.amountMinor);
}

typedef ExpenseShare = ({String name, int amountMinor});

/// Allocations only change reporting. The transaction remains the sole
/// account posting and the sole bank-statement match.
class FinancialDetails {
  const FinancialDetails({
    this.splits = const [],
    this.refundCategoryId,
    this.payer,
    this.shares = const [],
    this.reimbursable = false,
    this.discount = 0,
    this.fee = 0,
    this.feeDeducted = false,
    this.settlementKind,
    this.originalTransactionId,
    this.reimbursementBatchId,
    this.reimbursementClosed = false,
    this.debtKind,
    this.debtOriginId,
    this.isRepayment,
  });

  factory FinancialDetails.fromStorage(String? raw) {
    if (raw == null) return const FinancialDetails();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return FinancialDetails(
      splits: [
        for (final part in data['splits'] as List? ?? const [])
          ExpenseSplit(part['category_id'] as String,
              part['category_name'] as String, part['amount_minor'] as int)
      ],
      refundCategoryId: data['refund_category_id'] as String?,
      payer: data['payer'] as String?,
      shares: [
        for (final part in data['shares'] as List? ?? const [])
          (
            name: part['name'] as String,
            amountMinor: part['amount_minor'] as int
          )
      ],
      reimbursable: data['reimbursable'] == true,
      discount: data['discount_minor'] as int? ?? 0,
      fee: data['fee_minor'] as int? ?? 0,
      feeDeducted: data['fee_mode'] == 'deducted',
      settlementKind: data['settlement_kind'] as String?,
      originalTransactionId: data['original_transaction_id'] as String?,
      reimbursementBatchId: data['reimbursement_batch_id'] as String?,
      reimbursementClosed: data['reimbursement_closed'] == true,
      debtKind: data['debt_kind'] as String?,
      debtOriginId: data['debt_origin_id'] as String?,
      isRepayment: data['is_repayment'] as bool?,
    );
  }

  final bool reimbursable, feeDeducted;
  final int discount, fee;
  final String? settlementKind, originalTransactionId, debtKind, debtOriginId;
  final String? reimbursementBatchId;
  final bool reimbursementClosed;

  /// Only transfers use this flag. An explicit false must survive editing
  /// and sync, even when there are no fees or other financial details.
  final bool? isRepayment;

  bool repaymentFor({required bool toCreditCard}) =>
      debtKind == null && (isRepayment ?? toCreditCard);

  final List<ExpenseSplit> splits;
  final String? refundCategoryId;
  final String? payer;
  final List<ExpenseShare> shares;

  bool get hasAllocations =>
      splits.isNotEmpty || shares.isNotEmpty || payer != null;

  void validateAllocations(String kind, int paid) {
    if (isRepayment != null && (kind != 'transfer' || debtKind != null)) {
      throw ArgumentError('Repayment flag requires a non-debt transfer');
    }
    if (!hasAllocations && refundCategoryId == null) return;
    final ids = splits.map((p) => p.categoryId).toSet();
    if (kind != 'expense' ||
        paid <= 0 ||
        paid > 9007199254740991 ||
        splits.length == 1 ||
        splits.length > 50 ||
        shares.length > 50 ||
        ids.length != splits.length ||
        splits.any((p) =>
            p.categoryId.trim().isEmpty ||
            p.categoryName.trim().isEmpty ||
            p.amountMinor <= 0) ||
        (refundCategoryId != null && !ids.contains(refundCategoryId)) ||
        (splits.isNotEmpty &&
            splits.fold<int>(0, (a, b) => a + b.amountMinor) != paid) ||
        (payer != null && (payer!.trim().isEmpty || payer!.length > 80)) ||
        shares.any((p) =>
            p.name.trim().isEmpty ||
            p.name.length > 80 ||
            p.amountMinor <= 0) ||
        shares.map((p) => p.name.trim()).toSet().length != shares.length ||
        (shares.isNotEmpty &&
            shares.fold<int>(0, (a, b) => a + b.amountMinor) != paid)) {
      throw ArgumentError('Invalid expense allocation');
    }
  }

  /// Pass the original ledger amount when converting a foreign-currency refund.
  /// Use cumulative rounding so a one-cent residual is never counted twice.
  Map<String, double> categoryAmounts(double net, {double? gross}) {
    if (splits.isEmpty) return const {};
    final total = splits.fold<int>(0, (a, b) => a + b.amountMinor);
    final base = gross ?? total / 100;
    final refund =
        base > 0 ? (total * (1 - net / base)).round().clamp(0, total) : 0;
    final weights = [
      for (final part in splits)
        (part.amountMinor - (part.categoryId == refundCategoryId ? refund : 0))
            .clamp(0, part.amountMinor)
            .toInt()
    ];
    final remaining = weights.fold<int>(0, (a, b) => a + b);
    var prev = 0.0;
    var cumulative = 0;
    final result = <String, double>{};
    for (var i = 0; i < splits.length; i++) {
      cumulative += weights[i];
      final current = cumulative == remaining
          ? net
          : ((net * 100 * cumulative / remaining + 0.500000001).floor() / 100)
              .clamp(prev, net)
              .toDouble();
      result[splits[i].categoryId] = current - prev;
      prev = current;
    }
    return result;
  }

  bool get hasDetails =>
      hasAllocations ||
      reimbursable ||
      discount != 0 ||
      fee != 0 ||
      settlementKind != null ||
      isRepayment != null ||
      debtKind != null;

  FinancialDetails copyWith({
    List<ExpenseSplit>? splits,
    List<ExpenseShare>? shares,
    String? payer,
    String? refundCategoryId,
    bool? reimbursable,
    int? discount,
    int? fee,
    bool? feeDeducted,
    bool? reimbursementClosed,
    String? debtKind,
    bool? isRepayment,
    bool clearRepayment = false,
  }) =>
      FinancialDetails(
        splits: splits ?? this.splits,
        shares: shares ?? this.shares,
        payer: payer == '' ? null : payer ?? this.payer,
        refundCategoryId: refundCategoryId == ''
            ? null
            : refundCategoryId ?? this.refundCategoryId,
        reimbursable: reimbursable ?? this.reimbursable,
        discount: discount ?? this.discount,
        fee: fee ?? this.fee,
        feeDeducted: feeDeducted ?? this.feeDeducted,
        settlementKind: settlementKind,
        originalTransactionId: originalTransactionId,
        reimbursementBatchId: reimbursementBatchId,
        reimbursementClosed: reimbursementClosed ?? this.reimbursementClosed,
        debtKind: (debtKind ?? this.debtKind) == ''
            ? null
            : debtKind ?? this.debtKind,
        debtOriginId: debtOriginId,
        isRepayment: clearRepayment || (debtKind ?? this.debtKind ?? '').isNotEmpty
            ? null
            : isRepayment ?? this.isRepayment,
      );

  String? toStorage() => hasDetails
      ? jsonEncode({
          if (splits.isNotEmpty)
            'splits': [
              for (final p in splits)
                {
                  'category_id': p.categoryId,
                  'category_name': p.categoryName,
                  'amount_minor': p.amountMinor
                }
            ],
          if (refundCategoryId != null) 'refund_category_id': refundCategoryId,
          if (payer != null) 'payer': payer,
          if (shares.isNotEmpty)
            'shares': [
              for (final p in shares)
                {'name': p.name, 'amount_minor': p.amountMinor}
            ],
          'reimbursable': reimbursable,
          'discount_minor': discount,
          'fee_minor': fee,
          'fee_mode': feeDeducted ? 'deducted' : 'added',
          if (settlementKind != null) 'settlement_kind': settlementKind,
          if (originalTransactionId != null)
            'original_transaction_id': originalTransactionId,
          if (reimbursementBatchId != null)
            'reimbursement_batch_id': reimbursementBatchId,
          if (reimbursementClosed) 'reimbursement_closed': true,
          if (debtKind != null) 'debt_kind': debtKind,
          if (debtOriginId != null) 'debt_origin_id': debtOriginId,
          if (isRepayment != null) 'is_repayment': isRepayment,
        })
      : null;

  int inputAmount(String kind, int stored) => switch (kind) {
        'expense' => stored + discount,
        'transfer' when feeDeducted => stored + fee,
        _ => stored,
      };

  int storedAmount(String kind, int entered) {
    if (kind == 'expense') return expensePaid(entered, discount: discount);
    if (kind == 'transfer') {
      final principal = feeDeducted ? entered - fee : entered;
      transferAmounts(principal, fee: fee, discount: discount);
      if (debtKind != null && principal == 0) {
        throw ArgumentError('debt principal must be positive');
      }
      return principal;
    }
    return entered;
  }
}

/// Exact arithmetic for amounts already expressed in integer minor units.
int expensePaid(int gross, {int discount = 0}) {
  if (discount < 0 || discount > gross) {
    throw ArgumentError('discount must be between zero and the gross amount');
  }
  return gross - discount;
}

typedef TransferAmounts = ({int debit, int credit, int fee, int discount});

/// Principal is the amount received at the destination.
TransferAmounts transferAmounts(
  int principal, {
  int fee = 0,
  int discount = 0,
}) {
  if (principal < 0 || fee < 0) {
    throw ArgumentError('principal and fee must be nonnegative');
  }
  return (
    debit: expensePaid(principal + fee, discount: discount),
    credit: principal,
    fee: fee,
    discount: discount,
  );
}

typedef Settlement = ({int applied, int excess, int remaining});

/// An overpayment preserves the cash received without over-applying it.
Settlement settleAmount(int available, int received) {
  if (available < 0 || received < 0) {
    throw ArgumentError('settlement amounts must be nonnegative');
  }
  final applied = available < received ? available : received;
  return (
    applied: applied,
    excess: received - applied,
    remaining: available - applied,
  );
}
