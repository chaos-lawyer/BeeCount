import 'package:beecount/models/financial_amounts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('post actual spending after the coupon', () {
    expect(expensePaid(10000, discount: 100), 9900);
    expect(expensePaid(100, discount: 100), 0);
    expect(() => expensePaid(100, discount: 101), throwsArgumentError);
  });

  test('transfer keeps source debit and destination credit distinct', () {
    expect(
      transferAmounts(100000, fee: 100),
      (debit: 100100, credit: 100000, fee: 100, discount: 0),
    );
    expect(
      transferAmounts(100000, discount: 400),
      (debit: 99600, credit: 100000, fee: 0, discount: 400),
    );
  });

  test('refund and reimbursement share a balance without losing excess', () {
    final refund = settleAmount(10000, 3000);
    final reimbursement = settleAmount(refund.remaining, 9000);
    expect(refund, (applied: 3000, excess: 0, remaining: 7000));
    expect(reimbursement, (applied: 7000, excess: 2000, remaining: 0));
    expect(settleAmount(500, 0), (applied: 0, excess: 0, remaining: 500));
    expect(() => settleAmount(100, -1), throwsArgumentError);
  });
}
