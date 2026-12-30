import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_fakes/fake_beecount_cloud_provider.dart';

class _PagedCloud extends FakeBeeCountCloudProvider {
  List<BeeCountCloudSyncChange> recent = [];
  Future<void> Function(int since)? beforeRead;
  @override
  Future<BeeCountCloudPullResult> pullChanges({
    int? since,
    int limit = 1000,
    int recentLimit = 0,
    bool persistCursor = true,
  }) async {
    await beforeRead?.call(since ?? 0);
    final page = await super.pullChanges(
        since: since,
        limit: 2,
        recentLimit: recentLimit,
        persistCursor: persistCursor);
    return BeeCountCloudPullResult(
      changes: page.changes,
      serverCursor: page.serverCursor,
      hasMore: page.hasMore,
      recentChanges: recentLimit > 0 ? recent : const [],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late _PagedCloud cloud;
  late ChangeTracker changes;
  late LocalRepository repo;
  late SyncEngine engine;
  late int ledger;
  late List<int> notifications;
  void start() {
    engine =
        SyncEngine(db: db, provider: cloud, changeTracker: changes, repo: repo);
    engine.events.listen((event) {
      if (event is RecentTransactionsApplied) notifications.add(event.count);
    });
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cloud = _PagedCloud();
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    changes = ChangeTracker(db);
    repo = LocalRepository(db, changeTracker: changes);
    ledger = await db.into(db.ledgers).insert(
        LedgersCompanion.insert(name: 'Main', syncId: const Value('book')));
    notifications = [];
    start();
  });
  tearDown(() async {
    await engine.dispose();
    await db.close();
  });
  BeeCountCloudSyncChange bill(String id, double amount,
          {String? account, String book = 'book'}) =>
      cloud.pushFakeChange(entitySyncId: id, ledgerId: book, payload: {
        'syncId': id,
        'type': 'expense',
        'amount': amount,
        'happenedAt':
            id == 'recent' ? '2026-05-09T10:00:00Z' : '2026-04-02T08:00:00Z',
        if (account != null) 'accountId': account,
      });
  Future<Map<String, double>> amounts() async => {
        for (final t in await db.select(db.transactions).get())
          t.syncId!: t.amount
      };

  void populate() {
    bill('old1', 1);
    bill('old2', 2);
    bill('recent', 3);
    bill('old4', 4);
    final card = cloud.pushFakeChange(
        entityType: 'account',
        entitySyncId: 'card',
        ledgerId: '__user_global__',
        payload: {'syncId': 'card', 'name': 'Wallet'});
    final latest = bill('recent', 6, account: 'card');
    cloud.recent = [card, latest];
  }

  for (final startFrom in [0, 1]) {
    test('第 2 页请求之前先展示最新交易，常规游标独立推进（从 $startFrom 开始）', () async {
      if (startFrom > 0) {
        bill('already', 9);
        await engine.appCursor.commit(startFrom);
      }
      populate();
      final observed = <int>[];
      cloud.beforeRead = (since) async {
        observed.add(since);
        if (since == startFrom) return;
        expect(await engine.appCursor.read(), since);
        final txs = await amounts();
        expect(txs['recent'], 6);
        expect(txs.containsKey('old4'), since == startFrom + 4);
        expect(notifications, [1]);
        final row = await (db.select(db.transactions)
              ..where((t) => t.syncId.equals('recent')))
            .getSingle();
        expect(row.accountId, (await db.select(db.accounts).getSingle()).id);
        expect(await changes.getUnpushedChanges(), isEmpty);
      };
      await engine.pull('');
      expect(observed, [startFrom, startFrom + 2, startFrom + 4]);
      expect(cloud.pullCalls.map((c) => c.recentLimit), [100, 0, 0]);
      expect(await engine.appCursor.read(), startFrom + 6);
      expect(await amounts(), {'old1': 1, 'old2': 2, 'old4': 4, 'recent': 6});
      expect(await db.select(db.transactions).get(), hasLength(4));
      expect(
          (await db.select(db.localChanges).get())
              .where((c) => c.action == 'pull_recent'),
          isEmpty);
      expect(await engine.pushUserGlobalEntities(), 0);
      expect(cloud.pushedBatches, isEmpty);
    });
  }

  test('断网重启后即使没有优先数据，历史旧版本也不会覆盖已显示的账单', () async {
    populate();
    cloud.beforeRead = (since) async {
      if (since == 2) throw CloudNetworkException('offline');
    };
    await expectLater(engine.pull(''), throwsA(isA<CloudNetworkException>()));
    expect(await engine.appCursor.read(), 2);
    expect((await amounts())['recent'], 6);
    await engine.dispose();
    start();
    await changes.cleanupPushedChanges(retention: const Duration(days: -1));
    cloud.recent = [];
    cloud.beforeRead = (since) async {
      expect(since, anyOf(2, 4));
      expect((await amounts())['recent'], 6);
    };
    await engine.pull('');
    expect(await engine.appCursor.read(), 6);
    expect(notifications, [1]);
    expect((await amounts())['recent'], 6);
    expect(await db.select(db.transactions).get(), hasLength(4));
    cloud.beforeRead = null;
    cloud.pushFakeChange(
        entitySyncId: 'recent', ledgerId: 'book', action: 'delete');
    await engine.pull('');
    expect((await amounts()).containsKey('recent'), isFalse);
  });

  test('先显示后发生本地编辑，尾页保留本地草稿', () async {
    populate();
    cloud.beforeRead = (since) async {
      if (since != 2) return;
      final row = await (db.select(db.transactions)
            ..where((t) => t.syncId.equals('recent')))
          .getSingle();
      await repo.updateTransaction(
          id: row.id, type: 'expense', amount: 8, note: 'local');
    };
    await engine.pull('');
    expect((await amounts())['recent'], 8);
    final pending = (await changes.getUnpushedChanges()).single;
    expect(pending.entitySyncId, 'recent');
    expect(pending.deferredJson, isNotNull);
    expect(cloud.pushedBatches, isEmpty);
  });

  test('预取写入失败不留下半页数据或错误映射，顺序拉取仍能补齐', () async {
    populate();
    await db.customStatement(
        "CREATE TRIGGER fail_recent BEFORE INSERT ON transactions WHEN NEW.sync_id='recent' BEGIN SELECT RAISE(ABORT,'preview failed'); END");
    cloud.beforeRead = (since) async {
      if (since != 2) return;
      expect(await db.select(db.accounts).get(), isEmpty);
      expect((await amounts()).containsKey('recent'), isFalse);
      await db.customStatement('DROP TRIGGER fail_recent');
    };
    await engine.pull('');
    expect(await engine.pullErrors.watchUnresolved().first, isEmpty);
    expect(notifications, isEmpty);
    expect((await amounts())['recent'], 6);
    expect(await db.select(db.accounts).get(), hasLength(1));
    expect(await engine.appCursor.read(), 6);
  });
  test('优先数据不跨账本、不替换已有本地交易', () async {
    await repo.addTransaction(
        happenedAt: DateTime.utc(2026, 5, 8),
        ledgerId: ledger,
        type: 'expense',
        amount: 7,
        syncId: 'local');
    bill('old1', 1);
    bill('old2', 2);
    final local = bill('local', 20);
    bill('later', 4);
    cloud.recent = [
      local,
      const BeeCountCloudSyncChange(
          changeId: 7,
          entityType: 'transaction',
          entitySyncId: 'wrong',
          ledgerId: 'not-registered',
          action: 'upsert',
          payload: {
            'type': 'expense',
            'amount': 10,
            'happenedAt': '2026-05-06T00:00:00Z'
          })
    ];
    await engine.pull('');
    expect(await amounts(), {'old1': 1, 'old2': 2, 'local': 7, 'later': 4});
    expect(notifications, isEmpty);
    expect((await changes.getUnpushedChanges()).single.entitySyncId, 'local');
  });
  test('待推删除优先于提前到达的旧交易', () async {
    bill('x', 1);
    bill('y', 2);
    cloud.recent = [bill('deleted', 3)];
    await changes.recordLedgerChange(
        entityType: 'transaction',
        entityId: 99,
        entitySyncId: 'deleted',
        ledgerId: ledger,
        action: 'delete');
    cloud.beforeRead = (since) async {
      expect((await amounts()).containsKey('deleted'), isFalse);
    };
    await engine.pull('');
    expect((await amounts()).containsKey('deleted'), isFalse);
    expect((await changes.getUnpushedChanges()).single.action, 'delete');
    expect(notifications, isEmpty);
  });
}
