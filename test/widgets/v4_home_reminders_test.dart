import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/home/widgets/home_reminders.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/pages/report/annual/annual_reminder.dart';
import 'package:beecount/providers/budget_providers.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('跨年结账与预算提醒互不影响', () async {
    final prefs = await SharedPreferences.getInstance();
    expect(invitationYear(DateTime(2026, 12, 15), 1), isNull);
    await prefs.setInt(AnnualReminder.legacyKey, 2026);
    final january = HomeReminderPolicy(prefs);
    expect(invitationYear(DateTime(2027, 1, 7), 1), 2026);
    expect(AnnualReminder(prefs, 'local').dismissed(2026), isTrue);
    expect(january.budget, isTrue);
    await january.dismissBudget();
    expect(HomeReminderPolicy(prefs).budget, isFalse);
    expect(prefs.getInt('annual_report_reminder_dismissed'), 2026);
    expect(prefs.getBool('budget_setup_hint_dismissed'), isTrue);
  });

  for (final scale in [1.0, 1.4]) {
    testWidgets('月初不展示月报分享，预算可独立关闭 $scale', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final years = <int>[];
      var budgetVisits = 0;
      final container = ProviderContainer(overrides: [
        currentMonthStartDayProvider.overrideWith((ref) => 10),
        budgetOverviewProvider.overrideWith((ref) async => null),
      ]);
      addTearDown(container.dispose);
      Future<void> open(int instance, TargetPlatform platform) async {
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                theme: beeTheme().copyWith(platform: platform),
                locale: const Locale('zh'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!),
                home: Scaffold(
                    body: HomeReminders(
                        key: ValueKey(instance),
                        now: DateTime(2027, 1, 5),
                        onAnnual: years.add,
                        onBudget: () => budgetVisits++)))));
        await tester.pumpAndSettle();
      }

      await open(0, TargetPlatform.android);
      final l10n =
          AppLocalizations.of(tester.element(find.byType(HomeReminders)));
      expect(find.text(l10n.budgetSetupAction), findsNothing);
      expect(find.byType(BeeStatus), findsNothing);
      await open(1, TargetPlatform.iOS);
      expect(find.byType(BeeStatus), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(years, isEmpty);
      expect(prefs.containsKey(AnnualReminder.legacyKey), isFalse);
      await tester.tap(find.text(l10n.budgetSetupAction));
      await tester.pumpAndSettle();
      expect(budgetVisits, 1);
      expect(find.byType(BeeStatus), findsOneWidget);
      await open(2, TargetPlatform.iOS);
      expect(find.byType(BeeStatus), findsOneWidget);
      final close =
          MaterialLocalizations.of(tester.element(find.byType(HomeReminders)))
              .closeButtonTooltip;
      await tester.tap(find.byTooltip(close).first);
      await tester.pumpAndSettle();
      expect(prefs.getBool(HomeReminderPolicy.budgetKey), isTrue);
      await open(3, TargetPlatform.iOS);
      expect(find.byType(BeeStatus), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
