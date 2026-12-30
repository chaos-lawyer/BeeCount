import '../shared/scaffold/widgets/page_scaffold.dart';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_ui/status_pill.dart';
import '../../l10n/app_localizations.dart';
import 'mine/widgets/mine_profile.dart';
import 'mine/bindings/mine_cloud.dart';
import '../../services/ai/task_center/ai_task_providers.dart';
import '../../services/export/share_poster_service.dart';
import '../shared/widgets/feature_dot.dart';
import '../settings/data_management_page.dart';
import '../settings/appearance_settings_page.dart';
import '../settings/smart_billing_page.dart';
import '../automation/android/page_probe_page.dart';
import '../settings/about_page.dart';
import '../report/annual_report_page.dart';

class MinePage extends ConsumerWidget {
  const MinePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    void open(Widget page) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    Widget row(String title, String subtitle, String icon, VoidCallback onTap,
            {bool highlight = false, Widget? trailing}) =>
        BeeMenuRow(
            title: title,
            subtitle: subtitle,
            onTap: onTap,
            trailing: trailing,
            leading: highlight
                ? FeatureDot(
                    anchor: 'personalize', child: BeeLineIcon(icon, size: 19))
                : BeeLineIcon(icon, size: 19));
    Widget group(String label, List<Widget> rows) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 21, 4, 10),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 11, color: Theme.of(context).hintColor))),
          BeeSurface(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 12, endIndent: 12),
                  rows[i]
                ]
              ]))
        ]);
    final aiTaskSummary = ref.watch(aiTaskSummaryProvider);
    Widget smartBillingRow() {
      Widget? trailing;
      if (aiTaskSummary.pendingDraftCount > 0 &&
          aiTaskSummary.anomalyCount > 0) {
        trailing = BeeStatusPill(
          label: l.aiTaskBadgePendingAndAnomaly(
            aiTaskSummary.pendingDraftCount,
            aiTaskSummary.anomalyCount,
          ),
          tone: BeeTone.warning,
        );
      } else if (aiTaskSummary.pendingDraftCount > 0) {
        trailing = BeeStatusPill(
          label: l.aiTaskBadgePending(aiTaskSummary.pendingDraftCount),
          tone: BeeTone.warning,
        );
      } else if (aiTaskSummary.activeCount > 0) {
        trailing = BeeStatusPill(
          label: l.aiTaskBadgeRunning(aiTaskSummary.activeCount),
          tone: BeeTone.neutral,
        );
      } else if (aiTaskSummary.anomalyCount > 0) {
        trailing = BeeStatusPill(
          label: l.aiTaskBadgeFailed(aiTaskSummary.anomalyCount),
          tone: BeeTone.error,
        );
      }
      if (trailing == null) {
        return row(l.smartBilling, l.smartBillingDesc, 'Sparkles',
            () => open(const SmartBillingPage()));
      }
      return BeeMenuRow(
        title: l.smartBilling,
        subtitle: l.smartBillingDesc,
        leading: const BeeLineIcon('Sparkles', size: 19),
        trailing: trailing,
        onTap: () => open(const SmartBillingPage()),
      );
    }

    Widget preference(
            PreferenceSection section, String icon, String subtitle) =>
        row(section.title(l), subtitle, icon,
            () => open(AppearanceSettingsPage(section: section)),
            highlight: section == PreferenceSection.appearance);

    return V4PageScaffold(
        profileHeaderSkin: true,
        backgroundColor: BeeCardTheme.of(context).canvas,
        body: Column(children: [
          BeePageHeader(title: l.mineTitle),
          Expanded(
              child: ListView(
                  // extendBody publishes the actual floating navigation height
                  // in padding.bottom; its original viewPadding is already
                  // consumed by the outer Scaffold (notably on iOS).
                  padding: EdgeInsets.fromLTRB(
                      17, 0, 17, MediaQuery.paddingOf(context).bottom + 16),
                  children: [
                const MineProfileBinding(),
                group(l.v4MineFeaturesGroup, [
                  smartBillingRow(),
                  if (appFlavor == 'probe' && Platform.isAndroid)
                    row(l.pageProbeTitle, l.pageProbeSubtitle,
                        'MousePointerClick', () => open(const PageProbePage())),
                ]),
                group(l.minePreferences, [
                  preference(
                      PreferenceSection.recording,
                      'Keyboard',
                      Platform.isAndroid
                          ? l.mineRecordingSettingsDesc
                          : l.appearanceNoteHistory),
                  preference(PreferenceSection.journal, 'ReceiptText',
                      l.mineJournalSettingsDesc),
                  preference(
                      PreferenceSection.currency,
                      'Coins',
                      Platform.isAndroid
                          ? l.recordingMultiCurrency
                          : l.exchangeRateEntrySubtitle),
                  preference(PreferenceSection.appearance, 'Palette',
                      l.appearanceSettingsDesc),
                  preference(PreferenceSection.general, 'ShieldCheck',
                      l.mineGeneralSettingsDesc),
                ]),
                group(l.v4MineCloudGroup, [
                  row(l.dataManagement, l.dataManagementDesc, 'Database',
                      () => open(const DataManagementPage())),
                  const MineCloudBinding(),
                ]),
                group(l.commonMore, [
                  row(
                      l.annualReportTitle,
                      l.annualReportEntrySubtitle,
                      'ChartNoAxesCombined',
                      () => open(const AnnualReportPage())),
                  row(l.about, l.aboutDesc, 'Info',
                      () => open(const AboutPage())),
                  row(
                      l.mineShareApp,
                      l.mineShareWithFriends,
                      'Share2',
                      () => SharePosterService.showPosterCarouselPreview(
                          context)),
                ])
              ]))
        ]));
  }
}
