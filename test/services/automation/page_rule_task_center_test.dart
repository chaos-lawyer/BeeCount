import 'package:beecount/data/db.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/ai/task_center/ai_task_center_page.dart';
import 'package:beecount/services/ai/task_center/ai_task_models.dart';
import 'package:beecount/services/ai/task_center/ai_task_providers.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AiTaskWithDrafts _item(String id, {bool auto = false, String warning = '[]'}) {
  final now = DateTime(2026, 12, 29, 12);
  return AiTaskWithDrafts(
      task: AiRecognitionTask(
          id: id,
          sourceType: AiTaskSourceType.pageRule,
          status: auto ? AiTaskStatus.autoBooked : AiTaskStatus.pendingReview,
          landingMode:
              auto ? AiTaskLandingMode.autoBook : AiTaskLandingMode.review,
          targetLedgerId: 1,
          targetLedgerName: '日常',
          autoAddAttachment: false,
          keepOriginal: false,
          billingTypesJson: '[]',
          retryCount: 0,
          providerLabel: '微信支付成功页',
          createdAt: now,
          updatedAt: now),
      drafts: [
        AiRecognitionDraft(
            id: id,
            taskId: id,
            sortIndex: 0,
            status: auto ? AiDraftStatus.autoBooked : AiDraftStatus.pending,
            type: 'expense',
            amount: 9.99,
            happenedAt: now,
            note: '样例商户',
            accountName: '零钱',
            categoryName: '餐饮',
            ledgerId: 1,
            confirmedTransactionId: auto ? 1 : null,
            attachSourceImage: false,
            warningsJson: warning,
            rawBillJson: '{}'),
      ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final locale in [
    const Locale('zh'),
    const Locale('zh', 'TW'),
    const Locale('en')
  ]) {
    for (final auto in [false, true]) {
      testWidgets('页面规则进入任务中心 $locale ${auto ? "自动入账可撤销" : "缺少时间仅可编辑"}',
          (t) async {
        SharedPreferences.setMockInitialValues({});
        t.view.physicalSize = const Size(320, 650);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final item = _item('page-sample',
            auto: auto, warning: auto ? '[]' : '["page_time"]');
        await t.pumpWidget(ProviderScope(
          overrides: [
            aiTasksStreamProvider.overrideWith((ref) => Stream.value([item]))
          ],
          child: MaterialApp(
            locale: locale,
            theme: beeTheme(brightness: Brightness.dark),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AiTaskCenterPage(focusTaskId: 'page-sample'),
          ),
        ));
        await t.pumpAndSettle();
        final l = AppLocalizations.of(t.element(find.byType(AiTaskCenterPage)));
        expect(find.text(l.pageRulesTitle), findsOneWidget);
        if (auto) {
          expect(find.text(l.pageRuleUndo), findsOneWidget);
        } else {
          expect(find.text(l.pageRuleTimeWarning), findsOneWidget);
          expect(find.text(l.aiTaskActionConfirm), findsNothing);
          expect(find.text(l.aiTaskActionEdit), findsOneWidget);
        }
      });
    }
  }
}
