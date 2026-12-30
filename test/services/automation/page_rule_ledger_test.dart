import 'dart:convert';

import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/services/ai/task_center/ai_task_models.dart';
import 'package:beecount/services/ai/task_center/ai_task_providers.dart';
import 'package:beecount/services/automation/page_rule_ledger.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late ProviderContainer container;
  late PageRuleLedger service;
  late LocalRepository repo;
  late Map<String, dynamic> rule;
  late int ledgerId, accountId, categoryId;
  final clock = DateTime(2026, 12, 29, 16, 25);
  final stamp = clock.millisecondsSinceEpoch;

  Future<void> bind() async {
    final options = await service.handle({'op': 'options'});
    final ledger = (options['ledgers'] as List).single as Map;
    final account = (ledger['accounts'] as List).first as Map;
    final category = (ledger['categories'] as List).first as Map;
    rule = {
      'id': 'sample',
      'app': 'wechat',
      'page': 'success',
      'name': '微信日常',
      'enabled': true,
      'verified': true,
      'owner': options['owner'],
      'ledgerId': ledgerId,
      'ledgerKey': ledger['key'],
      'currency': 'CNY',
      'accountId': accountId,
      'accountKey': account['key'],
      'channel': '微信钱包',
      'categoryId': categoryId,
      'categoryKey': category['key'],
    };
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    ledgerId = await repo.createLedger(name: '日常');
    accountId = await repo.createAccount(ledgerId: ledgerId, name: '零钱');
    categoryId = await repo.createCategory(name: '餐饮', kind: 'expense');
    container =
        ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    service = PageRuleLedger(container, clock: () => clock);
    await bind();
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Map<String, dynamic> bill([Map<String, dynamic> extra = const {}]) => {
        'op': 'bill',
        'app': 'wechat',
        'page': 'success',
        'rule': rule,
        'ruleId': 'sample',
        'occurredAt': stamp - 3000,
        'capturedAt': stamp,
        'merchant': '合成面馆',
        'amountCents': 2730,
        'channel': '微信钱包',
        'mode': 'auto',
        'safe': true,
        'orderHash': 'a' * 64,
        'reason': '',
        ...extra,
      };

  Future<List<Transaction>> booked() => db.select(db.transactions).get();
  Future<Map<String, dynamic>> action(String op, Map result,
          [Map<String, dynamic>? edits]) =>
      service.handle({
        'op': op,
        'taskId': result['taskId'],
        if (edits != null) 'edits': edits,
      });

  test('同一笔成功页、详情页和并发触发只写一次，撤销保留去重历史', () async {
    final answers =
        await Future.wait([service.handle(bill()), service.handle(bill())]);
    expect(answers.map((m) => m['status']),
        unorderedEquals(['booked', 'duplicate']));
    final first = answers.singleWhere((m) => m['status'] == 'booked');
    final tx = (await booked()).single;
    expect(tx.amount, 27.30);
    expect(tx.accountId, accountId);
    expect(tx.categoryId, categoryId);
    expect(tx.note, '合成面馆');
    expect(tx.happenedAt.millisecondsSinceEpoch, stamp - 3000);
    final drafts = await db.select(db.aiRecognitionDrafts).get();
    expect(drafts.single.status, AiDraftStatus.autoBooked);
    expect(drafts.single.rawBillJson, isNot(contains('a' * 64)));
    final detail = bill({
      'page': 'detail',
      'rule': {...rule, 'page': 'detail'}
    });
    expect((await service.handle(detail))['status'], 'duplicate');
    expect((await service.handle(bill({'amountCents': 888})))['reason'],
        'conflict');
    expect((await action('undo', first))['status'], 'undone');
    expect((await action('undo', first))['status'], 'skipped');
    expect((await service.handle(detail))['status'], 'duplicate');
    expect(await booked(), isEmpty);
  });

  test('通知确认只能一次，划走后历史、编辑锁和取消仍有效', () async {
    final answer = await service.handle(bill({'mode': 'notify'}));
    expect(answer['status'], 'pending');
    expect(answer['canConfirm'], true);
    expect((await service.handle({'op': 'history'}))['items'], hasLength(1));
    expect((await action('beginEdit', answer))['status'], 'editing');
    expect((await action('confirm', answer))['status'], 'skipped');
    expect((await action('ignore', answer))['status'], 'skipped');
    await action('endEdit', answer);
    final results = await Future.wait(
        [action('confirm', answer), action('confirm', answer)]);
    expect(results.map((v) => v['status']),
        unorderedEquals(['booked', 'skipped']));
    expect((await action('undo', answer))['status'], 'skipped');
    expect(await booked(), hasLength(1));
  });

  test('弹窗只能编辑本账本可用账户、支出分类和备注', () async {
    final other = await repo.createAccount(ledgerId: ledgerId, name: '储蓄卡');
    final category = await repo.createCategory(name: '交通', kind: 'expense');
    final answer = await service.handle(bill({'mode': 'popup'}));
    expect(answer['choices']['accounts'], hasLength(2));
    expect(answer['choices']['categories'], hasLength(2));
    final edits = {
      'accountId': other,
      'categoryId': category,
      'note': '地铁乘车',
      'amountCents': 99
    };
    expect(
        (await action(
            'confirm', answer, {...edits, 'categoryId': 999}))['reason'],
        'mapping');
    expect((await action('confirm', answer, edits))['status'], 'booked');
    final tx = (await booked()).single;
    expect(tx.note, '地铁乘车');
    expect(tx.amount, 27.30);
    expect(tx.accountId, other);
    expect(tx.categoryId, category);
  });

  test('弹窗打开后账户变化，拒绝陈旧选择', () async {
    final other = await repo.createAccount(ledgerId: ledgerId, name: '银行卡');
    final answer = await service.handle(bill({'mode': 'popup'}));
    await (db.update(db.accounts)..where((a) => a.id.equals(other)))
        .write(const AccountsCompanion(hidden: Value(true)));
    expect(
        (await action('confirm', answer,
            {'accountId': other, 'categoryId': categoryId}))['reason'],
        'changed');
    expect(await booked(), isEmpty);
  });

  test('静默待确认支持忽略且不会反复弹出', () async {
    final answer = await service.handle(bill({'mode': 'silent'}));
    expect(answer['status'], 'pending');
    expect((await action('ignore', answer))['status'], 'ignored');
    expect((await service.handle(bill()))['status'], 'duplicate');
    expect((await action('confirm', answer))['status'], 'skipped');
    expect(await booked(), isEmpty);
  });

  test('旧账单、异常金额、作用域和账本标识错误均不新建', () async {
    for (final extra in [
      {'occurredAt': stamp - 3600000},
      {'occurredAt': stamp + 86400000},
      {'amountCents': 0},
      {
        'rule': {...rule, 'owner': 'another-user'}
      },
      {
        'rule': {...rule, 'ledgerKey': 'another-ledger'}
      },
      {
        'rule': {...rule, 'currency': 'EUR'}
      },
    ]) {
      expect((await service.handle(bill(extra)))['status'], 'skipped');
    }
    expect(await db.select(db.aiRecognitionTasks).get(), isEmpty);
    expect(await booked(), isEmpty);
  });

  test('时间、支付方式、分类和账户任一不可靠时禁止自动与批量入账', () async {
    var n = 0;
    for (final extra in [
      {'occurredAt': 0},
      {'channel': '信用卡'},
      {
        'rule': {...rule, 'accountKey': 'other'}
      },
      {
        'rule': {...rule, 'categoryKey': 'other'}
      },
      {'safe': false, 'reason': 'changed'},
    ]) {
      n++;
      final ans = await service.handle(
          bill({...extra, 'amountCents': 2700 + n, 'orderHash': '$n' * 64}));
      expect(ans['status'], 'pending');
      expect(ans['canConfirm'], false);
      expect((await action('confirm', ans))['status'], 'pending');
    }
    final queue = container.read(aiTaskQueueServiceProvider);
    final count = await queue.confirmAllPending();
    expect(count.confirmed, 0);
    expect(count.skipped, 5);
    expect(await booked(), isEmpty);
  });

  test('未验证规则、详情页、缺失可靠单号只生成候选，弱证据允许人工确认', () async {
    final detail = await service.handle(bill({
      'page': 'detail',
      'rule': {...rule, 'page': 'detail'}
    }));
    expect(detail['status'], 'pending');
    final trial = await service.handle(bill({
      'rule': {...rule, 'verified': false},
      'orderHash': 'b' * 64,
      'amountCents': 777
    }));
    expect(trial['status'], 'pending');
    final weak = await service.handle(bill({
      'orderHash': '',
      'reason': 'missingOrder',
      'safe': false,
      'amountCents': 765
    }));
    expect(weak['status'], 'pending');
    expect(weak['canConfirm'], true);
    expect((await action('confirm', weak))['status'], 'booked');
    expect(await booked(), hasLength(1));
  });

  test('全局先核对优先于自动，任务中心可直接确认', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SmartBillingPrefKeys.reviewBeforeSave, true);
    final answer = await service.handle(bill());
    expect(answer['status'], 'pending');
    final queue = container.read(aiTaskQueueServiceProvider);
    final id = await queue.confirmDraft(answer['taskId']);
    expect(id, (await booked()).single.id);
    expect((await action('get', answer))['status'], 'booked');
  });

  test('页规按本地自然日对比，跨午夜相距一秒不命中，当天相距近 24 小时仍需核对', () async {
    final midnight = DateTime(2027, 1, 1);
    await repo.addTransaction(
        ledgerId: ledgerId,
        type: 'expense',
        amount: 27.30,
        happenedAt: midnight.subtract(const Duration(seconds: 1)));
    Future<Map<String, dynamic>> trigger(DateTime time, String order) {
      service = PageRuleLedger(container, clock: () => time);
      return service.handle(bill({
        'orderHash': order * 64,
        'capturedAt': time.millisecondsSinceEpoch,
        'occurredAt': time.millisecondsSinceEpoch,
      }));
    }

    final first = await trigger(midnight, 'a');
    expect(first['status'], 'booked');
    final second = await trigger(DateTime(2027, 1, 1, 23, 59, 59), 'b');
    expect(second['reason'], 'duplicate');
    expect(second['canConfirm'], isFalse);
    expect(await booked(), hasLength(2));
    expect((await action('reviewed', second))['status'], 'booked');
    expect((await booked()).last.happenedAt, DateTime(2027, 1, 1, 23, 59, 59));
  });

  test('页规同日多笔待核对时优先时间接近的，跨天待确认不参与', () async {
    Future<String> pending(DateTime time, String order, bool possible) async {
      service = PageRuleLedger(container, clock: () => time);
      final result = await service.handle(bill({
        'orderHash': order * 64,
        'mode': 'silent',
        'capturedAt': time.millisecondsSinceEpoch,
        'occurredAt': time.millisecondsSinceEpoch,
      }));
      expect(result['status'], 'pending');
      expect(result['reason'] == 'duplicate', possible);
      return result['taskId'] as String;
    }

    await pending(DateTime(2026, 12, 28, 23, 59, 59), 'a', false);
    await pending(DateTime(2026, 12, 29), 'b', false);
    final closest = await pending(DateTime(2026, 12, 29, 15), 'c', true);
    final latest = await pending(DateTime(2026, 12, 29, 20), 'd', true);
    final current = (await db.select(db.aiRecognitionDrafts).get())
        .singleWhere((d) => d.taskId == latest);
    expect((await PageRuleLedger.candidateFor(db, current))?.pending?.taskId,
        closest);
    expect(await booked(), isEmpty);
  });

  test('已记账或待确认同额异单只提示比对，不吞掉也不自动写入', () async {
    final first = await service.handle(bill({'mode': 'silent'}));
    final second = await service.handle(bill({'orderHash': 'b' * 64}));
    expect(second['reason'], 'duplicate');
    expect(second['taskId'], isNot(first['taskId']));
    expect((await action('confirm', first))['reason'], 'duplicate');
    expect(await booked(), isEmpty);
    expect((await action('reviewed', first))['status'], 'booked');
    final third = await service.handle(bill({'orderHash': 'c' * 64}));
    expect(third['reason'], 'duplicate');
    expect(await booked(), hasLength(1));
  });

  test('已编辑交易拒绝撤销，清理历史后仍能防止重复入账', () async {
    final answer = await service.handle(bill());
    await db
        .update(db.transactions)
        .write(const TransactionsCompanion(note: Value('已人工修改')));
    expect((await action('undo', answer))['reason'], 'changed');
    await db.delete(db.aiRecognitionDrafts).go();
    await db.delete(db.aiRecognitionTasks).go();
    expect((await service.handle(bill()))['status'], 'duplicate');
    expect(await booked(), hasLength(1));
  });

  test('冷启动取得本地用户和 outbox，切换用户后不可改动原用户记录', () async {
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
    await bind();
    final answer = await service.handle(bill());
    expect(answer['status'], 'booked');
    expect((await booked()).single.createdByUserId, 'userA');
    expect(await db.select(db.localChanges).get(), isNotEmpty);
    await prefs.setString(key, jsonEncode({'userId': 'userB'}));
    expect((await action('undo', answer))['status'], 'skipped');
    expect((await service.handle({'op': 'history'}))['items'], isEmpty);
    expect(await booked(), hasLength(1));
  });
}
