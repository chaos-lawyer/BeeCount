import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:beecount/ai/core/ai_extraction_context.dart';
import 'package:beecount/ai/core/ai_extraction_engine.dart';
import 'package:beecount/ai/core/bill_info.dart';
import 'package:beecount/ai/providers/ai_provider_config.dart';
import 'package:beecount/ai/providers/ai_provider_factory.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/data/repositories/transaction_repository.dart';
import 'package:beecount/l10n/app_localizations_zh.dart';
import 'package:beecount/providers.dart'
    show databaseProvider, repositoryProvider;
import 'package:beecount/services/ai/ai_bookkeeper.dart';
import 'package:beecount/services/ai/task_center/auto_booking_notifications.dart';
import 'package:beecount/services/attachment_service.dart';
import 'package:beecount/services/ai/task_center/ai_task_background_bridge.dart';
import 'package:beecount/services/ai/task_center/ai_task_media_store.dart';
import 'package:beecount/services/ai/task_center/ai_task_models.dart';
import 'package:beecount/services/ai/task_center/ai_task_queue_service.dart';
import 'package:beecount/services/billing/bill_creation_service.dart';

class _TestAttachments implements AttachmentService {
  _TestAttachments(this.repository);
  final LocalRepository repository;
  bool fail = false;

  @override
  Future<TransactionAttachment?> saveAttachment({
    required int transactionId,
    required File sourceFile,
    required int index,
    bool urgent = false,
  }) async {
    if (fail || !await sourceFile.exists()) return null;
    final id = await repository.createAttachment(
        transactionId: transactionId,
        fileName: 'test-$index.png',
        sortOrder: index);
    return repository.getAttachmentById(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProgrammableEngine implements AiExtractionEngine {
  Future<List<BillInfo>> Function(File image)? onImage;
  Future<AudioExtractionResult> Function(File audio)? onAudio;
  Future<List<BillInfo>> Function(String text)? onText;

  @override
  Future<List<BillInfo>> extractFromImage(
    File image,
    AiExtractionContext ctx, {
    String billGuard = '',
  }) async =>
      onImage != null ? await onImage!(image) : const [];

  @override
  Future<AudioExtractionResult> extractFromAudio(
    File audio,
    AiExtractionContext ctx,
  ) async =>
      onAudio != null ? await onAudio!(audio) : const AudioExtractionResult();

  @override
  Future<List<BillInfo>> extractFromText(
    String text,
    AiExtractionContext ctx, {
    String billGuard = '',
  }) async =>
      onText != null ? await onText!(text) : const [];

  @override
  Future<String?> speechToText(File audio) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BeeDatabase db;
  late LocalRepository repo;
  late _ProgrammableEngine engine;
  late Directory tempRoot;
  late AiTaskMediaStore mediaStore;
  late AiTaskQueueService service;
  late int ledgerId;
  late _TestAttachments attachments;
  late DateTime clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    clock = DateTime(2026, 12, 14, 18, 0);
    tempRoot = await Directory.systemTemp.createTemp('beecount-ai-task-test-');
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    ledgerId = await repo.createLedger(name: '默认账本');
    await repo.createCategory(name: '餐饮', kind: 'expense');
    await repo.createCategory(name: '交通', kind: 'expense');
    await repo.createCategory(name: '其他', kind: 'expense');
    await repo.createAccount(ledgerId: ledgerId, name: '微信零钱');

    engine = _ProgrammableEngine();
    final bookkeeper = AiBookkeeper(
      repository: repo,
      engine: engine,
      persister: BillCreationService(repo),
    );
    mediaStore = AiTaskMediaStore(supportDirectory: () async => tempRoot);
    attachments = _TestAttachments(repo);
    service = AiTaskQueueService(
      attachmentService: attachments,
      db: db,
      repository: repo,
      bookkeeper: bookkeeper,
      mediaStore: mediaStore,
      backgroundBridge: AiTaskBackgroundBridge(enabled: false),
      l10nResolver: () => AppLocalizationsZh(),
      providerLabelResolver: (_) async => '本机 · Qwen3.5 2B',
      now: () => clock,
    );
  });

  tearDown(() async {
    service.dispose();
    await db.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Future<File> makeTempFile(String name, String content) async {
    final f = File('${tempRoot.path}/$name');
    await f.writeAsString(content);
    return f;
  }

  group('自动入账通知', () {
    const channel = AutoBookingNotifications.channel;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final messages = <Map<String, String>>[];
    setUp(() {
      messages.clear();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'show') {
          messages.add(Map<String, String>.from(call.arguments as Map));
        }
        return true;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Future<String> enqueue({bool silent = false, bool review = false}) =>
        service.enqueueText(
            text: '两笔',
            ledgerId: ledgerId,
            ledgerName: '默认账本',
            billingTypes: const ['ai'],
            reviewBeforeSave: review,
            notifyOnSuccess: !silent);

    test('前台等待时逐笔送达，直接撤销只移除对应交易，拒绝换单与重放', () async {
      engine.onText = (_) async => [
            BillInfo(
                amount: -17.25,
                type: BillType.expense,
                category: '餐饮',
                note: '午饭',
                time: clock),
            BillInfo(
                amount: -5.5,
                type: BillType.expense,
                category: '交通',
                note: '地铁',
                time: clock)
          ];
      final taskId = await enqueue();
      final task = (await service.waitForTask(taskId))!;
      expect(task.task.status, AiTaskStatus.autoBooked);
      expect(messages, hasLength(2));
      final first = messages.first, second = messages.last;
      expect(first['title'], contains('17.25'));
      expect(first['body'], contains('午饭'));
      expect(first['undoLabel'], '撤销入账');
      expect(first['draftId'], isNot(second['draftId']));
      expect(first['token'], isNotEmpty);
      expect(first['token'], isNot(second['token']));
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        repositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(c.dispose);
      String? opened;
      await AutoBookingNotifications.connect(c, onOpen: (id) => opened = id);
      addTearDown(() => channel.setMethodCallHandler(null));
      Future<bool> action(String method, Object data) async {
        final reply = Completer<bool>();
        await messenger.handlePlatformMessage(channel.name,
            channel.codec.encodeMethodCall(MethodCall(method, data)), (result) {
          reply.complete(channel.codec.decodeEnvelope(result!) as bool);
        });
        return reply.future;
      }

      expect(await action('open', taskId), isTrue);
      expect(opened, taskId);
      expect(await action('undo', {...first, 'draftId': second['draftId']}),
          isFalse);
      expect(await action('undo', first), isTrue);
      expect(await action('undo', first), isFalse);
      expect((await db.select(db.transactions).getSingle()).amount, 5.5);
      expect((await service.getTaskWithDrafts(taskId))!.task.status,
          AiTaskStatus.autoBooked);
      expect(await action('undo', second), isTrue);
      expect(await db.select(db.transactions).get(), isEmpty);
      expect((await service.getTaskWithDrafts(taskId))!.task.status,
          AiTaskStatus.cancelled);
    });

    for (final source in [
      AiTaskSourceType.screenshot,
      AiTaskSourceType.share,
      AiTaskSourceType.image,
      AiTaskSourceType.camera,
      AiTaskSourceType.voice,
    ]) {
      test('$source 自动入账只发一条可撤销通知，包含实际账户', () async {
        final bills = [
          BillInfo(
              amount: -18.6,
              type: BillType.expense,
              category: '餐饮',
              account: '微信零钱',
              note: '晚饭')
        ];
        engine.onImage = (_) async => bills;
        engine.onAudio = (_) async => AudioExtractionResult(bills: bills);
        final isAudio = AiTaskSourceType.isAudio(source);
        final taskId = isAudio
            ? await service.enqueueAudio(
                audioFile: await makeTempFile('voice.wav', 'RIFF'),
                ledgerId: ledgerId,
                ledgerName: '默认账本',
                billingTypes: const ['voice', 'ai'],
                reviewBeforeSave: false)
            : await service.enqueueImage(
                originalFile: await makeTempFile('dinner.jpg', 'fake-jpg'),
                sourceType: source,
                ledgerId: ledgerId,
                ledgerName: '默认账本',
                billingTypes: const ['image', 'ai'],
                reviewBeforeSave: false,
                autoAddAttachment: true,
                keepOriginal: true);
        final done = (await service.waitForTask(taskId))!;
        expect(done.task.status, AiTaskStatus.autoBooked);
        final msg = messages.single;
        expect(msg['title'], contains('18.60'));
        expect(msg['body'], contains('微信零钱'));
        expect(msg['taskId'], taskId);
        expect(msg['draftId'], done.drafts.single.id);
        expect(msg['token'], isNotEmpty);
        final tx = (await db.select(db.transactions).getSingle());
        expect(await repo.getAttachmentsByTransaction(tx.id),
            hasLength(isAudio ? 0 : 1));
      });
    }

    test('静默、待确认和人工确认不投递自动入账通知', () async {
      engine.onText = (_) async => [
            BillInfo(
                amount: -10,
                type: BillType.expense,
                category: '餐饮',
                time: clock)
          ];
      final first = await enqueue(silent: true);
      expect((await service.waitForTask(first))!.task.status,
          AiTaskStatus.autoBooked);
      final second = await enqueue();
      expect((await service.waitForTask(second))!.task.status,
          AiTaskStatus.pendingReview);
      expect(messages, isEmpty);
      await service.confirmTask(second);
      expect(messages, isEmpty);
    });

    test('系统拒绝通知不会触发重复写入', () async {
      var calls = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls++;
        throw PlatformException(code: 'denied');
      });
      engine.onText = (_) async =>
          [BillInfo(amount: -12, type: BillType.expense, time: clock)];
      final id = await enqueue();
      expect((await service.waitForTask(id))!.task.status,
          AiTaskStatus.autoBooked);
      expect(calls, 1);
      expect(await db.select(db.transactions).get(), hasLength(1));
    });
  });

  test('本地自然日使用相邻零点，接受 UTC 时间且兼容夏令时切换与跨年', () {
    for (final local in [
      DateTime(2026, 3, 8, 23, 59, 59),
      DateTime(2026, 11, 1, 0, 0, 1),
      DateTime(2026, 12, 31, 23, 59, 59),
    ]) {
      final day = localTransactionDay(local.toUtc());
      expect(day.start, DateTime(local.year, local.month, local.day));
      expect(
          day.endExclusive, DateTime(local.year, local.month, local.day + 1));
      expect(day.start.isUtc, isFalse);
    }
  });

  test('直记截图同日多笔先匹配商户，再选时间最近的一笔，混合批次及原图保留供核对', () async {
    final midnight = DateTime(2026, 12, 14);
    final late = DateTime(2026, 12, 14, 23, 59, 59);
    Future<int> existing(DateTime time, String note) => repo.addTransaction(
        ledgerId: ledgerId,
        type: 'expense',
        amount: 43.50,
        happenedAt: time,
        note: note);
    await existing(late, '其他商户');
    await existing(midnight, '茶 餐厅');
    final closest = await existing(DateTime(2026, 12, 14, 22), '茶餐厅');
    var calls = 0;
    engine.onImage = (file) async {
      calls++;
      expect(await file.readAsString(), 'compressed');
      return [
        BillInfo(
            amount: -43.50,
            type: BillType.expense,
            category: '餐饮',
            account: '微信零钱',
            time: late.toUtc(),
            note: '茶餐厅'),
        BillInfo(
            amount: -5,
            type: BillType.expense,
            category: '交通',
            account: '微信零钱',
            time: late,
            note: '地铁'),
      ];
    };
    final id = await service.enqueueImage(
        originalFile: await makeTempFile('source.jpg', 'original'),
        recognitionFile: await makeTempFile('recognition.jpg', 'compressed'),
        sourceType: AiTaskSourceType.screenshot,
        ledgerId: ledgerId,
        ledgerName: '默认账本',
        billingTypes: const ['image', 'ai'],
        reviewBeforeSave: false,
        autoAddAttachment: true,
        keepOriginal: true);
    final result = (await service.waitForTask(id))!;
    expect(result.task.status, AiTaskStatus.pendingReview);
    expect(result.pendingDrafts, hasLength(2));
    final match = result.pendingDrafts.first;
    expect(match.warnings, contains(AiDraftWarning.possibleDuplicate));
    expect((await service.candidateFor(match))?.booked?.id, closest);
    expect(result.pendingDrafts.last.warnings,
        isNot(contains(AiDraftWarning.possibleDuplicate)));
    expect(await db.select(db.transactions).get(), hasLength(3));
    expect(result.task.recognitionMediaPath, isNull);
    expect(await File(result.task.stagedMediaPath!).readAsString(), 'original');
    expect(await service.confirmTask(id), (confirmed: 1, skipped: 1));
    expect(await service.protectedMediaTaskIds(), contains(id));
    final newId = (await service.confirmDraft(match.id))!;
    expect((await repo.getTransactionById(newId))!.happenedAt, late);
    expect(await db.select(db.transactions).get(), hasLength(5));
    expect(await db.select(db.transactionAttachments).get(), hasLength(2));
    expect(await File(result.task.stagedMediaPath!).exists(), isFalse);
    expect(calls, 1);
  });

  test('语音直记跨日相差一秒仍入账，同日不同金额、方向、账本、币种、账户互不影响', () async {
    final day = DateTime(2027, 1, 1);
    final otherId = await repo.createAccount(ledgerId: ledgerId, name: '银行卡');
    final otherLedger = await repo.createLedger(name: '其他账本');
    Future<int> add(
            {DateTime? at,
            int? ledger,
            int? account,
            String? currency,
            String type = 'expense',
            double amount = 25}) =>
        repo.addTransaction(
            ledgerId: ledger ?? ledgerId,
            type: type,
            amount: amount,
            happenedAt: at ?? day,
            accountId: account,
            currencyCode: currency);
    await add(at: day.subtract(const Duration(seconds: 1)));
    await add(ledger: otherLedger);
    await add(type: 'income');
    await add(amount: 25.01);
    await add(currency: 'USD');
    await add(account: otherId);
    engine.onAudio =
        (_) async => AudioExtractionResult(recognizedText: '微信支付餐费25元', bills: [
              BillInfo(
                  amount: -25,
                  type: BillType.expense,
                  account: '微信零钱',
                  time: day.toUtc(),
                  category: '餐饮')
            ]);
    final id = await service.enqueueAudio(
        audioFile: await makeTempFile('new.wav', 'voice'),
        ledgerId: ledgerId,
        ledgerName: '默认账本',
        billingTypes: const ['voice', 'ai'],
        reviewBeforeSave: false);
    final done = (await service.waitForTask(id))!;
    expect(done.task.status, AiTaskStatus.autoBooked);
    final tx = (await repo
        .getTransactionById(done.drafts.single.confirmedTransactionId!))!;
    expect(tx.happenedAt, day);
    expect(tx.accountId, isNot(otherId));
    expect(await db.select(db.transactions).get(), hasLength(7));
  });

  test('多图直记首张正常入账，第二张同日相同消费可重试并保留独立原单', () async {
    var calls = 0;
    engine.onImage = (_) async {
      calls++;
      if (calls == 2) throw Exception('超时');
      return [
        BillInfo(
            amount: -31,
            type: BillType.expense,
            category: '餐饮',
            time: DateTime(2026, 12, 14, calls == 1 ? 1 : 22))
      ];
    };
    Future<String> queue(String name) async => service.enqueueImage(
        originalFile: await makeTempFile(name, name),
        sourceType: AiTaskSourceType.image,
        ledgerId: ledgerId,
        ledgerName: '默认账本',
        billingTypes: const ['image', 'ai'],
        reviewBeforeSave: false,
        autoAddAttachment: false,
        keepOriginal: true);
    final first = await queue('first.png');
    final next = await queue('next.png');
    expect((await service.waitForTask(first))!.task.status,
        AiTaskStatus.autoBooked);
    expect((await service.waitForTask(next))!.task.status, AiTaskStatus.failed);
    expect(await service.retryTask(next), isTrue);
    final retried = (await service.waitForTask(next))!;
    expect(retried.task.status, AiTaskStatus.pendingReview);
    expect(retried.pendingDrafts.single.warnings,
        contains(AiDraftWarning.possibleDuplicate));
    expect(await db.select(db.transactions).get(), hasLength(1));
    expect(
        await service.confirmDraft(retried.pendingDrafts.single.id), isNotNull);
    expect(await db.select(db.transactions).get(), hasLength(2));
    expect(calls, 3);
  });

  test('语音直记同日转账先核对两个账户，时间更近的不同转入卡不替代原单', () async {
    final source = (await repo.getAllAccounts()).single;
    final target = await repo.createAccount(ledgerId: ledgerId, name: '工资卡');
    final other = await repo.createAccount(ledgerId: ledgerId, name: '储蓄卡');
    Future<int> transfer(int? to, int hour) => repo.addTransaction(
        ledgerId: ledgerId,
        type: 'transfer',
        amount: 32,
        accountId: source.id,
        toAccountId: to,
        happenedAt: DateTime(2026, 12, 14, hour));
    final original = await transfer(target, 1);
    await transfer(other, 18);
    await transfer(null, 17);
    engine.onAudio = (_) async =>
        AudioExtractionResult(recognizedText: '微信零钱转工资卡32元', bills: [
          BillInfo(
              amount: 32,
              type: BillType.transfer,
              fromAccount: source.name,
              toAccount: '工资卡',
              time: clock)
        ]);
    final id = await service.enqueueAudio(
        audioFile: await makeTempFile('transfer.wav', 'voice'),
        ledgerId: ledgerId,
        ledgerName: '默认账本',
        billingTypes: const ['voice', 'ai'],
        reviewBeforeSave: false);
    final task = (await service.waitForTask(id))!;
    expect(task.task.status, AiTaskStatus.pendingReview);
    expect(task.task.rawText, '微信零钱转工资卡32元');
    final draft = task.pendingDrafts.single;
    expect(draft.toAccountId, target);
    expect((await service.candidateFor(draft))?.booked?.id, original);
    expect(await db.select(db.transactions).get(), hasLength(3));
  });

  test('文本直记同批早晚两笔进入待确认，次日零点同额不重复', () async {
    engine.onText = (_) async => [
          for (final at in [
            DateTime(2026, 12, 14),
            DateTime(2026, 12, 14, 23, 59, 59),
            DateTime(2026, 12, 15)
          ])
            BillInfo(
                amount: -25, type: BillType.expense, category: '餐饮', time: at),
        ];
    final id = await service.enqueueText(
        text: '三笔餐费各25元',
        ledgerId: ledgerId,
        ledgerName: '默认账本',
        billingTypes: const ['ai'],
        reviewBeforeSave: false);
    final pending = (await service.waitForTask(id))!.pendingDrafts;
    expect(pending, hasLength(3));
    expect((await service.candidateFor(pending[1]))?.pending?.id,
        pending.first.id);
    expect(await service.candidateFor(pending[2]), isNull);
    expect(await service.confirmTask(id), (confirmed: 2, skipped: 1));
    expect(await service.confirmTask(id, onlyDraftIds: {pending[1].id}),
        (confirmed: 1, skipped: 0));
    expect(await db.select(db.transactions).get(), hasLength(3));
  });

  test('默认 auto_book 模式：自动写入正式账本、生成历史并回收暂存图', () async {
    engine.onImage = (_) async => [
          BillInfo(
            amount: -36.80,
            type: BillType.expense,
            category: '餐饮',
            account: '微信零钱',
            time: DateTime(2026, 12, 14, 12, 18),
            note: '松林面馆',
          ),
        ];

    final src = await makeTempFile('receipt.jpg', 'fake-jpg');
    final taskId = await service.enqueueImage(
      originalFile: src,
      sourceType: AiTaskSourceType.image,
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['image', 'ai'],
      reviewBeforeSave: false,
      autoAddAttachment: false,
      keepOriginal: false,
    );

    final done = await service.waitForTask(taskId);
    expect(done, isNotNull);
    expect(done!.task.status, AiTaskStatus.autoBooked);
    expect(done.drafts.length, 1);
    expect(done.drafts.first.confirmedTransactionId, isNotNull);

    final txs = await db.select(db.transactions).get();
    expect(txs.length, 1);
    expect(txs.first.amount, closeTo(36.80, 0.001));
    expect(txs.first.note, '松林面馆');

    // 自动入账完成后暂存目录已清理
    final stagedDir = Directory('${tempRoot.path}/ai_tasks/$taskId');
    expect(await stagedDir.exists(), isFalse);
  });

  test('待确认模式：暂不写账本，生成风险标签，并发双击 confirmDraft 仅写入 1 笔', () async {
    // 先插入一笔同日同金额记录以触发疑似重复预警
    await repo.addTransaction(
      ledgerId: ledgerId,
      type: 'expense',
      amount: 38.50,
      happenedAt: DateTime(2026, 12, 14, 12, 15),
      note: '已有打车',
    );

    engine.onAudio = (_) async => AudioExtractionResult(
          recognizedText: '昨晚买了一件神秘冷门物品花了三十八块五',
          bills: [
            BillInfo(
              amount: -38.50,
              type: BillType.expense,
              category: '未知冷门分类',
              account: null,
              time: DateTime(2026, 12, 14, 22, 18),
              note: '神秘冷门物品',
            ),
          ],
        );

    final wav = await makeTempFile('voice.wav', 'RIFF');
    final taskId = await service.enqueueAudio(
      audioFile: wav,
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['voice', 'ai'],
      reviewBeforeSave: true,
    );

    final pending = await service.waitForTask(taskId);
    expect(pending, isNotNull);
    expect(pending!.task.status, AiTaskStatus.pendingReview);
    expect(pending.task.rawText, '昨晚买了一件神秘冷门物品花了三十八块五');
    expect(pending.pendingDrafts.length, 1);

    final draft = pending.pendingDrafts.first;
    expect(draft.warnings, contains(AiDraftWarning.fallbackCategory));
    expect(draft.warnings, contains(AiDraftWarning.missingAccount));
    expect(draft.warnings, contains(AiDraftWarning.possibleDuplicate));

    expect((await service.candidateFor(draft))?.booked?.note, '已有打车');
    expect(await service.confirmAllPending(), (confirmed: 0, skipped: 1));
    // 确认前交易表仍只有先前那 1 笔
    expect((await db.select(db.transactions).get()).length, 1);

    // 并发双击 confirmDraft：原子 CAS 保证只多写 1 笔
    final results = await Future.wait([
      service.confirmDraft(draft.id),
      service.confirmDraft(draft.id),
    ]);
    expect(results.whereType<int>().toSet().length, 1);
    expect((await db.select(db.transactions).get()).length, 2);

    final after = await service.getTaskWithDrafts(taskId);
    expect(after!.task.status, AiTaskStatus.confirmed);
  });

  test('同批候选只默认确认第一笔，忽略另一笔不影响已记流水', () async {
    engine.onImage = (_) async => [
          for (final minute in [40, 43])
            BillInfo(
              amount: -19.90,
              type: BillType.expense,
              category: '餐饮',
              time: DateTime(2026, 12, 14, 9, minute),
              note: '同一商户',
            ),
        ];
    final taskId = await service.enqueueImage(
      originalFile: await makeTempFile('duplicate.jpg', 'image'),
      sourceType: AiTaskSourceType.screenshot,
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['image', 'ai'],
      reviewBeforeSave: true,
      autoAddAttachment: false,
      keepOriginal: false,
    );
    final drafts = (await service.waitForTask(taskId))!.pendingDrafts;
    expect(drafts, hasLength(2));
    expect(drafts.first.warnings,
        isNot(contains(AiDraftWarning.possibleDuplicate)));
    expect(drafts.last.warnings, contains(AiDraftWarning.possibleDuplicate));
    expect((await service.candidateFor(drafts.last))?.pending?.id,
        drafts.first.id);
    expect(await service.confirmTask(taskId), (confirmed: 1, skipped: 1));
    final remaining =
        (await service.getTaskWithDrafts(taskId))!.pendingDrafts.single;
    expect((await service.candidateFor(remaining))?.booked?.note, '同一商户');
    await service.discardDraft(remaining.id);
    expect((await service.getTaskWithDrafts(taskId))!.pendingDrafts, isEmpty);
    expect(await db.select(db.transactions).get(), hasLength(1));
  });

  test('疑似重复仅补附件，失败保留草稿，重试不会重复记账或重复添票', () async {
    final time = DateTime(2026, 12, 14, 8, 30);
    final id = await repo.addTransaction(
        ledgerId: ledgerId,
        type: 'expense',
        amount: 43.50,
        happenedAt: time,
        note: '同一小票');
    engine.onImage = (_) async => [
          BillInfo(
              amount: -43.50,
              type: BillType.expense,
              category: '餐饮',
              time: time,
              note: '同一小票'),
        ];
    final taskId = await service.enqueueImage(
        originalFile: await makeTempFile('duplicate-single.png', 'img'),
        sourceType: AiTaskSourceType.screenshot,
        ledgerId: ledgerId,
        ledgerName: '默认账本',
        billingTypes: const ['image', 'ai'],
        reviewBeforeSave: true,
        autoAddAttachment: false,
        keepOriginal: false);
    final draft = (await service.waitForTask(taskId))!.pendingDrafts.single;
    final booked = (await service.candidateFor(draft))!.booked!;
    expect(booked.id, id);
    attachments.fail = true;
    expect(await service.attachDuplicate(draft, booked), isFalse);
    expect(
        (await service.getTaskWithDrafts(taskId))!.pendingDrafts, hasLength(1));
    attachments.fail = false;
    expect(await service.attachDuplicate(draft, booked), isTrue);
    expect(await service.attachDuplicate(draft, booked), isFalse);
    expect(await db.select(db.transactions).get(), hasLength(1));
    expect(await repo.getAttachmentsByTransaction(id), hasLength(1));
    expect(
        (await service.getTaskWithDrafts(taskId))!
            .drafts
            .single
            .confirmedTransactionId,
        id);
  });

  test('多笔待确认：部分确认 + 外部完整记账页保存回调 + 暂存目录回收', () async {
    engine.onImage = (_) async => [
          BillInfo(
            amount: -19.90,
            type: BillType.expense,
            category: '餐饮',
            account: '微信零钱',
            time: DateTime(2026, 12, 14, 9, 40),
            note: '瑞幸咖啡',
          ),
          BillInfo(
            amount: -4.99,
            type: BillType.expense,
            category: '餐饮',
            currency: 'USD',
            time: DateTime(2026, 12, 14, 9, 42),
            note: '外币订阅',
          ),
        ];

    final src = await makeTempFile('multi.jpg', 'img');
    final taskId = await service.enqueueImage(
      originalFile: src,
      sourceType: AiTaskSourceType.screenshot,
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['image', 'ai'],
      reviewBeforeSave: true,
      autoAddAttachment: false,
      keepOriginal: false,
    );

    final pending = await service.waitForTask(taskId);
    expect(pending!.pendingDrafts.length, 2);
    expect(pending.pendingDrafts[1].warnings,
        contains(AiDraftWarning.missingRate));

    // 只确认第 1 笔，第 2 笔保持 pending，媒体仍受保护
    final firstId = pending.pendingDrafts[0].id;
    final secondId = pending.pendingDrafts[1].id;
    final res = await service.confirmTask(taskId, onlyDraftIds: {firstId});
    expect(res.confirmed, 1);
    expect((await service.protectedMediaTaskIds()), contains(taskId));

    // 模拟通过完整记账页保存第 2 笔
    final txId = await repo.addTransaction(
      ledgerId: ledgerId,
      type: 'expense',
      amount: 4.99,
      happenedAt: DateTime(2026, 12, 14, 9, 42),
      note: '外币订阅（已改）',
    );
    await service.markDraftConfirmedExternally(
      taskId: taskId,
      draftId: secondId,
      transactionId: txId,
      categoryName: '餐饮',
      note: '外币订阅（已改）',
    );

    final finished = await service.getTaskWithDrafts(taskId);
    expect(finished!.task.status, AiTaskStatus.confirmed);
    expect((await service.protectedMediaTaskIds()), isNot(contains(taskId)));
    expect(
        await Directory('${tempRoot.path}/ai_tasks/$taskId').exists(), isFalse);
  });

  test('串行执行守卫：同时入队 2 项任务绝不并发推理', () async {
    var active = 0;
    var maxActive = 0;
    engine.onText = (text) async {
      active++;
      if (active > maxActive) maxActive = active;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      active--;
      return [
        BillInfo(
          amount: -12,
          type: BillType.expense,
          category: '餐饮',
          time: clock,
          note: text,
        ),
      ];
    };

    final id1 = await service.enqueueText(
      text: '早餐12',
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['ai'],
      reviewBeforeSave: true,
    );
    final id2 = await service.enqueueText(
      text: '午饭12',
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['ai'],
      reviewBeforeSave: true,
    );

    await Future.wait([service.waitForTask(id1), service.waitForTask(id2)]);
    expect(maxActive, 1);
  });

  test('失败重试 + 冷启动恢复中断 running 任务 + 7 天过期清理', () async {
    var attempts = 0;
    engine.onImage = (_) async {
      attempts++;
      if (attempts == 1) throw Exception('超时');
      return [
        BillInfo(
          amount: -20,
          type: BillType.expense,
          category: '餐饮',
          time: clock,
          note: '重试成功',
        ),
      ];
    };

    final img = await makeTempFile('retry.jpg', 'img');
    final taskId = await service.enqueueImage(
      originalFile: img,
      sourceType: AiTaskSourceType.camera,
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['camera', 'ai'],
      reviewBeforeSave: true,
      autoAddAttachment: false,
      keepOriginal: false,
    );

    final failed = await service.waitForTask(taskId);
    expect(failed!.task.status, AiTaskStatus.failed);
    expect(failed.task.errorMessage, contains('超时'));

    // 重试后成功
    final retried = await service.retryTask(taskId);
    expect(retried, isTrue);
    final ok = await service.waitForTask(taskId);
    expect(ok!.task.status, AiTaskStatus.pendingReview);

    // 模拟冷启动发现 1 条中断的 running 任务和 1 条 10 天前已完成任务
    final staleRunningId = 'stale-running';
    final expiredDoneId = 'expired-done';
    await db.into(db.aiRecognitionTasks).insert(
          AiRecognitionTasksCompanion.insert(
            id: staleRunningId,
            sourceType: AiTaskSourceType.shortcutText,
            status: AiTaskStatus.running,
            landingMode: AiTaskLandingMode.review,
            targetLedgerId: ledgerId,
            rawText: const Value('中断后自动续跑 15 元'),
          ),
        );
    await db.into(db.aiRecognitionTasks).insert(
          AiRecognitionTasksCompanion.insert(
            id: expiredDoneId,
            sourceType: AiTaskSourceType.shortcutText,
            status: AiTaskStatus.confirmed,
            landingMode: AiTaskLandingMode.review,
            targetLedgerId: ledgerId,
            updatedAt: Value(clock.subtract(const Duration(days: 10))),
          ),
        );

    engine.onText = (_) async => [
          BillInfo(
            amount: -15,
            type: BillType.expense,
            category: '餐饮',
            time: clock,
            note: '续跑成功',
          ),
        ];

    await service.recoverInterruptedOnStartup();
    final recovered = await service.waitForTask(staleRunningId);
    expect(recovered!.task.status, AiTaskStatus.pendingReview);
    expect(await service.getTaskWithDrafts(expiredDoneId), isNull);
  });

  test('自动入账转入后台，同日重复时通知待确认且不直接写入', () async {
    await repo.addTransaction(
        ledgerId: ledgerId,
        type: 'expense',
        amount: 25,
        happenedAt: DateTime(2026, 12, 14));
    final gate = Completer<void>();
    engine.onText = (_) async {
      await gate.future;
      return [
        BillInfo(
          amount: -25,
          type: BillType.expense,
          category: '餐饮',
          time: clock,
          note: '咖啡',
        ),
      ];
    };

    final toastReceived = Completer<AiTaskToastEvent>();
    final events = <AiTaskToastEvent>[];
    final sub = service.toastEvents.listen((event) {
      events.add(event);
      if (!toastReceived.isCompleted) toastReceived.complete(event);
    });
    addTearDown(sub.cancel);

    final id = await service.enqueueText(
      text: '咖啡25',
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['ai'],
      reviewBeforeSave: false,
    );
    final waiterFuture = service.waitForTask(id);
    // 模拟用户点「转入后台」
    service.detachWaiter(id);
    expect(await waiterFuture, isNull);

    gate.complete();
    final event =
        await toastReceived.future.timeout(const Duration(seconds: 5));

    expect(events.length, 1);
    expect(event.taskId, id);
    expect(event.status, AiTaskStatus.pendingReview);
    expect(event.savedOrPendingCount, 1);
    expect(await db.select(db.transactions).get(), hasLength(1));
  });

  test('语音转写成功后若文本提取抛出异常，标记为 failed 且保留原文与错误原因', () async {
    engine.onAudio = (_) async => throw AudioExtractionException(
          AIException('未配置文本对话服务商'),
          recognizedText: '中午吃饭花了10块钱。',
        );

    final wav = await makeTempFile('voice_fail.wav', 'RIFF');
    final taskId = await service.enqueueAudio(
      audioFile: wav,
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['voice', 'ai'],
      reviewBeforeSave: false,
    );

    final done = await service.waitForTask(taskId);
    expect(done, isNotNull);
    expect(done!.task.status, AiTaskStatus.failed);
    expect(done.task.rawText, '中午吃饭花了10块钱。');
    expect(done.task.errorMessage, '未配置文本对话服务商');
  });

  test('语音任务在语音与文本服务商不同时合并展示双阶段 providerLabel', () async {
    final dualService = AiTaskQueueService(
      db: db,
      repository: repo,
      bookkeeper: AiBookkeeper(
        repository: repo,
        engine: engine,
        persister: BillCreationService(repo),
      ),
      mediaStore: mediaStore,
      backgroundBridge: AiTaskBackgroundBridge(enabled: false),
      l10nResolver: () => AppLocalizationsZh(),
      providerLabelResolver: (cap) async => switch (cap) {
        AICapabilityType.speech => '本机 · SenseVoice Small',
        AICapabilityType.text => '本机 · Qwen3.5 2B',
        AICapabilityType.vision => '本机 · Qwen3.5 2B',
      },
      now: () => clock,
    );
    addTearDown(dualService.dispose);

    engine.onAudio = (_) async => AudioExtractionResult(
          recognizedText: '中午吃饭花了10块钱。',
          bills: [
            BillInfo(
              amount: -10,
              type: BillType.expense,
              category: '餐饮',
              time: clock,
              note: '午饭',
            ),
          ],
        );

    final wav = await makeTempFile('voice_dual.wav', 'RIFF');
    final taskId = await dualService.enqueueAudio(
      audioFile: wav,
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['voice', 'ai'],
      reviewBeforeSave: true,
    );

    final done = await dualService.waitForTask(taskId);
    expect(done, isNotNull);
    expect(done!.task.providerLabel, '本机 · SenseVoice Small + Qwen3.5 2B');
  });

  test('waitForTask(suppressForegroundToast: false) 保留前台 Toast 事件供分享/自动渠道使用',
      () async {
    engine.onText = (_) async => [
          BillInfo(
            amount: -18,
            type: BillType.expense,
            category: '餐饮',
            time: clock,
            note: '拉面',
          ),
        ];

    final toastReceived = Completer<AiTaskToastEvent>();
    final sub = service.toastEvents.listen((e) {
      if (!toastReceived.isCompleted) toastReceived.complete(e);
    });
    addTearDown(sub.cancel);

    final taskId = await service.enqueueText(
      text: '拉面18元',
      ledgerId: ledgerId,
      ledgerName: '默认账本',
      billingTypes: const ['ai'],
      reviewBeforeSave: true,
      sourceType: AiTaskSourceType.shortcutText,
    );
    final done = await service.waitForTask(
      taskId,
      suppressForegroundToast: false,
    );
    expect(done?.task.status, AiTaskStatus.pendingReview);
    final event =
        await toastReceived.future.timeout(const Duration(seconds: 5));
    expect(event.taskId, taskId);
    expect(event.status, AiTaskStatus.pendingReview);
  });
}
