import 'package:beecount/ai/providers/ai_constants.dart';
import 'package:beecount/ai/providers/ai_provider_manager.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/settings/smart_billing_page.dart';
import 'package:beecount/pages/settings/smart_billing/bindings/automation_status.dart';
import 'package:beecount/pages/settings/smart_billing/bindings/schedule_status.dart';
import 'package:beecount/pages/settings/smart_billing/bindings/smart_billing_entries.dart';
import 'package:beecount/providers/attachment_settings_providers.dart';
import 'package:beecount/providers/smart_billing_providers.dart';
import 'package:beecount/providers/voice_billing_providers.dart';
import 'package:beecount/services/ai/task_center/ai_task_models.dart';
import 'package:beecount/services/ai/task_center/ai_task_providers.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer c;
  late SharedPreferences prefs;
  var configChanges = 0;
  const rulesPolicy = SmartBillingAvailability(
      android: true, googlePlay: false, flavor: 'rules');
  var rulesStatus = BillingAutomationStatus.disabled;
  var rulesReads = 0;
  var screenshotReads = 0;
  final paused = StateProvider((_) => false);
  final counts = StateProvider((_) => AiTaskSummaryCounts.empty);

  List<Override> overrides(SmartBillingAvailability p) => [
        smartBillingAvailabilityProvider.overrideWithValue(p),
        aiTaskSummaryProvider.overrideWith((ref) => ref.watch(counts)),
        recurringBillingStatusProvider.overrideWith(
            (ref) => AsyncData((count: 3, paused: ref.watch(paused)))),
        billingReminderStatusProvider.overrideWithValue('21:00'),
        pageRulesStatusProvider.overrideWith((_) async {
          rulesReads++;
          return rulesStatus;
        }),
        screenshotBillingStatusProvider.overrideWith((_) async {
          screenshotReads++;
          return BillingAutomationStatus.enabled;
        }),
      ];
  ProviderContainer container(SmartBillingAvailability p) =>
      ProviderContainer(overrides: overrides(p));
  Future<void> initialize() async {
    await c.read(smartBillingBackgroundModeInitProvider.future);
    await c.read(smartBillingReviewBeforeSaveInitProvider.future);
    await c.read(smartBillingAutoTagsInitProvider.future);
    await c.read(smartBillingAutoAttachmentInitProvider.future);
    await c.read(attachmentKeepOriginalProvider.future);
    await c.read(voiceBillingSettingsProvider.notifier).ensureLoaded();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'smartBillingAutoTags': true,
      'smartBillingAutoAttachment': false,
      'attachmentKeepOriginal': false,
      AIConstants.keyVoiceTriggerMode: 'auto',
      AIConstants.keyVoiceSilenceTimeoutMs: 1500
    });
    prefs = await SharedPreferences.getInstance();
    configChanges = 0;
    rulesStatus = BillingAutomationStatus.disabled;
    rulesReads = screenshotReads = 0;
    AIProviderManager.onConfigChanged = () => configChanges++;
    c = container(
        const SmartBillingAvailability(android: true, googlePlay: false));
    await initialize();
  });
  tearDown(() {
    c.dispose();
    AIProviderManager.onConfigChanged = null;
  });
  Future<void> open(WidgetTester t,
      {bool narrow = false,
      bool reduced = false,
      SmartBillingAvailability? policy}) async {
    if (policy != null) {
      c.updateOverrides(overrides(policy));
    }
    t.view.physicalSize = narrow ? const Size(320, 568) : const Size(398, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            theme: beeTheme(
                brightness: narrow ? Brightness.dark : Brightness.light),
            locale: narrow ? const Locale('en') : const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    disableAnimations: reduced,
                    textScaler: TextScaler.linear(narrow ? 1.4 : 1)),
                child: child!),
            home: const SmartBillingPage())));
    await t.pumpAndSettle();
  }

  AppLocalizations l(WidgetTester t) =>
      AppLocalizations.of(t.element(find.byType(SmartBillingPage)));
  Future<void> tapVisible(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  }

  testWidgets('任务中心置顶，常用入口在首屏，实时状态只配一个右箭头', (t) async {
    await open(t, policy: rulesPolicy);
    final x = l(t);
    expect(find.text(x.smartBillingNoTasks), findsOneWidget);
    expect(find.text(x.smartBillingGroupAiAndTasks), findsNothing);
    expect(find.text(x.aiTaskCenterSubtitle), findsNothing);
    expect(find.text(x.smartBillingRecurringActiveCount(3)), findsOneWidget);
    expect(find.text(x.smartBillingReminderDaily('21:00')), findsOneWidget);
    c.read(paused.notifier).state = true;
    await t.pumpAndSettle();
    expect(find.text(x.smartBillingRecurringActiveCount(3)), findsNothing);
    expect(find.text(x.v4RecurringStatusPaused), findsOneWidget);
    var previous = 0.0;
    for (final title in [
      x.pageRulesTaskCenter,
      x.pageRulesTitle,
      x.autoScreenshotBilling,
      x.shortcutsGuide,
      x.mineRecurringTransactions,
      x.mineReminderSettings,
      x.aiSettingsTitle
    ]) {
      final row = find.widgetWithText(BeeMenuRow, title);
      final rect = t.getRect(row);
      expect(rect.top, greaterThan(previous));
      expect(rect.bottom, lessThan(720));
      expect(rect.height, inInclusiveRange(48, 56));
      final icons =
          find.descendant(of: row, matching: find.byType(BeeLineIcon));
      expect(icons, findsNWidgets(2));
      previous = rect.bottom;
    }
    for (final (summary, label) in [
      (
        const AiTaskSummaryCounts(queuedCount: 1, runningCount: 1),
        x.aiTaskBadgeRunning(2)
      ),
      (
        const AiTaskSummaryCounts(pendingDraftCount: 2),
        x.aiTaskBadgePending(2)
      ),
      (
        const AiTaskSummaryCounts(noBillCount: 1, runningCount: 1),
        x.smartBillingIssues(1)
      ),
      (
        const AiTaskSummaryCounts(
            pendingDraftCount: 3, failedCount: 1, noBillCount: 1),
        x.aiTaskBadgePendingAndAnomaly(3, 2)
      ),
      (const AiTaskSummaryCounts(doneCount: 2), x.smartBillingNoTasks),
    ]) {
      c.read(counts.notifier).state = summary;
      await t.pumpAndSettle();
      final taskRow = find.widgetWithText(BeeMenuRow, x.pageRulesTaskCenter);
      expect(find.descendant(of: taskRow, matching: find.text(label)),
          findsOneWidget);
    }
    await close(t);
  });

  testWidgets('恢复前台时重读页面规则状态，两个开关独立生效并提示自动入账影响', (t) async {
    await open(t, policy: rulesPolicy);
    final x = l(t);
    final row = find.widgetWithText(BeeMenuRow, x.pageRulesTitle);
    expect(
        find.descendant(
            of: row, matching: find.text(x.smartBillingAiStatusDisabled)),
        findsOneWidget);
    rulesStatus = BillingAutomationStatus.missingPermission;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(
        find.descendant(
            of: row, matching: find.text(x.smartBillingPermissionMissing)),
        findsOneWidget);
    expect(find.text(x.smartBillingBackgroundModeDesc), findsOneWidget);
    expect(find.text(x.smartBillingReviewPageRules), findsNothing);
    await tapVisible(t, find.text(x.smartBillingBackgroundModeTitle));
    expect(find.text(x.smartBillingBackgroundEnabled), findsOneWidget);
    expect(find.text(x.smartBillingReviewModeDesc), findsOneWidget);
    expect(prefs.getBool(SmartBillingPrefKeys.backgroundMode), isTrue);
    await tapVisible(t, find.text(x.smartBillingReviewModeTitle));
    expect(find.text(x.smartBillingReviewEnabled), findsOneWidget);
    expect(find.text(x.smartBillingReviewPageRules), findsOneWidget);
    expect(prefs.getBool(SmartBillingPrefKeys.reviewBeforeSave), isTrue);
    await tapVisible(t, find.text(x.smartBillingReviewModeTitle));
    expect(find.text(x.smartBillingReviewPageRules), findsNothing);
    expect(prefs.getBool(SmartBillingPrefKeys.reviewBeforeSave), isFalse);
    expect(prefs.getBool(SmartBillingPrefKeys.backgroundMode), isTrue);
    await close(t);
  });

  testWidgets('窄屏大字的组合状态换行显示，保留两项数字和标题', (t) async {
    rulesStatus = BillingAutomationStatus.missingPermission;
    await open(t, narrow: true, policy: rulesPolicy);
    final x = l(t);
    c.read(counts.notifier).state =
        const AiTaskSummaryCounts(pendingDraftCount: 128, failedCount: 32);
    await t.pumpAndSettle();
    final label = find.text(x.aiTaskBadgePendingAndAnomaly(128, 32));
    expect(
        t.getTopLeft(label).dy,
        greaterThanOrEqualTo(
            t.getBottomLeft(find.text(x.pageRulesTaskCenter)).dy));
    expect(t.widget<Text>(label).overflow, isNot(TextOverflow.ellipsis));
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('三个原设置真实持久化并在新容器恢复', (t) async {
    await open(t);
    final x = l(t);
    for (final title in [
      x.smartBillingAutoTags,
      x.smartBillingAutoAttachment,
      x.attachmentKeepOriginal
    ]) {
      await tapVisible(t, find.widgetWithText(BeeToggleRow, title));
    }
    expect(prefs.getBool('smartBillingAutoTags'), false);
    expect(prefs.getBool('smartBillingAutoAttachment'), true);
    expect(prefs.getBool('attachmentKeepOriginal'), true);
    await close(t);
    c.dispose();
    c = container(
        const SmartBillingAvailability(android: true, googlePlay: false));
    await initialize();
    expect(c.read(smartBillingAutoTagsProvider), false);
    expect(c.read(smartBillingAutoAttachmentProvider), true);
    expect(c.read(attachmentKeepOriginalProvider).valueOrNull, true);
  });
  for (final reduced in [false, true]) {
    testWidgets('在屏幕底部展开使用指南，掉帧也能看到最后一项 reduced=$reduced', (t) async {
      await open(t, policy: rulesPolicy, reduced: reduced);
      final x = l(t);
      await tapVisible(t, find.text(x.smartBillingReviewModeTitle));
      expect(find.text(x.smartBillingReviewPageRules), findsOneWidget);
      final guide = find.text(x.smartBillingGroupGuide);
      await t.ensureVisible(guide);
      await t.pumpAndSettle();
      await t.tap(guide);
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
      expect(find.text(x.shareBilling).hitTestable(), findsOneWidget);
      await close(t);
    });
  }
  testWidgets('四种引导保持弹窗，完整原描述/AI要求/操作提示，不改变滚动位置', (t) async {
    await open(t);
    final x = l(t);
    expect(find.text(x.smartBillingImageBilling), findsNothing);
    await tapVisible(t, find.text(x.smartBillingGroupGuide));
    for (final (title, desc, req, hint) in [
      (
        x.smartBillingImageBilling,
        x.smartBillingImageBillingGuide,
        x.smartBillingVisionAIRequired,
        x.smartBillingGuideHint
      ),
      (
        x.smartBillingCameraBilling,
        x.smartBillingCameraBillingGuide,
        x.smartBillingVisionAIRequired,
        x.smartBillingGuideHint
      ),
      (
        x.smartBillingVoiceBilling,
        x.smartBillingVoiceBillingGuide,
        x.smartBillingAIRequired,
        x.smartBillingGuideHint
      ),
      (
        x.shareBilling,
        x.shareBillingGuide,
        x.smartBillingVisionAIRequired,
        x.shareBillingActionHint
      )
    ]) {
      final row = find.widgetWithText(BeeMenuRow, title);
      await t.ensureVisible(row);
      await t.pumpAndSettle();
      final scroll = t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.byType(BeeDialog), findsOneWidget);
      final guide = t.widget<BeeBillingGuide>(find.byType(BeeBillingGuide));
      expect(guide.description, desc);
      expect(guide.requirement, req);
      expect(guide.actionHint, hint);
      await t.tap(find.text(x.commonKnow));
      await t.pumpAndSettle();
      expect(
          t
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .pixels,
          scroll);
    }
    await tapVisible(t, find.text(x.smartBillingGroupGuide));
    expect(find.text(x.smartBillingImageBilling), findsNothing);
    expect(configChanges, 0);
    await close(t);
  });
  for (final policy in [
    const SmartBillingAvailability(
        android: true, googlePlay: false, flavor: 'prod'),
    const SmartBillingAvailability(
        android: true, googlePlay: false, flavor: 'rules'),
    const SmartBillingAvailability(
        android: true, googlePlay: true, flavor: 'rules'),
    const SmartBillingAvailability(
        android: true, googlePlay: true, flavor: 'prod'),
    const SmartBillingAvailability(
        android: false, googlePlay: false, flavor: null),
  ]) {
    testWidgets(
        '智能记账入口 ${policy.flavor} android=${policy.android} GP=${policy.googlePlay}',
        (t) async {
      await open(t, policy: policy);
      final x = l(t);
      final rules = find.widgetWithText(BeeMenuRow, x.pageRulesTitle);
      if (policy.flavor == 'rules' && !policy.googlePlay && policy.android) {
        expect(rules, findsOneWidget);
        expect(
            find.descendant(
                of: find.byType(SmartBillingAutomationSection),
                matching: rules),
            findsOneWidget);
        expect(t.getTopLeft(rules).dy,
            lessThan(t.getTopLeft(find.text(x.autoScreenshotBilling)).dy));
      } else {
        expect(rules, findsNothing);
      }
      expect(rulesReads, policy.pageRules ? 1 : 0);
      expect(screenshotReads, policy.screenshot && policy.android ? 1 : 0);
      await tapVisible(t, find.text(x.smartBillingGroupGuide));
      expect(find.widgetWithText(BeeMenuRow, x.shareBilling),
          policy.share ? findsOneWidget : findsNothing);
      final title = policy.android
          ? x.autoScreenshotBilling
          : x.autoScreenshotBillingIosTitle;
      expect(find.widgetWithText(BeeMenuRow, title),
          policy.screenshot ? findsOneWidget : findsNothing);
      expect(find.widgetWithText(BeeMenuRow, x.shortcutsGuide), findsOneWidget);
      expect(
          find.widgetWithText(BeeMenuRow, x.aiSettingsTitle), findsOneWidget);
      await close(t);
    });
  }
  testWidgets('滑杆拖动只预览，松手才保存并通知配置；触发方式选择即保存/取消保持', (t) async {
    await open(t);
    final x = l(t), slider = find.byType(Slider);
    await t.ensureVisible(slider);
    await t.pumpAndSettle();
    final bounds = t.getRect(slider),
        gesture = await t.startGesture(bounds.center);
    await gesture.moveTo(Offset(bounds.right - 1, bounds.center.dy));
    await t.pump();
    expect(prefs.getInt(AIConstants.keyVoiceSilenceTimeoutMs), 1500);
    expect(c.read(voiceBillingSettingsProvider).silenceTimeoutMs, 1500);
    expect(configChanges, 0);
    await gesture.up();
    await t.pumpAndSettle();
    expect(prefs.getInt(AIConstants.keyVoiceSilenceTimeoutMs), 4000);
    expect(configChanges, 1);
    await tapVisible(
        t, find.widgetWithText(BeeMenuRow, x.smartBillingVoiceTrigger));
    expect(find.byType(BeeDialog), findsOneWidget);
    await t.tap(find.text(x.voiceTriggerModeHold));
    await t.pumpAndSettle();
    expect(prefs.getString(AIConstants.keyVoiceTriggerMode), 'hold_to_talk');
    expect(find.byType(Slider), findsNothing);
    await tapVisible(
        t, find.widgetWithText(BeeMenuRow, x.smartBillingVoiceTrigger));
    await t.tap(find.text(x.commonCancel));
    await t.pumpAndSettle();
    expect(prefs.getString(AIConstants.keyVoiceTriggerMode), 'hold_to_talk');
    await tapVisible(
        t, find.widgetWithText(BeeMenuRow, x.smartBillingVoiceTrigger));
    await t.tap(find.text(x.voiceTriggerModeAuto));
    await t.pumpAndSettle();
    expect(c.read(voiceBillingSettingsProvider).silenceTimeoutMs, 4000);
    expect(find.byType(Slider), findsOneWidget);
    await close(t);
  });
  testWidgets('320英文深色140%和长说明弹窗无溢出', (t) async {
    await open(t, narrow: true);
    final x = l(t);
    await tapVisible(t, find.text(x.smartBillingGroupGuide));
    await tapVisible(
        t, find.widgetWithText(BeeMenuRow, x.smartBillingImageBilling));
    expect(find.byType(BeeDialog), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text(x.commonKnow));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byType(Slider));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await close(t);
  });
}
