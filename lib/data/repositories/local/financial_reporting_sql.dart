/// Shared SQLite calculations for linked receipts in spending reports and budgets.
const recognizedExpenseSql = r"""
  (COALESCE(json_extract(financial_details_json, '$.reimbursable'), 0) = 0
   OR COALESCE(json_extract(financial_details_json, '$.reimbursement_closed'), 0) = 1)
  """;
const _receiptOrigin = r"json_extract(transactions.financial_details_json, '$.original_transaction_id')";
const _joinedReceiptOrigin = r"json_extract(receipt.financial_details_json, '$.original_transaction_id')";
const _receivedCents = """
  COALESCE((SELECT SUM(ROUND(receipt.amount * 100)) FROM transactions receipt
    WHERE receipt.ledger_id = transactions.ledger_id
      AND $_joinedReceiptOrigin = transactions.sync_id), 0)
  """;
const _nativeRate = "COALESCE(native_amount / NULLIF(amount, 0), 1.0)";
const netExpenseSql = """
  CASE WHEN $_receivedCents = 0 THEN COALESCE(native_amount, amount)
       ELSE MAX(ROUND(amount * 100) - $_receivedCents, 0) / 100.0 * $_nativeRate END
  """;
const settlementExcessSql = """
  MAX(ROUND(amount * 100) - MAX(
    COALESCE((SELECT ROUND(original.amount * 100) FROM transactions original
      WHERE original.ledger_id = transactions.ledger_id AND original.sync_id = $_receiptOrigin), 0)
    - COALESCE((SELECT SUM(ROUND(receipt.amount * 100)) FROM transactions receipt
      WHERE receipt.ledger_id = transactions.ledger_id
        AND $_joinedReceiptOrigin = $_receiptOrigin
        AND (receipt.happened_at, receipt.sync_id) < (transactions.happened_at, transactions.sync_id)), 0),
    0), 0) / 100.0 * $_nativeRate
  """;
const feeInLedgerCurrencySql =
    r"COALESCE(json_extract(financial_details_json, '$.fee_minor'), 0) / 100.0"
    " * $_nativeRate";


const recognizedPostingSql = """
  (exclude_from_stats = 0 AND (type != 'expense' OR $recognizedExpenseSql))
  OR (type = 'income' AND $_receiptOrigin IS NOT NULL AND $settlementExcessSql > 0)
  """;

const reportingAmountSql = """
  CASE
    WHEN type = 'income' AND $_receiptOrigin IS NOT NULL THEN $settlementExcessSql
    WHEN type = 'expense' THEN $netExpenseSql
    ELSE COALESCE(native_amount, amount)
  END
  """;
const receiptOriginSql = _receiptOrigin;
