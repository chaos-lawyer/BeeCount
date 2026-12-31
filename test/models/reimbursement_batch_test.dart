import 'package:beecount/data/db.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/models/reimbursement_activity.dart';
import 'package:beecount/models/reimbursement_batch.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Transaction row(int id,
          {String? batch,
          int ledger = 1,
          String currency = 'CNY',
          int? account = 1,
          String? origin,
          int second = 12,
          String kind = 'reimbursement_receipt'}) =>
      Transaction(
          id: id,
          ledgerId: ledger,
          syncId: 'tx-$id',
          type: 'income',
          accountId: account,
          currencyCode: currency,
          amount: 0.29,
          nativeAmount: 1.25,
          happenedAt: DateTime(2026, 12, 18, 11, 12, second, id),
          excludeFromStats: true,
          excludeFromBudget: true,
          financialDetailsJson: FinancialDetails(
            reimbursementBatchId: batch,
            settlementKind: kind,
            originalTransactionId: origin ?? 'expense-$id',
          ).toStorage());

  test('a 37-item payment is one row, even at a preview cut, with exact cents',
      () {
    final source = List.generate(37, (i) => row(i, batch: 'one'));
    final grouped = ReimbursementRows(source, (r) => r);
    final batch = grouped.batches[0]!;
    expect(grouped.rows, [source.first]);
    expect(batch.receipts, source);
    expect(batch.totalMinor, 1073);
    expect(batch.nativeAmount, 46.25);
    expect(source, hasLength(37));
    final page =
        ReimbursementRows(source.sublist(19), (r) => r, index: grouped.batches);
    expect(page.rows, [source[19]]);
    expect(page.batches[19], same(batch));
    final details =
        FinancialDetails.fromStorage(source.first.financialDetailsJson);
    expect(
        FinancialDetails.fromStorage(details.copyWith().toStorage())
            .reimbursementBatchId,
        'one');
  });

  test(
      'explicit batch does not absorb other ledgers, currencies, refunds or individual receipts',
      () {
    final rows = [
      row(1, batch: 'team'),
      row(2, batch: 'team', ledger: 2),
      row(3, batch: 'team', currency: 'USD'),
      row(4, kind: 'refund'),
      row(5, batch: 'individual'),
      row(6, batch: 'team', second: 24),
      row(7),
      row(8, batch: 'team', kind: 'refund')
    ];
    final grouped = ReimbursementRows(rows, (r) => r);
    expect(grouped.rows.map((tx) => tx.id), [1, 2, 3, 4, 5, 7, 8]);
    expect(grouped.batches.keys, [1, 6]);
  });

  test(
      'legacy grouping needs distinct originals, account, ledger, currency and same second',
      () {
    final rows = [
      row(1),
      row(2, account: 2),
      row(3, ledger: 2),
      row(4, currency: 'USD'),
      row(5, second: 13),
      row(6, kind: 'refund'),
      row(7),
      row(8, account: null),
      row(9, account: null),
      row(10, second: 23, origin: 'same'),
      row(11, second: 23, origin: 'same'),
    ];
    final index = ReimbursementBatch.index(rows);
    expect(index.keys, [1, 7]);
    expect(index[1]!.totalMinor, 58);
    expect(index[1], same(index[7]));
  });

  Transaction expense(int id) => Transaction(
        id: -id,
        ledgerId: 1,
        type: 'expense',
        syncId: 'expense-$id',
        amount: 1.00,
        happenedAt: DateTime(2026, 11),
        excludeFromStats: false,
        excludeFromBudget: false,
        financialDetailsJson:
            const FinancialDetails(reimbursable: true).toStorage(),
      );

  ReimbursementActivity activity(List<Transaction> transactions) =>
      ReimbursementActivity([
        for (final tx in transactions)
          (t: tx, category: null, account: null, toAccount: null),
      ]);

  test(
      'edit rows preserve the selected order and exclude only their own receipt',
      () {
    final receipts = [row(1, batch: 'trip'), row(2, batch: 'trip')];
    final data = activity([
      expense(1),
      expense(2),
      ...receipts,
      row(3, origin: 'expense-1', kind: 'refund'),
      row(4, origin: 'expense-1', batch: 'other'),
      row(5, origin: 'expense-2', kind: 'refund').copyWith(amount: 1.50),
    ]);
    final reverse = ReimbursementBatch.index(receipts.reversed)[2]!;
    final entries = data.batchEntries(reverse);
    expect(entries.map((e) => e.row.t.id), [-2, -1]);
    expect(entries.map((e) => e.receipt), receipts.reversed);
    expect(entries.map((e) => e.remainingMinor), [0, 42]);
    expect(reverse.batchId, 'trip');
  });

  test(
      'missing origins, duplicate originals and clipped or stale groups cannot be edited',
      () {
    final receipts = [row(1, batch: 'trip'), row(2, batch: 'trip')];
    final batch = ReimbursementBatch.index(receipts)[1]!;
    expect(activity([expense(1), ...receipts]).batchEntries(batch), isEmpty);
    final origins = [expense(1), expense(2), expense(3)];
    expect(
        activity([...origins, ...receipts, row(3, batch: 'trip')])
            .batchEntries(batch),
        isEmpty);
    expect(
        activity([
          ...origins,
          receipts.first,
          receipts.last.copyWith(amount: 3.2)
        ]).batchEntries(batch),
        isEmpty);
    final duplicate = activity(
        [...origins, ...receipts, row(3, batch: 'trip', origin: 'expense-2')]);
    expect(duplicate.batchEntries(duplicate.batches[1]!), isEmpty);
  });
}
