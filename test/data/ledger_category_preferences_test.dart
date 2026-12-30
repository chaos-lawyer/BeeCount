import 'dart:convert';
import 'dart:io';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/category_node.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/ledger_category_preferences.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/utils/shared_ledger_picker_filter.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/sync/_fakes/fake_beecount_cloud_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late int book;
  const original =
      LedgerCategoryPreferences(disabled: ['food'], order: ['work', 'travel']);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db, changeTracker: ChangeTracker(db));
    book = await repo.createLedger(name: '旅行');
  });
  tearDown(() async => db.close());

  test(
      'version 43 opens with the global library and retains overrides on restart',
      () async {
    final dir = await Directory.systemTemp.createTemp('category-migration-');
    try {
      final file = File('${dir.path}/test.db');
      var disk = BeeDatabase.forTesting(NativeDatabase(file));
      final local = LocalRepository(disk);
      final id = await local.createLedger(name: '旧账本');
      await local.createCategory(name: '交通', kind: 'expense', syncId: 'travel');
      await disk.customStatement(
          'ALTER TABLE ledgers DROP COLUMN category_preferences');
      await disk.customStatement('PRAGMA user_version = 43');
      await disk.close();
      disk = BeeDatabase.forTesting(NativeDatabase(file));
      final upgraded = LocalRepository(disk);
      final ledger = (await upgraded.getLedgerById(id))!;
      expect(ledger.categoryPreferences, isNull);
      expect((await CategoryHierarchy.forLedger(upgraded, ledger)).single.name,
          '交通');
      await saveLedgerCategoryPreferences(upgraded, id, original);
      await disk.close();
      disk = BeeDatabase.forTesting(NativeDatabase(file));
      final restored = await disk.select(disk.ledgers).getSingle();
      expect(restored.categoryPreferences, original.stored);
      expect(restored.name, '旧账本');
      await disk.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test(
      'disabled parent, child ordering, legacy IDs, history and new categories',
      () async {
    final parent = await repo.createCategory(
        name: '餐饮', kind: 'expense', syncId: 'food', sortOrder: 0);
    await repo.createSubCategory(
        parentId: parent,
        name: '午餐',
        kind: 'expense',
        syncId: 'lunch',
        sortOrder: 0);
    await repo.createSubCategory(
        parentId: parent,
        name: '早餐',
        kind: 'expense',
        syncId: 'breakfast',
        sortOrder: 1);
    await repo.createCategory(
        name: '交通', kind: 'expense', syncId: 'travel', sortOrder: 1);
    await repo.createCategory(
        name: '办公', kind: 'expense', syncId: 'work', sortOrder: 2);
    await saveLedgerCategoryPreferences(repo, book, original);
    await db
        .into(db.categories)
        .insert(CategoriesCompanion.insert(name: '新分类', kind: 'expense'));
    await ensureCategorySyncIds(repo);
    final all = await repo.getAllCategories();
    expect(all.every((c) => c.syncId?.isNotEmpty == true), isTrue);
    final scope = await db.loadLedgerPickerContext(book);
    final choices = await db.filterCategoriesForLedger(all, scope,
        forRecording: true, topLevelOnly: false);
    expect(choices.map((c) => c.name), ['办公', '交通', '新分类']);
    expect(await db.filterCategoriesForLedger(all, scope, topLevelOnly: false),
        all);
    const children = LedgerCategoryPreferences(order: ['breakfast', 'lunch']);
    expect(
        CategoryHierarchy.getSubCategoriesOf(children.apply(all), parent)
            .map((c) => c.syncId),
        ['breakfast', 'lunch']);
    expect(
        CategoryHierarchy.getSubCategoriesOf(all, parent).map((c) => c.syncId),
        ['lunch', 'breakfast']);
    expect(await repo.getAllCategories(), all);
  });

  test(
      'shared editors use owner mirror IDs, not personal categories, and cannot save',
      () async {
    final shared = await db.into(db.ledgers).insert(LedgersCompanion.insert(
        name: '共享',
        myRole: const Value('editor'),
        isShared: const Value(true),
        syncId: const Value('shared'),
        categoryPreferences: Value(original.stored)));
    for (final key in ['travel', 'food', 'lunch', 'work']) {
      await db.into(db.sharedLedgerCategories).insert(
          SharedLedgerCategoriesCompanion.insert(
              ledgerSyncId: 'shared',
              syncId: key,
              name: key,
              kind: 'expense',
              level: Value(key == 'lunch' ? 2 : 1),
              parentSyncId: Value(key == 'lunch' ? 'food' : null),
              updatedAt: DateTime.utc(2026)));
    }
    await repo.createCategory(name: '个人', kind: 'expense', syncId: 'personal');
    final scope = await db.loadLedgerPickerContext(shared);
    final rows = await db.filterCategoriesForLedger(
        await repo.getAllCategories(), scope,
        forRecording: true, topLevelOnly: false);
    expect(rows.map((c) => c.syncId), ['work', 'travel']);
    expect(rows.every((c) => c.id < 0), isTrue);
    expect(
        (await CategoryHierarchy.forLedger(
                repo, await repo.getLedgerById(shared)))
            .map((c) => c.syncId),
        ['work', 'travel']);
    await expectLater(
        saveLedgerCategoryPreferences(
            repo, shared, const LedgerCategoryPreferences()),
        throwsStateError);
  });

  test(
      'local ledger field and outbox are atomic, remote edits preserve pending preferences',
      () async {
    final tracker = repo.changeTracker!;
    final provider = FakeBeeCountCloudProvider();
    final key = (await repo.getLedgerById(book))!.syncId!;
    final engine = SyncEngine(
        db: db, repo: repo, changeTracker: tracker, provider: provider);
    addTearDown(engine.dispose);
    await db.customStatement(
        "CREATE TRIGGER fail BEFORE INSERT ON local_changes BEGIN SELECT RAISE(ABORT,'fail'); END");
    await expectLater(
        saveLedgerCategoryPreferences(repo, book, original), throwsA(anything));
    expect((await repo.getLedgerById(book))!.categoryPreferences, isNull);
    await db.customStatement('DROP TRIGGER fail');
    await saveLedgerCategoryPreferences(repo, book, original);
    await saveLedgerCategoryPreferences(repo, book, original);
    final change = (await tracker.getUnpushedChangesForLedger(book)).single;
    expect(jsonDecode(change.payloadJson!),
        {'categoryPreferences': original.toJson()});
    Future<void> receive(Map<String, dynamic> payload) async {
      provider.pushFakeChange(
          ledgerId: key,
          entitySyncId: key,
          entityType: 'ledger',
          payload: payload);
      await engine.pull('');
    }

    await receive({'ledgerName': 'Web', 'categoryPreferences': {}});
    final edited = (await repo.getLedgerById(book))!;
    expect(edited.name, 'Web');
    expect(edited.categoryPreferences, original.stored);
    await tracker.markPushed([change.id]);
    await receive({'monthStartDay': 7});
    expect(
        (await repo.getLedgerById(book))!.categoryPreferences, original.stored);
    await receive({'categoryPreferences': {}});
    expect((await repo.getLedgerById(book))!.categoryPreferences, isNull);
  });
}
