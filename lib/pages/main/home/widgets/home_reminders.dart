import 'dart:async';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../data/credit_statement_store.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../providers/budget_providers.dart';
import '../../../../providers/local_day_provider.dart';
import '../../../../services/ai/task_center/ai_task_providers.dart';
import '../../../../utils/currencies.dart';
import '../../../../utils/format_money.dart';
import '../../../../widgets/cloud_version_notice_card.dart';
import '../../../ai/task_center/ai_task_editor_launcher.dart';
import '../../../report/annual/annual_reminder.dart';
import '../../../transaction/transaction_editor_page.dart';
import '../bindings/credit_card_reminders.dart';
import 'annual_invitation.dart';

class HomeReminderPolicy {
  HomeReminderPolicy(this.preferences);
  final SharedPreferences preferences;
  // Kept for callers that seed an existing pre-upgrade dismissal.
  static const annualKey = AnnualReminder.legacyKey;
  static const budgetKey = 'budget_setup_hint_dismissed';
  bool get budget => !(preferences.getBool(budgetKey) ?? false);
  Future<void> dismissBudget() => preferences.setBool(budgetKey, true);
}

/// Preferences and budget visibility belong to the App.
/// The reusable UI only renders the status, actions and dismiss control.
class HomeReminders extends ConsumerStatefulWidget {
  const HomeReminders(
      {super.key,
      required this.onAnnual,
      required this.onBudget,
      this.onCloudVersion,
      this.onAiTasks,
      this.pendingInOverview = false,
      this.now});
  final ValueChanged<int> onAnnual;
  final VoidCallback onBudget;
  final VoidCallback? onCloudVersion;
  final VoidCallback? onAiTasks;
  final bool pendingInOverview;
  final DateTime? now;
  @override
  ConsumerState<HomeReminders> createState() => _HomeRemindersState();
}

class _HomeRemindersState extends ConsumerState<HomeReminders> {
  HomeReminderPolicy? policy;
  final _savingCards = <int>{};
  bool budget = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    final loaded = HomeReminderPolicy(preferences);
    setState(() {
      policy = loaded;
      budget = loaded.budget;
    });
  }

  Future<void> _dismiss(
      Future<void> Function() persist, VoidCallback hide) async {
    await persist();
    if (mounted) setState(hide);
  }

  EdgeInsets _insets(BuildContext context) =>
      Theme.of(context).platform == TargetPlatform.android
          ? const EdgeInsets.fromLTRB(16, 0, 16, 12)
          : const EdgeInsets.fromLTRB(17, 0, 17, 8);

  @override
  Widget build(BuildContext context) {
    final current = policy;
    if (current == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final android = Theme.of(context).platform == TargetPlatform.android;
    final overview = android ? null : ref.watch(budgetOverviewProvider);
    final showBudget = overview != null &&
        ref.watch(homeSummaryStyleProvider) == BeeHomeSummaryStyle.full &&
        budget &&
        overview.hasValue &&
        !overview.hasError &&
        overview.valueOrNull?.totalBudget == null;
    final cloudCompat =
        ref.watch(cloudVersionCompatibilityProvider).valueOrNull;
    final dismissedPairs =
        ref.watch(cloudVersionDismissedPairsProvider).valueOrNull;
    final showCloudVersion = widget.onCloudVersion != null &&
        cloudCompat != null &&
        cloudCompat.isBlocking &&
        dismissedPairs != null &&
        !dismissedPairs.contains(cloudCompat.dismissPairKey);

    final aiTaskSummary =
        widget.onAiTasks != null ? ref.watch(aiTaskSummaryProvider) : null;
    Widget? aiTaskBanner;
    final showPending = !widget.pendingInOverview &&
        (aiTaskSummary?.pendingDraftCount ?? 0) > 0;
    if (aiTaskSummary != null &&
        (showPending ||
            aiTaskSummary.activeCount > 0 ||
            aiTaskSummary.anomalyCount > 0)) {
      late final String iconName;
      late final String labelText;
      late final String detailText;
      late final String actionText;
      if (showPending) {
        iconName = 'Inbox';
        labelText = appFlavor == 'rules'
            ? l10n.aiTaskBadgePending(aiTaskSummary.pendingDraftCount)
            : l10n
                .aiTaskHomeBannerPendingTitle(aiTaskSummary.pendingDraftCount);
        detailText = aiTaskSummary.activeCount > 0
            ? l10n.aiTaskHomeBannerPendingWithRunning(aiTaskSummary.activeCount)
            : (aiTaskSummary.anomalyCount > 0
                ? l10n.aiTaskHomeBannerPendingWithAnomaly(
                    aiTaskSummary.anomalyCount)
                : appFlavor == 'rules'
                    ? l10n.pageRuleReviewWarning
                    : l10n.aiTaskHomeBannerPendingDetail);
        actionText = l10n.aiTaskHomeBannerGoReview;
      } else if (aiTaskSummary.activeCount > 0) {
        iconName = 'RefreshCw';
        labelText =
            l10n.aiTaskHomeBannerRunningTitle(aiTaskSummary.activeCount);
        final src = aiTaskSummary.activeRunningTask?.sourceType;
        detailText = l10n.aiTaskHomeBannerRunningDetail(
          src != null
              ? AiTaskEditorLauncher.sourceLabel(l10n, src)
              : l10n.aiTaskCenterTitle,
        );
        actionText = l10n.aiTaskHomeBannerView;
      } else {
        iconName = 'CircleAlert';
        labelText =
            l10n.aiTaskHomeBannerFailedTitle(aiTaskSummary.anomalyCount);
        detailText = l10n.aiTaskHomeBannerFailedDetail;
        actionText = l10n.aiTaskHomeBannerView;
      }
      aiTaskBanner = Padding(
        key: const ValueKey('home-ai-task-banner'),
        padding: _insets(context),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: widget.onAiTasks,
          child: BeeSurface(
            padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
            child: BeeStatus(
              label: labelText,
              detail: detailText,
              icon: BeeLineIcon(
                iconName,
                size: 20,
                color: Theme.of(context).hintColor,
              ),
              action: TextButton(
                onPressed: widget.onAiTasks,
                child: Text(actionText, style: const TextStyle(fontSize: 12)),
              ),
            ),
          ),
        ),
      );
    }

    final creditReminders =
        ref.watch(homeCreditCardRemindersProvider(current.preferences));
    final cards = <Widget>[
      if (android)
        for (final notice in creditReminders) _creditReminder(context, notice),
      AnnualInvitation(
        blocked: (aiTaskSummary?.hasHomeBanner ?? false) || showCloudVersion,
        onClassic: widget.onAnnual,
        now: widget.now,
      ),
      if (aiTaskBanner != null) aiTaskBanner,
      if (showCloudVersion)
        Padding(
          padding: _insets(context),
          child: CloudVersionNoticeCard(
            compatibility: cloudCompat,
            compact: true,
            primaryLabel: l10n.cloudVersionViewAction,
            onPrimary: widget.onCloudVersion,
            secondaryLabel: l10n.cloudVersionUseOfflineAction,
            onSecondary: () => ref
                .read(cloudVersionDismissedPairsProvider.notifier)
                .dismiss(cloudCompat.dismissPairKey),
          ),
        ),
      if (!android)
        for (final notice in creditReminders) _creditReminder(context, notice),
      if (showBudget)
        _notice(context,
            icon: 'ChartPie',
            label: l10n.budgetSetupHint,
            action: l10n.budgetSetupAction,
            onOpen: widget.onBudget,
            onDismiss: () =>
                _dismiss(current.dismissBudget, () => budget = false)),
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: cards);
  }

  Future<void> _markPaid(CreditCardNotice notice,
      {CreditStatementStore? undoStore}) async {
    final card = notice.card;
    if (!mounted || !_savingCards.add(card.id)) return;
    final l = AppLocalizations.of(context);
    final undo = undoStore != null;
    final paid =
        (amountMinor: notice.adjustment.amountMinor, confirmedPaid: true);
    try {
      // 撤销沿用原用户的存储和原账期，不能覆盖期间修改过的银行金额。
      final store = undoStore ?? await CreditStatementStore.open();
      final rule = await CreditCardBillingRuleStore.load(card.id);
      if (!mounted) return;
      final reminders = homeCreditCardRemindersProvider(policy!.preferences);
      if (ref.read(hideAmountsProvider) ||
          rule != notice.rule ||
          (!undo && !ref.read(reminders).contains(notice))) {
        throw StateError('Reminder changed');
      }
      final saved = await store.save(card, notice.statementDate, rule,
          expected: undo ? paid : notice.adjustment,
          next: undo ? notice.adjustment : paid);
      if (!saved) throw StateError('Statement changed');
      if (!mounted) return;
      // 同时刷新资产、详情和系统通知，不创建转账。
      ref.read(statsRefreshProvider.notifier).state++;
      if (undo) return;
      final date = DateFormat.Md(l.localeName).format(notice.statementDate);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            '${card.name} · ${l.creditStatementConfirmedPaid}\n${l.creditStatementBillDateOnly(date)}'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: l.billCardUndo,
          onPressed: () => _markPaid(notice, undoStore: store),
        ),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.commonError)));
      }
    } finally {
      _savingCards.remove(card.id);
    }
  }

  Widget _creditReminder(BuildContext context, CreditCardNotice notice) {
    final l = AppLocalizations.of(context);
    final card = notice.card;
    final today = ref.watch(localDayProvider);
    final due = notice.due;
    final days = DateTime.utc(due.year, due.month, due.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;
    final android = Theme.of(context).platform == TargetPlatform.android;
    final status = days < 0
        ? l.creditStatementPastDue
        : days == 0
            ? l.creditStatementDueTodayShort
            : android
                ? l.creditStatementDaysLeft(days)
                : l.creditCardDaysUntilPayment(days);
    final hidden = ref.watch(hideAmountsProvider);
    final remaining = notice.isPrevious
        ? l.creditStatementPreviousRemaining
        : notice.adjustment.amountMinor != null
            ? l.creditStatementActualRemaining
            : l.creditStatementRemaining;
    final amount = hidden
        ? '••••'
        : '${getDistinctCurrencySymbol(card.currency)}${formatMoneyCompact(notice.amount, trimZeros: false)}';
    final key = ValueKey('home-credit-reminder-${card.id}');
    final date = DateFormat.Md(l.localeName).format(due);
    // 点击卡片正文仍可记一笔真实还款。
    void repay() {
      Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) => TransactionEditorPage(
                  initialKind: 'transfer',
                  initialToAccountId: card.id,
                  initialCurrencyCode: card.currency,
                  initialAmount: notice.amount,
                  quickAdd: true)));
    }

    if (!android) {
      return _notice(context,
          key: key,
          icon: 'CreditCard',
          label: '${card.name} · $status',
          detail: '$date · $remaining $amount',
          action: l.creditCardReminderPaid,
          onOpen: repay);
    }
    final colors = Theme.of(context).colorScheme;
    return Padding(
      key: key,
      padding: _insets(context),
      child: BeeSurface(
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Semantics(
            liveRegion: true,
            child: Row(children: [
              Expanded(
                child: Tooltip(
                  message: l.creditCardQuickRepay,
                  child: InkWell(
                    onTap: hidden ? null : repay,
                    borderRadius: BorderRadius.circular(12),
                    child: Row(children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(12)),
                        child: BeeLineIcon('CreditCard',
                            size: 21, color: colors.onPrimaryContainer),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(card.name,
                                style: TextStyle(
                                    color: colors.onSurface,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600)),
                            Text('$date · $status · $remaining $amount',
                                style: TextStyle(
                                    fontSize: 12,
                                    height: 1.55,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                    color: days < 0
                                        ? colors.error
                                        : colors.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                      minimumSize: const Size(48, 34),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                    ),
                    onPressed: hidden ? null : () => _markPaid(notice),
                    child: Text(l.creditCardReminderPaid,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  )),
            ])),
      ),
    );
  }

  Widget _notice(BuildContext context,
          {Key? key,
          required String icon,
          required String label,
          String? detail,
          int? detailMaxLines,
          required String action,
          required VoidCallback onOpen,
          VoidCallback? onDismiss}) =>
      Padding(
          key: key,
          padding: _insets(context),
          child: BeeSurface(
              padding: const EdgeInsets.fromLTRB(12, 4, 2, 4),
              child: BeeStatus(
                  label: label,
                  detail: detail,
                  detailMaxLines: detailMaxLines,
                  detailOverflow:
                      detailMaxLines == null ? null : TextOverflow.ellipsis,
                  icon: BeeLineIcon(icon,
                      size: 20, color: Theme.of(context).hintColor),
                  action: TextButton(
                      onPressed: onOpen,
                      child:
                          Text(action, style: const TextStyle(fontSize: 12))),
                  onDismiss: onDismiss)));
}
