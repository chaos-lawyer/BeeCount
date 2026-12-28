import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';

import '../../../../data/db.dart';
import '../../../../data/repositories/local/local_transaction_deletion.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../utils/category_utils.dart';
import '../../../../utils/currencies.dart';
import '../../../../utils/format_money.dart';
import 'transaction_search.dart';

String _date(DateTime? day) =>
    day == null ? '…' : day.toLocal().toIso8601String().substring(0, 10);

Map<String, String> searchFilters(
    TransactionSearchController c, AppLocalizations l) {
  final f = c.filter;
  final categoryName = CategoryUtils.displayName(f.category?.name, l,
      kind: f.category?.kind ?? 'expense');
  return {
    if (f.noAttachment) 'noAttachment': l.searchMissingAttachment,
    if (f.uncategorized) 'uncategorized': l.commonUncategorized,
    if (f.pending) 'pending': l.reimbursementPending,
    if (f.category != null)
      'category': f.directOnly
          ? '$categoryName · ${l.analyticsCategoryUnspecified}'
          : categoryName,
    if (f.accountId != null)
      'account':
          c.accounts.where((a) => a.id == f.accountId).firstOrNull?.name ??
              l.exportCsvHeaderAccount,
    if (f.tagId != null)
      'tag': c.availableTags.where((t) => t.id == f.tagId).firstOrNull?.name ??
          l.exportCsvHeaderTags,
    if (f.kind != null)
      'kind': f.kind == 'income'
          ? l.exportTypeIncome
          : f.kind == 'expense'
              ? l.exportTypeExpense
              : l.transferTitle,
    if (f.minimum != null || f.maximum != null)
      'amount':
          '${f.basis == SearchAmountBasis.original ? l.v4SearchOriginalAmount : l.v4SearchLedgerAmount} ${f.minimum ?? 0} — ${f.maximum ?? '∞'}',
    if (f.start != null || f.end != null)
      'date': '${_date(f.start)} – ${_date(f.end)}',
  };
}

String batchScope(
    TransactionSearchController c, AppLocalizations l, String ledger) {
  final labels = searchFilters(c, l);
  return [
    ledger,
    labels.remove('date') ?? l.searchBatchAllHistory,
    if (c.query.isNotEmpty) '“${c.query}”',
    ...labels.values,
  ].join(' · ');
}

String batchAmounts(Iterable<Transaction> rows, AppLocalizations l,
    String currency, bool hidden) {
  final amounts = batchFlows(rows);
  String label(BatchFlow kind) => switch (kind) {
        BatchFlow.expense => l.exportTypeExpense,
        BatchFlow.income => l.exportTypeIncome,
        BatchFlow.refund => l.recordingRefund,
        BatchFlow.reimbursement => l.recordingReimbursementReceipt,
        BatchFlow.transfer => l.exportTypeTransfer,
        BatchFlow.fee => l.recordingTransferFee,
        BatchFlow.discount => l.recordingDiscount,
      };
  String money(double value) => hidden
      ? '••••'
      : '${getDistinctCurrencySymbol(currency)}${formatMoneyCompact(value, trimZeros: false)}';
  return [
    for (final kind in BatchFlow.values)
      if (amounts.containsKey(kind)) '${label(kind)} ${money(amounts[kind]!)}',
  ].join(' · ');
}

enum BatchReviewStage { blocked, confirm, result }

/// A blocked preview has no destructive action. Opting into a subset always
/// opens a second, independent confirmation for those exact rows.
Future<bool> reviewBatchDeletion(
  BuildContext context, {
  required BatchDeletionPreview preview,
  required String scope,
  required bool hidden,
  required BatchReviewStage stage,
  required ValueChanged<int> onView,
}) async {
  final l = AppLocalizations.of(context);
  final blocked = stage == BatchReviewStage.blocked;
  final result = stage == BatchReviewStage.result;
  final eligible = preview.eligible;
  final kept = preview.blocked.length;
  final ledger = preview.selection.ledger;
  final rows = result
      ? preview.selection.rows.values.toList()
      : blocked
          ? preview.selection.rows.values
              .where((t) => preview.blocked.containsKey(t.id))
              .toList()
          : eligible;
  String amounts(Iterable<Transaction> values) =>
      batchAmounts(values, l, ledger.currency, hidden);
  final title = result
      ? l.searchBatchDeletedCount(eligible.length, kept)
      : l.searchBatchDeleteConfirmTitle;
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => BeeDialog(
          title: Text(title),
          stackActions: blocked,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(scope),
              const SizedBox(height: 8),
              if (!result) ...[
                Text(blocked
                    ? l.searchBatchBlocked
                    : l.searchBatchDeleteConfirmMessage(eligible.length)),
                const SizedBox(height: 8),
              ],
              if (!blocked)
                Text(amounts(eligible),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              SizedBox(
                height: (rows.length * 90.0).clamp(90.0, 210.0),
                child: ListView.separated(
                  primary: false,
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (_, index) {
                    final t = rows[index];
                    final refund = preview.blocked[t.id];
                    final row = [
                      _date(t.happenedAt),
                      if (t.note?.isNotEmpty ?? false) t.note!,
                      amounts([t]),
                    ].join(' · ');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row),
                        if (refund != null)
                          TextButton(
                            onPressed: () {
                              Navigator.pop(dialog, false);
                              onView(t.id);
                            },
                            child: Text(refund
                                ? l.searchBatchViewRefund
                                : l.searchBatchViewLinked),
                          )
                        else if (result)
                          Text(l.commonDeleted),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(result ? l.commonConfirm : l.commonCancel),
            ),
            if (blocked && eligible.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(l.searchBatchOnlyEligible(eligible.length)),
              ),
            if (!blocked && !result)
              BeeButton(
                kind: BeeButtonKind.danger,
                label: l.commonDelete,
                onPressed: () => Navigator.pop(dialog, true),
              ),
          ],
        ),
      ) ??
      false;
}
