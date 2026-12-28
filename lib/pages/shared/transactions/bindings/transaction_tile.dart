import '../../../../models/reimbursement_batch.dart';
import '../../../transaction/reimbursement/reimbursement_batch_page.dart';
import '../../../../models/financial_amounts.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/db.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../attachment/attachment_preview_page.dart';
import '../../../tag/tag_detail_page.dart';
import '../../../transaction/category_detail_page.dart';
import '../../../transaction/transaction_detail_page.dart';
import '../../../../utils/category_utils.dart';
import '../../../../utils/transaction_edit_utils.dart';
import '../transaction_list_item.dart';
import '../../resources/category_icon_adapter.dart';
import '../../../transaction/search/bindings/transaction_search.dart';

class TransactionTileBinding extends ConsumerWidget {
  const TransactionTileBinding(
      {super.key,
      required this.row,
      required this.tags,
      required this.attachmentCount,
      this.batch = false,
      this.receiptBatch,
      this.selected = false,
      this.onSelect,
      this.fullDate = false,
      this.allLedgers = false,
      this.ledgerName,
      this.baseCurrency,
      this.transferDirection,
      this.canDelete = false,
      this.allowManagement,
      this.openDetailsOnTap = false,
      this.allowCategoryNavigation = true,
      this.accountsEnabled = true,
      required this.onReturned});
  final SearchTransaction row;
  final ReimbursementBatch? receiptBatch;
  final List<Tag> tags;
  final int attachmentCount;
  final bool batch,
      selected,
      accountsEnabled,
      fullDate,
      openDetailsOnTap,
      allLedgers,
      allowCategoryNavigation;
  final String? ledgerName, baseCurrency;
  final int? transferDirection;
  final bool canDelete;

  /// 账户和分类详情根据每条流水的账本权限开启编辑和删除。其他列表保留自己的操作。
  final bool? allowManagement;
  final VoidCallback? onSelect;
  final VoidCallback onReturned;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = row.t, transfer = row.t.type == 'transfer';
    final group = receiptBatch;
    if (group != null && !batch) {
      return ReimbursementBatchTile(
        batch: group,
        baseCurrency: baseCurrency,
        accountName: accountsEnabled ? row.account?.name : null,
        ledgerName: ledgerName,
        alwaysShowCurrency: allLedgers,
        fullDate: fullDate,
        horizontalInset: 0,
        onReturned: onReturned,
      );
    }
    final detailsOnly = openDetailsOnTap || allowManagement == false;
    final l = AppLocalizations.of(context);
    final financial = FinancialDetails.fromStorage(t.financialDetailsJson);
    final isSettlement =
        financial.reimbursable || financial.settlementKind != null;
    final name =
        CategoryUtils.getDisplayName(row.category?.name, context, kind: t.type);
    Future<void> open(Widget page) async {
      await Navigator.push(
          context, MaterialPageRoute<void>(builder: (_) => page));
      onReturned();
    }

    Future<void> openDetails() => open(TransactionDetailPage(
        transactionId: t.id, ledgerId: t.ledgerId, allLedgers: allLedgers));

    Future<void> edit() async {
      await TransactionEditUtils.editTransaction(context, ref, t, row.category);
      if (context.mounted) onReturned();
    }

    return TransactionListItem(
        reimbursementTransaction: t,
        gestureTransaction: detailsOnly ? null : t,
        gestureAllLedgers: allLedgers,
        afterGestureAction: onReturned,
        horizontalInset: 0,
        icon: getCategoryIconData(category: row.category, categoryName: name),
        category: row.category,
        ledgerName: ledgerName,
        baseCurrencyCode: baseCurrency,
        alwaysShowCurrency: allLedgers,
        canDelete: allowManagement ?? canDelete,
        title: transfer && (t.note?.isEmpty ?? true)
            ? l.transferTitle
            : t.note ?? '',
        categoryName: transfer ? null : name,
        accountName: !accountsEnabled
            ? null
            : transfer
                ? [row.account?.name, row.toAccount?.name]
                    .whereType<String>()
                    .join(' → ')
                : row.account?.name,
        amount: t.amount,
        currencyCode: t.currencyCode,
        nativeAmount: t.nativeAmount,
        isExpense: t.type == 'expense',
        isTransfer: transfer,
        transferDirection: transferDirection,
        excludeFromStats: t.excludeFromStats,
        excludeFromBudget: t.excludeFromBudget,
        happenedAt: t.happenedAt,
        showFullDate: fullDate,
        tags: tags
            .map((tag) => (id: tag.id, name: tag.name, color: tag.color))
            .toList(),
        attachmentCount: attachmentCount,
        onAttachmentTap: () => open(AttachmentPreviewPage.fromTransaction(
            transactionId: t.id, allowDelete: false)),
        onTagTap: (id, name) => open(
            TagDetailPage(tagId: id, tagName: name, allLedgers: allLedgers)),
        isSelectionMode: batch,
        isSelected: selected,
        onSelectionChanged: onSelect,
        onTap: batch
            ? null
            : detailsOnly || isSettlement
                ? openDetails
                : edit,
        onLongPressStart: batch
            ? null
            : (details) async {
                final action = await showBeeContextMenu<String>(context,
                    anchor: details.globalPosition,
                    items: [
                      BeeMenuAction(
                          value: 'detail',
                          label: l.v4TransactionDetailTitle,
                          icon: const BeeLineIcon('FileText', size: 18)),
                      if (allowManagement == true && !detailsOnly) ...[
                        BeeMenuAction(
                            value: 'edit',
                            label: l.commonEdit,
                            icon: const BeeLineIcon('Pencil', size: 18)),
                        BeeMenuAction(
                            value: 'delete',
                            label: l.commonDelete,
                            danger: true,
                            icon: const BeeLineIcon('Trash2', size: 18)),
                      ],
                    ]);
                if (!context.mounted) return;
                switch (action) {
                  case 'detail':
                    await openDetails();
                  case 'edit':
                    await edit();
                  case 'delete':
                    TransactionListItem.scheduleDeletion(context, ref, t);
                }
              },
        onCategoryTap: !allowCategoryNavigation ||
                batch ||
                transfer ||
                row.category == null
            ? null
            : () => open(CategoryDetailPage(
                categoryId: row.category!.id,
                categoryName: name,
                allLedgers: allLedgers)));
  }
}
