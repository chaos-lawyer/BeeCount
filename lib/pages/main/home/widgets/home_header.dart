import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../providers/transaction_gesture_preferences.dart';
import '../../../../services/ai/task_center/ai_task_providers.dart';
import '../../../shared/appearance/primary_header.dart';
import 'home_overview.dart';
import 'home_journal.dart';
import '../../../../utils/format_utils.dart';

/// App-owned availability and callbacks around the controlled home identity and
/// summary. Navigation and financial data are not moved into presentation packages.
class HomeHeaderBinding extends ConsumerWidget {
  const HomeHeaderBinding(
      {super.key,
      required this.jumping,
      required this.onMonth,
      this.onMonthStep,
      this.periodOnly = false,
      required this.onLedger,
      required this.onAI,
      required this.onSearch,
      required this.onTool,
      this.collapseProgress = 0});
  final bool jumping;
  final bool periodOnly;
  final ValueChanged<int>? onMonthStep;
  final double collapseProgress;
  final VoidCallback onMonth, onLedger, onAI, onSearch;
  final ValueChanged<String> onTool;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final android = Theme.of(context).platform == TargetPlatform.android;
    final ai = ref.watch(aiAssistantEnabledProvider).valueOrNull ?? false;
    final showAiTasksMenu = !android &&
        (ref.watch(smartBillingBackgroundModeProvider) ||
            ref.watch(smartBillingReviewBeforeSaveProvider) ||
            ref.watch(aiTaskSummaryProvider).totalCount > 0);
    final progress = BeeMotion.reduced(context) && collapseProgress < 1
        ? 0.0
        : collapseProgress;
    final collapsed = progress >= .5;
    final compactActions = android && MediaQuery.sizeOf(context).width < 380;
    final identityActions = <Widget>[
      if (ai && !compactActions)
        Tooltip(
            message: l.aiChatTitle,
            child: TextButton.icon(
                onPressed: onAI,
                style: TextButton.styleFrom(
                    minimumSize: const Size(40, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    foregroundColor: Color.lerp(
                        Theme.of(context).colorScheme.primary,
                        Theme.of(context).colorScheme.onSurface,
                        .4)),
                icon: const BeeLineIcon('Sparkles', size: 18),
                label: const Text('AI',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))),
    ];
    final actions = <Widget>[
      BeeIconButton(
          label: l.homeSearch,
          icon: const BeeLineIcon('Search', size: 21),
          onPressed: onSearch),
      if (android)
        HomeJournalToolsButton(
            periodOnly: periodOnly,
            onTool: onTool,
            onAI: ai && (collapsed || compactActions) ? onAI : null)
      else
        BeeMenuButton<String>(
            label: l.commonMore,
            onSelected: (value) => value == 'ai' ? onAI() : onTool(value),
            items: [
              if (collapsed) ...[
                BeeMenuAction(
                    value: 'filter',
                    label: l.searchFilterTitle,
                    icon: const BeeLineIcon('SlidersHorizontal', size: 20)),
                BeeMenuAction(
                    value: 'batch',
                    label: l.v4HomeBatch,
                    icon: const BeeLineIcon('List', size: 20)),
              ],
              if (ai && (collapsed || compactActions))
                BeeMenuAction(
                    value: 'ai',
                    label: l.aiChatTitle,
                    icon: const BeeLineIcon('Sparkles', size: 20)),
              BeeMenuAction(
                  value: 'calendar',
                  label: l.calendarTitle,
                  icon: const BeeLineIcon('CalendarDays', size: 20)),
              if (showAiTasksMenu)
                BeeMenuAction(
                    value: 'ai-tasks',
                    label: l.aiTaskCenterTitle,
                    icon: const BeeLineIcon('Inbox', size: 20)),
              if (kDebugMode &&
                  const bool.fromEnvironment('BEECOUNT_V4_RECORDING')) ...[
                const BeeMenuAction(
                    value: 'components',
                    label: 'V4 组件验收',
                    icon: BeeLineIcon('Grid2x2', size: 20)),
                const BeeMenuAction(
                    value: 'theme',
                    label: '切换深浅色',
                    icon: BeeLineIcon('Palette', size: 20)),
              ],
            ]),
    ];
    return PrimaryHeader(
        title: '',
        showTitleSection: false,
        padding: android
            ? const EdgeInsetsDirectional.only(start: 13, end: 8)
            : const EdgeInsets.fromLTRB(17, 4, 17, 4),
        content: SizedBox(
            height: android ? 54 : 56,
            child: Row(children: [
              Expanded(
                  child: Stack(alignment: Alignment.center, children: [
                if (progress < 1)
                  _phase(
                      1 - progress,
                      !collapsed,
                      HomeIdentityBinding(
                          ledgerFirst: android,
                          onLedgerTap: onLedger,
                          actions: identityActions)),
                if (progress > 0)
                  _phase(progress, collapsed, _compactToolbar(context, ref)),
              ])),
              ...actions,
            ])));
  }

  // During the handoff only the more visible title owns taps and focus.
  Widget _phase(double opacity, bool active, Widget child) => ExcludeFocus(
      excluding: !active,
      child: ExcludeSemantics(
          excluding: !active,
          child: IgnorePointer(
              ignoring: !active,
              child: Opacity(opacity: opacity, child: child))));

  Widget _compactToolbar(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    final month = ref.watch(selectedMonthProvider);
    final colors = Theme.of(context).colorScheme;
    Widget choice(String text, VoidCallback? onTap, Key key) => TextButton(
        key: key,
        style: TextButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            foregroundColor: colors.onSurface),
        onPressed: onTap,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
              child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 3),
          const BeeLineIcon('ChevronDown', size: 14),
        ]));
    final monthChoice = choice(
        homeMonthLabel(l, month,
            android: Theme.of(context).platform == TargetPlatform.android),
        jumping ? null : onMonth,
        const ValueKey('home-compact-month'));
    return Row(key: const ValueKey('home-compact-toolbar'), children: [
      Expanded(
          child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: choice(
                  ledger == null
                      ? l.ledgersNew
                      : translateLedgerName(context, ledger.name),
                  onLedger,
                  const ValueKey('home-compact-ledger')))),
      Expanded(
        flex: 2,
        child: Align(
          child: onMonthStep == null
              ? monthChoice
              : BeeVerticalStepper(
                  value: month,
                  threshold: ref.watch(verticalSwipeDistanceProvider),
                  enabled: !jumping,
                  onStep: onMonthStep!,
                  hint: l.homeSwipeMonth,
                  child: monthChoice,
                ),
        ),
      ),
    ]);
  }
}
