import 'dart:convert';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/base_repository.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late ChangeTracker tracker;
  late BaseRepository repo;
  late Ledger first, second;
  late int tag;
  final date = DateTime(2026, 12, 1);

  Future<Ledger> createLedger(String name) async {
    final id = await repo.createLedger(name: name);
    return (await repo.getLedgerById(id))!;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    tracker = ChangeTracker(db);
    repo = LocalRepository(db, changeTracker: tracker);
    first = await createLedger('first');
    second = await createLedger('second');
    tag = await repo.createTag(name: 'global');
  });
  tearDown(() => db.close());

  Future<int> populate(Ledger ledger) async {
    final id = ledger.id;
    final rule = await repo.addRecurringTransaction(
        ledgerId: id,
        type: 'expense',
        amount: 10,
        frequency: 'daily',
        interval: 1,
        startDate: date);
    final tx = await repo.addTransaction(
        ledgerId: id,
        type: 'expense',
        amount: 10,
        happenedAt: date,
        syncId: 'tx-$id',
        recurringId: rule);
    await repo.updateTransactionTags(transactionId: tx, tagIds: [tag]);
    await repo.createAttachment(transactionId: tx, fileName: 'shared.jpg');
    await db.into(db.transactionTagOverrides).insert(
        TransactionTagOverridesCompanion.insert(
            transactionSyncId: 'tx-$id',
            tagSyncId: 'owner-tag',
            createdAt: date));
    await db.into(db.sharedLedgerTags).insert(SharedLedgerTagsCompanion.insert(
        ledgerSyncId: ledger.syncId!,
        syncId: 'owner-tag',
        name: 'shared',
        updatedAt: date));
    await repo.createBudget(ledgerId: id, type: 'total', amount: 100);
    await repo.updateLedgerName(id: id, name: 'edited-$id');
    return tx;
  }

  test('本机移除仅清目标账本的数据和待传项，不生成任何云端写操作', () async {
    final removed = await populate(first);
    final kept = await populate(second);
    await repo.createAccount(ledgerId: first.id, name: 'global account');
    await db.customStatement(
        'UPDATE recurring_transactions SET cloud_handoff_key = ? WHERE ledger_id = ?',
        ['pending-rule', first.id]);
    final pending = await tracker.getUnpushedChangesForLedger(first.id);
    expect(pending.map((c) => c.entityType),
        containsAll(['budget', 'transaction', 'ledger']));
    await tracker.markPushed([pending.first.id]);
    final retained = (await db.select(db.localChanges).get())
        .where((c) => c.ledgerId != first.id || c.pushedAt != null)
        .toList();
    await db.customStatement('''
      CREATE TRIGGER forbid_sync_writes BEFORE INSERT ON local_changes
      BEGIN SELECT RAISE(ABORT, 'unexpected sync write'); END
    ''');

    await repo.removeLedgerFromDevice(first.id);
    await repo.removeLedgerFromDevice(first.id);
    await repo.removeLedgerFromDevice(0);

    expect(await db.select(db.localChanges).get(), retained);
    expect(await tracker.getUnpushedChangesForLedger(first.id), isEmpty);
    expect((await repo.getAllLedgers()).single.id, second.id);
    expect(await repo.getTransactionById(removed), isNull);
    expect((await db.select(db.transactions).get()).single.id, kept);
    expect((await db.select(db.budgets).get()).single.ledgerId, second.id);
    expect((await db.select(db.recurringTransactions).get()).single.ledgerId,
        second.id);
    expect(
        (await db.select(db.transactionTags).get()).single.transactionId, kept);
    expect(
        (await db.select(db.transactionTagOverrides).get())
            .single
            .transactionSyncId,
        'tx-${second.id}');
    expect((await db.select(db.sharedLedgerTags).get()).single.ledgerSyncId,
        second.syncId);
    expect(await repo.getAttachmentsByTransaction(removed), isEmpty);
    expect(await repo.countAttachmentsByFileName('shared.jpg'), 1);
    expect((await db.select(db.accounts).get()).single.name, 'global account');
    expect(await repo.getTagById(tag), isNotNull);
  });

  test('无追踪器时也清理已有的待传操作，仅清涉及目标账本的跨账本移动', () async {
    await populate(first);
    final third = await createLedger('third');
    Future<void> enqueue(String operation, Ledger source, Ledger target) async {
      await db
          .into(db.pendingTransactionMoves)
          .insert(PendingTransactionMovesCompanion.insert(
              operationId: operation,
              scope: 'device',
              payload: jsonEncode({
                'sourceId': source.id,
                'source': source.syncId,
                'targetId': target.id,
                'target': target.syncId,
              })));
    }

    await enqueue('from', first, second);
    await enqueue('to', second, first);
    await enqueue('keep', second, third);
    await enqueue('other-account', third.copyWith(id: first.id), second);

    await LocalRepository(db).removeLedgerFromDevice(first.id);

    expect(await tracker.getUnpushedChangesForLedger(first.id), isEmpty);
    expect(await db.select(db.budgets).get(), isEmpty);
    expect(
        (await db.select(db.pendingTransactionMoves).get())
            .map((m) => m.operationId),
        unorderedEquals(['keep', 'other-account']));
  });

  test('删除中断时原子保留账本、关联和待传项', () async {
    final tx = await populate(first);
    final before = await tracker.getUnpushedChanges();
    await db.customStatement('''
      CREATE TRIGGER fail_removal BEFORE DELETE ON ledgers
      BEGIN SELECT RAISE(ABORT, 'rollback'); END
    ''');
    await expectLater(
        repo.removeLedgerFromDevice(first.id), throwsA(isA<Exception>()));
    expect(await repo.getLedgerById(first.id), isNotNull);
    expect(await repo.getTransactionById(tx), isNotNull);
    expect(await repo.getAttachmentsByTransaction(tx), hasLength(1));
    expect(await db.select(db.budgets).get(), hasLength(1));
    expect(await db.select(db.recurringTransactions).get(), hasLength(1));
    expect(await tracker.getUnpushedChanges(), before);
  });

  test('旧库中的重复同步 ID 仍有本地引用时保留共享镜像及标签', () async {
    await populate(first);
    await db.customStatement('UPDATE ledgers SET sync_id = ? WHERE id = ?',
        [first.syncId, second.id]);
    await repo.addTransaction(
        ledgerId: second.id,
        type: 'expense',
        amount: 10,
        happenedAt: date,
        syncId: 'tx-${first.id}');

    await repo.removeLedgerFromDevice(first.id);

    expect((await db.select(db.transactions).get()).single.ledgerId, second.id);
    expect(await db.select(db.sharedLedgerTags).get(), hasLength(1));
    expect(await db.select(db.transactionTagOverrides).get(), hasLength(1));

    await repo.removeLedgerFromDevice(second.id);
    expect(await db.select(db.sharedLedgerTags).get(), isEmpty);
    expect(await db.select(db.transactionTagOverrides).get(), isEmpty);
  });

  test('完整删除仍登记账单、预算和账本删除，过期的本机移除不撤销删除指令', () async {
    await populate(first);
    await tracker.markPushed(
        (await tracker.getUnpushedChanges()).map((c) => c.id).toList());
    await repo.deleteLedger(first.id);
    await repo.removeLedgerFromDevice(first.id);
    final changes = await tracker.getUnpushedChanges();
    expect(changes.map((c) => c.entityType),
        ['transaction', 'budget', 'ledger_snapshot']);
    expect(changes.every((c) => c.action == 'delete' && c.ledgerId == first.id),
        isTrue);
    expect(changes.last.entitySyncId, first.syncId);
    expect(await db.select(db.budgets).get(), isEmpty);
    expect(await db.select(db.transactionAttachments).get(), isEmpty);
  });
}
