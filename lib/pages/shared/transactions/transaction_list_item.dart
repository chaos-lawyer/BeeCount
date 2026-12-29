import '../../../models/financial_amounts.dart';
import '../../../providers/reimbursement_provider.dart';
import '../../../styles/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/db.dart' as db;
import '../../../l10n/app_localizations.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import '../resources/bindings/recording_category_icon.dart';
import '../../../utils/currencies.dart';
import '../../../utils/category_utils.dart';
import '../../../providers/database_providers.dart';
import '../../../providers/theme_providers.dart';
import '../../../utils/format_money.dart';
import 'bindings/transaction_row_labels.dart';
import 'bindings/transaction_gesture_labels.dart';
import '../../../providers/transaction_gesture_preferences.dart';
import '../../../providers/transaction_swipe_deletion.dart';
import '../../../utils/transaction_edit_utils.dart';
import '../../transaction/transaction_detail_page.dart';
import '../../transaction/detail/bindings/transaction_settlement.dart';
import '../../../providers/recording_preferences.dart';

Color reimbursementReceiptColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xffd6bdff)
        : const Color(0xff6443a0);

class TransactionListItem extends ConsumerWidget {
  static void scheduleDeletion(
      BuildContext context, WidgetRef ref, db.Transaction transaction) {
    final l10n = AppLocalizations.of(context);
    ref.read(transactionSwipeDeletionProvider.notifier).schedule(transaction,
        onFailure: () {
      if (context.mounted) {
        showBeeToast(context, l10n.ledgersDeleteFailed, tone: BeeTone.error);
      }
    });
  }

  final IconData icon;
  final db.Category? category; // 可选的分类对象，用于显示自定义图标
  final String title;
  final double amount;

  /// v30 多币种:交易原币种(null/等于账本本位币 → 维持无符号纯数字;
  /// 外币 → 金额前显示其币种符号,如 JP¥/US$,一眼区分原币)。
  final String? currencyCode;
  final String? baseCurrencyCode;
  final bool alwaysShowCurrency;
  final int? reimbursementCount;
  final int? refundedMinor;

  /// v30 多币种:折账本本位币快照。外币交易在金额右下角显示 ≈ 折算小字(反馈13)。
  final double? nativeAmount;
  final double? horizontalInset;
  final bool journal;
  final bool isExpense; // 决定正负号
  final bool isTransfer; // 是否为转账（转账不显示正负号）
  /// Account history: -1 out, 1 in, 0 same account. Other lists stay neutral.
  final int? transferDirection;
  final bool? hide; // 改为可选,null时使用全局状态
  final VoidCallback? onTap;
  final db.Transaction? gestureTransaction, reimbursementTransaction;
  final VoidCallback? beforeGestureAction, afterGestureAction;
  final bool gestureAllLedgers;
  final GestureLongPressStartCallback? onLongPressStart;
  final VoidCallback? onCategoryTap; // 点击分类图标/名称的回调
  final String? categoryName; // 分类名称，用于显示
  final String? ledgerName; // 账本名称（仅"全部账本"模式下显示标签）
  final bool canDelete;
  final String? accountName; // 账户名称，用于显示
  final DateTime? happenedAt; // 交易时间，用于显示时分

  // 批量选择模式相关
  final bool isSelectionMode; // 是否处于选择模式
  final bool isSelected; // 是否被选中
  final VoidCallback? onSelectionChanged; // 选中状态改变回调
  final bool showFullDate; // 是否显示完整日期（年-月-日 时:分）

  // 标签相关
  final List<({int id, String name, String? color})>? tags; // 关联的标签
  final void Function(int tagId, String tagName)? onTagTap; // 点击标签回调

  // 附件相关
  final int attachmentCount; // 附件数量
  final VoidCallback? onAttachmentTap; // 点击附件图标回调

  final bool excludeFromStats; // 不计入收支:第二行显示「不计收支」标签
  final bool excludeFromBudget; // 不计入预算:第二行显示「不计预算」标签

  const TransactionListItem({
    super.key,
    this.journal = false,
    required this.icon,
    this.category,
    required this.title,
    required this.amount,
    this.currencyCode,
    this.baseCurrencyCode,
    this.alwaysShowCurrency = false,
    this.reimbursementCount,
    this.refundedMinor,
    this.nativeAmount,
    this.horizontalInset,
    required this.isExpense,
    this.isTransfer = false,
    this.transferDirection,
    this.hide,
    this.onTap,
    this.gestureTransaction,
    this.reimbursementTransaction,
    this.beforeGestureAction,
    this.afterGestureAction,
    this.gestureAllLedgers = false,
    this.onLongPressStart,
    this.onCategoryTap,
    this.categoryName,
    this.ledgerName,
    this.canDelete = false,
    this.accountName,
    this.happenedAt,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onSelectionChanged,
    this.showFullDate = false,
    this.tags,
    this.onTagTap,
    this.attachmentCount = 0,
    this.onAttachmentTap,
    this.excludeFromStats = false,
    this.excludeFromBudget = false,
  });

  Color _tagColor(String? value, BuildContext context) {
    if (value == null) return Theme.of(context).colorScheme.primary;
    final hex = value.replaceFirst('#', '');
    final parsed = int.tryParse(hex.length == 6 ? 'ff$hex' : hex, radix: 16);
    return parsed == null
        ? Theme.of(context).colorScheme.primary
        : Color(parsed);
  }

  // The tint belongs to the category symbol, never the sign or transaction
  // type. User-provided artwork keeps its own colors on the Android journal.
  (Color, Color) _categoryColors(BuildContext context) {
    if (!journal) {
      return (BeeCardTheme.of(context).soft, BeeTokens.textSecondary(context));
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (category?.icon) {
      'restaurant' || 'restaurant_menu' || 'fastfood' || 'local_dining' => dark
          ? (const Color(0xff3e3422), const Color(0xfff3ce8e))
          : (const Color(0xfffff5dc), const Color(0xff754b12)),
      'train' ||
      'directions_subway' ||
      'directions_car' ||
      'directions_bus' =>
        dark
            ? (const Color(0xff273950), const Color(0xffa1c1ec))
            : (const Color(0xffe8f1ff), const Color(0xff355e93)),
      'shopping_basket' || 'shopping_bag' || 'shopping_cart' || 'movie' => dark
          ? (const Color(0xff3d315b), const Color(0xffdfc7ff))
          : (const Color(0xfff1ecfb), const Color(0xff76559c)),
      'home' || 'coffee' || 'local_cafe' => dark
          ? (const Color(0xff462f25), const Color(0xffefbb9b))
          : (const Color(0xfffff0e3), const Color(0xff915228)),
      _ => dark
          ? (const Color(0xff193d3c), const Color(0xff8cdbce))
          : (const Color(0xffe2f3ef), const Color(0xff09675d)),
    };
  }

  Widget _transactionIcon(BuildContext context,
      {required bool receipt, required Color color}) {
    if (receipt) return Icon(Icons.call_received, size: 19, color: color);
    final source = category;
    if (source == null) return Icon(icon, size: 19, color: color);
    final glyph =
        RecordingCategoryIcon(category: source, size: 19, color: color);
    if (source.iconType != 'custom' || journal) return glyph;

    // Preserve shading and transparency in custom artwork, only in this list.
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        .2126,
        .7152,
        .0722,
        0,
        0,
        .2126,
        .7152,
        .0722,
        0,
        0,
        .2126,
        .7152,
        .0722,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ]),
      child: glyph,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hidden = hide ?? ref.watch(hideAmountsProvider) ?? false;
    final base = baseCurrencyCode ??
        (currencyCode == null || currencyCode!.isEmpty
            ? 'CNY'
            : ref.watch(currentLedgerProvider).valueOrNull?.currency ?? 'CNY');
    final foreign = currencyCode != null &&
        currencyCode!.isNotEmpty &&
        currencyCode!.toUpperCase() != base.toUpperCase();
    final financialTransaction = reimbursementTransaction ?? gestureTransaction;
    final financial = FinancialDetails.fromStorage(
        financialTransaction?.financialDetailsJson);
    final advance =
        financialTransaction?.type == 'expense' && financial.reimbursable;
    final receipt = financialTransaction?.type == 'income' &&
        financial.settlementKind == 'reimbursement_receipt';
    final refund = financialTransaction?.type == 'income' &&
        financial.settlementKind == 'refund';
    final refundCategory = refund
        ? ref.watch(
            reimbursementActivityProvider(financialTransaction!.ledgerId)
                .select((activity) => activity.valueOrNull
                    ?.origins[financial.originalTransactionId]?.category?.name))
        : null;
    final refunded = advance ? null : refundedMinor;
    final balance = advance
        ? ref.watch(
            reimbursementActivityProvider(financialTransaction!.ledgerId)
                .select((activity) =>
                    activity.valueOrNull?.balances[financialTransaction.id]))
        : null;
    final closed = balance?.closed ?? financial.reimbursementClosed;
    final reimbursementColor = refund
        ? BeeTokens.textSecondary(context)
        : receipt
            ? reimbursementReceiptColor(context)
            : advance
                ? (closed
                    ? BeeTokens.textSecondary(context)
                    : BeeTokens.info(context))
                : null;
    final outstanding = balance == null || closed || hidden
        ? null
        : '${l10n.reimbursementOutstanding} ${formatMoneyCompact(balance.remaining / 100, trimZeros: false)}';
    final reimbursementStatuses = <String, Color>{};
    if (isTransfer && financial.fee > 0) {
      final fee = hidden
          ? l10n.recordingTransferFee
          : '${l10n.recordingTransferFee} ${formatMoneyCompact(financial.fee / 100, trimZeros: false)}';
      reimbursementStatuses[fee] = BeeTokens.textSecondary(context);
    }
    if (advance && reimbursementColor != null) {
      final status = closed
          ? l10n.reimbursementClosed
          : (balance?.received ?? 0) > 0
              ? l10n.reimbursementPartial
              : l10n.reimbursementUnpaid;
      if (closed || outstanding == null || (balance?.received ?? 0) > 0) {
        reimbursementStatuses[status] = reimbursementColor;
      }
      if (outstanding != null) {
        reimbursementStatuses[outstanding] = reimbursementColor;
      }
    }
    if (refunded != null && refunded > 0) {
      final label = refunded >= (amount * 100).round()
          ? l10n.settlementFullyRefunded
          : hidden
              ? l10n.tagDefaultRefunded
              : '${l10n.settlementRefunded} ${formatMoneyCompact(refunded / 100, trimZeros: false)}';
      reimbursementStatuses[label] = BeeTokens.textSecondary(context);
      final remaining = (amount * 100).round() - refunded;
      if (!advance && !hidden && remaining > 0) {
        final actual = formatMoneyCompact(remaining / 100, trimZeros: false);
        reimbursementStatuses['${l10n.settlementActualExpense} $actual'] =
            BeeTokens.textSecondary(context);
      }
    }
    final composed = composeTransactionRowTitle(
        mode: ref.watch(noteDisplayModeProvider),
        categoryName: categoryName,
        title: title);
    final value = isTransfer
        ? (transferDirection == -1 ? -amount : amount)
        : (isExpense ? -amount : amount);
    final sign = advance
        ? ''
        : value < 0
            ? '−'
            : (value == 0 || (isTransfer && transferDirection != 1) ? '' : '+');
    final money = '$sign'
        '${foreign || alwaysShowCurrency ? getDistinctCurrencySymbol(currencyCode?.isNotEmpty == true ? currencyCode! : base) : ''}'
        '${formatMoneyCompact(value.abs(), trimZeros: false)}';
    final hasConversion =
        foreign && nativeAmount != null && nativeAmount != amount;
    final transaction = gestureTransaction;
    final preferences = transaction == null || isSelectionMode
        ? null
        : ref.watch(transactionGesturePreferencesProvider).valueOrNull;
    final region = journal ? JournalDetailRegion.of(context) : null;
    final requestedTap = preferences?[TransactionGesture.tap] ??
        TransactionGestureAction.pageDefault;
    final tap = region != null &&
            transaction != null &&
            !isSelectionMode &&
            requestedTap == TransactionGestureAction.pageDefault
        ? TransactionGestureAction.details
        : requestedTap;

    final refundEnabled = supportsExpenseSettlement(transaction) &&
        (preferences?.containsValue(TransactionGestureAction.refund) ??
            false) &&
        ref.watch(recordingFinancialDetailsAvailableProvider).valueOrNull ==
            true;

    Future<void> open(TransactionGestureAction action) async {
      if (transaction == null) return;
      beforeGestureAction?.call();
      switch (action) {
        case TransactionGestureAction.details:
          final page = TransactionDetailPage(
              transactionId: transaction.id,
              ledgerId: transaction.ledgerId,
              allLedgers: gestureAllLedgers);
          if (region != null) {
            await region.open(context, page);
          } else {
            await Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => page));
          }
        case TransactionGestureAction.edit:
          await TransactionEditUtils.editTransaction(
              context, ref, transaction, category);
        case TransactionGestureAction.copy:
          await TransactionEditUtils.copyTransaction(context, ref, transaction);
        case TransactionGestureAction.refund:
          try {
            await showTransactionRefund(context, ref, transaction);
          } catch (_) {
            if (context.mounted) {
              showBeeToast(context, l10n.commonError, tone: BeeTone.error);
            }
          }
        default:
          return;
      }
      if (context.mounted) afterGestureAction?.call();
    }

    final deletion = transaction == null
        ? null
        : ref.watch(transactionSwipeDeletionProvider
            .select((pending) => pending[transaction.id]));

    Future<void> delete() async {
      if (transaction == null || !canDelete) return;
      scheduleDeletion(context, ref, transaction);
    }

    final legacyDirection = Directionality.of(context) == TextDirection.ltr
        ? TransactionGesture.swipeLeft
        : TransactionGesture.swipeRight;
    BeeTransactionSwipeAction? swipe(TransactionGesture gesture) {
      final choice =
          preferences?[gesture] ?? TransactionGestureAction.pageDefault;
      final action = choice == TransactionGestureAction.pageDefault
          ? (gesture == legacyDirection
              ? TransactionGestureAction.delete
              : TransactionGestureAction.none)
          : choice;
      if (action == TransactionGestureAction.none ||
          (action == TransactionGestureAction.refund && !refundEnabled) ||
          (action == TransactionGestureAction.delete &&
              (!canDelete || transaction == null))) {
        return null;
      }
      final linked = action == TransactionGestureAction.copy &&
          transaction != null &&
          TransactionEditUtils.linksToOriginal(transaction);
      return (
        label: linked ? l10n.settlementViewOriginal : action.label(l10n),
        icon: linked ? 'Link' : action.icon,
        destructive: action == TransactionGestureAction.delete,
        onPressed: action == TransactionGestureAction.delete
            ? delete
            : () => open(action),
      );
    }

    final tapAction = switch (tap) {
      TransactionGestureAction.none || TransactionGestureAction.delete => null,
      TransactionGestureAction.pageDefault => onTap,
      TransactionGestureAction.refund when !refundEnabled => null,
      _ => () => open(tap),
    };
    final (iconSurface, iconColor) = _categoryColors(context);
    final row = BeeTransactionRow(
      journal: journal,
      compact: ref.watch(compactJournalProvider).valueOrNull ?? false,
      horizontalInset: horizontalInset,
      title: reimbursementCount != null
          ? l10n.reimbursementBatchTitle(reimbursementCount!)
          : receipt
              ? l10n.recordingReimbursementReceipt
              : refund
                  ? refundCategory == null
                      ? l10n.recordingRefund
                      : '${l10n.recordingRefund} · ${CategoryUtils.getDisplayName(refundCategory, context, kind: 'expense')}'
                  : composed.primary,
      note: reimbursementCount != null
          ? null
          : receipt || refund
              ? financialTransaction?.note
              : composed.parenNote,
      detailsNote: title.isEmpty ? null : title,
      amountColor: reimbursementColor,
      labels: transactionRowLabels(context),
      amount: money,
      hidden: hidden,
      incomeIsRed: ref.watch(incomeExpenseColorSchemeProvider),
      converted: hasConversion
          ? '≈ ${getDistinctCurrencySymbol(base)}${formatMoneyCompact(nativeAmount!, trimZeros: false)}'
          : null,
      icon: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
              color: iconSurface, borderRadius: BorderRadius.circular(12)),
          child: Center(
              child: refund
                  ? Icon(Icons.undo_rounded, size: 19, color: iconColor)
                  : _transactionIcon(context,
                      receipt: receipt, color: iconColor))),
      kind: isTransfer
          ? BeeTransactionKind.transfer
          : isExpense
              ? BeeTransactionKind.expense
              : BeeTransactionKind.income,
      accountName: accountName,
      categoryLabel: receipt || refund ? null : categoryName,
      categoryActionLabel: categoryName,
      ledgerName: ledgerName,
      happenedAt: happenedAt,
      showTime: ref.watch(showTransactionTimeProvider),
      showFullDate: showFullDate,
      selected: isSelectionMode ? isSelected : null,
      onSelected: (_) => onSelectionChanged?.call(),
      tags: (tags ?? [])
          .map(
              (t) => BeeTagData('${t.id}', t.name, _tagColor(t.color, context)))
          .toList(),
      onTagTap:
          onTagTap == null ? null : (t) => onTagTap!(int.parse(t.id), t.label),
      onMoreTagsTap: () => showBeeSheet<void>(context,
          title: l10n.tagSelectAllTags,
          child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: (tags ?? [])
                  .map((t) => BeeTag(
                      tag: BeeTagData(
                          '${t.id}', t.name, _tagColor(t.color, context)),
                      onTap: onTagTap == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onTagTap!(t.id, t.name);
                            }))
                  .toList())),
      attachmentCount: attachmentCount,
      onAttachmentTap: onAttachmentTap,
      statusColors: reimbursementStatuses,
      statusLabels: [
        ...reimbursementStatuses.keys,
        if (!receipt && !refund && excludeFromStats) l10n.txFlagExcludedTag,
        if (!receipt && !refund && excludeFromBudget)
          l10n.txFlagBudgetExcludedTag,
      ],
      onTap: tapAction,
      onCategoryTap: onCategoryTap ?? tapAction,
      shortSwipeLeft:
          isSelectionMode ? null : swipe(TransactionGesture.shortSwipeLeft),
      shortSwipeRight:
          isSelectionMode ? null : swipe(TransactionGesture.shortSwipeRight),
      swipeLeft: isSelectionMode ? null : swipe(TransactionGesture.swipeLeft),
      swipeRight: isSelectionMode ? null : swipe(TransactionGesture.swipeRight),
    );
    if (deletion != null && transaction != null) {
      return Stack(
        children: [
          Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: row,
          ),
          Positioned.fill(
              child: Material(
                  color: BeeCardTheme.of(context).soft,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(children: [
                        Expanded(child: Text(l10n.commonDeleted)),
                        TextButton(
                            key: ValueKey('undo-transaction-${transaction.id}'),
                            onPressed: deletion ==
                                    TransactionSwipeDeletionPhase.undoable
                                ? () => ref
                                    .read(transactionSwipeDeletionProvider
                                        .notifier)
                                    .undo(transaction.id)
                                : null,
                            child: Text(l10n.billCardUndo)),
                      ])))),
        ],
      );
    }
    return GestureDetector(
      // Consume a held press without turning its release into a selection tap.
      excludeFromSemantics: isSelectionMode,
      onLongPressStart: isSelectionMode ? (_) {} : onLongPressStart,
      child: row,
    );
  }
}
