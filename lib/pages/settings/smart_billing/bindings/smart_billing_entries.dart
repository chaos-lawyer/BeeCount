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
import 'automation_status.dart';
import 'schedule_status.dart';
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
          if (i > 0) _divider(context),
          rows[i],
        ]
      ]),
    );

// Match the leading slot and horizontal padding of BeeMenuRow and BeeToggleRow.
Widget _divider(BuildContext context) => Divider(
      height: 1,
      indent: 50,
      endIndent: 12,
      color: Theme.of(context).dividerColor,
    );

// A zero-duration AnimatedSize can request layout during its own layout pass.
Widget _expand(BuildContext context,
    {required Widget child, VoidCallback? onEnd}) {
  if (BeeMotion.reduced(context)) return child;
  return AnimatedSize(
    alignment: Alignment.topLeft,
    duration: BeeMotion.expand,
    curve: BeeMotion.curve,
    onEnd: onEnd,
    child: child,
  );
}

class SmartBillingValue extends StatelessWidget {
  const SmartBillingValue(this.label, {super.key, this.highlight = false});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Text(label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: highlight ? FontWeight.w600 : FontWeight.normal,
          color: highlight ? colors.onSurface : colors.onSurfaceVariant,
        ));
    if (!highlight) return text;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: text),
    );
  }
}

class SmartBillingCoreSection extends ConsumerWidget {
  const SmartBillingCoreSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final summary = ref.watch(aiTaskSummaryProvider);
    final pending = summary.pendingDraftCount;
    final issues = summary.anomalyCount;
    final label = switch ((pending, issues, summary.activeCount)) {
      (> 0, > 0, _) => l.aiTaskBadgePendingAndAnomaly(pending, issues),
      (> 0, _, _) => l.aiTaskBadgePending(pending),
      (_, > 0, _) => l.smartBillingIssues(issues),
      (_, _, > 0) => l.aiTaskBadgeRunning(summary.activeCount),
      _ => l.smartBillingNoTasks,
    };

    return smartBillingCard(context, [
      DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: FontWeight.w600),
        child: BeeMenuRow(
          title: ref.watch(smartBillingAvailabilityProvider).pageRules
              ? l.pageRulesTaskCenter
              : l.aiTaskCenterTitle,
          leading: const BeeLineIcon('Inbox', size: 20),
          inlineValue:
              SmartBillingValue(label, highlight: summary.hasHomeBanner),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => AiTaskCenterPage(
                        initialTab: pending == 0 && issues > 0
                            ? AiTaskCenterTab.anomaly
                            : null,
                      ))),
        ),
      ),
    ]);
  }
}

class SmartBillingAutomationSection extends ConsumerStatefulWidget {
  const SmartBillingAutomationSection({super.key});

  @override
  ConsumerState<SmartBillingAutomationSection> createState() =>
      _SmartBillingAutomationSectionState();
}

class _SmartBillingAutomationSectionState
    extends ConsumerState<SmartBillingAutomationSection> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Accessibility can change outside the app without a settings page visit.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (ref.read(smartBillingAvailabilityProvider).pageRules) {
        ref.invalidate(pageRulesStatusProvider);
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final policy = ref.watch(smartBillingAvailabilityProvider);
    Future<void> open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

    Widget? status(AsyncValue<BillingAutomationStatus> result) =>
        switch (result.valueOrNull) {
          BillingAutomationStatus.enabled =>
            SmartBillingValue(l.smartBillingAiStatusEnabled),
          BillingAutomationStatus.disabled =>
            SmartBillingValue(l.smartBillingAiStatusDisabled),
          BillingAutomationStatus.missingPermission =>
            SmartBillingValue(l.smartBillingPermissionMissing, highlight: true),
          null => null,
        };

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.smartBillingGroupAutomation),
      smartBillingCard(context, [
        if (policy.pageRules)
          BeeMenuRow(
            title: l.pageRulesTitle,
            leading: const BeeLineIcon('MousePointerClick', size: 20),
            inlineValue: status(ref.watch(pageRulesStatusProvider)),
            onTap: () async {
              await open(const PageRulesPage());
              if (mounted) ref.invalidate(pageRulesStatusProvider);
            },
          ),
        if (policy.screenshot)
          BeeMenuRow(
            title: policy.android
                ? l.autoScreenshotBilling
                : l.autoScreenshotBillingIosTitle,
            leading: const BeeLineIcon('ScanLine', size: 20),
            inlineValue: policy.android
                ? status(ref.watch(screenshotBillingStatusProvider))
                : null,
            onTap: () async {
              await open(const AutoBillingSettingsPage());
              if (mounted && policy.android) {
                ref.invalidate(screenshotBillingStatusProvider);
              }
            },
          ),
        BeeMenuRow(
          title: l.shortcutsGuide,
          leading: const BeeLineIcon('Command', size: 20),
          onTap: () => open(const ShortcutsGuidePage()),
        ),
      ]),
    ]);
  }
}

class SmartBillingScheduleSection extends ConsumerWidget {
  const SmartBillingScheduleSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final recurring = ref.watch(recurringBillingStatusProvider).asData?.value;
    final time = ref.watch(billingReminderStatusProvider);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.automation),
      smartBillingCard(context, [
        BeeMenuRow(
          title: l.mineRecurringTransactions,
          leading: const BeeLineIcon('Repeat2', size: 20),
          inlineValue: switch (recurring) {
            null => null,
            (paused: true, count: _) =>
              SmartBillingValue(l.v4RecurringStatusPaused),
            (paused: false, count: 0) =>
              SmartBillingValue(l.smartBillingAiStatusDisabled),
            _ => SmartBillingValue(
                l.smartBillingRecurringActiveCount(recurring.count)),
          },
          onTap: () async {
            await Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => const RecurringTransactionPage()));
            if (context.mounted) ref.invalidate(recurringBillingStatusProvider);
          },
        ),
        BeeMenuRow(
          title: l.mineReminderSettings,
          leading: const BeeLineIcon('Bell', size: 20),
          inlineValue: SmartBillingValue(
            time == null
                ? l.smartBillingAiStatusDisabled
                : l.smartBillingReminderDaily(time),
          ),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => const ReminderSettingsPage())),
        ),
      ]),
    ]);
  }
}

class SmartBillingExecutionSection extends ConsumerWidget {
  const SmartBillingExecutionSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final aiEnabled = ref.watch(aiConfigProvider.select((c) => c.enabled));
    final bgMode = ref.watch(smartBillingBackgroundModeProvider);
    final reviewMode = ref.watch(smartBillingReviewBeforeSaveProvider);
    final policy = ref.watch(smartBillingAvailabilityProvider);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.smartBillingGroupExecution),
      smartBillingCard(context, [
        BeeMenuRow(
          title: l.aiSettingsTitle,
          leading: const BeeLineIcon('Sparkles', size: 20),
          inlineValue: SmartBillingValue(aiEnabled
              ? l.smartBillingAiStatusEnabled
              : l.smartBillingAiStatusDisabled),
          onTap: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => const AISettingsPage())),
        ),
        BeeToggleRow(
          title: l.smartBillingBackgroundModeTitle,
          subtitle: bgMode
              ? l.smartBillingBackgroundEnabled
              : l.smartBillingBackgroundModeDesc,
          leading: const BeeLineIcon('Layers', size: 20),
          value: bgMode,
          onChanged: (v) =>
              ref.read(smartBillingBackgroundModeProvider.notifier).state = v,
        ),
        BeeToggleRow(
          title: l.smartBillingReviewModeTitle,
          subtitle: reviewMode
              ? l.smartBillingReviewEnabled
              : l.smartBillingReviewModeDesc,
          leading: const BeeLineIcon('Check', size: 20),
          value: reviewMode,
          onChanged: (v) =>
              ref.read(smartBillingReviewBeforeSaveProvider.notifier).state = v,
        ),
      ]),
      if (policy.pageRules)
        _expand(
          context,
          child: reviewMode
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                  child: Text(l.smartBillingReviewPageRules,
                      style: TextStyle(
                          fontSize: 12, color: Theme.of(context).hintColor)),
                )
              : const SizedBox.shrink(),
        ),
    ]);
  }
}

class SmartBillingGuideSection extends ConsumerStatefulWidget {
  const SmartBillingGuideSection({super.key});

  @override
  ConsumerState<SmartBillingGuideSection> createState() =>
      _SmartBillingGuideSectionState();
}

class _SmartBillingGuideSectionState
    extends ConsumerState<SmartBillingGuideSection> {
  bool _expanded = false;

  void _revealGuide() {
    if (!_expanded) return;
    // The last animation tick can precede layout of the expanded rows.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_expanded) return;
      Scrollable.ensureVisible(context,
          duration: BeeMotion.duration(context, BeeMotion.expand),
          curve: BeeMotion.curve);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final policy = ref.watch(smartBillingAvailabilityProvider);
    final duration = BeeMotion.duration(context, BeeMotion.expand);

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

    return BeeSurface(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: _expand(
        context,
        onEnd: _revealGuide,
        child: Column(children: [
          Semantics(
            expanded: _expanded,
            child: BeeMenuRow(
              title: l.smartBillingGroupGuide,
              leading: const BeeLineIcon('CircleHelp', size: 20),
              trailing: AnimatedRotation(
                  turns: _expanded ? .5 : 0,
                  duration: duration,
                  curve: BeeMotion.curve,
                  child: const BeeLineIcon('ChevronDown', size: 16)),
              onTap: () {
                setState(() => _expanded = !_expanded);
                if (duration == Duration.zero) _revealGuide();
              },
            ),
          ),
          if (_expanded) ...[
            _divider(context),
            guide(
                'Images',
                l.smartBillingImageBilling,
                l.smartBillingImageBillingDesc,
                l.smartBillingImageBillingGuide,
                l.smartBillingVisionAIRequired),
            guide(
                'Camera',
                l.smartBillingCameraBilling,
                l.smartBillingCameraBillingDesc,
                l.smartBillingCameraBillingGuide,
                l.smartBillingVisionAIRequired),
            guide(
                'Mic',
                l.smartBillingVoiceBilling,
                l.smartBillingVoiceBillingDesc,
                l.smartBillingVoiceBillingGuide,
                l.smartBillingAIRequired),
            if (policy.share)
              guide('Share2', l.shareBilling, l.shareBillingDesc,
                  l.shareBillingGuide, l.smartBillingVisionAIRequired,
                  hint: l.shareBillingActionHint),
          ],
        ]),
      ),
    );
  }
}
