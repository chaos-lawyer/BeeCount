import 'dart:async';

import 'package:beecount/cloud/recurring/cloud_recurring_rules.dart';
import 'package:beecount/cloud/recurring/recurring_rule_cache.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/pages/settings/smart_billing/bindings/schedule_status.dart';
import 'package:beecount/providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/sync/_fakes/fake_beecount_cloud_provider.dart';

class _Auth extends FakeBeeCountCloudAuthService {
  final changes = StreamController<CloudUser?>.broadcast();

  @override
  Stream<CloudUser?> get authStateChanges => changes.stream;
}

class _Cloud extends FakeBeeCountCloudProvider {
  @override
  final _Auth auth = _Auth();

  var reads = 0;
  bool? schedulerEnabled;
  bool denied = false;
  List<String> statuses = [];

  @override
  Future<RuleJson> recurringRules(String ledgerId, {RuleJson? change}) async {
    reads++;
    if (denied) throw const RecurringRuleException(403, 'forbidden');
    return {
      if (schedulerEnabled != null) 'scheduler_enabled': schedulerEnabled,
      'items': [
        for (final status in statuses) {'status': status}
      ]
    };
  }

  @override
  Future<BeeCountCloudSharedResources> fetchSharedResources(
          {required String ledgerId}) async =>
      const BeeCountCloudSharedResources(
          ownerUserId: 'test-user-id', categories: [], accounts: [], tags: []);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CloudServiceStore.resetRecurringSupportCacheForTesting();
  });

  test('daily time follows enabled settings without initializing notifications',
      () async {
    SharedPreferences.setMockInitialValues({
      'reminder_enabled': true,
      'reminder_hour': 7,
      'reminder_minute': 5,
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final status = container.listen(billingReminderStatusProvider, (_, __) {});
    await Future<void>.delayed(Duration.zero);
    expect(status.read(), '07:05');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('reminder_enabled', false);
    container.invalidate(reminderSettingsProvider);
    await Future<void>.delayed(Duration.zero);
    expect(status.read(), isNull);
    expect(container.exists(reminderNotificationsProvider), isFalse);
  });

  group('recurring rule counts', () {
    late BeeDatabase db;
    late LocalRepository repo;
    late ProviderContainer container;
    late _Cloud cloud;
    setUp(() async {
      db = BeeDatabase.forTesting(NativeDatabase.memory());
      repo = LocalRepository(db);
      await db.customStatement(
          "INSERT INTO ledgers(id,name,currency,sync_id) VALUES(1,'A','CNY','one'),(2,'B','USD','two')");
      cloud = _Cloud();
      container = ProviderContainer(overrides: [
        repositoryProvider.overrideWithValue(repo),
        beecountCloudProviderInstance.overrideWith((_) async => cloud),
      ]);
    });
    tearDown(() async {
      container.dispose();
      await cloud.auth.changes.close();
      await db.close();
    });

    Future<void> expectCount(int value, {bool paused = false}) async {
      final ready = Completer<void>();
      final subscription =
          container.listen(recurringBillingStatusProvider, (_, next) {
        if (ready.isCompleted) return;
        if (next.hasError) ready.completeError(next.error!, next.stackTrace);
        if (next.asData?.value == (count: value, paused: paused)) {
          ready.complete();
        }
      }, fireImmediately: true);
      await ready.future.timeout(const Duration(seconds: 3));
      subscription.close();
    }

    test('local includes all ledgers and follows changes to rules and accounts',
        () async {
      container.listen(recurringBillingStatusProvider, (_, __) {});
      await expectCount(0);
      final account = await repo.createAccount(ledgerId: 1, name: 'Cash');
      final day = DateTime(2024);
      Future<int> add(int id,
              {bool completed = false, String mode = 'auto', int? from}) =>
          repo.addRecurringTransaction(
              ledgerId: id,
              type: 'expense',
              amount: 1,
              frequency: 'monthly',
              interval: 1,
              startDate: day,
              endDate: completed ? day : null,
              lastGeneratedDate: completed ? day : null,
              executionMode: mode,
              accountId: from);
      final rule = await add(1, from: account);
      await add(2, mode: 'confirm');
      await add(2, mode: 'remind');
      await add(1, completed: true);
      await expectCount(3);
      await repo.setAccountHidden(account, true);
      await expectCount(2);
      await repo.setAccountHidden(account, false);
      await expectCount(3);
      await repo.toggleRecurringTransaction(rule, false);
      await expectCount(2);
      expect(container.exists(beecountCloudProviderInstance), isFalse);
    });

    test('welcome waits for the cloud ledger identity before reading rules',
        () async {
      final local = await db.into(db.ledgers).insert(
          LedgersCompanion.insert(name: '默认账本'));
      final ready = Completer<void>();
      final sub = container.listen(cloudRuleBookProvider(local), (_, next) {
        if (next.asData?.value.ledger.syncId == 'ready' && !ready.isCompleted) {
          ready.complete();
        }
      });
      final pending = await container.read(cloudRuleBookProvider(local).future);
      expect(pending.rules, isEmpty);
      expect(pending.canCreate, isFalse);
      expect(cloud.reads, 0);
      await (db.update(db.ledgers)..where((l) => l.id.equals(local)))
          .write(const LedgersCompanion(syncId: Value('ready')));
      await ready.future.timeout(const Duration(seconds: 3));
      expect(cloud.reads, 1);
      sub.close();
    });

    test(
        'cloud reads only current ledger cache and follows sync without a network probe',
        () async {
      await CloudServiceStore().saveAndActivate(const CloudServiceConfig(
          type: CloudBackendType.beecountCloud,
          name: 'Test',
          beecountCloudBaseUrl: 'https://fake.test'));
      Future<void> sync(int id, List<String> statuses) async {
        cloud.statuses = statuses;
        await refreshRecurringRuleBook(
            api: cloud,
            ledger: (await repo.getLedgerById(id))!,
            repo: repo,
            userId: 'test-user-id',
            fromSync: true);
      }

      await sync(1, ['active', 'executing', 'paused', 'completed']);
      final count =
          container.listen(recurringBillingStatusProvider, (_, __) {});
      await expectCount(2);
      cloud.schedulerEnabled = false;
      await sync(1, ['active', 'executing', 'paused', 'completed']);
      await expectCount(2, paused: true);
      cloud.schedulerEnabled = true;
      await sync(1, ['paused']);
      await expectCount(0);
      container.read(currentLedgerIdProvider.notifier).state = 2;
      await container.read(currentLedgerProvider.future);
      await container.pump();
      expect(count.read().asData, isNull);
      await sync(2, ['active']);
      await expectCount(1);
      cloud.denied = true;
      await expectLater(sync(2, []), throwsA(isA<RecurringRuleException>()));
      await Future<void>.delayed(Duration.zero);
      expect(count.read().asData, isNull);
      cloud.denied = false;
      await sync(2, ['active']);
      await expectCount(1);
      cloud.auth.setLoggedIn(userId: null);
      cloud.auth.changes.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(count.read().asData, isNull);
      expect(cloud.reads, 6);
      expect(container.exists(allRecurringTransactionsProvider), isFalse);
      expect(container.exists(beecountCloudServerInfoProvider), isFalse);
      expect(container.exists(cloudRuleBookProvider(2)), isFalse);
    });
  });
}
