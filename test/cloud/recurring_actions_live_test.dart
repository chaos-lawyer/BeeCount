import 'dart:convert';
import 'dart:io';

import 'package:beecount/cloud/recurring/recurring_handoff.dart';
import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/services/data/recurring_occurrence.dart';
import 'package:beecount/services/system/recurring_alerts.dart';
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:uuid/uuid.dart';

import '../../integration_test/support/recurring_cloud_case.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'Web and App share one confirmed payment and never post a skipped reminder',
      () async {
    HttpOverrides.global = null;
    tz.initializeTimeZones();
    SharedPreferences.setMockInitialValues({});
    final address = email.replaceFirst(
        '@', '+decision-${DateTime.now().microsecondsSinceEpoch}@');
    await registerQa(address);
    await CloudServiceStore().saveAndActivate(CloudServiceConfig(
        type: CloudBackendType.beecountCloud,
        name: 'QA',
        beecountCloudBaseUrl: origin,
        beecountCloudEmail: address,
        beecountCloudPassword: password));
    final api = BeeCountCloudProvider();
    await api.initialize(
        {'baseUrl': origin, 'email': address, 'password': password});
    await api.auth.signInWithEmail(email: address, password: password);
    final db = BeeDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final tracker = ChangeTracker(db);
    final repo = LocalRepository(db, changeTracker: tracker);
    final engine =
        SyncEngine(db: db, provider: api, changeTracker: tracker, repo: repo);
    addTearDown(engine.dispose);
    final id =
        await repo.createLedger(name: 'QA recurring review', currency: 'CNY');
    final ledger = (await repo.getLedgerById(id))!;
    final key = ledger.syncId!;
    await engine.fullPush(ledgerId: id);
    final token = (await qaRequest('POST', '/api/v1/auth/login', data: {
      'email': address,
      'password': password,
      'client_type': 'web',
      'device_name': 'QA Web',
    }))['access_token'] as String;
    final path = '/api/v1/ledgers/$key/recurring-rules';
    Future<CloudRuleBook> read() async =>
        CloudRuleBook(api, ledger, 'qa', await api.recurringRules(key), false);
    final today = ruleDate(DateTime.now().toUtc());
    Map<String, dynamic> create(String mode) => {
          'action': 'create',
          'client_id': const Uuid().v4(),
          'confirm': true,
          'data': {
            'name': 'QA $mode',
            'frequency': 'monthly',
            'interval': 1,
            'time_zone': 'UTC',
            'starts_at': today,
            'execution_mode': mode,
            'reminder_days': 3,
            'notify_after': mode == 'confirm',
            'transaction': {
              'tx_type': 'expense',
              'amount': 64,
              'note': 'QA $mode'
            },
          }
        };
    await qaRequest('POST', path, token: token, data: create('confirm'));
    final book = await read();
    expect(book.supportsOccurrenceActions, isTrue);
    final due = RecurringOccurrence.forCloud(book).single;
    expect(due.visible(DateTime.now()), isTrue);
    expect(due.days, 3);
    expect(due.mode, 'confirm');
    final decision = due.cloudAction('confirm_occurrence', amount: 71.28);
    await api.recurringRules(key, change: decision);
    await expectLater(
        api.recurringRules(key, change: decision),
        throwsA(isA<RecurringRuleException>()
            .having((e) => e.status, 'revision', 409)));
    final posted =
        RecurringOccurrence.forCloud(await read()).singleWhere((i) => i.posted);
    expect(posted.amount, 71.28);
    expect(RecurringAlerts.plan([posted], DateTime.now()).single.kind,
        RecurringAlertKind.posted);
    await qaRequest('POST', path,
        token: token, data: posted.cloudAction('dismiss_notice'));
    await api.recurringRules(key, change: create('remind'));
    final web = await qaRequest('GET', path, token: token);
    final row = (web['items'] as List)
        .singleWhere((r) => r['data']['rule']['execution_mode'] == 'remind');
    await qaRequest('POST', path, token: token, data: {
      'action': 'skip_occurrence',
      'record_id': row['id'],
      'expected_revision': row['revision'],
      'due_at': row['next_due_at'],
      'confirm': true,
    });
    final next = RecurringOccurrence.forCloud(await read()).toList();
    expect(next, hasLength(2));
    expect(
        next.every((item) =>
            !item.visible(DateTime.now()) && item.amount == 64 && !item.posted),
        isTrue);
    await engine.pull(id.toString());
    await engine.pull(id.toString(), sinceOverride: 0);
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.amount, 71.28);
    final full = await qaRequest('GET', '/api/v1/sync/full?ledger_id=$key',
        token: token);
    final remote =
        (jsonDecode(full['snapshot']['payload']['content'])['items'] as List)
            .single;
    expect(remote['syncId'], tx.syncId);
    expect(remote['amount'], tx.amount);
  }, skip: runId.isEmpty, timeout: const Timeout(Duration(minutes: 2)));
}
