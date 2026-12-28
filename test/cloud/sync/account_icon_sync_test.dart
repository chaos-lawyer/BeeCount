import 'dart:convert';
import 'dart:io';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/entity_serializer.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/services/export/config_export_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_fakes/fake_beecount_cloud_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('从 v41 升级个人和共享账户，保留旧数据并继续自动匹配', () async {
    final dir = await Directory.systemTemp.createTemp('account-icons-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/test.db');
    final old = BeeDatabase.forTesting(NativeDatabase(file));
    final id =
        await LocalRepository(old).createAccount(ledgerId: 0, name: '测试账户');
    await old.into(old.sharedLedgerAccounts).insert(
        SharedLedgerAccountsCompanion.insert(
            ledgerSyncId: 'book',
            syncId: 'a',
            name: '共享账户',
            updatedAt: DateTime.now()));
    for (final table in ['accounts', 'shared_ledger_accounts']) {
      await old.customStatement('ALTER TABLE $table DROP COLUMN brand_icon');
    }
    await old.customStatement('PRAGMA user_version=41');
    await old.close();

    final db = BeeDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    final account = (await LocalRepository(db).getAccount(id))!;
    expect(account.name, '测试账户');
    expect(EntitySerializer.serializeAccount(account).containsKey('brandIcon'),
        isFalse);
    final shared = await db.select(db.sharedLedgerAccounts).getSingle();
    expect(shared.name, '共享账户');
    expect(shared.brandIcon, isNull);
  });

  group('账户图标同步', () {
    late BeeDatabase db;
    late LocalRepository repo;
    late FakeBeeCountCloudProvider provider;
    late SyncEngine engine;
    late int ledgerId;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = BeeDatabase.forTesting(NativeDatabase.memory());
      final tracker = ChangeTracker(db);
      repo = LocalRepository(db, changeTracker: tracker);
      provider = FakeBeeCountCloudProvider();
      engine = SyncEngine(
          db: db, provider: provider, changeTracker: tracker, repo: repo);
      ledgerId = await db.into(db.ledgers).insert(LedgersCompanion.insert(
          name: '测试账本', syncId: const Value('book-icons')));
    });
    tearDown(() async {
      await engine.dispose();
      await db.close();
    });

    test('增量、全量上传和备份保留自定义图标，用户恢复自动时显式清空', () async {
      final id = await repo.createAccount(
          ledgerId: ledgerId, name: '测试账户', syncId: 'a', brandIcon: 'gift');
      Future<Map> pushAccount() async {
        provider.pushedBatches.clear();
        await engine.pushUserGlobalEntities();
        return provider.pushedBatches.expand((batch) => batch).singleWhere(
            (change) => change['entity_sync_id'] == 'a')['payload'] as Map;
      }

      expect((await pushAccount())['brandIcon'], 'gift');
      await repo.updateAccount(id, brandIcon: 'emoji:🍜');
      expect((await pushAccount())['brandIcon'], 'emoji:🍜');
      await repo.updateAccount(id, name: '重命名', clearMetadataFields: true);
      final backup = AccountItem.fromDb((await repo.getAccount(id))!).toMap();
      expect(AccountItem.fromMap(backup).brandIcon, 'emoji:🍜');
      await engine.fullPush(ledgerId: ledgerId);
      final snapshot =
          jsonDecode((await provider.storage.download(path: 'book-icons'))!);
      expect((snapshot['accounts'] as List).single['brandIcon'], 'emoji:🍜');
      await repo.updateAccount(id, brandIcon: '');
      final reset = await pushAccount();
      expect(reset.containsKey('brandIcon'), isTrue);
      expect(reset['brandIcon'], isNull);
      await repo.updateAccount(id, note: '修改备注');
      expect((await pushAccount()).containsKey('brandIcon'), isFalse);
      await expectLater(
          repo.updateAccount(id, brandIcon: 'https://example.invalid/image'),
          throwsArgumentError);
    });

    test('拉取兼容旧客户端缺键、显式清空、两种键名和无效值', () async {
      Future<String?> pull(Map<String, dynamic> fields) async {
        provider.pushFakeChange(
            entityType: 'account',
            entitySyncId: 'abc',
            payload: {
              'name': '测试',
              'syncId': 'abc',
              'type': 'cash',
              'currency': 'CNY',
              ...fields
            });
        await engine.pull('');
        return (await repo.getAllAccounts()).single.brandIcon;
      }

      expect(await pull({'brandIcon': 'gift'}), 'gift');
      expect(await pull({}), 'gift');
      expect(await pull({'brandIcon': 'https://example.invalid/'}), 'gift');
      expect(await pull({'brand_icon': 'emoji:🍜'}), 'emoji:🍜');
      expect(await pull({'brandIcon': null}), isNull);
    });
  });
}
