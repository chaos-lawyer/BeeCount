import 'dart:async';

import 'package:beecount/providers/account_groups_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const travel = AccountGroupLayout(groups: [
  CustomAccountGroup(
      id: 'trip', name: '旅行', icon: 'emoji:🧳', accountIds: ['a', 'b'])
], defaultIcons: {
  'daily': 'gift'
});
const family = AccountGroupLayout(groups: [
  CustomAccountGroup(id: 'family', name: '家庭', accountIds: ['b'])
]);

Future<ProviderContainer> open(AccountGroupSession? session) async {
  final c = ProviderContainer(
      overrides: [accountGroupSessionProvider.overrideWithValue(session)]);
  addTearDown(c.dispose);
  await c.read(accountGroupsProvider.future);
  return c;
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
      'single account choices merge with reorders, keep hidden IDs and persist',
      () async {
    final c = await open(null);
    final notifier = c.read(accountGroupsProvider.notifier);
    final layout = travel.copyWith(
      groups: [
        ...travel.groups,
        const CustomAccountGroup(id: 'empty', name: '空组')
      ],
      groupOrder: ['empty', 'trip'],
      accountOrder: ['a', 'b', 'remote'],
      removedDefaults: ['daily'],
    );
    await notifier.save(layout);
    const choice =
        AccountGroupChoice(profile: null, original: null, target: 'empty');
    final results = await Future.wait([
      notifier.assignAccount('new', choice),
      notifier.assignAccount('other', choice),
      notifier.assignAccount('new', choice),
    ]);
    expect(results, everyElement(isTrue));
    final saved = (await open(null)).read(accountGroupsProvider).requireValue;
    expect(saved.groups.last.accountIds, ['new', 'other']);
    expect(saved.copyWith(groups: layout.groups).sameContent(layout), isTrue);
    expect(saved.groups.first.accountIds, ['a', 'b']);
  });

  test(
      'stale account group edits never overwrite a newer membership or another profile',
      () async {
    final c = await open(null);
    final notifier = c.read(accountGroupsProvider.notifier);
    await notifier.save(travel);
    for (final choice in const [
      AccountGroupChoice(profile: 'other', original: 'trip', target: null),
      AccountGroupChoice(profile: null, original: 'trip', target: 'gone'),
      AccountGroupChoice(profile: null, original: 'family', target: null),
    ]) {
      expect(await notifier.assignAccount('a', choice), isFalse);
    }
    expect(
        c.read(accountGroupsProvider).requireValue.sameContent(travel), isTrue);
  });

  test('legacy profiles can still edit groups without dropping sort edits', () {
    const oldCloud = {'account_groups_v1'};
    final legacy = travel.toProfileJson(oldCloud);
    expect(
        legacy.keys, unorderedEquals(['version', 'groups', 'default_icons']));
    final removed = travel.copyWith(removedDefaults: ['daily']);
    expect(removed.toProfileJson(oldCloud), removed.toJson());
    expect(travel.toProfileJson({...oldCloud, 'asset_group_order_v1'}),
        travel.toJson());
  });

  test('legacy layouts load without manual order and edits survive restart',
      () async {
    final legacy = AccountGroupLayout.fromJson({
      'version': 3,
      'groups': [travel.groups.single.toJson()],
      'default_icons': travel.defaultIcons,
    });
    expect(legacy.sameContent(travel), isTrue);
    final sorted = legacy.copyWith(
      groupOrder: ['@ungrouped', 'trip'],
      accountOrder: ['b', 'offline', 'a'],
      removedDefaults: ['daily'],
    );
    expect(sorted.sameContent(sorted.copyWith(groupOrder: [])), isFalse);
    expect(sorted.sameContent(sorted.copyWith(accountOrder: [])), isFalse);
    expect(sorted.sameContent(sorted.copyWith(removedDefaults: [])), isFalse);
    final device = await open(null);
    await device
        .read(accountGroupsProvider.notifier)
        .save(sorted.copyWith(version: 0));
    final restarted = await open(null);
    expect(
        restarted.read(accountGroupsProvider).requireValue.sameContent(sorted),
        isTrue);
  });

  test('concurrent sort and deletion count as conflicting changes', () async {
    final remote = travel.copyWith(version: 1, removedDefaults: ['daily']);
    final c = await open(AccountGroupSession(
        'a', (_) async => throw StateError('409'), () async => remote));
    final notifier = c.read(accountGroupsProvider.notifier);
    await notifier.save(travel.copyWith(accountOrder: ['b', 'a']));
    await settle();
    expect(c.read(accountGroupsConflictProvider), isTrue);
    expect(c.read(accountGroupsProvider).requireValue.accountOrder, ['b', 'a']);
    await notifier.resolveConflict(useLocal: false);
    expect(
        c.read(accountGroupsProvider).requireValue.sameContent(remote), isTrue);
  });

  test('local layouts survive restart and stay separate from cloud accounts',
      () async {
    final device = await open(null);
    await device.read(accountGroupsProvider.notifier).save(travel);
    expect(device.read(accountGroupsPendingProvider), isFalse);
    final reopened = await open(null);
    expect(
        reopened.read(accountGroupsProvider).requireValue.sameContent(travel),
        isTrue);
    final cloud = await open(AccountGroupSession(
        'a', (_) => throw StateError('unexpected write'), () async => null));
    expect(cloud.read(accountGroupsProvider).requireValue.groups, isEmpty);
  });

  test(
      'offline edits retry after restart and ignore out of order profile events',
      () async {
    var online = false;
    final session = AccountGroupSession('a', (layout) async {
      if (!online) throw StateError('offline');
      return layout.copyWith(version: layout.version + 1);
    }, () async => null);
    final device = await open(session);
    final first = device.read(accountGroupsProvider.notifier);
    await first.receive(family.copyWith(version: 2));
    await first.save(travel.copyWith(version: 2));
    await settle();
    expect(device.read(accountGroupsPendingProvider), isTrue);
    final reopened = await open(session);
    expect(reopened.read(accountGroupsPendingProvider), isTrue);
    final notifier = reopened.read(accountGroupsProvider.notifier);
    online = true;
    await notifier.receive(family.copyWith(version: 2));
    await notifier.receive(family.copyWith(version: 1));
    final restored = reopened.read(accountGroupsProvider).requireValue;
    expect(restored.sameContent(travel), isTrue);
    expect(restored.version, 3);
    expect(reopened.read(accountGroupsPendingProvider), isFalse);
    await expectLater(notifier.save(family), throwsStateError);
  });

  for (final useLocal in [true, false]) {
    test('simultaneous edits require a choice, keep local = $useLocal',
        () async {
      var remote = family.copyWith(version: 1);
      final session = AccountGroupSession('a', (layout) async {
        if (remote.version != layout.version) throw StateError('409');
        return remote = layout.copyWith(version: layout.version + 1);
      }, () async => remote);
      final c = await open(session);
      await c.read(accountGroupsProvider.notifier).save(travel);
      await settle();
      expect(c.read(accountGroupsConflictProvider), isTrue);
      final reopened = await open(session);
      final groups = reopened.read(accountGroupsProvider.notifier);
      expect(reopened.read(accountGroupsConflictProvider), isTrue);
      await expectLater(groups.save(travel), throwsStateError);
      await groups.resolveConflict(useLocal: useLocal);
      await settle();
      final layout = reopened.read(accountGroupsProvider).requireValue;
      expect(reopened.read(accountGroupsPendingProvider), isFalse);
      expect(reopened.read(accountGroupsConflictProvider), isFalse);
      expect(layout.sameContent(remote), isTrue);
      expect(remote.sameContent(useLocal ? travel : family), isTrue);
      expect(layout.version, useLocal ? 2 : 1);
    });
  }

  test('edits queued during a write use the newly acknowledged version',
      () async {
    final response = Completer<AccountGroupLayout>();
    final writes = <AccountGroupLayout>[];
    final c = await open(AccountGroupSession('a', (layout) async {
      writes.add(layout);
      if (writes.length == 1) return response.future;
      return layout.copyWith(version: layout.version + 1);
    }, () async => null));
    final groups = c.read(accountGroupsProvider.notifier);
    await groups.save(travel);
    await groups.save(family);
    expect(writes, hasLength(1));
    await groups.receive(travel.copyWith(version: 1));
    response.complete(travel.copyWith(version: 1));
    await settle();
    expect(writes.last.sameContent(family), isTrue);
    expect(writes.last.version, 1);
    expect(c.read(accountGroupsProvider).requireValue.version, 2);
    expect(c.read(accountGroupsPendingProvider), isFalse);
    expect(c.read(accountGroupsConflictProvider), isFalse);
  });

  test('a late reply cannot change the next signed in user', () async {
    final reply = Completer<AccountGroupLayout>();
    final first =
        AccountGroupSession('a', (_) => reply.future, () async => null);
    final second = AccountGroupSession(
        'b', (_) => throw StateError('unexpected write'), () async => null);
    final c = await open(first);
    await c.read(accountGroupsProvider.notifier).save(travel);
    c.updateOverrides([accountGroupSessionProvider.overrideWithValue(second)]);
    await c.read(accountGroupsProvider.future);
    reply.complete(travel.copyWith(version: 1));
    await settle();
    expect(c.read(accountGroupsProvider).requireValue.groups, isEmpty);
    expect(c.read(accountGroupsPendingProvider), isFalse);
    final reopened = await open(first);
    expect(
        reopened.read(accountGroupsProvider).requireValue.sameContent(travel),
        isTrue);
    expect(reopened.read(accountGroupsPendingProvider), isTrue);
  });
}
