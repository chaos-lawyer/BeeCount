import 'package:beecount/cloud/cloud_version_policy.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/home/widgets/home_reminders.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/budget_providers.dart';
import 'package:beecount/widgets/cloud_version_notice_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('zh')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CloudVersionNoticeCard renders zh, zh_TW, and en copy',
      (tester) async {
    const compat = CloudVersionCompatibility(
      status: CloudVersionMatchStatus.upgradeCloudRequired,
      appVersion: '4.1.0',
      serverVersion: '1.9.0',
      targetVersion: '1.10.0',
    );

    for (final entry in <(Locale, String)>[
      (const Locale('zh'), '请先升级 BeeCount Cloud'),
      (const Locale('zh', 'TW'), '請先升級 BeeCount Cloud'),
      (const Locale('en'), 'BeeCount Cloud Upgrade Required'),
    ]) {
      await tester.pumpWidget(
        _wrap(
          CloudVersionNoticeCard(
            compatibility: compat,
            primaryLabel: 'Recheck',
            onPrimary: () {},
          ),
          locale: entry.$1,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.$2), findsOneWidget);
      expect(find.text('App v4.1.0'), findsOneWidget);
      expect(find.text('Cloud v1.9.0'), findsOneWidget);
    }
  });

  testWidgets('HomeReminders ignores recommendations and legacy APK offers',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      HomeReminderPolicy.budgetKey: true,
      'app_update_available_v1': '{"version":"9.9.9","apk":{"universal":'
          '{"url":"https://github.com/TNT-Likely/BeeCount/releases/download/'
          '9.9.9/beecount-9.9.9.apk"}}}',
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppVersionProvider.overrideWith((_) async => '4.1.0'),
          beecountCloudServerInfoProvider.overrideWith(
            (_) async => const BeeCountCloudServerVersion(
              name: 'BeeCount Cloud',
              version: '1.12.0',
              minAppVersion: '4.0.0',
              recommendedAppVersion: '4.3.0',
            ),
          ),
          budgetOverviewProvider.overrideWith((_) async => null),
        ],
        child: _wrap(
          HomeReminders(
            now: DateTime(2026, 11, 2),
            onMonthly: (_) {},
            onAnnual: (_) {},
            onBudget: () {},
            onCloudVersion: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('查看'), findsOneWidget); // Monthly reminder remains.
    expect(find.byType(CloudVersionNoticeCard), findsNothing);
    expect(find.byKey(const ValueKey('home-update-banner')), findsNothing);
    expect(find.textContaining('9.9.9'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('HomeReminders opens sync and persists dismissal when blocked',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      HomeReminderPolicy.budgetKey: true,
    });
    const compat = CloudVersionCompatibility(
      status: CloudVersionMatchStatus.upgradeCloudRequired,
      appVersion: '4.1.0',
      serverVersion: '1.9.0',
      targetVersion: '1.10.0',
    );
    var openedSync = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cloudVersionCompatibilityProvider.overrideWith((_) async => compat),
          budgetOverviewProvider.overrideWith((_) async => null),
        ],
        child: _wrap(
          HomeReminders(
            now: DateTime(2026, 11, 20),
            onMonthly: (_) {},
            onAnnual: (_) {},
            onBudget: () {},
            onCloudVersion: () => openedSync = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('云同步已暂停 · 请升级 Cloud'), findsOneWidget);
    await tester.tap(find.text('去查看'));
    await tester.pump();
    expect(openedSync, isTrue);
    await tester.tap(find.text('先离线记账'));
    await tester.pumpAndSettle();
    expect(find.byType(CloudVersionNoticeCard), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList('cloud_version_dismissed_pairs_v1'),
      contains(compat.dismissPairKey),
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('HTTP 426 without a minimum shows no invented version number',
      (tester) async {
    await tester.pumpWidget(
      _wrap(CloudVersionNoticeCard(
        compatibility: CloudVersionCompatibility.fromUpgradeRequired(
          BeeCountCloudUpgradeRequiredException(
            'Upgrade required',
            serverVersion: '1.13.0',
            recommendedAppVersion: '4.3.0',
          ),
        ),
        compact: true,
        primaryLabel: 'Recheck',
        onPrimary: () {},
      )),
    );
    await tester.pumpAndSettle();
    expect(find.text('云同步已暂停 · 请更新 App'), findsOneWidget);
    expect(find.textContaining('4.3.0'), findsNothing);
    expect(find.textContaining('v-'), findsNothing);
    expect(find.text('Recheck'), findsOneWidget);
  });
}
