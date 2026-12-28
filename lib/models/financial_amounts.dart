import 'dart:convert';

class FinancialDetails {
  const FinancialDetails({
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
  });

  factory FinancialDetails.fromStorage(String? raw) {
    if (raw == null) return const FinancialDetails();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return FinancialDetails(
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
    );
  }

  final bool reimbursable, feeDeducted;
  final int discount, fee;
  final String? settlementKind, originalTransactionId, debtKind, debtOriginId;
  final String? reimbursementBatchId;
  final bool reimbursementClosed;

  bool get hasDetails =>
      reimbursable ||
      discount != 0 ||
      fee != 0 ||
      settlementKind != null ||
      debtKind != null;

  FinancialDetails copyWith({
    bool? reimbursable,
    int? discount,
    int? fee,
    bool? feeDeducted,
    bool? reimbursementClosed,
    String? debtKind,
  }) =>
      FinancialDetails(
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
      );

  String? toStorage() => hasDetails
      ? jsonEncode({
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
