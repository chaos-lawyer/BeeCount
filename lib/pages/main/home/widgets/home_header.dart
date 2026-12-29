import 'dart:async';

import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../settings/personalize_page.dart' show headerStyleProvider;
import '../../../../providers.dart';
import '../../../../services/ai/task_center/ai_task_providers.dart';
import '../../../shared/branding/bee_artwork.dart';
import '../../../shared/selectors/ledger_icon.dart';
import '../../../../providers/ledger_icons_provider.dart';
import '../../../shared/appearance/primary_header.dart';
import 'home_overview.dart';
import 'home_journal.dart';
import 'ledger_cover_editor.dart';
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

  String _styleLabel(AppLocalizations l, BeeHomeSummaryStyle style) =>
      switch (style) {
        BeeHomeSummaryStyle.full => l.v4HomeSummaryFull,
        BeeHomeSummaryStyle.compact => l.v4HomeSummaryCompact,
        BeeHomeSummaryStyle.sliding => l.v4HomeSummarySliding,
      };

  Future<void> _chooseSummaryStyle(BuildContext context, WidgetRef ref) async {
    if (!context.mounted) return;
    final l = AppLocalizations.of(context);
    final current = ref.read(homeSummaryStyleProvider);
    final options = [
      (
        BeeHomeSummaryStyle.full,
        l.v4HomeSummaryFullDescription,
        'PanelsTopLeft'
      ),
      (
        BeeHomeSummaryStyle.compact,
        l.v4HomeSummaryCompactDescription,
        'ChartPie'
      ),
      (
        BeeHomeSummaryStyle.sliding,
        l.v4HomeSummarySlidingDescription,
        'Ellipsis'
      ),
    ];
    final selected = await showBeeSheet<BeeHomeSummaryStyle>(context,
        title: l.v4HomeSummaryStyle, child: Builder(builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final accent = theme.colorScheme.primary;
      final surfaces = BeeCardTheme.of(sheetContext);
      return ListView.separated(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          separatorBuilder: (_, __) => const SizedBox(height: 4),
          itemCount: options.length,
          itemBuilder: (_, index) {
            final (style, description, icon) = options[index];
            final active = style == current;
            return Material(
                borderRadius: BorderRadius.circular(12),
                color: active
                    ? Color.alphaBlend(
                        accent.withValues(alpha: .14), surfaces.overlay)
                    : Colors.transparent,
                child: BeeMenuRow(
                    title: l.v4HomeSummaryStyleOption(_styleLabel(l, style)),
                    subtitle: description,
                    selected: active,
                    leading: Container(
                        height: 32,
                        decoration: BoxDecoration(
                            color: active ? surfaces.overlay : surfaces.soft,
                            borderRadius: BorderRadius.circular(9)),
                        child: Center(child: BeeLineIcon(icon, size: 17))),
                    trailing: active
                        ? CircleAvatar(
                            radius: 10,
                            backgroundColor: accent,
                            child: BeeLineIcon('Check',
                                size: 14, color: theme.colorScheme.onPrimary))
                        : BeeLineIcon('Circle',
                            size: 20, color: theme.dividerColor),
                    onTap: () => Navigator.of(sheetContext).pop(style)));
          });
    }));
    if (selected == null || selected == current || !context.mounted) return;
    await setHomeSummaryStyle(ref, selected);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final style = ref.watch(homeSummaryStyleProvider);
    final android = Theme.of(context).platform == TargetPlatform.android;
    ref.watch(headerStyleProvider);
    final ledger =
        android ? ref.watch(currentLedgerProvider).valueOrNull : null;
    final canEditAppearance =
        ledger != null && ledger.id == ref.watch(currentLedgerIdProvider);
    final customIcon =
        canEditAppearance ? ref.watch(ledgerIconProvider(ledger)) : null;
    final ai = ref.watch(aiAssistantEnabledProvider).valueOrNull ?? false;
    final showAiTasksMenu = ref.watch(smartBillingBackgroundModeProvider) ||
        ref.watch(smartBillingReviewBeforeSaveProvider) ||
        ref.watch(aiTaskSummaryProvider).totalCount > 0;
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
        HomeJournalToolsButton(periodOnly: periodOnly, onTool: onTool),
      BeeMenuButton<String>(
          label: l.commonMore,
          onSelected: (value) {
            if (value == 'summary-style') {
              unawaited(_chooseSummaryStyle(context, ref));
            } else if (value == 'ledger-icon' && ledger != null) {
              unawaited(showLedgerIconPicker(context, ref, ledger));
            } else if (value == 'ledger-cover' && ledger != null) {
              unawaited(showLedgerCoverEditor(context, ledger));
            } else if (value == 'ai') {
              onAI();
            } else {
              onTool(value);
            }
          },
          items: [
            if (collapsed && !android) ...[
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
            if (android)
              BeeMenuAction(
                  value: 'budget',
                  label: l.budgetTitle,
                  icon: const BeeLineIcon('ChartPie', size: 20)),
            if (android)
              BeeMenuAction(
                  value: 'reimbursement',
                  label: l.recordingReimbursement,
                  icon: const BeeLineIcon('ReceiptText', size: 20)),
            if (showAiTasksMenu)
              BeeMenuAction(
                  value: 'ai-tasks',
                  label: l.aiTaskCenterTitle,
                  icon: const BeeLineIcon('Inbox', size: 20)),
            BeeMenuAction(
                value: 'share',
                label: l.v4HomeMonthShare,
                icon: const BeeLineIcon('Share2', size: 20)),
            BeeMenuAction(
                value: 'annual',
                label: l.annualReportTitle,
                icon: const BeeLineIcon('ChartNoAxesCombined', size: 20)),
            BeeMenuAction(
                value: 'ledgers',
                label: l.homeManageLedgers,
                icon: const BeeLineIcon('BookOpen', size: 20)),
            BeeMenuAction(
                value: 'summary-style',
                label: l.v4HomeSummaryStyle,
                icon: const BeeLineIcon('PanelsTopLeft', size: 20),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(_styleLabel(l, style),
                      style: TextStyle(
                          fontSize: 11, color: Theme.of(context).hintColor)),
                  const SizedBox(width: 3),
                  const BeeLineIcon('ChevronRight', size: 13),
                ])),
            if (canEditAppearance) ...[
              BeeMenuAction(
                  value: 'ledger-icon',
                  label: l.ledgerIconTitle,
                  icon: ledgerIconArtwork(customIcon, size: 20) ??
                      const BeeLineIcon('BookOpen', size: 20)),
              BeeMenuAction(
                  value: 'ledger-cover',
                  label: l.ledgerCoverTitle,
                  icon: const BeeLineIcon('ImagePlus', size: 20)),
            ],
            if (customIcon == null)
              BeeMenuAction(
                  value: 'brand',
                  label: ref.watch(homeBrandVisibleProvider)
                      ? l.v4HomeBrandHide
                      : l.v4HomeBrandShow,
                  icon: BeeIcon(
                      size: 18, color: Theme.of(context).colorScheme.primary)),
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
          child: jumping || onMonthStep == null
              ? monthChoice
              : BeeVerticalStepper(
                  onStep: onMonthStep!,
                  hint: l.homeSwipeMonth,
                  child: monthChoice,
                ),
        ),
      ),
    ]);
  }
}
