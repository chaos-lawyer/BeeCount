import 'dart:async';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart'
    show BeeCountCloudLedgerStats, BeeCountCloudPullResult;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_fakes/fake_beecount_cloud_provider.dart';

class _StatusProvider extends FakeBeeCountCloudProvider {
  @override
  Future<BeeCountCloudLedgerStats> readLedgerStats(
          {required String ledgerId}) async =>
      BeeCountCloudLedgerStats.fromJson({});
}

class _PausedProvider extends FakeBeeCountCloudProvider {
  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<BeeCountCloudPullResult> pullChanges({
    int? since,
    int limit = 1000,
    int recentLimit = 0,
    bool persistCursor = true,
  }) async {
    if (!started.isCompleted) started.complete();
    await resume.future;
    return super.pullChanges(
        since: since,
        limit: limit,
        recentLimit: recentLimit,
        persistCursor: persistCursor);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BeeDatabase db;
  late ChangeTracker tracker;
  late LocalRepository repo;
  late FakeBeeCountCloudProvider provider;
  late SyncEngine engine;
  late int ledger;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    tracker = ChangeTracker(db);
    repo = LocalRepository(db, changeTracker: tracker);
    provider = _StatusProvider();
    engine = SyncEngine(
        db: db, provider: provider, changeTracker: tracker, repo: repo);
    ledger = await db.into(db.ledgers).insert(
        LedgersCompanion.insert(name: '测试账本', syncId: const Value('book')));
  });

  tearDown(() async {
    await engine.dispose();
    await db.close();
  });

  Future<int> backfill() => engine.backfillUntrackedEntities(ledgerId: ledger);

  test('大账本健康检查不展开交易 ID，本账本和全部账本按原口径去重附件', () async {
    final other = await db.into(db.ledgers).insert(
        LedgersCompanion.insert(name: '另一本', syncId: const Value('other')));
    // 超过原有逐笔 IN 参数可能撞到的 32766 上限。
    await db.customStatement('''
      WITH RECURSIVE ids(n) AS (
        SELECT 1 UNION ALL SELECT n + 1 FROM ids WHERE n < 35000
      )
      INSERT INTO transactions (id, ledger_id, type, amount, sync_id)
      SELECT n, ?, 'expense', 10, 'tx-' || n FROM ids
    ''', [ledger]);
    final unsynced = await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
            ledgerId: ledger, type: 'expense', amount: 1));
    final otherTx = await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
            ledgerId: other,
            type: 'expense',
            amount: 1,
            syncId: const Value('other-tx')));
    for (final (id, file, digest) in [
      (1, 'one.png', 'digest'),
      (35000, 'two.png', 'digest'),
      (3, 'local.png', null),
      (4, 'local.png', null),
      (unsynced, 'pending.png', null),
      (otherTx, 'other.png', 'digest'),
      (otherTx, 'more.png', 'other-digest'),
    ]) {
      await db.into(db.transactionAttachments).insert(
          TransactionAttachmentsCompanion.insert(
              transactionId: id, fileName: file, cloudSha256: Value(digest)));
    }
    for (final (id, syncId) in [
      (ledger, 'first'),
      (ledger, null),
      (other, 'second')
    ]) {
      await db.into(db.budgets).insert(BudgetsCompanion.insert(
          ledgerId: id, amount: 1, syncId: Value(syncId)));
    }
    final report = await engine.checkSyncHealth(ledgerId: ledger);
    expect(report.error, isNull);
    expect(report.ledgerTx.local, 35000);
    expect(report.totalTx.local, 35001);
    expect(report.ledgerAttachments.local, 2);
    expect(report.totalAttachments.local, 4);
    expect(report.ledgerBudgets.local, 1);
    expect(report.totalBudgets.local, 2);
  });

  test('已拉取、已推送和待推的字典不会重新登记，真实修改仍能推送', () async {
    for (final type in ['account', 'category', 'tag']) {
      provider.pushFakeChange(
          entityType: type,
          entitySyncId: 'remote-$type',
          payload: {'name': 'remote-$type'});
    }
    expect(await engine.pull(''), 3);
    await repo.createTag(name: '本地标签', syncId: 'local-tag');
    await repo.createAccount(
        ledgerId: ledger, name: '本地账户', syncId: 'local-account');
    await repo.createCategory(
        name: '本地分类', kind: 'expense', syncId: 'local-category');
    final pending = await tracker.getUnpushedChanges();
    expect(pending, hasLength(3));
    expect(await backfill(), 0);
    expect(await tracker.getUnpushedChanges(), pending);
    expect(await engine.pushUserGlobalEntities(), 3);
    expect(await backfill(), 0);
    expect(await engine.pushUserGlobalEntities(), 0);

    final remote = await (db.select(db.categories)
          ..where((c) => c.syncId.equals('remote-category')))
        .getSingle();
    provider.pushedBatches.clear();
    await repo.updateCategory(remote.id, name: '本地修改');
    expect(await backfill(), 0);
    expect((await tracker.getUnpushedChanges()).single.action, 'update');
    expect(await engine.pushUserGlobalEntities(), 1);
    final sent = provider.pushedBatches.single.single;
    expect(sent['entity_sync_id'], 'remote-category');
    expect(sent['payload']['name'], '本地修改');
  });

  test('新设备与中断的初始恢复不补发种子，也不丢弃本地编辑', () async {
    await LocalRepository(db)
        .createCategory(name: '默认分类', kind: 'expense', syncId: 'seed');
    await repo.createTag(name: '手工标签', syncId: 'manual');
    final queued = await tracker.getUnpushedChanges();
    expect(queued.single.entitySyncId, 'manual');
    expect(await backfill(), 0);
    await engine.appCursor.commit(500, restoring: true, hasMore: true);
    expect(await engine.appCursor.read(), 500);
    expect(await backfill(), 0);
    expect(await tracker.getUnpushedChanges(), queued);
    expect(provider.pushedBatches, isEmpty);
    await engine.appCursor.commit(880, restoring: true);
    expect(await backfill(), 1);
    expect(await backfill(), 0);
    expect((await tracker.getUnpushedChanges()).map((c) => c.entitySyncId),
        ['manual', 'seed']);
  });

  test('按类型和稳定 ID 排重，兼容旧账本的标记，并发补登仍先父后子', () async {
    await engine.appCursor.commit(42);
    final legacy = LocalRepository(db);
    final tagId = await legacy.createTag(name: '旧标签', syncId: 'shared-id');
    await tracker.recordPulledFromServer(
        entityType: 'tag',
        entityId: tagId,
        entitySyncId: 'shared-id',
        ledgerId: ledger);
    await legacy.createAccount(
        ledgerId: ledger, name: '账户', syncId: 'shared-id');
    await db.into(db.tags).insert(TagsCompanion.insert(name: '无 ID'));
    await db
        .into(db.tags)
        .insert(TagsCompanion.insert(name: '空 ID', syncId: const Value('')));
    await db.into(db.categories).insert(CategoriesCompanion.insert(
        name: '子分类',
        kind: 'expense',
        level: const Value(2),
        syncId: const Value('child')));
    await legacy.createCategory(
        name: '一级分类', kind: 'expense', syncId: 'parent');
    final results = await Future.wait([backfill(), backfill()]);
    expect(results, unorderedEquals([3, 0]));
    final queued = await tracker.getUnpushedChangesForLedger(0);
    expect(queued.map((c) => (c.entityType, c.entitySyncId)), [
      ('account', 'shared-id'),
      ('category', 'parent'),
      ('category', 'child'),
    ]);
    expect(queued.every((c) => c.action == 'create'), isTrue);
  });

  test('有旧游标的拉取正在等待远端时，不能把即将到达的字典登记为新增', () async {
    final paused = _PausedProvider();
    final syncing = SyncEngine(
        db: db, provider: paused, changeTracker: tracker, repo: repo);
    addTearDown(syncing.dispose);
    paused.pushFakeChange(entityType: 'tag', entitySyncId: 'previous');
    paused.pushFakeChange(
        entityType: 'tag', entitySyncId: 'incoming', payload: {'name': '标签'});
    await syncing.appCursor.commit(1);
    await LocalRepository(db).createTag(name: '标签', syncId: 'incoming');

    final pulling = syncing.pull('');
    await paused.started.future;
    try {
      expect(await syncing.backfillUntrackedEntities(ledgerId: ledger), 0);
    } finally {
      paused.resume.complete();
      await pulling;
    }
    expect(await syncing.backfillUntrackedEntities(ledgerId: ledger), 0);
    expect(await tracker.getUnpushedChanges(), isEmpty);
  });

  test('补登写入出错时整批回滚，重试只写一次', () async {
    await engine.appCursor.commit(42);
    final legacy = LocalRepository(db);
    await legacy.createTag(name: '旧标签', syncId: 'tag');
    await legacy.createCategory(name: '旧分类', kind: 'income', syncId: 'cat');
    await db.customStatement('''
      CREATE TRIGGER fail_backfill BEFORE INSERT ON local_changes
      WHEN NEW.entity_type = 'category'
      BEGIN SELECT RAISE(ABORT, 'test failure'); END
    ''');
    await expectLater(backfill(), throwsA(isA<Exception>()));
    expect(await tracker.getUnpushedChanges(), isEmpty);
    await db.customStatement('DROP TRIGGER fail_backfill');
    expect(await backfill(), 2);
    expect(await backfill(), 0);
  });
}
