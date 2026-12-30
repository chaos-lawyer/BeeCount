import '../l10n/app_localizations.dart';
import '../models/financial_amounts.dart';

String? transactionDebtLabel(AppLocalizations l, String? kind) =>
    switch (kind) {
      'borrow' => l.recordingDebtBorrow,
      'lend' => l.recordingDebtLend,
      'repay' => l.recordingDebtRepay,
      'collect' => l.recordingDebtCollect,
      _ => null,
    };

String transferLabel(AppLocalizations l, FinancialDetails details,
        {required bool toCreditCard}) =>
    transactionDebtLabel(l, details.debtKind) ??
    (details.repaymentFor(toCreditCard: toCreditCard)
        ? l.repaymentLabel
        : l.transferTitle);
