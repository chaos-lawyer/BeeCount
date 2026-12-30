import 'dart:async';

import 'package:beecount/data/db.dart';
import 'package:beecount/providers/default_ledger_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Ledger _book(int id, String? syncId) => Ledger(
      id: id,
      name: '同名账本',
      currency: 'CNY',
      type: 'personal',
      createdAt: DateTime(2026),
      syncId: syncId,
      myRole: 'owner',
      memberCount: 1,
      isShared: false,
      monthStartDay: 1,
    );

Map<String, dynamic> _remote(int version, String? value) => {
      'default_ledger_id_version': version,
      'default_ledger_id': value,
    };

Future<ProviderContainer> _open(DefaultLedgerSession? session) async {
  final c = ProviderContainer(overrides: [
    defaultLedgerSessionProvider.overrideWithValue(session),
  ]);
  addTearDown(c.dispose);
  await c.read(defaultLedgerProvider.future);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('按外部标识匹配同名账本，编号可不同；不可用时回退上次、首个或空', () {
    final books = [_book(7, 'home'), _book(4, 'trip')];
    expect(startupLedgerId(books, defaultLedgerKey(7, 'trip'), 7), 4);
    expect(startupLedgerId(books, 'missing', 4), 4);
    expect(startupLedgerId(books, 'missing', 3), 7);
    expect(startupLedgerId([], 'missing', 3), isNull);
  });

  test('本机设置不绑定登录用户，云端用户之间也不共享', () async {
    final local = await _open(null);
    await local
        .read(defaultLedgerProvider.notifier)
        .save('home', expectedProfile: null);
    final a = await _open((key: 'a', patch: (id) async => _remote(2, id)));
    expect(a.read(defaultLedgerProvider).requireValue, isNull);
    await a.read(defaultLedgerProvider.notifier).receive(_remote(1, 'trip'));
    final b = await _open((key: 'b', patch: (id) async => _remote(2, id)));
    expect(b.read(defaultLedgerProvider).requireValue, isNull);
    await expectLater(
        b
            .read(defaultLedgerProvider.notifier)
            .save('trip', expectedProfile: 'a'),
        throwsStateError);
    expect(
        (await _open(null)).read(defaultLedgerProvider).requireValue, 'home');
  });

  for (final choice in ['trip', null]) {
    test('离线修改 $choice 跨重启保留，旧服未确认时继续保留，再连后补传', () async {
      final offline = await _open(
          (key: 'a', patch: (id) async => throw StateError('offline')));
      final editor = offline.read(defaultLedgerProvider.notifier);
      await editor.receive(_remote(1, 'home'));
      await editor.save(choice, expectedProfile: 'a');
      await Future<void>.delayed(Duration.zero);
      final legacy =
          await _open((key: 'a', patch: (id) async => <String, dynamic>{}));
      await legacy
          .read(defaultLedgerProvider.notifier)
          .receive(_remote(2, 'home'));
      expect(legacy.read(defaultLedgerProvider).requireValue, choice);
      final sent = <String?>[];
      final online = await _open((
        key: 'a',
        patch: (id) async {
          sent.add(id);
          return _remote(3, id);
        }
      ));
      final sync = online.read(defaultLedgerProvider.notifier);
      expect(online.read(defaultLedgerProvider).requireValue, choice);
      await sync.receive(_remote(2, 'home'));
      await sync.receive(_remote(1, 'home'));
      expect(sent, [choice]);
      expect(online.read(defaultLedgerProvider).requireValue, choice);
      await sync.receive(_remote(4, 'work'));
      expect(online.read(defaultLedgerProvider).requireValue, 'work');
    });
  }

  test('离线新建账本获分配外部标识前，绝不上传本机行号', () async {
    final sent = <String?>[];
    final c = await _open((
      key: 'a',
      patch: (id) async {
        sent.add(id);
        return _remote(2, id);
      }
    ));
    final sync = c.read(defaultLedgerProvider.notifier);
    await sync.save(defaultLedgerKey(123, null), expectedProfile: 'a');
    await sync.receive(_remote(1, 'home'), ledgers: [_book(123, null)]);
    expect(sent, isEmpty);
    await sync.receive(_remote(1, 'home'), ledgers: [_book(123, 'trip')]);
    expect(sent, ['trip']);
    expect(c.read(defaultLedgerProvider).requireValue, 'trip');
  });

  test('旧请求未返回时可立即再次设置，迟到回执不能覆盖新选择', () async {
    final old = Completer<Map<String, dynamic>>();
    final sent = <String?>[];
    final c = await _open((
      key: 'a',
      patch: (id) async {
        sent.add(id);
        return sent.length == 1 ? old.future : _remote(3, id);
      }
    ));
    final sync = c.read(defaultLedgerProvider.notifier);
    await sync.save('home', expectedProfile: 'a');
    await sync.save('trip', expectedProfile: 'a');
    expect(c.read(defaultLedgerProvider).requireValue, 'trip');
    old.complete(_remote(2, 'home'));
    await Future<void>.delayed(Duration.zero);
    await sync.receive(_remote(2, 'home'));
    expect(sent, ['home', 'trip']);
    expect(c.read(defaultLedgerProvider).requireValue, 'trip');
  });
}
