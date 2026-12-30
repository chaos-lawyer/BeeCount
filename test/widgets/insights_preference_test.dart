import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/settings/appearance_settings_page.dart';
import 'package:beecount/providers/insights_preferences.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  ProviderContainer container() {
    final instance = ProviderContainer();
    addTearDown(instance.dispose);
    return instance;
  }

  test('无效的本机偏好回退到月，拒绝保存临时范围', () async {
    for (final bad in ['custom', 'all', false, 3]) {
      SharedPreferences.setMockInitialValues({'insights.defaultScope': bad});
      final c = container();
      expect(await c.read(insightsDefaultScopeProvider.future), 'month');
      final settings = c.read(insightsDefaultScopeProvider.notifier);
      await settings.setScope('year');
      await expectLater(settings.setScope('custom'), throwsArgumentError);
      expect(
          await container().read(insightsDefaultScopeProvider.future), 'year');
    }
  });

  for (final locale in [
    const Locale('zh'),
    const Locale('zh', 'TW'),
    const Locale('en'),
  ]) {
    testWidgets('$locale 账单显示中可设置默认年视图，重启保留，取消不改变，支持切回月', (t) async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 568);
      addTearDown(t.view.reset);
      await t.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
              theme: beeTheme().copyWith(platform: TargetPlatform.android),
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const AppearanceSettingsPage(
                  section: PreferenceSection.journal))));
      await t.pumpAndSettle();
      final l =
          AppLocalizations.of(t.element(find.byType(AppearanceSettingsPage)));
      final entry = find.text(l.insightsDefaultScope);
      await t.ensureVisible(entry);
      await t.pumpAndSettle();
      final row = find.widgetWithText(BeeMenuRow, l.insightsDefaultScope);
      expect(t.widget<BeeMenuRow>(row).subtitle, l.v4InsightsBucketMonth);

      Future<void> pick(String? title) async {
        await t.tap(entry);
        await t.pumpAndSettle();
        final dialog = find.byType(BeeDialog);
        expect(dialog, findsOneWidget);
        await t.tap(find.descendant(
            of: dialog,
            matching:
                title == null ? find.byType(CloseButton) : find.text(title)));
        await t.pumpAndSettle();
        expect(dialog, findsNothing);
      }

      await pick(l.v4InsightsBucketYear);
      expect(t.widget<BeeMenuRow>(row).subtitle, l.v4InsightsBucketYear);
      expect(
          await container().read(insightsDefaultScopeProvider.future), 'year');
      await pick(null);
      expect(c.read(insightsDefaultScopeProvider).requireValue, 'year');
      await pick(l.v4InsightsBucketMonth);
      expect(t.widget<BeeMenuRow>(row).subtitle, l.v4InsightsBucketMonth);
      expect(
          await container().read(insightsDefaultScopeProvider.future), 'month');
      expect(t.takeException(), isNull);
    });
  }
}
