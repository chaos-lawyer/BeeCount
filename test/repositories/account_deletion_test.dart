import 'dart:convert';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/account_deletion.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late int home, work, source, wallet, card;
  const remove = AccountDeletionDecision.delete();
  AccountDeletionDecision move(int id) => AccountDeletionDecision.move(id);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db, changeTracker: ChangeTracker(db));
    home = await repo.createLedger(name: '生活');
    work = await repo.createLedger(name: '出差');
    source = await repo.createAccount(
        ledgerId: home, name: '旧卡', syncId: 'old', initialBalance: 200);
    wallet =
        await repo.createAccount(ledgerId: home, name: '钱包', syncId: 'wallet');
    card =
        await repo.createAccount(ledgerId: work, name: '工资卡', syncId: 'card');
  });
  tearDown(() => db.close());

  Future<int> add(String id,
          {String type = 'expense',
          int? ledger,
          int? from,
          int? to,
          int day = 1,
          FinancialDetails? details}) =>
      repo.addTransaction(
          ledgerId: ledger ?? home,
          type: type,
          amount: 12,
          currencyCode: 'CNY',
          nativeAmount: 12,
          accountId: from ?? source,
          toAccountId: to,
          happenedAt: DateTime(2026, 10, day),
          note: '原备注',
          excludeFromStats: true,
          syncId: id,
          financialDetailsJson: details?.toStorage());

  Future<void> attach(int tx, String syncId) async {
    await db.into(db.transactionAttachments).insert(
        TransactionAttachmentsCompanion.insert(
            transactionId: tx, fileName: 'shared.png'));
    await db
        .into(db.transactionTags)
        .insert(TransactionTagsCompanion.insert(transactionId: tx, tagId: 9));
    await db.into(db.transactionTagOverrides).insert(
        TransactionTagOverridesCompanion.insert(
            transactionSyncId: syncId,
            tagSyncId: 'tag',
            createdAt: DateTime.now()));
  }

  test('跨账本混合处理收支和转账双向，完整保留移动记录并逐账本写入变更队列', () async {
    final a = await add('spend', details: const FinancialDetails(discount: 2));
    final b = await add('remove', type: 'income', day: 2);
    final c =
        await add('out', ledger: work, type: 'transfer', to: wallet, day: 3);
    final d = await add('in',
        ledger: work, type: 'transfer', from: card, to: source, day: 4);
    final unrelated = await add('unrelated', from: wallet);
    await attach(a, 'spend');
    await attach(b, 'remove');
    final original = (await repo.getTransactionById(a))!;
    await db.delete(db.localChanges).go();
    final preview = await repo.previewAccountDeletion(source);
    expect(preview.transactions.map((e) => e.id), [d, c, b, a]);
    final files = await repo.deleteReviewedAccount(preview, {
      a: move(wallet),
      b: remove,
      c: move(card),
      d: move(wallet),
    });

    expect(files, {'shared.png'});
    expect(await repo.getAccount(source), isNull);
    expect(await repo.getTransactionById(a),
        original.copyWith(accountId: Value(wallet)));
    expect(await repo.getTransactionById(b), isNull);
    expect((await repo.getTransactionById(unrelated))!.accountId, wallet);
    final outgoing = (await repo.getTransactionById(c))!;
    final incoming = (await repo.getTransactionById(d))!;
    expect((outgoing.accountId, outgoing.toAccountId), (card, wallet));
    expect((incoming.accountId, incoming.toAccountId), (card, wallet));
    expect(
        (await db.select(db.transactionAttachments).getSingle()).transactionId,
        a);
    expect((await db.select(db.transactionTags).getSingle()).transactionId, a);
    expect(
        (await db.select(db.transactionTagOverrides).getSingle())
            .transactionSyncId,
        'spend');
    final changes = await db.select(db.localChanges).get();
    expect(changes, hasLength(5));
    expect(changes.every((c) => c.operationId != null && c.writeMicros != null),
        isTrue);
    final byKey = {for (final row in changes) row.entitySyncId: row};
    expect(byKey['old']!.ledgerId, 0);
    expect(byKey['old']!.action, 'delete');
    expect(byKey['remove']!.ledgerId, home);
    expect(byKey['remove']!.action, 'delete');
    expect(byKey['in']!.ledgerId, work);
    expect(byKey['out']!.ledgerId, work);
    expect(jsonDecode(byKey['spend']!.payloadJson!),
        {'accountId': 'wallet', 'accountName': '钱包'});
    expect(jsonDecode(byKey['in']!.payloadJson!),
        {'toAccountId': 'wallet', 'toAccountName': '钱包'});
    expect(jsonDecode(byKey['out']!.payloadJson!), {
      'accountId': 'card',
      'accountName': '工资卡',
      'fromAccountId': 'card',
      'fromAccountName': '工资卡'
    });
  });

  test('拒绝缺选、多选、自己、异币、隐藏、无效目标及转账同账户', () async {
    final tx = await add('tx', type: 'transfer', from: card, to: source);
    final hidden = await repo.createAccount(ledgerId: home, name: '隐藏');
    await repo.setAccountHidden(hidden, true);
    final usd =
        await repo.createAccount(ledgerId: home, name: '外币', currency: 'USD');
    final snapshot = await repo.previewAccountDeletion(source);
    await expectLater(repo.deleteAccount(source), throwsStateError);
    for (final choices in <Map<int, AccountDeletionDecision>>[
      {},
      {tx: move(wallet), 99: remove},
      for (final id in [source, hidden, usd, card, 999]) {tx: move(id)},
    ]) {
      await expectLater(repo.deleteReviewedAccount(snapshot, choices),
          throwsA(AccountDeletionIssue.incomplete));
    }
    expect(await repo.getAccount(source), isNotNull);
    expect((await repo.getTransactionById(tx))!.toAccountId, source);
  });

  test('账本本位币不同，两个美元账户之间移动时保留历史折算值', () async {
    final oldUsd =
        await repo.createAccount(ledgerId: home, name: '美元卡', currency: 'USD');
    final newUsd =
        await repo.createAccount(ledgerId: work, name: '美元现金', currency: 'USD');
    final tx = await repo.addTransaction(
        ledgerId: home,
        accountId: oldUsd,
        amount: 12.75,
        currencyCode: 'USD',
        nativeAmount: 91.35,
        type: 'expense',
        happenedAt: DateTime(2026, 10, 12));
    final snapshot = await repo.previewAccountDeletion(oldUsd);
    expect(
        snapshot.canMove(
            snapshot.transactions.single, snapshot.accounts[wallet]!),
        isFalse);
    await repo.deleteReviewedAccount(snapshot, {tx: move(newUsd)});
    final result = (await repo.getTransactionById(tx))!;
    expect((
      result.accountId,
      result.amount,
      result.currencyCode,
      result.nativeAmount
    ), (
      newUsd,
      12.75,
      'USD',
      91.35
    ));
  });

  test('确认前新增交易、修改原交易或目标账户时整批拒绝', () async {
    final blank = await repo.previewAccountDeletion(source);
    final tx = await add('tx');
    await expectLater(repo.deleteReviewedAccount(blank, {}),
        throwsA(AccountDeletionIssue.stale));
    final snapshot = await repo.previewAccountDeletion(source);
    await (db.update(db.transactions)..where((t) => t.id.equals(tx)))
        .write(const TransactionsCompanion(note: Value('新备注')));
    await expectLater(repo.deleteReviewedAccount(snapshot, {tx: remove}),
        throwsA(AccountDeletionIssue.stale));
    final edited = await repo.previewAccountDeletion(source);
    await repo.setAccountHidden(wallet, true);
    await expectLater(repo.deleteReviewedAccount(edited, {tx: move(wallet)}),
        throwsA(AccountDeletionIssue.stale));
    expect((await repo.getTransactionById(tx))!.note, '新备注');
    expect(await repo.getAccount(source), isNotNull);
  });

  test('有其他账户的退款时只能移动原单，不能隐式删除关联退款', () async {
    final original = await add('base');
    final refund = await add('refund',
        type: 'income',
        from: wallet,
        details: const FinancialDetails(
            settlementKind: 'refund', originalTransactionId: 'base'));
    final snapshot = await repo.previewAccountDeletion(source);
    expect(snapshot.payments[original], {refund});
    await expectLater(repo.deleteReviewedAccount(snapshot, {original: remove}),
        throwsA(AccountDeletionIssue.linkedPayment));
    await repo.deleteReviewedAccount(snapshot, {original: move(card)});
    expect((await repo.getTransactionById(original))!.accountId, card);
    expect((await repo.getTransactionById(refund))!.accountId, wallet);
  });

  test('报销与原单同时删除时，先登记到账行，不能删除原单而保留到账行', () async {
    final original = await add('base',
        day: 2, details: const FinancialDetails(reimbursable: true));
    final receipt = await add('receipt',
        type: 'income',
        details: const FinancialDetails(
            settlementKind: 'reimbursement_receipt',
            originalTransactionId: 'base'));
    await db.delete(db.localChanges).go();
    final snapshot = await repo.previewAccountDeletion(source);
    await expectLater(
        repo.deleteReviewedAccount(
            snapshot, {original: remove, receipt: move(wallet)}),
        throwsA(AccountDeletionIssue.linkedPayment));
    await repo
        .deleteReviewedAccount(snapshot, {original: remove, receipt: remove});
    expect((await db.select(db.localChanges).get()).map((c) => c.entitySyncId),
        ['receipt', 'base', 'old']);
  });

  test('借款还款固定债务端，移走本金前要先撤销还款', () async {
    final original = await add('loan',
        type: 'transfer',
        to: wallet,
        details: const FinancialDetails(debtKind: 'borrow'));
    final repayment = await add('repay',
        type: 'transfer',
        from: wallet,
        to: source,
        details:
            const FinancialDetails(debtKind: 'repay', debtOriginId: 'loan'));
    final snapshot = await repo.previewAccountDeletion(source);
    expect(snapshot.payments[original], {repayment});
    expect(
        snapshot.canMove((await repo.getTransactionById(repayment))!,
            snapshot.accounts[card]!),
        isFalse);
    await repo.deleteReviewedAccount(
        snapshot, {original: move(card), repayment: remove});
    expect((await repo.getTransactionById(original))!.accountId, card);
    expect(await repo.getTransactionById(repayment), isNull);
  });

  test('共享账本他人账户关联不允许越权改动', () async {
    final tx = await add('tx', ledger: work);
    final snapshot = await repo.previewAccountDeletion(source);
    await (db.update(db.ledgers)..where((t) => t.id.equals(work))).write(
        const LedgersCompanion(myRole: Value('editor'), isShared: Value(true)));
    await expectLater(repo.deleteReviewedAccount(snapshot, {tx: remove}),
        throwsA(AccountDeletionIssue.readOnly));
    expect(await repo.getTransactionById(tx), isNotNull);
    expect(await repo.getAccount(source), isNotNull);
  });

  test('账户删除入队失败时回滚移动、删除、关联标签及附件和周期模板', () async {
    final tx = await add('tx');
    final gone = await add('gone');
    await attach(gone, 'gone');
    await repo.addRecurringTransaction(
        ledgerId: home,
        type: 'transfer',
        amount: 2,
        accountId: card,
        toAccountId: source,
        frequency: 'monthly',
        interval: 1,
        startDate: DateTime(2026, 1, 1));
    final snapshot = await repo.previewAccountDeletion(source);
    final decisions = {tx: move(wallet), gone: remove};
    await db.delete(db.localChanges).go();
    await db.customStatement(
        "CREATE TRIGGER fail_delete BEFORE INSERT ON local_changes WHEN NEW.entity_type = 'account' "
        "BEGIN SELECT RAISE(ABORT, 'account rejected'); END");
    await expectLater(
        repo.deleteReviewedAccount(snapshot, decisions), throwsA(anything));
    expect((await repo.getTransactionById(tx))!.accountId, source);
    expect(await repo.getTransactionById(gone), isNotNull);
    expect(await repo.getAccount(source), isNotNull);
    expect(await db.select(db.localChanges).get(), isEmpty);
    expect(await db.select(db.transactionAttachments).get(), hasLength(1));
    expect(await db.select(db.transactionTags).get(), hasLength(1));
    expect((await db.select(db.recurringTransactions).getSingle()).enabled,
        isTrue);
    await db.customStatement('DROP TRIGGER fail_delete');
    await repo.deleteReviewedAccount(snapshot, decisions);
    final template = await db.select(db.recurringTransactions).getSingle();
    expect(template.toAccountId, isNull);
    expect(template.accountId, card);
    expect(template.enabled, isFalse);
  });
}
