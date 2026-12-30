import 'dart:convert';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_fakes/fake_beecount_cloud_provider.dart';

class _Provider extends FakeBeeCountCloudProvider {
  bool rejectCreate = false;
  @override
  Future<BeeCountCloudWriteCommitMeta> writeCreateLedger({
    String? ledgerId,
    required String ledgerName,
    String currency = 'CNY',
    int? monthStartDay,
    Map<String, dynamic>? categoryPreferences,
    String? idempotencyKey,
  }) async {
    if (rejectCreate) throw CloudStorageException('Ledger already exists');
    return super.writeCreateLedger(ledgerId: ledgerId, ledgerName: ledgerName);
  }
}

class _Auth extends FakeBeeCountCloudAuthService {
  _Auth() : super(deviceId: 'fixture');
  @override
  Future<String> requireAccessToken() async => 'test';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late _Provider cloud;
  late SyncEngine engine;
  late LocalRepository repo;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    final journal = ChangeTracker(db);
    repo = LocalRepository(db, changeTracker: journal);
    cloud = _Provider();
    engine =
        SyncEngine(db: db, repo: repo, provider: cloud, changeTracker: journal);
  });
  tearDown(() async {
    await engine.dispose();
    await db.close();
  });

  Future<int> seed({String? key}) => db
      .into(db.ledgers)
      .insert(LedgersCompanion.insert(name: '默认账本', syncId: Value(key)));

  test(
      'welcome row adopts an existing personal book without uploading defaults',
      () async {
    final local = await seed();
    for (final key in ['daily', 'family', 'travel']) {
      cloud.pushFakeLedger(ledgerId: key, ledgerName: key, monthStartDay: 8);
      cloud.pushFakeLedgerSnapshot(ledgerId: key);
    }
    for (var i = 0; i < 2; i++) {
      await engine.syncLedgersFromServer();
      final result = await engine.sync(ledgerId: '$local');
      expect(result.error, isNull);
    }
    final rows = await db.select(db.ledgers).get();
    expect(rows.map((e) => e.syncId),
        unorderedEquals(['daily', 'family', 'travel']));
    final selected = rows.singleWhere((e) => e.id == local);
    expect(selected.name, 'daily');
    expect(selected.monthStartDay, 8);
    expect(cloud.writeCreateLedgerCalls, isEmpty);
    expect(cloud.pushedBatches, isEmpty);
  });

  test(
      'empty seed remains local until first use, intentional empty ledger syncs',
      () async {
    final local = await seed();
    expect((await engine.sync(ledgerId: '$local')).error, isNull);
    expect(cloud.writeCreateLedgerCalls, isEmpty);
    expect((await db.select(db.ledgers).getSingle()).syncId, isNull);
    final manual = await repo.createLedger(name: '默认账本');
    expect((await engine.sync(ledgerId: '$manual')).error, isNull);
    expect(cloud.writeCreateLedgerCalls, hasLength(1));
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
        ledgerId: local,
        type: 'expense',
        amount: 8,
        syncId: const Value('offline')));
    cloud.pushFakeLedger(ledgerId: 'other');
    await engine.syncLedgersFromServer();
    expect((await engine.sync(ledgerId: '$local')).error, isNull);
    expect(cloud.writeCreateLedgerCalls, hasLength(2));
    expect(cloud.pushedBatches.expand((e) => e).map((x) => x['entity_sync_id']),
        contains('offline'));
  });

  test('confirmed deletion retires only a fully empty default', () async {
    final local = await seed(key: 'removed');
    cloud.ledgerStates['removed'] = BeeCountLedgerState.deleted;
    expect((await engine.sync(ledgerId: '$local')).error, isNull);
    expect(await db.select(db.ledgers).get(), isEmpty);
    expect(cloud.writeCreateLedgerCalls, isEmpty);
    expect(cloud.pushedBatches, isEmpty);
    expect(await cloud.storage.download(path: 'removed'), isNull);
  });

  test('retains offline edits and does not replay even a stale preparation',
      () async {
    final local = await seed(key: 'removed');
    await repo.insertTransactionsBatch([
      TransactionsCompanion.insert(
          ledgerId: local,
          type: 'expense',
          amount: 8,
          syncId: const Value('offline'))
    ]);
    cloud.rejectCreate = true;
    expect((await engine.sync(ledgerId: '$local')).hasError, isTrue);
    expect(await cloud.storage.download(path: 'removed'), isNull);
    cloud.ledgerStates['removed'] = BeeCountLedgerState.deleted;
    cloud.rejectCreate = false;
    expect((await engine.sync(ledgerId: '$local')).hasError, isTrue);
    await expectLater(engine.uploadCurrentLedger(ledgerId: local),
        throwsA(isA<CloudStorageException>()));
    expect(await db.select(db.ledgers).get(), hasLength(1));
    expect((await db.select(db.transactions).getSingle()).amount, 8);
    expect(cloud.writeCreateLedgerCalls, isEmpty);
    expect(cloud.pushedBatches, isEmpty);
  });

  test(
      'only an explicit restore retries scoped hydration after an interrupted pull',
      () async {
    final id = await seed(key: 'restored');
    cloud.pushFakeLedger(ledgerId: 'restored');
    cloud.pushFakeChange(
        entityType: 'ledger_snapshot',
        entitySyncId: 'restored',
        ledgerId: 'restored',
        payload: {});
    await engine.pull('');
    cloud.pushFakeChange(
        entityType: 'ledger_snapshot',
        entitySyncId: 'ledger_snapshot_restore',
        ledgerId: 'restored',
        payload: {});
    expect(await engine.pull(''), 0);
    expect(await engine.appCursor.read(), 2);
    await engine.dispose();
    engine = SyncEngine(
        db: db, repo: repo, provider: cloud, changeTracker: ChangeTracker(db));
    await cloud.storage.upload(
        path: 'restored',
        data: jsonEncode({
          'ledgerSyncId': 'restored',
          'count': 1,
          'budgets': [],
          'items': [
            {
              'syncId': 'restored-tx',
              'type': 'expense',
              'amount': 12,
              'happenedAt': '2026-12-01T11:00:00Z',
              'excludeFromStats': false,
              'excludeFromBudget': false
            }
          ]
        }));
    expect(await engine.pull(''), 1);
    expect((await db.select(db.transactions).getSingle()).ledgerId, id);
    expect(await engine.pull(''), 0);
    expect(cloud.pushedBatches, isEmpty);
  });

  test('list race or unavailable list cannot authorize a full upload',
      () async {
    final local = await seed(key: 'racing');
    cloud.ledgerStates['racing'] = BeeCountLedgerState.active;
    expect((await engine.sync(ledgerId: '$local')).error, isNull);
    cloud.storageListError = Exception('unavailable');
    expect((await engine.sync(ledgerId: '$local')).hasError, isTrue);
    expect(cloud.writeCreateLedgerCalls, isEmpty);
    expect(cloud.pushedBatches, isEmpty);
  });

  test(
      'SDK distinguishes absence, tombstone, malformed reply and HTTP 200 conflicts',
      () async {
    final auth = _Auth();
    addTearDown(auth.dispose);
    var body = <String, dynamic>{
      'ledger_id': 'removed',
      'snapshot': null,
      'deleted_change_id': 42
    };
    final sdk = BeeCountCloudStorageService(
        baseUrl: 'https://qa.invalid',
        apiPrefix: '/api/v1',
        auth: auth,
        httpClient: MockClient((req) async {
          if (req.method == 'POST') {
            expect(jsonDecode(req.body)['return_results'], isTrue);
            return http.Response(
                jsonEncode({
                  'accepted': 0,
                  'rejected': 1,
                  'conflict_count': 1,
                  'results': [
                    {
                      'status': 'conflict',
                      'reason': 'ledger_deleted',
                      'change_id': 42
                    }
                  ]
                }),
                200);
          }
          expect(req.url.queryParameters['ledger_id'], 'removed');
          return http.Response(jsonEncode(body), 200);
        }));
    addTearDown(sdk.dispose);
    expect(await sdk.probeLedger('removed'), BeeCountLedgerState.deleted);
    expect(await sdk.download(path: 'removed'), isNull);
    body.remove('deleted_change_id');
    expect(await sdk.probeLedger('removed'), BeeCountLedgerState.missing);
    body['snapshot'] = {
      'payload': {'content': '{}'}
    };
    expect(await sdk.probeLedger('removed'), BeeCountLedgerState.active);
    body = {};
    await expectLater(
        sdk.probeLedger('removed'), throwsA(isA<CloudStorageException>()));
    await expectLater(sdk.upload(path: 'removed', data: '{}'),
        throwsA(isA<CloudStorageException>()));
  });
}
