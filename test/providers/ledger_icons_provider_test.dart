import 'dart:async';
import 'dart:convert';

import 'package:beecount/data/db.dart';
import 'package:beecount/providers/ledger_icons_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Ledger _ledger(String? syncId, {int id = 7}) => Ledger(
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

Future<ProviderContainer> _open(LedgerIconSession? session) async {
  final c = ProviderContainer(overrides: [
    ledgerIconSessionProvider.overrideWithValue(session),
  ]);
  addTearDown(c.dispose);
  await c.read(ledgerIconsProvider.future);
  return c;
}

Map<String, dynamic> _profile(int revision, LedgerIconMap icons) => {
      'ledger_icons': icons,
      'ledger_icons_version': revision,
    };

Future<Map> _cached(String key) async {
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString('ledger_icons.v1.$key')!) as Map;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
      'external IDs survive renames and local ID changes, invalid icons rejected',
      () async {
    final c = await _open(null);
    final n = c.read(ledgerIconsProvider.notifier);
    await n.save(_ledger('1'), 'wechat', expectedProfile: null);
    await n.save(_ledger('other'), 'emoji:🌻', expectedProfile: null);
    await expectLater(
        n.save(_ledger('unsafe'), 'https://example.com/image.png',
            expectedProfile: null),
        throwsFormatException);
    final reopened = await _open(null);
    final renamed = _ledger('1', id: 99).copyWith(name: '新的账本名');
    expect(reopened.read(ledgerIconProvider(renamed)), 'wechat');
    expect(reopened.read(ledgerIconBySyncIdProvider('other')), 'emoji:🌻');
    expect((await _cached('local'))['pending'], isEmpty);
    await n.save(_ledger('1'), null, expectedProfile: null);
    expect(c.read(ledgerIconProvider(renamed)), isNull);
  });

  test(
      'offline reset remains pending across restart and retries only the changed ledger',
      () async {
    var offline = true;
    final changes = <LedgerIconMap>[];
    final session = LedgerIconSession('one', (sent) async {
      changes.add(sent);
      if (offline) throw StateError('offline');
      return _profile(6, {'book': null, 'other': 'ccb'});
    });
    final c = await _open(session);
    final n = c.read(ledgerIconsProvider.notifier);
    await n.receive(_profile(2, {'book': 'wechat'}));
    await n.save(_ledger('book'), null, expectedProfile: 'one');
    await _settle();
    expect((await _cached('one'))['pending'], {'book': null});
    final next = await _open(session);
    expect(next.read(ledgerIconProvider(_ledger('book'))), isNull);
    offline = false;
    final restarted = next.read(ledgerIconsProvider.notifier);
    await restarted.receive(_profile(5, {'book': 'wechat', 'other': 'ccb'}));
    expect(changes, [
      {'book': null},
      {'book': null}
    ]);
    expect((await _cached('one'))['pending'], isEmpty);
    await restarted.receive(_profile(1, {'book': 'emoji:🍎'}));
    expect(next.read(ledgerIconsProvider).requireValue,
        {'book': null, 'other': 'ccb'});
  });

  test(
      'out-of-order acknowledgement keeps newer server state and intervening local edits',
      () async {
    final first = Completer<Map<String, dynamic>>();
    final second = Completer<Map<String, dynamic>>();
    final sent = <LedgerIconMap>[];
    final c = await _open(LedgerIconSession('me', (changes) {
      sent.add(changes);
      return sent.length == 1 ? first.future : second.future;
    }));
    final n = c.read(ledgerIconsProvider.notifier);
    await n.save(_ledger('book'), 'alipay', expectedProfile: 'me');
    await n.save(_ledger('book'), 'ccb', expectedProfile: 'me');
    await n.save(_ledger('other'), 'wechat', expectedProfile: 'me');
    expect(sent, [
      {'book': 'alipay'}
    ]);
    first.complete(_profile(1, sent.first));
    await _settle();
    expect(sent.last, {'book': 'ccb', 'other': 'wechat'});
    await n.receive(_profile(3, {'book': 'emoji:🍎', 'other': 'wechat'}));
    second.complete(_profile(2, sent.last));
    await _settle();
    expect(c.read(ledgerIconBySyncIdProvider('book')), 'emoji:🍎');
    expect((await _cached('me'))['pending'], isEmpty);
  });

  test(
      'unknown server fields retain the durable edit without a PATCH echo loop',
      () async {
    var supported = false;
    var calls = 0;
    final c = await _open(LedgerIconSession('me', (changes) async {
      calls++;
      return supported ? _profile(2, changes) : {'compact_amount': true};
    }));
    final n = c.read(ledgerIconsProvider.notifier);
    await n.save(_ledger('book'), 'ccb', expectedProfile: 'me');
    await _settle();
    await n.receive({'compact_amount': false});
    expect(calls, 1);
    expect((await _cached('me'))['pending'], {'book': 'ccb'});
    supported = true;
    await n.receive(_profile(1, {'book': 'wechat'}));
    expect(calls, 2);
    expect(c.read(ledgerIconBySyncIdProvider('book')), 'ccb');
    expect((await _cached('me'))['pending'], isEmpty);
  });

  test('unbound books never upload their local integer as a cloud ID',
      () async {
    final sent = <LedgerIconMap>[];
    final c = await _open(LedgerIconSession('me', (changes) async {
      sent.add(changes);
      return _profile(3, {...changes, 'existing': null});
    }));
    final n = c.read(ledgerIconsProvider.notifier);
    await n.save(_ledger(null), 'emoji:🍎', expectedProfile: 'me');
    await n.save(_ledger(null, id: 9), 'alipay', expectedProfile: 'me');
    expect(sent, isEmpty);
    await n.receive(_profile(2, {'existing': null}), ledgers: [
      _ledger('new-book'),
      _ledger('existing', id: 9),
    ]);
    expect(sent.single, {'new-book': 'emoji:🍎'});
    expect(c.read(ledgerIconsProvider).requireValue,
        {'new-book': 'emoji:🍎', 'existing': null});
  });

  test(
      'swapping cloud identity isolates pending writes and rejects a stale picker',
      () async {
    final first = Completer<Map<String, dynamic>>();
    final before = LedgerIconSession('before', (_) => first.future);
    final after = LedgerIconSession(
        'after', (_) async => throw StateError('unexpected write'));
    final c = await _open(before);
    final n = c.read(ledgerIconsProvider.notifier);
    await n.save(_ledger('book'), 'alipay', expectedProfile: 'before');
    c.updateOverrides([ledgerIconSessionProvider.overrideWithValue(after)]);
    await c.read(ledgerIconsProvider.future);
    expect(c.read(ledgerIconBySyncIdProvider('book')), isNull);
    await expectLater(
      n.save(_ledger('book'), 'wechat', expectedProfile: 'before'),
      throwsStateError,
    );
    await n
        .receive(_profile(7, {'book': 'emoji:🌻', 'invalid': 'file:///abc'}));
    first.complete(_profile(12, {'book': 'alipay'}));
    await _settle();
    expect(c.read(ledgerIconsProvider).requireValue, {'book': 'emoji:🌻'});
    expect((await _cached('before'))['pending'], {'book': 'alipay'});
    expect((await _cached('after'))['pending'], isEmpty);
  });
}
