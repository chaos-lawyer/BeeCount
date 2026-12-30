import 'dart:convert';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/services/data/seed_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart'
    show BeeCountCloudReadCategory;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_fakes/fake_beecount_cloud_provider.dart';

class _Cloud extends FakeBeeCountCloudProvider {
  final renamed = <String>[];

  @override
  Future<List<BeeCountCloudReadCategory>> readCategories(
          {required String ledgerId}) async =>
      [
        for (final id in renamed)
          BeeCountCloudReadCategory(
              id: id, kind: 'expense', name: '云端改名', lastChangeId: 1)
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late ChangeTracker tracker;
  late _Cloud cloud;
  late SyncEngine engine;
  late int ledger;

  void start() {
    engine =
        SyncEngine(db: db, repo: repo, changeTracker: tracker, provider: cloud);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    tracker = ChangeTracker(db);
    repo = LocalRepository(db, changeTracker: tracker);
    cloud = _Cloud();
    start();
    ledger = await db.into(db.ledgers).insert(
        LedgersCompanion.insert(name: 'local', syncId: const Value('book')));
  });
  tearDown(() async {
    await engine.dispose();
    await db.close();
  });

  Future<List<Category>> seed(
      {bool hierarchical = false, Locale locale = const Locale('zh')}) async {
    final strings = lookupAppLocalizations(locale);
    if (hierarchical) {
      await SeedService.createHierarchicalCategories(db, strings);
    } else {
      await SeedService.createFlatCategories(db, strings);
    }
    await SeedService.createTransferCategory(db, strings);
    return db.select(db.categories).get();
  }

  List<String> uploads() => [
        for (final item in cloud.pushedBatches.expand((batch) => batch))
          if (item['entity_type'] == 'category')
            item['entity_sync_id'] as String,
      ];

  test(
      'first login and a restart never backfill unused Welcome rows over a remote library',
      () async {
    final seeds = await seed();
    expect(seeds, hasLength(60));
    cloud.pushFakeLedger(ledgerId: 'book');
    cloud.pushFakeChange(
        entityType: 'category',
        entitySyncId: seeds.first.syncId!,
        payload: {
          'kind': 'expense',
          'name': '云端改名',
          'icon': 'coffee',
          'sortOrder': 321
        });
    await engine.syncLedgersFromServer();
    expect(await engine.pull(''), 1);
    expect(await engine.pushUserGlobalEntities(), 0);
    expect(await engine.backfillUntrackedEntities(ledgerId: ledger), 0);
    await engine.dispose();
    start();
    await engine.push('$ledger');
    expect(uploads(), isEmpty);
    final restored = await repo.getCategoryById(seeds.first.id);
    expect(restored!.name, '云端改名');
    expect(restored.icon, 'coffee');
    expect(restored.sortOrder, 321);
    expect(await db.select(db.categories).get(), hasLength(60));
  });

  test(
      'empty cloud receives the full library once, even across concurrent pushes',
      () async {
    final defaults = await seed(locale: const Locale('en'));
    await Future.wait(
        [engine.fullPush(ledgerId: ledger), engine.pushUserGlobalEntities()]);
    expect(uploads(), unorderedEquals(defaults.map((row) => row.syncId)));
    final snapshot = jsonDecode((await cloud.storage.download(path: 'book'))!);
    expect(snapshot['categories'], hasLength(defaults.length));
    await engine.dispose();
    start();
    expect(await engine.pushUserGlobalEntities(), 0);
  });

  test(
      'direct full upload to an existing account filters nested defaults in both paths',
      () async {
    final rows =
        await seed(hierarchical: true, locale: const Locale('zh', 'TW'));
    final child = rows.firstWhere((c) => c.level == 2);
    final parent = rows.firstWhere((c) => c.id == child.parentId);
    cloud.pushFakeLedger(ledgerId: 'older');
    await LocalRepository(db).addTransaction(
        ledgerId: ledger,
        type: 'expense',
        amount: 8,
        categoryId: child.id,
        happenedAt: DateTime(2026, 9));
    await engine.fullPush(ledgerId: ledger);
    expect(uploads(), [parent.syncId, child.syncId]);
    final snapshot = jsonDecode((await cloud.storage.download(path: 'book'))!);
    expect((snapshot['categories'] as List).map((c) => c['syncId']),
        [parent.syncId, child.syncId]);
    expect(snapshot['items'].single['categoryId'], child.syncId);
    expect(await db.select(db.categories).get(), rows);
  });

  test(
      'journalled edits, local personalization and later first use are preserved',
      () async {
    final rows = await seed();
    cloud.pushFakeChange(
        entityType: 'tag', entitySyncId: 'older', payload: {'name': 'older'});
    await engine.pull('');
    await LocalRepository(db).updateCategory(rows[0].id, name: '重新命名');
    await LocalRepository(db).updateCategory(rows[1].id, icon: 'wine');
    await (db.update(db.categories)..where((row) => row.id.equals(rows[2].id)))
        .write(const CategoriesCompanion(sortOrder: Value(86)));
    await repo.updateCategory(rows[3].id, name: rows[3].name);
    await engine.pushUserGlobalEntities();
    expect(uploads(), unorderedEquals(rows.take(4).map((row) => row.syncId)));
    cloud.pushedBatches.clear();
    await repo.addTransaction(
        ledgerId: ledger,
        type: 'expense',
        amount: 30,
        categoryId: rows[4].id,
        happenedAt: DateTime(2026, 9));
    await engine.push('$ledger');
    expect(uploads(), [rows[4].syncId]);
    expect(cloud.pushedBatches.last.single['entity_type'], 'transaction');
  });

  test(
      'a user-global-only account is not empty, and a failed probe does not create uploads',
      () async {
    await seed();
    cloud.pullErrorInjector = (_) => Exception('offline');
    await expectLater(engine.pushUserGlobalEntities(), throwsException);
    expect(await tracker.getUnpushedChanges(), isEmpty);
    cloud.pullErrorInjector = null;
    cloud.pushFakeChange(
        entityType: 'category',
        entitySyncId: 'mine',
        payload: {'name': 'mine'});
    expect(await engine.pushUserGlobalEntities(), 0);
    expect(await engine.appCursor.read(), 0);
    expect(uploads(), isEmpty);
  });

  test(
      'a personal snapshot updates a pristine seed but leaves local personalization alone',
      () async {
    final rows = await seed();
    await LocalRepository(db).updateCategory(rows[1].id, name: 'personal');
    cloud.pushFakeLedger(ledgerId: 'book');
    await cloud.storage.upload(
        path: 'book',
        data: jsonEncode({
          'ledgerSyncId': 'book',
          'count': 0,
          'items': [],
          'budgets': [],
          'categories': [
            for (final row in rows.take(2))
              {
                'syncId': row.syncId,
                'name': 'cloud-${row.id}',
                'kind': row.kind,
                'sortOrder': 42
              }
          ],
        }));
    await engine.hydrateLedgerFromServer('book');
    expect(
        (await repo.getCategoryById(rows[0].id))!.name, 'cloud-${rows[0].id}');
    expect((await repo.getCategoryById(rows[1].id))!.name, 'personal');
    await engine.pushUserGlobalEntities();
    expect(uploads(), [rows[1].syncId]);
  });

  test('an obsolete automatic batch does not mask an incoming cloud edit',
      () async {
    final rows = await seed();
    for (final row in rows) {
      await tracker.recordUserGlobalChange(
          entityType: 'category',
          entityId: row.id,
          entitySyncId: row.syncId!,
          action: 'upsert');
    }
    cloud.pushFakeChange(
        entityType: 'category',
        entitySyncId: rows.first.syncId!,
        payload: {'name': '云端已修改', 'kind': 'expense', 'sortOrder': 92});
    await engine.pull('');
    await engine.pushUserGlobalEntities();
    expect(uploads(), isEmpty);
    expect(await tracker.getUnpushedChanges(), isEmpty);
    expect((await repo.getCategoryById(rows.first.id))!.name, '云端已修改');
    expect(await db.select(db.categories).get(), hasLength(60));
  });

  test('receipt retention keeps the latest identity after cold restart',
      () async {
    final rows = await seed();
    await engine.pushUserGlobalEntities();
    await repo.updateCategory(rows[0].id, name: 'changed');
    await engine.pushUserGlobalEntities();
    expect(
        await tracker.cleanupPushedChanges(retention: const Duration(days: -1)),
        1);
    await engine.dispose();
    start();
    cloud.pushedBatches.clear();
    cloud.pushFakeLedger(ledgerId: 'book');
    expect(await engine.pushUserGlobalEntities(), 0);
    expect(uploads(), isEmpty);
  });

  test(
      'budget and split dependencies are registered without the rest of the library',
      () async {
    final rows = await seed();
    await engine.appCursor.commit(50);
    await db.into(db.budgets).insert(BudgetsCompanion.insert(
        ledgerId: ledger, amount: 100, categoryId: Value(rows[1].id)));
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
        ledgerId: ledger,
        type: 'expense',
        amount: 10,
        financialDetailsJson: Value(jsonEncode({
          'splits': [
            {'category_id': rows[2].syncId, 'amount': 10}
          ]
        }))));
    await engine.pushUserGlobalEntities();
    expect(uploads(), [rows[1].syncId, rows[2].syncId]);
  });

  test('a local bill cannot reset an existing cloud category before first pull',
      () async {
    final rows = await seed();
    cloud.pushFakeLedger(ledgerId: 'older');
    cloud.renamed.add(rows[0].syncId!);
    await repo.addTransaction(
        ledgerId: ledger,
        type: 'expense',
        amount: 4,
        categoryId: rows[0].id,
        happenedAt: DateTime(2026, 9));
    await engine.fullPush(ledgerId: ledger);
    expect(uploads(), isEmpty);
    final snapshot = jsonDecode((await cloud.storage.download(path: 'book'))!);
    expect(snapshot['categories'], isEmpty);
    expect(snapshot['items'].single['categoryId'], rows[0].syncId);
  });

  test('ledger order and disabled categories are preserved without bills',
      () async {
    final rows = await seed();
    await engine.appCursor.commit(50);
    await (db.update(db.ledgers)..where((row) => row.id.equals(ledger)))
        .write(LedgersCompanion(
            categoryPreferences: Value(jsonEncode({
      'disabled': [rows[0].syncId],
      'order': [rows[3].syncId, rows[1].syncId],
    }))));
    await engine.pushUserGlobalEntities();
    expect(uploads(),
        unorderedEquals([rows[0].syncId, rows[1].syncId, rows[3].syncId]));
  });
}
