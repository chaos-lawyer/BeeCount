import 'dart:io' show Platform;
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers/ai_config_providers.dart';
import '../../../../providers/smart_billing_providers.dart';
import '../../../../services/ai/task_center/ai_task_providers.dart';
import '../../../ai/ai_settings_page.dart';
import '../../../ai/task_center/ai_task_center_page.dart';
import '../../../automation/android/page_rules_page.dart';
import '../../../automation/auto_billing_settings_page.dart';
import '../../../transaction/recurring_transaction_page.dart';
import '../../reminder_settings_page.dart';
import '../../shortcuts_guide_page.dart';
import 'smart_billing_dialogs.dart';

/// Host-only distribution policy. Presentation packages never inspect Platform.
class SmartBillingAvailability {
  const SmartBillingAvailability({
    required this.android,
    required this.googlePlay,
    this.flavor = appFlavor,
  });
  final bool android, googlePlay;
  final String? flavor;
  bool get pageRules => android && !googlePlay && flavor == 'rules';
  bool get share => android;
  bool get screenshot => !(android && googlePlay);
}

final smartBillingAvailabilityProvider = Provider((ref) =>
    SmartBillingAvailability(
        android: Platform.isAndroid,
        googlePlay:
            const bool.fromEnvironment('GOOGLE_PLAY', defaultValue: false)));

Widget smartBillingGroupHeader(BuildContext context, String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).hintColor,
        ),
      ),
    );

Widget smartBillingCard(BuildContext context, List<Widget> rows) => BeeSurface(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Column(children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0)
          Divider(
              height: 1,
              indent: 12,
              endIndent: 12,
              color: Theme.of(context).dividerColor),
        rows[i]
      ]
    ]));

Widget _trailingValue(BuildContext context, String label,
        {bool accent = false}) =>
    ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 148),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: accent ? FontWeight.w600 : FontWeight.w400,
              color: accent
                  ? Color.lerp(Theme.of(context).colorScheme.primary,
                      Theme.of(context).colorScheme.onSurface, .42)
                  : Theme.of(context).hintColor,
            ),
          ),
        ),
        const SizedBox(width: 4),
        BeeLineIcon('ChevronRight',
            size: 15, color: Theme.of(context).hintColor),
      ]),
    );

/// AI 与任务（最高频核心入口置顶）。
class SmartBillingCoreSection extends ConsumerWidget {
  const SmartBillingCoreSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final aiEnabled = ref.watch(aiConfigProvider.select((c) => c.enabled));
    final summary = ref.watch(aiTaskSummaryProvider);

    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

    final String taskValue;
    final bool taskAccent;
    if (summary.pendingDraftCount > 0 && summary.anomalyCount > 0) {
      taskValue = l.aiTaskBadgePendingAndAnomaly(
        summary.pendingDraftCount,
        summary.anomalyCount,
      );
      taskAccent = true;
    } else if (summary.pendingDraftCount > 0) {
      taskValue = l.aiTaskBadgePending(summary.pendingDraftCount);
      taskAccent = true;
    } else if (summary.activeCount > 0) {
      taskValue = l.aiTaskBadgeRunning(summary.activeCount);
      taskAccent = false;
    } else if (summary.anomalyCount > 0) {
      taskValue = l.aiTaskBadgeFailed(summary.anomalyCount);
      taskAccent = true;
    } else {
      taskValue = l.aiTaskBadgeHistory;
      taskAccent = false;
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.smartBillingGroupAiAndTasks),
      smartBillingCard(context, [
        BeeMenuRow(
          title: l.aiSettingsTitle,
          subtitle: l.aiSettingsSubtitle,
          leading: const BeeLineIcon('Sparkles', size: 20),
          trailing: _trailingValue(
            context,
            aiEnabled
                ? l.smartBillingAiStatusEnabled
                : l.smartBillingAiStatusDisabled,
          ),
          onTap: () => open(const AISettingsPage()),
        ),
        BeeMenuRow(
          title: appFlavor == 'rules'
              ? l.pageRulesTaskCenter
              : l.aiTaskCenterTitle,
          subtitle: l.aiTaskCenterSubtitle,
          leading: const BeeLineIcon('Inbox', size: 20),
          trailing: _trailingValue(context, taskValue, accent: taskAccent),
          onTap: () => open(const AiTaskCenterPage()),
        ),
      ]),
    ]);
  }
}

/// 识别与入账方式（后台静默执行 + 待确认区双开关）。
class SmartBillingExecutionSection extends ConsumerWidget {
  const SmartBillingExecutionSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cards = BeeCardTheme.of(context);
    final theme = Theme.of(context);
    final bgMode = ref.watch(smartBillingBackgroundModeProvider);
    final reviewMode = ref.watch(smartBillingReviewBeforeSaveProvider);

    final summaryText = !bgMode && !reviewMode
        ? l.smartBillingModeSummaryDefault
        : (bgMode && !reviewMode
            ? l.smartBillingModeSummaryBgAuto
            : (!bgMode && reviewMode
                ? l.smartBillingModeSummaryFgReview
                : l.smartBillingModeSummaryBgReview));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.smartBillingGroupExecution),
      BeeSurface(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BeeToggleRow(
              title: l.smartBillingBackgroundModeTitle,
              subtitle: l.smartBillingBackgroundModeDesc,
              leading: const BeeLineIcon('Clock', size: 20),
              value: bgMode,
              onChanged: (v) => ref
                  .read(smartBillingBackgroundModeProvider.notifier)
                  .state = v,
            ),
            Divider(
              height: 1,
              indent: 12,
              endIndent: 12,
              color: theme.dividerColor,
            ),
            BeeToggleRow(
              title: l.smartBillingReviewModeTitle,
              subtitle: l.smartBillingReviewModeDesc,
              leading: const BeeLineIcon('CircleCheck', size: 20),
              value: reviewMode,
              onChanged: (v) => ref
                  .read(smartBillingReviewBeforeSaveProvider.notifier)
                  .state = v,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: cards.soft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  summaryText,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: theme.hintColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ]);
  }
}

/// Automatic entry from a page, a screenshot or a shortcut.
class SmartBillingAutomationSection extends ConsumerWidget {
  const SmartBillingAutomationSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final policy = ref.watch(smartBillingAvailabilityProvider);
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.smartBillingGroupAutomation),
      smartBillingCard(context, [
        if (policy.pageRules)
          BeeMenuRow(
            title: l.pageRulesTitle,
            subtitle: l.pageRulesSubtitle,
            leading: const BeeLineIcon('MousePointerClick', size: 20),
            onTap: () => open(const PageRulesPage()),
          ),
        if (policy.screenshot)
          BeeMenuRow(
            title: policy.android
                ? l.autoScreenshotBilling
                : l.autoScreenshotBillingIosTitle,
            subtitle: policy.android
                ? l.autoScreenshotBillingDesc
                : l.autoScreenshotBillingIosDesc,
            leading: const BeeLineIcon('ScanLine', size: 20),
            onTap: () => open(const AutoBillingSettingsPage()),
          ),
        BeeMenuRow(
          title: l.shortcutsGuide,
          subtitle: l.shortcutsGuideDesc,
          leading: const BeeLineIcon('Command', size: 20),
          onTap: () => open(const ShortcutsGuidePage()),
        ),
      ]),
    ]);
  }
}

class SmartBillingScheduleSection extends StatelessWidget {
  const SmartBillingScheduleSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.automation),
      smartBillingCard(context, [
        BeeMenuRow(
          title: l.mineRecurringTransactions,
          subtitle: l.mineRecurringTransactionsSubtitle,
          leading: const BeeLineIcon('Repeat2'),
          onTap: () => open(const RecurringTransactionPage()),
        ),
        BeeMenuRow(
          title: l.mineReminderSettings,
          subtitle: l.mineReminderSettingsSubtitle,
          leading: const BeeLineIcon('Bell'),
          onTap: () => open(const ReminderSettingsPage()),
        ),
      ]),
    ]);
  }
}

/// 使用指南（底部默认展开的手风琴卡，保留原有 4 项引导弹窗）。
class SmartBillingGuideSection extends ConsumerWidget {
  const SmartBillingGuideSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final policy = ref.watch(smartBillingAvailabilityProvider);

    Widget guide(String icon, String title, String desc, String body,
            String requirement,
            {String? hint}) =>
        BeeMenuRow(
          title: title,
          subtitle: desc,
          leading: BeeLineIcon(icon, size: 20),
          onTap: () => SmartBillingDialogs.guide(
            context,
            title: title,
            description: body,
            requirement: requirement,
            actionHint: hint,
          ),
        );

    final rows = <Widget>[
      guide(
        'Images',
        l.smartBillingImageBilling,
        l.smartBillingImageBillingDesc,
        l.smartBillingImageBillingGuide,
        l.smartBillingVisionAIRequired,
      ),
      guide(
        'Camera',
        l.smartBillingCameraBilling,
        l.smartBillingCameraBillingDesc,
        l.smartBillingCameraBillingGuide,
        l.smartBillingVisionAIRequired,
      ),
      guide(
        'Mic',
        l.smartBillingVoiceBilling,
        l.smartBillingVoiceBillingDesc,
        l.smartBillingVoiceBillingGuide,
        l.smartBillingAIRequired,
      ),
      if (policy.share)
        guide(
          'Share2',
          l.shareBilling,
          l.shareBillingDesc,
          l.shareBillingGuide,
          l.smartBillingVisionAIRequired,
          hint: l.shareBillingActionHint,
        ),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.smartBillingGroupGuide),
      BeeSurface(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: BeeAccordion(
          title: l.smartBillingGuideAccordionTitle,
          subtitle: l.smartBillingGuideAccordionSubtitle,
          initiallyExpanded: true,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 0,
                    endIndent: 0,
                    color: Theme.of(context).dividerColor,
                  ),
                rows[i],
              ],
            ],
          ),
        ),
      ),
    ]);
  }
}
