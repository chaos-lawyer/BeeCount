import 'dart:convert';
import 'dart:io';

import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/services/ai/task_center/ai_task_models.dart';
import 'package:beecount/services/ai/task_center/auto_booking_undo.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final at = DateTime(2026, 12, 31, 12, 52);
  late BeeDatabase db;
  late LocalRepository repo;
  late ProviderContainer container;
  late int ledger;
  late Directory scratch;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    scratch = await Directory.systemTemp.createTemp('bee-undo-');
    messenger.setMockMethodCallHandler(paths, (_) async => scratch.path);
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    ledger = await repo.createLedger(name: '日常');
    container =
        ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    messenger.setMockMethodCallHandler(paths, null);
    await scratch.delete(recursive: true);
  });

  Future<int> record({int? tag}) => repo.addTransaction(
      ledgerId: ledger,
      type: 'expense',
      amount: 12.34,
      happenedAt: at,
      note: '餐费',
      tagIds: [if (tag != null) tag]);

  Future<File> attach(int id) async {
    final file = File('${scratch.path}/attachments/shared.jpg');
    await file.parent.create(recursive: true);
    await file.writeAsBytes([1, 2, 3]);
    await repo.createAttachment(
        transactionId: id,
        fileName: 'shared.jpg',
        originalName: 'receipt.jpg',
        fileSize: 3);
    return file;
  }

  Future<AiRecognitionDraft> draft(int id) => (db.select(db.aiRecognitionDrafts)
        ..where((r) => r.id.equals('draft-$id')))
      .getSingle();

  Future<void> history(List<int> ids,
      {String source = AiTaskSourceType.screenshot,
      Map<int, String>? snapshots}) async {
    final hashes = snapshots ??
        {
          for (final id in ids) id: (await AutoBookingUndo.snapshot(repo, id))!,
        };
    await db.into(db.aiRecognitionTasks).insert(
        AiRecognitionTasksCompanion.insert(
            id: 'task',
            sourceType: source,
            status: AiTaskStatus.autoBooked,
            landingMode: AiTaskLandingMode.autoBook,
            targetLedgerId: ledger,
            finishedAt: Value(at)));
    for (final id in ids) {
      final tx = (await repo.getTransactionById(id))!;
      await db.into(db.aiRecognitionDrafts).insert(
          AiRecognitionDraftsCompanion.insert(
              id: 'draft-$id',
              taskId: 'task',
              sortIndex: Value(ids.indexOf(id)),
              status: AiDraftStatus.autoBooked,
              type: tx.type,
              amount: tx.amount,
              currencyCode: Value(tx.currencyCode),
              happenedAt: tx.happenedAt,
              ledgerId: ledger,
              note: Value(tx.note),
              confirmedTransactionId: Value(id),
              rawBillJson:
                  Value(jsonEncode({'amount': -tx.amount, 'type': tx.type}))));
    }
    await AutoBookingUndo.seal(repo, 'task', snapshots: hashes);
  }

  Future<String> token(int id) async =>
      AutoBookingUndo.tokenFor(await draft(id))!;

  Future<int?> undo(int id, String receipt, {String taskId = 'task'}) =>
      AutoBookingUndo.undo(container,
          taskId: taskId, draftId: 'draft-$id', token: receipt);

  test('同一任务逐笔撤销，重复点击只能生效一次，保留其他账单、标签和共用附件', () async {
    final tag = await repo.createTag(name: '午饭');
    final first = await record(tag: tag),
        second = await record(tag: tag),
        untouched = await record();
    final file = await attach(first);
    await attach(second);
    await history([first, second]);
    final a = await token(first), b = await token(second);
    expect(a, matches(RegExp(r'^[a-f0-9]{64}$')));
    expect(a, isNot(b));
    expect(await undo(first, b), isNull);
    expect(await undo(first, a, taskId: 'other'), isNull);
    expect(await undo(first, 'invalid'), isNull);
    final actions = await Future.wait([undo(first, a), undo(first, a)]);
    expect(actions, unorderedEquals([ledger, null]));
    expect(await repo.getTransactionById(first), isNull);
    expect((await draft(first)).confirmedTransactionId, isNull);
    expect((await draft(first)).status, AiDraftStatus.discarded);
    expect(AutoBookingUndo.tokenFor(await draft(first)), isNull);
    expect((await db.select(db.aiRecognitionTasks).getSingle()).status,
        AiTaskStatus.autoBooked);
    expect((await db.select(db.transactionTags).getSingle()).transactionId,
        second);
    expect(
        (await db.select(db.transactionAttachments).getSingle()).transactionId,
        second);
    expect(await file.exists(), isTrue);
    expect(await undo(second, b), ledger);
    expect((await db.select(db.aiRecognitionTasks).getSingle()).status,
        AiTaskStatus.cancelled);
    expect(await db.select(db.transactionTags).get(), isEmpty);
    expect(await db.select(db.transactionAttachments).get(), isEmpty);
    expect(await file.exists(), isFalse);
    expect((await db.select(db.transactions).getSingle()).id, untouched);
    expect(await undo(second, b), isNull);
    expect(container.read(statsRefreshProvider), 2);
  });

  test('保存至通知之间内容已变、缺少快照及旧任务均不生成凭据', () async {
    final id = await record(), other = await record();
    final snapshot = (await AutoBookingUndo.snapshot(repo, id))!;
    await db.customStatement(
        "UPDATE transactions SET note = '改过' WHERE id = ?", [id]);
    await history([id, other], snapshots: {id: snapshot});
    expect(AutoBookingUndo.tokenFor(await draft(id)), isNull);
    expect(AutoBookingUndo.tokenFor(await draft(other)), isNull);
    expect(await undo(id, snapshot), isNull);
    expect(await db.select(db.transactions).get(), hasLength(2));
  });

  test('保存附件期间只接受本次自动添加的图片，账单或其他附件有变化则不允许撤销', () async {
    final first = await record(),
        edited = await record(),
        extra = await record();
    final ids = [first, edited, extra];
    final hashes = <int, String>{};
    for (final id in ids) {
      final before = (await AutoBookingUndo.snapshot(repo, id))!;
      expect(AutoBookingUndo.withAttachment(before, null), before);
      await attach(id);
      final file = (await repo.getAttachmentsByTransaction(id)).single;
      if (id == edited) {
        await db.customStatement(
            'UPDATE transactions SET amount=15 WHERE id=?', [id]);
      }
      if (id == extra) {
        await repo.createAttachment(
            transactionId: id, fileName: 'personal.jpg');
      }
      hashes[id] = AutoBookingUndo.withAttachment(before, file);
    }
    await history(ids, snapshots: hashes);
    expect(AutoBookingUndo.tokenFor(await draft(edited)), isNull);
    expect(AutoBookingUndo.tokenFor(await draft(extra)), isNull);
    expect(await undo(first, await token(first)), ledger);
    expect(await repo.getTransactionById(edited), isNotNull);
    expect(await repo.getAttachmentsByTransaction(extra), hasLength(2));
  });

  test('页面规则有独立撤销渠道，不能借用 AI 任务通知', () async {
    final id = await record();
    await history([id], source: AiTaskSourceType.pageRule);
    expect(AutoBookingUndo.tokenFor(await draft(id)), isNull);
  });

  test('启用应用锁后旧通知不可操作，历史任务和草稿必须都是自动记账且未被篡改', () async {
    final id = await record();
    await history([id], source: AiTaskSourceType.voice);
    final t = await token(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('app_lock_enabled', true);
    expect(await undo(id, t), isNull);
    await prefs.setBool('app_lock_enabled', false);
    await db
        .customStatement("UPDATE ai_recognition_tasks SET status='confirmed'");
    expect(await undo(id, t), isNull);
    await db.customStatement(
        "UPDATE ai_recognition_tasks SET status='auto_booked'");
    await db
        .customStatement("UPDATE ai_recognition_drafts SET status='confirmed'");
    expect(await undo(id, t), isNull);
    await db.customStatement(
        "UPDATE ai_recognition_drafts SET status='auto_booked', raw_bill_json=json_set(raw_bill_json, '\$.amount', 15)");
    expect(await undo(id, t), isNull);
    expect(await repo.getTransactionById(id), isNotNull);
  });

  test('拒绝编辑、复用数字 ID、跨账本、标签及附件变化，不能重新封装旧凭据', () async {
    final ids = [for (var i = 0; i < 8; i++) await record()];
    await attach(ids[4]);
    await history(ids);
    final tokens = [for (final id in ids) await token(id)];
    await db.customStatement(
        "UPDATE transactions SET note='改过' WHERE id=?", [ids[0]]);
    await db.customStatement(
        "UPDATE transactions SET sync_id='new' WHERE id=?", [ids[1]]);
    await db.customStatement(
        'UPDATE transactions SET ledger_id=ledger_id+1 WHERE id=?', [ids[2]]);
    await db.customStatement(
        'INSERT INTO transaction_tags(transaction_id,tag_id) VALUES(?,1)',
        [ids[3]]);
    await db.customStatement(
        "UPDATE transaction_attachments SET file_name='changed.jpg' WHERE transaction_id=?",
        [ids[4]]);
    await db.customStatement(
        "INSERT INTO transaction_tag_overrides(transaction_sync_id,tag_sync_id,created_at) SELECT sync_id,'tag',1 FROM transactions WHERE id=?",
        [ids[5]]);
    await db.customStatement(
        'UPDATE transactions SET amount=amount+1 WHERE id=?', [ids[6]]);
    await db.customStatement(
        'UPDATE transactions SET exclude_from_stats=1 WHERE id=?', [ids[7]]);
    await AutoBookingUndo.seal(repo, 'task',
        snapshots: {ids[7]: (await AutoBookingUndo.snapshot(repo, ids[7]))!});
    for (var i = 0; i < ids.length; i++) {
      expect(await token(ids[i]), tokens[i]);
      expect(await undo(ids[i], tokens[i]), isNull, reason: 'case $i');
      expect(await repo.getTransactionById(ids[i]), isNotNull);
    }
  });

  test('账本被替换或同步标识对应多笔账单时拒绝撤销', () async {
    final first = await record(), second = await record();
    await history([first]);
    final t = await token(first);
    final original = (await repo.getLedgerById(ledger))!;
    await db.customStatement(
        "UPDATE ledgers SET sync_id='replacement' WHERE id=?", [ledger]);
    expect(await undo(first, t), isNull);
    await db.customStatement(
        "UPDATE ledgers SET sync_id=? WHERE id=?", [original.syncId, ledger]);
    await db.customStatement(
        'UPDATE transactions SET sync_id=(SELECT sync_id FROM transactions WHERE id=?) WHERE id=?',
        [first, second]);
    expect(await undo(first, t), isNull);
    expect(await db.select(db.transactions).get(), hasLength(2));
  });

  test('后续关联退款时，原支出和退款都保留', () async {
    final id = await record();
    await history([id]);
    final tx = (await repo.getTransactionById(id))!;
    await repo.addTransaction(
        ledgerId: ledger,
        type: 'income',
        amount: 1.23,
        happenedAt: at.add(const Duration(days: 2)),
        financialDetailsJson: FinancialDetails(
                settlementKind: 'refund', originalTransactionId: tx.syncId)
            .toStorage());
    expect(await undo(id, await token(id)), isNull);
    expect(await db.select(db.transactions).get(), hasLength(2));
    expect((await draft(id)).status, AiDraftStatus.autoBooked);
  });

  test('删除失败时回滚草稿、任务、附件和交易，允许重试', () async {
    final id = await record();
    final file = await attach(id);
    await history([id]);
    final t = await token(id);
    await db.customStatement(
        "CREATE TRIGGER reject_delete BEFORE DELETE ON transactions BEGIN SELECT RAISE(ABORT, 'refused'); END");
    expect(await undo(id, t), isNull);
    expect((await db.select(db.aiRecognitionTasks).getSingle()).status,
        AiTaskStatus.autoBooked);
    expect(await token(id), t);
    expect(await repo.getTransactionById(id), isNotNull);
    expect(await repo.getAttachmentsByTransaction(id), hasLength(1));
    expect(await file.exists(), isTrue);
    await db.customStatement('DROP TRIGGER reject_delete');
    expect(await undo(id, t), ledger);
    expect(await file.exists(), isFalse);
  });

  test('冷启动离线撤销只允许同一用户，上传元数据和本人署名回填不阻断删除入队', () async {
    final prefs = await SharedPreferences.getInstance();
    final config = CloudServiceConfig(
        type: CloudBackendType.beecountCloud,
        name: 'test',
        beecountCloudBaseUrl: 'https://example.invalid',
        beecountCloudApiPrefix: '/api/v1');
    await prefs.setString('cloud_active_type', 'beecount_cloud');
    await prefs.setString(
        'cloud_beecount_cloud_cfg', jsonEncode(config.toJson()));
    final auth = BeeCountCloudAuthService(
        baseUrl: 'https://example.invalid', apiPrefix: '/api/v1');
    final key = auth.sessionStorageKey;
    auth.dispose();
    await prefs.setString(key, jsonEncode({'userId': 'userA'}));
    await db.customStatement(
        "UPDATE ledgers SET is_shared=1, my_role='editor', owner_user_id='owner' WHERE id=?",
        [ledger]);
    final id = await record(tag: await repo.createTag(name: '标签'));
    final tx = (await repo.getTransactionById(id))!;
    await attach(id);
    await db.customStatement(
        "INSERT INTO transaction_tag_overrides(transaction_sync_id,tag_sync_id,created_at) VALUES(?,'shared-tag',1)",
        [tx.syncId]);
    await history([id], source: AiTaskSourceType.shortcutText);
    final t = await token(id);
    await prefs.setString(key, jsonEncode({'userId': 'userB'}));
    expect(await undo(id, t), isNull);
    expect(await db.select(db.localChanges).get(), isEmpty);
    await prefs.setString(key, jsonEncode({'userId': 'userA'}));
    await db.customStatement(
        "UPDATE ledgers SET my_role='viewer' WHERE id=?", [ledger]);
    expect(await undo(id, t), isNull);
    await db.customStatement(
        "UPDATE ledgers SET my_role='editor' WHERE id=?", [ledger]);
    await repo.markTxAuthor(txId: id, userId: 'userB', isCreate: false);
    expect(await undo(id, t), isNull);
    await repo.markTxAuthor(txId: id, userId: 'userA', isCreate: true);
    await db.customStatement(
        "UPDATE transaction_attachments SET cloud_file_id='id', cloud_sha256='upload-hash'");
    await db.customStatement('UPDATE transaction_tags SET id=id+100');
    expect(await undo(id, t), ledger);
    expect(await db.select(db.transactionTagOverrides).get(), isEmpty);
    final change = await db.select(db.localChanges).getSingle();
    expect(change.entityType, 'transaction');
    expect(change.entitySyncId, tx.syncId);
    expect(change.action, 'delete');
    expect(change.pushedAt, isNull);
  });
}
