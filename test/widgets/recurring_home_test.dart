import 'package:beecount/cloud/recurring/cloud_recurring_rules.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/home/widgets/home_recurring.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/services/data/recurring_occurrence.dart';
import 'package:beecount/services/system/recurring_alerts.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tz.initializeTimeZones);
  late BeeDatabase db;
  late LocalRepository repo;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'QA CNY','CNY'),(2,'QA USD','USD')");
  });
  tearDown(() async => db.close());

  test('Advance alert uses the rule time zone and natural days across DST',
      () async {
    final ledger = (await repo.getLedgerById(1))!;
    final row = <String, dynamic>{
      'status': 'active',
      'id': 'qa',
      'revision': 7,
      'can_edit': true,
      'next_due_at': '2026-03-09T04:00:00+00:00',
      'data': {
        'rule': {
          'name': 'Private title',
          'transaction': {'tx_type': 'expense', 'amount': 20},
          'execution_mode': 'confirm',
          'reminder_days': 3,
          'time_zone': 'America/New_York',
        }
      }
    };
    final book = CloudRuleBook(
        BeeCountCloudProvider(),
        ledger,
        'test',
        {
          'occurrence_actions_supported': true,
          'items': [row]
        },
        false);
    final item = RecurringOccurrence.forCloud(book).single;
    final before = DateTime.utc(2026, 3, 6, 4, 59);
    expect(item.visible(before), isFalse);
    expect(item.visible(DateTime.utc(2026, 3, 6, 5)), isTrue);
    final plan = RecurringAlerts.plan([item], before).toList();
    expect(plan.first.when.toUtc(), DateTime.utc(2026, 3, 6, 14));
    expect(plan.last.when.toUtc(), DateTime.utc(2026, 3, 9, 13));
    expect(plan.first.key, isNot(contains('Private title')));
    expect(RecurringAlerts.plan([item], before).first.key, plan.first.key);
    expect(RecurringAlerts.plan([item], item.date).single.kind,
        RecurringAlertKind.due);
    expect(item.cloudAction('confirm_occurrence', amount: 19.5), {
      'action': 'confirm_occurrence',
      'expected_revision': 7,
      'record_id': 'qa',
      'due_at': row['next_due_at'],
      'confirm': true,
      'amount': 19.5,
    });
    row['can_edit'] = false;
    expect(RecurringOccurrence.forCloud(book), isEmpty);
  });

  for (final locale in [
    const Locale('zh'),
    const Locale('zh', 'TW'),
    const Locale('en')
  ]) {
    testWidgets(
        'Home lists only its ledger and respects privacy and acknowledgement ($locale)',
        (t) async {
      for (final id in [1, 2]) {
        await repo.addRecurringTransaction(
            ledgerId: id,
            type: 'expense',
            amount: 87.9,
            note: 'QA-$id',
            frequency: 'monthly',
            interval: 1,
            startDate: DateTime.now(),
            executionMode: 'remind');
      }
      final container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        repositoryProvider.overrideWithValue(repo),
        cloudRecurringModeProvider.overrideWith((_) async => false),
      ]);
      addTearDown(container.dispose);
      t.view.physicalSize = const Size(320, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      try {
        await t.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              locale: locale,
              theme: beeTheme().copyWith(platform: TargetPlatform.android),
              home: Scaffold(
                  body: MediaQuery(
                      data: const MediaQueryData(
                          textScaler: TextScaler.linear(1.35)),
                      child: Column(children: const [
                        RecurringMonitor(ledgerId: 1),
                        HomeRecurring(ledgerId: 1)
                      ]))),
            )));
        await t.pumpAndSettle();
        expect(find.text('QA-1'), findsOneWidget);
        expect(find.text('QA-2'), findsNothing);
        container.read(hideAmountsProvider.notifier).state = true;
        await t.pumpAndSettle();
        expect(find.text('QA-1'), findsNothing);
        expect(find.byKey(const ValueKey('recurring-dismiss')), findsNothing);
        container.read(hideAmountsProvider.notifier).state = false;
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('recurring-dismiss')));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('recurring-inbox')), findsNothing);
        expect(await db.select(db.transactions).get(), isEmpty);
        final rows = await repo.getAllRecurringTransactions();
        expect(
            rows.singleWhere((r) => r.ledgerId == 2).lastSkippedDate, isNull);
        expect(rows.singleWhere((r) => r.ledgerId == 1).lastSkippedDate,
            isNotNull);
      } finally {
        await t.pump(const Duration(seconds: 3));
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
      }
    });
  }
}
