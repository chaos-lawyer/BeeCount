import 'dart:convert';
import 'dart:io';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/utils/account_icon_value.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/providers/database_providers.dart';
import 'package:beecount/providers/account_groups_provider.dart';
import 'package:beecount/providers/ledger_icons_provider.dart';
import 'package:beecount/providers/sync_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/support/recurring_cloud_case.dart'
    show email, origin, password, qaRequest, registerQa, runId;

class _Runtime extends ActiveCloudRuntimeController {
  _Runtime(this.runtime);

  final ActiveCloudRuntime runtime;

  @override
  Future<ActiveCloudRuntime?> build() async => runtime;
}

class _Client {
  _Client(this.container, this.cloud, this.runtime, this.db);

  final ProviderContainer container;
  final BeeCountCloudProvider cloud;
  final ActiveCloudRuntime runtime;
  final BeeDatabase db;
  bool _closed = false;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    container.dispose();
    await runtime.close();
    await db.close();
  }
}

Future<_Client> _openClient(String address) async {
  SharedPreferences.setMockInitialValues({
    'auto_sync': false,
  });
  final cloud = BeeCountCloudProvider();
  await cloud.initialize({'baseUrl': origin});
  await cloud.auth.signInWithEmail(email: address, password: password);
  final db = BeeDatabase.forTesting(NativeDatabase.memory());
  final tracker = ChangeTracker(db);
  final repo = LocalRepository(db, changeTracker: tracker);
  final engine =
      SyncEngine(db: db, provider: cloud, changeTracker: tracker, repo: repo);
  final config = CloudServiceConfig(
      type: CloudBackendType.beecountCloud,
      name: 'QA',
      beecountCloudBaseUrl: origin);
  final runtime = ActiveCloudRuntime(
    config: config,
    provider: cloud,
    auth: cloud.auth,
    syncService: engine,
    syncEngine: engine,
    identity: ActiveCloudRuntime.identityFor(config),
  );
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    repositoryProvider.overrideWithValue(repo),
    currentLedgerIdProvider.overrideWith((ref) => 0),
    activeCloudRuntimeProvider.overrideWith(() => _Runtime(runtime)),
  ]);
  final client = _Client(container, cloud, runtime, db);
  addTearDown(client.close);
  await container.read(activeCloudRuntimeProvider.future);
  await container.read(accountGroupsProvider.future);
  final connected = cloud.realtimeEvents
      .firstWhere((event) => event.type == 'connected')
      .timeout(const Duration(seconds: 20));
  expect(container.read(syncServiceProvider), same(engine));
  await connected;
  return client;
}

Future<void> _waitFor(String description, Future<bool> Function() ready) async {
  final deadline = Stopwatch()..start();
  while (deadline.elapsed < const Duration(seconds: 15)) {
    if (await ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail(description);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    HttpOverrides.global = null;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'dev.fluttercommunity.plus/connectivity',
      'dev.fluttercommunity.plus/connectivity_status',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(channel), (_) async => null);
      addTearDown(() =>
          messenger.setMockMethodCallHandler(MethodChannel(channel), null));
    }
  });

  test('账本图标通过 Cloud 资料、WS 和重新登录往返且不改变 Web 导航', () async {
    final address = email.replaceFirst(
        '@', '+ledger-icons-${DateTime.now().millisecondsSinceEpoch}@');
    await registerQa(address);
    final session = await qaRequest('POST', '/api/v1/auth/login', data: {
      'email': address,
      'password': password,
      'client_type': 'web',
      'device_name': 'QA ledger icons',
    });
    final token = session['access_token'] as String;
    Future<Map<String, dynamic>> web([Map<String, dynamic>? fields]) async {
      final profile = await qaRequest(
          fields == null ? 'GET' : 'PATCH', '/api/v1/profile/me',
          token: token, data: fields);
      return profile['appearance'] as Map<String, dynamic>? ?? {};
    }

    final client = await _openClient(address);
    final c = client.container;
    final repo = c.read(repositoryProvider);
    final id = await repo.createLedger(name: '图标验证');
    final ledger = (await repo.getLedgerById(id))!;
    final key = ledger.syncId!;
    await client.runtime.syncEngine!.fullPush(ledgerId: id);
    const navigation = [
      {'key': 'accounts', 'visible': true},
      {'key': 'overview', 'visible': false}
    ];
    await web({
      'web_navigation': navigation,
      'ledger_icons': {key: 'emoji:🧳', 'other-book': 'wechat'},
    });
    await _waitFor('Web 表情应通过实时事件显示在手机',
        () async => c.read(ledgerIconProvider(ledger)) == 'emoji:🧳');
    final artwork = await AccountIconValue.fromImage(
        await File('assets/icons/account_brands/ccb.webp').readAsBytes());
    final profile = c.read(ledgerIconSessionProvider)!.key;
    await c
        .read(ledgerIconsProvider.notifier)
        .save(ledger, artwork, expectedProfile: profile);
    await _waitFor('App 自定义图片应同步到 Web',
        () async => (await web())['ledger_icons']?[key] == artwork);
    final stale = await client.cloud.updateMyProfileAppearance(appearance: {
      'compact_amount': true,
      'ledger_icons': {key: 'wechat'},
      'web_navigation': [],
    });
    expect(stale.appearance?['ledger_icons'][key], artwork);
    expect(stale.appearance?['ledger_icons']['other-book'], 'wechat');
    expect(stale.appearance?['web_navigation'], navigation);
    await client.close();

    final next = await _openClient(address);
    final device = next.container;
    await _waitFor('新设备按外部编号读取缩略图',
        () async => device.read(ledgerIconBySyncIdProvider(key)) == artwork);
    await device
        .read(ledgerIconsProvider.notifier)
        .save(ledger, null, expectedProfile: profile);
    await _waitFor('App 重置应保留空值以阻止旧浏览器回填', () async {
      final icons = (await web())['ledger_icons'] as Map;
      return icons.containsKey(key) && icons[key] == null;
    });
    final result = await web({
      'ledger_icons': {key: 'alipay'},
    });
    expect(result['web_navigation'], navigation);
    expect(result['ledger_icons']['other-book'], 'wechat');
    await _waitFor('Web 重新设置应同步到已登录手机',
        () async => device.read(ledgerIconBySyncIdProvider(key)) == 'alipay');
  }, skip: runId.isEmpty);

  test('账户分组与图标通过真实 Cloud API、增量同步和 WS 往返', () async {
    final address = email.replaceFirst(
        '@', '+groups-${DateTime.now().millisecondsSinceEpoch}@');
    await registerQa(address);
    final session = await qaRequest('POST', '/api/v1/auth/login', data: {
      'email': address,
      'password': password,
      'client_type': 'web',
      'device_name': 'QA profile settings',
    });
    final token = session['access_token'] as String;
    Future<Map<String, dynamic>> patchProfile(Map<String, dynamic> fields) =>
        qaRequest('PATCH', '/api/v1/profile/me', token: token, data: fields);
    final client = await _openClient(address);
    final c = client.container;
    final engine = client.runtime.syncEngine!;
    final repo = c.read(repositoryProvider);
    final ledger = await repo.createLedger(name: '测试账本', currency: 'CNY');
    final key = (await repo.getLedgerById(ledger))!.syncId!;
    final image = await AccountIconValue.fromImage(
        await File('assets/icons/account_brands/ccb.webp').readAsBytes());
    final id = await repo.createAccount(
        ledgerId: ledger,
        name: '备用金',
        type: 'cash',
        initialBalance: 500,
        brandIcon: image);
    final accountKey = (await repo.getAccount(id))!.syncId!;
    final card = await repo.createAccount(
        ledgerId: ledger, name: '交通卡', type: 'bank_card', initialBalance: 125);
    final cardKey = (await repo.getAccount(card))!.syncId!;
    await engine.fullPush(ledgerId: ledger);
    Future<String?> webIcon() async {
      final request = http.Request(
          'GET', Uri.parse('$origin/api/v1/read/workspace/accounts'))
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token';
      final response = await http.Response.fromStream(await request.send());
      expect(response.statusCode, 200);
      final accounts = jsonDecode(utf8.decode(response.bodyBytes)) as List;
      final row = accounts.singleWhere((row) => row['id'] == accountKey);
      return row['brand_icon'] as String?;
    }

    expect(await webIcon(), image);
    final layout = AccountGroupLayout(groupOrder: const [
      '@ungrouped',
      'travel'
    ], accountOrder: [
      cardKey,
      accountKey
    ], removedDefaults: const [
      'daily'
    ], groups: [
      CustomAccountGroup(
          id: 'travel', name: '旅行', icon: image, accountIds: [accountKey])
    ], defaultIcons: const {
      'daily': 'emoji:☕'
    });
    await c.read(accountGroupsProvider.notifier).save(layout);
    await _waitFor('手机分组和缩略图应上传', () async {
      final data =
          (await client.cloud.getMyProfile()).appearance?['account_groups'];
      return data != null &&
          AccountGroupLayout.fromJson(data).sameContent(layout);
    });
    await patchProfile({
      'account_groups': layout.copyWith(version: 1, groupOrder: [
        'travel',
        'liability'
      ], accountOrder: [
        accountKey,
        cardKey
      ], removedDefaults: [], groups: [
        layout.groups.single.copyWith(
            name: '出行', icon: 'emoji:🧳', accountIds: [cardKey, accountKey])
      ]).toJson()
    });
    await _waitFor('Web 修改应实时到达手机',
        () async => c.read(accountGroupsProvider).requireValue.version == 2);
    final synced = c.read(accountGroupsProvider).requireValue;
    expect(synced.groupOrder, ['travel', 'liability']);
    expect(synced.accountOrder, [accountKey, cardKey]);
    expect(synced.removedDefaults, isEmpty);
    final group = synced.groups.single;
    expect(group.name, '出行');
    expect(group.icon, 'emoji:🧳');
    expect(group.accountIds, [cardKey, accountKey]);
    final path = '/api/v1/write/ledgers/$key/accounts/$accountKey';
    await qaRequest('PATCH', path,
        token: token,
        data: {'base_change_id': 0, 'name': '旅行备用金', 'brand_icon': 'emoji:🎒'});
    await engine.pull(key);
    final account = (await repo.getAccount(id))!;
    expect(account.brandIcon, 'emoji:🎒');
    expect(account.name, '旅行备用金');
    expect(account.initialBalance, 500);
    expect(account.syncId, accountKey);
    expect(c.read(accountGroupsProvider).requireValue.accountOrder,
        [accountKey, cardKey]);
    expect((await repo.getAccount(card))!.initialBalance, 125);
    await qaRequest('PATCH', path,
        token: token, data: {'base_change_id': 0, 'brand_icon': null});
    await engine.pull(key);
    expect((await repo.getAccount(id))!.brandIcon, isNull);
    await repo.updateAccount(id, brandIcon: 'gift');
    await engine.pushUserGlobalEntities();
    expect(await webIcon(), 'gift');
    await repo.updateAccount(id, brandIcon: '');
    await engine.pushUserGlobalEntities();
    expect(await webIcon(), isNull);

    // Match the account editor: attach the new sync ID even when the
    // profile update reaches Cloud before the account itself.
    final wallet = await repo.createAccount(
        ledgerId: ledger, name: '出行零钱', type: 'wechat', initialBalance: 75);
    final walletKey = (await repo.getAccount(wallet))!.syncId!;
    final choice = AccountGroupChoice(
        profile: c.read(accountGroupSessionProvider)?.key,
        original: null,
        target: group.id);
    expect(
        await c
            .read(accountGroupsProvider.notifier)
            .assignAccount(walletKey, choice),
        isTrue);
    await _waitFor('新建账户的分组归属应上传到个人配置', () async {
      final data =
          (await client.cloud.getMyProfile()).appearance?['account_groups'];
      return data != null &&
          AccountGroupLayout.fromJson(data).customGroupId(walletKey) ==
              group.id;
    });
    await engine.pushUserGlobalEntities();
    await engine.pull(key);
    final result = c.read(accountGroupsProvider).requireValue;
    expect(result.groups.single.accountIds, [cardKey, accountKey, walletKey]);
    expect(result.accountOrder, synced.accountOrder);
    expect((await repo.getAccount(wallet))!.type, 'wechat');
  }, skip: runId.isEmpty);
}
