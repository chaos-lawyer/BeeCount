import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../data/db.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../providers/security_providers.dart';
import '../../../../services/ai/task_center/ai_task_models.dart';
import '../../../../services/ai/task_center/ai_task_providers.dart';
import '../../../../styles/tokens.dart';
import '../../../../utils/currencies.dart';
import '../../../../utils/format_money.dart';
import '../../../../utils/shared_ledger_picker_filter.dart';
import '../../../ai/task_center/ai_task_center_page.dart';
import '../../../ai/task_center/ai_task_editor_launcher.dart';

typedef _Pending = ({
  AiRecognitionTask task,
  AiRecognitionDraft draft,
  int count
});

// The shared stream already filters page receipts by local session, orders
// tasks newest first and preserves the source order within each batch.
_Pending? _pending(List<AiTaskWithDrafts>? items, int ledgerId) {
  if (items == null) return null;
  AiRecognitionTask? task;
  AiRecognitionDraft? draft;
  var count = 0;
  for (final item in items) {
    if (item.task.status != AiTaskStatus.pendingReview ||
        item.task.targetLedgerId != ledgerId) {
      continue;
    }
    for (final d in item.drafts) {
      if (d.status != AiDraftStatus.pending || d.ledgerId != ledgerId) continue;
      task ??= item.task;
      draft ??= d;
      count++;
    }
  }
  if (task == null || draft == null) return null;
  return (task: task, draft: draft, count: count);
}

class HomePendingBilling extends ConsumerStatefulWidget {
  const HomePendingBilling({super.key, required this.ledgerId});
  final int ledgerId;

  @override
  ConsumerState<HomePendingBilling> createState() => _HomePendingBillingState();
}

class _HomePendingBillingState extends ConsumerState<HomePendingBilling> {
  bool _busy = false;

  bool _current(_Pending bill) =>
      mounted &&
      bill.draft.ledgerId == ref.read(currentLedgerIdProvider) &&
      !ref.read(isAppLockedProvider) &&
      !ref.read(showPrivacyScreenProvider);

  void _review(_Pending bill) {
    if (!mounted || !_current(bill)) return;
    Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => AiTaskCenterPage(focusTaskId: bill.task.id)));
  }

  Future<void> _act(_Pending bill, {String? confirmation}) async {
    if (_busy || !_current(bill)) return;
    final l = AppLocalizations.of(context);
    final draft = bill.draft;
    setState(() => _busy = true);
    try {
      if (confirmation == null) {
        await ref.read(aiTaskQueueServiceProvider).discardDraft(draft.id);
        return;
      }
      final save = await showBeeConfirm(context,
          title: l.aiTaskActionConfirm,
          message: confirmation,
          cancelLabel: l.commonCancel,
          confirmLabel: l.commonSave);
      if (!save || !_current(bill) || ref.read(hideAmountsProvider)) return;

      // A new receipt may have arrived while this dialog was open. Never
      // resolve the current top item again or confirm a sibling by mistake.
      final ledger =
          await ref.read(repositoryProvider).getLedgerById(draft.ledgerId);
      if (!mounted || !_current(bill)) return;
      if (ledger == null || !canRecordInLedger(ledger)) {
        showBeeToast(context, l.commonError, tone: BeeTone.warning);
        return;
      }
      final result = await ref.read(aiTaskQueueServiceProvider).confirmTask(
          bill.task.id,
          onlyDraftIds: {draft.id},
          skipWarnings: true);
      if (!mounted || !_current(bill)) return;
      if (result.confirmed == 1) {
        showBeeToast(context, l.aiTaskToastConfirmedCount(1),
            tone: BeeTone.success);
      } else if (result.skipped > 0) {
        _review(bill);
      }
    } catch (_) {
      if (mounted) showBeeToast(context, l.commonError, tone: BeeTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(isAppLockedProvider) ||
        ref.watch(showPrivacyScreenProvider)) {
      return const SizedBox.shrink();
    }
    final bill = ref.watch(aiTasksStreamProvider
        .select((state) => _pending(state.asData?.value, widget.ledgerId)));
    if (bill == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final draft = bill.draft;
    final hidden = ref.watch(hideAmountsProvider);
    final review = hidden || draft.warnings.isNotEmpty;
    final category = draft.categoryName ??
        (draft.type == 'transfer'
            ? l.transferTitle
            : AiTaskEditorLauncher.sourceLabel(l, bill.task.sourceType));
    final sign =
        switch (draft.type) { 'expense' => '−', 'income' => '+', _ => '' };
    final currency =
        draft.currencyCode ?? ref.watch(currentLedgerCurrencyProvider) ?? "CNY";
    final amount = hidden
        ? '••••'
        : '$sign${getDistinctCurrencySymbol(currency)}${formatMoneyCompact(draft.amount, trimZeros: false)}';
    final color = hidden
        ? colors.onSurface
        : switch (draft.type) {
            'expense' => BeeTokens.expenseColor(context, ref),
            'income' => BeeTokens.incomeColor(context, ref),
            _ => colors.onSurface,
          };
    void confirm() {
      if (review) return _review(bill);
      final source = AiTaskEditorLauncher.sourceLabel(l, bill.task.sourceType);
      _act(bill,
          confirmation: [
            '$category   $amount',
            [draft.accountName, draft.toAccountName].nonNulls.join(' → '),
            draft.note?.trim() ?? '',
            DateFormat.yMd(l.localeName)
                .add_Hm()
                .format(draft.happenedAt.toLocal()),
            source,
          ].where((v) => v.isNotEmpty).join('\n'));
    }

    final details = Wrap(
        spacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!hidden)
            Text(category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13)),
          Text(amount,
              style: TextStyle(
                  color: color, fontSize: 14, fontWeight: FontWeight.w600)),
        ]);
    final actions =
        Wrap(key: ValueKey(draft.id), alignment: WrapAlignment.end, children: [
      if (!hidden)
        TextButton(
            key: const ValueKey('home-pending-ignore'),
            style:
                TextButton.styleFrom(foregroundColor: colors.onSurfaceVariant),
            onPressed: _busy ? null : () => _act(bill),
            child: Text(l.aiTaskActionDiscard,
                style: const TextStyle(fontSize: 13))),
      TextButton(
          key: const ValueKey('home-pending-confirm'),
          style: TextButton.styleFrom(
              minimumSize: const Size(48, 34),
              tapTargetSize: MaterialTapTargetSize.padded,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              foregroundColor: colors.onPrimaryContainer,
              backgroundColor: colors.primaryContainer),
          onPressed: _busy ? null : confirm,
          child: Text(
              review ? l.aiTaskHomeBannerGoReview : l.aiTaskActionConfirm,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
    ]);

    return Padding(
      key: const ValueKey('home-pending-billing'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: BeeSurface(
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 5),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            key: const ValueKey('home-pending-open'),
            onTap: _busy ? null : () => _review(bill),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(children: [
                Expanded(
                    child: Text(l.autoBilling,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600))),
                Expanded(
                    child: Text(l.aiTaskBadgePending(bill.count),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                            fontSize: 12, color: colors.onSurfaceVariant))),
                const SizedBox(width: 4),
                BeeLineIcon('ChevronRight',
                    size: 15, color: colors.onSurfaceVariant),
              ]),
            ),
          ),
          LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth < 290 ||
                MediaQuery.textScalerOf(context).scale(13) > 16) {
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    details,
                    Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: actions),
                  ]);
            }
            return Row(children: [
              Expanded(child: details),
              const SizedBox(width: 4),
              actions,
            ]);
          }),
        ]),
      ),
    );
  }
}
