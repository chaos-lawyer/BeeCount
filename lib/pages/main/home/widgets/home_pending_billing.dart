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

typedef _Pending = ({AiRecognitionTask task, AiRecognitionDraft draft});

const _inlineLimit = 3;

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

  void _review(_Pending bill, {bool focus = true}) {
    if (!mounted || !_current(bill)) return;
    Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => bill.task.sourceType == AiTaskSourceType.pageRule
                ? AiTaskCenterPage.pageRulePending(
                    ledgerId: bill.draft.ledgerId,
                    focusTaskId: focus ? bill.task.id : null)
                : AiTaskCenterPage(focusTaskId: bill.task.id)));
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
    // The shared stream is owner-filtered, newest first. Keep the existing
    // one-row preview for multi-draft AI tasks separate from page receipts.
    final items = ref.watch(aiTasksStreamProvider).asData?.value;
    if (items == null) return const SizedBox.shrink();
    final receipts = <_Pending>[];
    var ruleCount = 0;
    _Pending? firstOther;
    var otherCount = 0;
    for (final item in items) {
      if (item.task.sourceType == AiTaskSourceType.pageRule) {
        if (item.isPendingPageRuleFor(widget.ledgerId)) {
          ruleCount++;
          if (ruleCount <= _inlineLimit) {
            receipts.add((task: item.task, draft: item.drafts.single));
          }
        }
        continue;
      }
      if (item.task.status != AiTaskStatus.pendingReview ||
          item.task.targetLedgerId != widget.ledgerId) {
        continue;
      }
      for (final draft in item.drafts) {
        if (draft.status != AiDraftStatus.pending ||
            draft.ledgerId != widget.ledgerId) {
          continue;
        }
        firstOther ??= (task: item.task, draft: draft);
        otherCount++;
      }
    }
    if (receipts.isEmpty && firstOther == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Column(
        key: const ValueKey('home-pending-billing'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (receipts.isNotEmpty)
            _card(l.pageRulesTitle, receipts, ruleCount,
                folded: ruleCount > _inlineLimit),
          if (firstOther != null)
            _card(l.autoBilling, [firstOther], otherCount),
        ]);
  }

  Widget _card(String title, List<_Pending> bills, int count,
      {bool folded = false}) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: BeeSurface(
        borderRadius: BorderRadius.circular(16),
        padding: EdgeInsets.fromLTRB(14, 0, 12, folded ? 0 : 5),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            key: const ValueKey('home-pending-open'),
            onTap: _busy ? null : () => _review(bills.first, focus: false),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(children: [
                Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600))),
                Expanded(
                    child: Text(l.aiTaskBadgePending(count),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                            fontSize: 12, color: colors.onSurfaceVariant))),
                const SizedBox(width: 4),
                BeeLineIcon('ChevronRight',
                    size: 15, color: colors.onSurfaceVariant),
              ]),
            ),
          ),
          if (!folded)
            for (final bill in bills) ...[
              if (bill != bills.first)
                Divider(
                    height: 1,
                    thickness: 0.6,
                    color: Theme.of(context).dividerColor),
              KeyedSubtree(
                key: ValueKey(bill.draft.id),
                child: _row(bill, showTime: bills.length > 1),
              ),
            ],
        ]),
      ),
    );
  }

  Widget _row(_Pending bill, {required bool showTime}) {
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

    final info = Wrap(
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
    final details = InkWell(
      onTap: _busy ? null : () => _review(bill),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            info,
            if (showTime && !hidden)
              Text(DateFormat('MM-dd HH:mm').format(draft.happenedAt.toLocal()),
                  style:
                      TextStyle(fontSize: 11, color: colors.onSurfaceVariant)),
          ],
        ),
      ),
    );
    final actions = Wrap(alignment: WrapAlignment.end, children: [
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

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 290 ||
          MediaQuery.textScalerOf(context).scale(13) > 16) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          details,
          Align(alignment: AlignmentDirectional.centerEnd, child: actions),
        ]);
      }
      return Row(children: [
        Expanded(child: details),
        const SizedBox(width: 4),
        actions,
      ]);
    });
  }
}
