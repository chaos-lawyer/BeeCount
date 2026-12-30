/// Shared SQLite calculations for linked receipts in spending reports and budgets.
const recognizedExpenseSql = r"""
  (COALESCE(json_extract(financial_details_json, '$.reimbursable'), 0) = 0
   OR COALESCE(json_extract(financial_details_json, '$.reimbursement_closed'), 0) = 1)
  """;
const _receiptOrigin = r"json_extract(transactions.financial_details_json, '$.original_transaction_id')";
const _joinedReceiptOrigin = r"json_extract(receipt.financial_details_json, '$.original_transaction_id')";
// json_extract has no affinity. A TEXT column on the right of "=" makes
// SQLite coerce the indexed expression, scanning the ledger once per expense.
// Unary + strips the column affinity without changing the string ID. Force the
// matching indexes for the correlated reads even before SQLite has statistics.
const _receivedCents = """
  COALESCE((SELECT SUM(ROUND(receipt.amount * 100)) FROM transactions receipt
    INDEXED BY idx_transactions_settlement_origin
    WHERE receipt.ledger_id = transactions.ledger_id
      AND $_joinedReceiptOrigin = +transactions.sync_id), 0)
  """;
const _nativeRate = "COALESCE(native_amount / NULLIF(amount, 0), 1.0)";
const netExpenseSql = """
  CASE WHEN $_receivedCents = 0 THEN COALESCE(native_amount, amount)
       ELSE MAX(ROUND(amount * 100) - $_receivedCents, 0) / 100.0 * $_nativeRate END
  """;
const settlementExcessSql = """
  MAX(ROUND(amount * 100) - MAX(
    COALESCE((SELECT ROUND(original.amount * 100) FROM transactions original
      INDEXED BY idx_transactions_sync_id
      WHERE original.ledger_id = transactions.ledger_id AND original.sync_id = $_receiptOrigin), 0)
    - COALESCE((SELECT SUM(ROUND(receipt.amount * 100)) FROM transactions receipt
      INDEXED BY idx_transactions_settlement_origin
      WHERE receipt.ledger_id = transactions.ledger_id
        AND $_joinedReceiptOrigin = $_receiptOrigin
        AND (receipt.happened_at, receipt.sync_id) < (transactions.happened_at, transactions.sync_id)), 0),
    0), 0) / 100.0 * $_nativeRate
  """;
const feeInLedgerCurrencySql =
    r"COALESCE(json_extract(financial_details_json, '$.fee_minor'), 0) / 100.0"
    " * $_nativeRate";


// A transfer principal is never a spending posting. The fee has no
// persisted category and is projected into its own read-only category.
const transferFeeCategoryId = 0;
const reportingFeeSql = "type = 'transfer' AND $feeInLedgerCurrencySql > 0";
// Never label foreign face value as ledger currency when the snapshot is
// missing. Explicit conversions (also an explicit 1:1) are left untouched.
const valuedPostingSql = """
  (transactions.native_amount IS NOT NULL
    OR COALESCE(transactions.currency_code, '') = ''
    OR UPPER(transactions.currency_code) = UPPER(COALESCE(
      (SELECT currency FROM ledgers WHERE id = transactions.ledger_id), 'CNY')))
  """;
const recognizedPostingSql = """
  $valuedPostingSql AND (
  (exclude_from_stats = 0 AND (type != 'expense' OR $recognizedExpenseSql)
    AND (type != 'income' OR $_receiptOrigin IS NULL))
  OR (type = 'income' AND $_receiptOrigin IS NOT NULL AND $settlementExcessSql > 0))
  """;

const reportingAmountSql = """
  CASE
    WHEN type = 'income' AND $_receiptOrigin IS NOT NULL THEN $settlementExcessSql
    WHEN type = 'expense' THEN $netExpenseSql
    WHEN type = 'transfer' THEN $feeInLedgerCurrencySql
    ELSE COALESCE(native_amount, amount)
  END
  """;

/// Matches ReportingPostings.pendingReimbursement and reimbursementReceipt.
/// The correlated settlement lookups cover all dates, including later months.
const reimbursementTotalsSql = """
  COALESCE(SUM(CASE
    WHEN type = 'expense' AND NOT $recognizedExpenseSql AND $valuedPostingSql
      THEN $netExpenseSql
    ELSE 0 END), 0) AS advances,
  COALESCE(SUM(CASE
    WHEN type = 'income' AND $valuedPostingSql
      AND json_extract(financial_details_json, '\$.settlement_kind') = 'reimbursement_receipt'
      THEN MAX(0.0, COALESCE(native_amount, amount) - $settlementExcessSql)
    ELSE 0 END), 0) AS receipts
  """;

/// Canonical ledger-currency totals for date groups, calendar and summary.
/// Check settlement receipts first because their principal is excluded from
/// statistics but an overpayment belongs to the actual day of receipt.
const reportingTotalsSql = """
  COALESCE(SUM(CASE
    WHEN NOT $valuedPostingSql THEN 0
    WHEN type = 'income' AND $_receiptOrigin IS NOT NULL THEN $settlementExcessSql
    WHEN type = 'income' AND exclude_from_stats = 0 THEN COALESCE(native_amount, amount)
    ELSE 0 END), 0) AS income,
  COALESCE(SUM(CASE
    WHEN NOT $valuedPostingSql THEN 0
    WHEN exclude_from_stats = 1 THEN 0
    WHEN type = 'expense' AND $recognizedExpenseSql THEN $netExpenseSql
    WHEN type = 'transfer' THEN $feeInLedgerCurrencySql
    ELSE 0 END), 0) AS expense
  """;
