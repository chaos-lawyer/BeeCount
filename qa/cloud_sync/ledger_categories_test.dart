import 'dart:io';

import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/category_node.dart';
import 'package:beecount/data/ledger_category_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixture_client.dart';

/// Run only against the isolated loopback Cloud created by cloud_sync_baseline.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  test('ledger category settings round trip through Web, WS and a fresh App',
      () async {
    final cloud = await FixtureCloud.create('categories');
    final a = await cloud.device();
    addTearDown(a.close);
    final book = await a.repo.createLedger(name: '旅行');
    final other = await a.repo.createLedger(name: '工作');
    final key = (await a.repo.getLedgerById(book))!.syncId!;
    final second = (await a.repo.getLedgerById(other))!.syncId!;
    final food = await a.repo.createCategory(
        name: '餐饮', kind: 'expense', syncId: 'food', sortOrder: 1);
    await a.repo.createSubCategory(
        parentId: food, name: '午餐', kind: 'expense', syncId: 'lunch');
    await a.repo.createCategory(
        name: '交通', kind: 'expense', syncId: 'travel', sortOrder: 2);
    await a.repo.createCategory(
        name: '购物', kind: 'expense', syncId: 'shop', sortOrder: 3);
    await a.repo.addTransaction(
        ledgerId: book,
        type: 'expense',
        amount: 22,
        categoryId: food,
        happenedAt: DateTime.now());
    const defaults = LedgerCategoryPreferences();
    const local = LedgerCategoryPreferences(
        disabled: ['food'], order: ['shop', 'travel', 'food']);
    await saveLedgerCategoryPreferences(a.repo, book, local);
    for (final id in [book, other]) {
      final result = await a.engine.sync(ledgerId: '$id');
      expect(result.error, isNull);
    }
    Future<dynamic> web(String id) => cloud.get('/api/v1/read/ledgers/$id');
    expect((await web(key))['category_preferences'], local.toJson());
    expect((await web(second))['category_preferences'], defaults.toJson());
    Future<List<String?>> choices(FixtureDevice device, int id) async {
      final rows = await CategoryHierarchy.forLedger(
          device.repo, await device.repo.getLedgerById(id));
      return rows
          .where((c) => c.kind == 'expense')
          .map((c) => c.syncId)
          .toList();
    }

    expect(await choices(a, book), ['shop', 'travel']);
    final connected = a.provider.realtimeEvents
        .firstWhere((event) => event.type == 'connected');
    a.engine.startListeningRealtime();
    await connected.timeout(const Duration(seconds: 15));
    final changed = a.provider.realtimeEvents.firstWhere(
        (event) => event.type == 'sync_change' && event.ledgerId == key);
    const remote = LedgerCategoryPreferences(
        disabled: ['lunch'], order: ['travel', 'shop', 'food']);
    await cloud.patch('/api/v1/write/ledgers/$key/meta', {
      'base_change_id': (await web(key))['source_change_id'],
      'category_preferences': remote.toJson(),
    });
    await changed.timeout(const Duration(seconds: 15));
    await a.repo
        .watchLedger(book)
        .firstWhere((l) => l?.categoryPreferences == remote.stored)
        .timeout(const Duration(seconds: 15));
    expect(await choices(a, book), ['travel', 'shop', 'food']);
    expect(await choices(a, other),
        containsAll(['food', 'lunch', 'travel', 'shop']));
    final b = await cloud.device();
    addTearDown(b.close);
    await b.engine.syncLedgersFromServer();
    final id = await b.ledger(key);
    await b.engine.downloadAndRestoreToCurrentLedger(ledgerId: id);
    expect(await choices(b, id), ['travel', 'shop', 'food']);
    expect((await b.db.select(b.db.transactions).get()).single.amount, 22);
    await saveLedgerCategoryPreferences(b.repo, id, defaults);
    expect((await b.engine.sync(ledgerId: '$id')).error, isNull);
    expect((await web(key))['category_preferences'], defaults.toJson());
    await a.engine.pull('');
    expect(await choices(a, book), contains('lunch'));
    expect(
        (await a.db.select(a.db.transactions).get()).single.categoryId, food);
    expect(await b.tracker.getUnpushedCount(), 0);
  });
}
