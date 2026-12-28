import '../db.dart';
import '../../models/financial_amounts.dart';

/// An absent decision is never interpreted as a request to delete.
class AccountDeletionDecision {
  const AccountDeletionDecision.delete() : destinationId = null;
  const AccountDeletionDecision.move(int id) : destinationId = id;

  final int? destinationId;
  bool get deletes => destinationId == null;
}

enum AccountDeletionIssue implements Exception {
  stale,
  incomplete,
  readOnly,
  linkedPayment,
}

/// A snapshot of the account and all its transactions, independent of the
/// current ledger, date, visibility and pagination filters in the detail page.
class AccountDeletionPreview {
  AccountDeletionPreview({
    required this.source,
    required this.transactions,
    required this.accounts,
    required this.ledgers,
    required this.categories,
    required this.payments,
    required this.recurring,
  });

  final Account source;
  final List<Transaction> transactions;
  final Map<int, Account> accounts;
  final Map<int, Ledger> ledgers;
  final Map<int, String> categories;
  // Also includes payment IDs on other accounts. They may never be deleted
  // implicitly to make an original transaction removable.
  final Map<int, Set<int>> payments;
  final List<RecurringTransaction> recurring;

  bool get readOnly => transactions.any((tx) =>
      ledgers[tx.ledgerId]?.myRole != 'owner' ||
      (tx.accountSyncIdOverride?.isNotEmpty ?? false) ||
      (tx.toAccountSyncIdOverride?.isNotEmpty ?? false));

  bool canMove(Transaction tx, Account target) {
    if (target.id == source.id ||
        target.hidden ||
        target.currency.toUpperCase() != source.currency.toUpperCase() ||
        (tx.currencyCode != null &&
            tx.currencyCode!.toUpperCase() != target.currency.toUpperCase())) {
      return false;
    }
    if (tx.type != 'transfer') return true;
    final from = tx.accountId == source.id ? target.id : tx.accountId;
    final to = tx.toAccountId == source.id ? target.id : tx.toAccountId;
    if (from == null || to == null || from == to) return false;
    // The debt endpoint of a repayment is fixed by its original principal.
    final detail = FinancialDetails.fromStorage(tx.financialDetailsJson);
    if (detail.debtOriginId == null) return true;
    return !(detail.debtKind == 'repay' && tx.toAccountId == source.id ||
        detail.debtKind == 'collect' && tx.accountId == source.id);
  }

  /// A receipt may live in another account. An expense with remaining receipts
  /// can move, but cannot be removed. A serviced principal cannot change sides.
  bool needsPaymentReversal(
      Transaction tx, Map<int, AccountDeletionDecision> decisions) {
    final linked = payments[tx.id];
    if (linked == null || !linked.any((id) => decisions[id]?.deletes != true)) {
      return false;
    }
    return tx.type == 'transfer' || decisions[tx.id]?.deletes == true;
  }

  void validate(Map<int, AccountDeletionDecision> decisions) {
    if (readOnly) throw AccountDeletionIssue.readOnly;
    if (decisions.length != transactions.length) {
      throw AccountDeletionIssue.incomplete;
    }
    for (final tx in transactions) {
      final choice = decisions[tx.id];
      if (choice == null) throw AccountDeletionIssue.incomplete;
      if (!choice.deletes) {
        final target = accounts[choice.destinationId];
        if (target == null || !canMove(tx, target)) {
          throw AccountDeletionIssue.incomplete;
        }
      }
      if (needsPaymentReversal(tx, decisions)) {
        throw AccountDeletionIssue.linkedPayment;
      }
    }
  }
}
