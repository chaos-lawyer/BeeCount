import 'dart:convert';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/pages/cloud/shared/bindings/cloud_shared_user.dart';
import 'package:beecount/providers/database_providers.dart';
import 'package:beecount/providers/sync_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Store extends CloudServiceStore {
  bool fail = false;
  @override
  Future<void> saveAndActivate(CloudServiceConfig cfg) async {
    if (fail) throw StateError('write failed');
    await super.saveAndActivate(cfg);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const server = 'https://auth.example.invalid';
  const email = 'owner@example.invalid';
  const password = 'synthetic password';
  const cfg = CloudServiceConfig(
    type: CloudBackendType.beecountCloud,
    name: 'QA',
    beecountCloudBaseUrl: server,
    beecountCloudApiPrefix: '/api/v1',
    beecountCloudEmail: email,
    beecountCloudPassword: password,
  );
  const legacy = CloudServiceConfig(
    type: CloudBackendType.beecountCloud,
    name: 'QA',
    beecountCloudBaseUrl: server,
    beecountCloudApiPrefix: '/api/v1',
  );
  const other = CloudServiceConfig(
    type: CloudBackendType.beecountCloud,
    name: 'QA',
    beecountCloudBaseUrl: server,
    beecountCloudApiPrefix: '/api/v1',
    beecountCloudEmail: 'second@example.invalid',
    beecountCloudPassword: 'new',
  );
  late _Store store;
  late BeeDatabase db;
  late ProviderContainer container;
  late ActiveCloudRuntimeController controller;
  late SharedPreferences prefs;
  final requests = <String>[];
  var twoFactor = false, reject = false, expired = false;
  var revoked = false;
  var deviceId = 'local-test';
  final previousHandler = BeeCountCloudProvider.globalTwoFactorHandler;

  void mount() {
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(
          LocalRepository(db, changeTracker: ChangeTracker(db))),
      cloudServiceStoreProvider.overrideWithValue(store),
    ]);
    controller = container.read(activeCloudRuntimeProvider.notifier);
  }

  Future<void> unmount() async {
    final runtime = await container.read(activeCloudRuntimeProvider.future);
    container.dispose();
    await runtime?.close();
  }

  Future<http.Response> respond(http.Request req) async {
    expect(req.url.origin, server);
    requests.add(req.url.path);
    final body = req.body.isEmpty ? null : jsonDecode(req.body);
    http.Response reply(Map data, [int code = 200]) =>
        http.Response(jsonEncode(data), code,
            headers: {'content-type': 'application/json'});
    switch (req.url.path) {
      case '/api/v1/auth/login':
        expect(body['interactive_login'], isTrue);
        if (reject) return reply({'detail': 'Invalid credentials'}, 401);
        if (twoFactor) {
          return reply({
            'requires_2fa': true,
            'challenge_token': 'test-challenge',
            'available_methods': ['totp']
          });
        }
      case '/api/v1/auth/2fa/verify':
        expect(body.containsKey('interactive_login'), isFalse);
        expect(body['challenge_token'], 'test-challenge');
        expect(body['method'], 'totp');
        if (body['code'] != '123456') {
          return reply({'detail': 'Invalid code'}, 401);
        }
      case '/api/v1/auth/refresh':
        return reply({'detail': 'refresh rejected'}, 401);
      case '/api/v1/profile/me':
        if (revoked) return reply({'detail': 'device_revoked'}, 401);
        if (expired) return reply({'detail': 'expired'}, 401);
        expect(req.headers['Authorization'], 'Bearer token-owner');
        return reply({'user_id': 'owner', 'email': email});
      case '/api/v1/auth/logout':
        return reply({});
      default:
        fail('Unexpected call: ${req.url.path}');
    }
    final address = body['email'] ?? email;
    final id = address == email ? 'owner' : 'second';
    return reply({
      'user': {'id': id, 'email': address},
      'device_id': deviceId,
      'access_token': 'token-$id',
      'refresh_token': 'refresh-$id',
      'expires_in': 3600,
    });
  }

  void scenario(String name, Future<void> Function() action) {
    test(
        name,
        () => http.runWithClient(() async {
              SharedPreferences.setMockInitialValues({});
              prefs = await SharedPreferences.getInstance();
              db = BeeDatabase.forTesting(NativeDatabase.memory());
              store = _Store();
              requests.clear();
              twoFactor = reject = expired = revoked = false;
              deviceId = 'local-test';
              mount();
              try {
                await action();
              } finally {
                await unmount();
                await db.close();
                BeeCountCloudProvider.globalTwoFactorHandler = previousHandler;
              }
            }, () => MockClient(respond)));
  }

  scenario(
      'configuration completes 2FA once on the auth used by sync and restart',
      () async {
    twoFactor = true;
    var challenges = 0;
    BeeCountCloudProvider.globalTwoFactorHandler = (request) async {
      challenges++;
      expect((await store.loadActive()).type, CloudBackendType.local);
      expect(await store.loadBeeCountCloud(), isNull);
      expect(await request.verify('totp', '000000'), isNotNull);
      expect(await request.verify('totp', '123456'), isNull);
      expect(
          prefs
              .getKeys()
              .where((key) => key.startsWith('beecount_cloud_session_')),
          isEmpty);
      return true;
    };
    await controller.saveAndActivate(cfg);
    final runtime = (await container.read(activeCloudRuntimeProvider.future))!;
    final auth = await container.read(authServiceProvider.future);
    expect(runtime.syncEngine!.provider.auth, same(auth));
    expect((await container.read(beecountCloudProviderInstance.future))!.auth,
        same(auth));
    expect((await container.read(cloudSharedUserProvider.future))?.id, 'owner');
    expect(prefs.getBool('auto_sync'), isTrue);
    expect((await store.loadActive()).beecountCloudEmail, email);
    await unmount();
    mount();
    expect((await container.read(cloudSharedUserProvider.future))?.id, 'owner');
    expect(challenges, 1);
    expect(requests, [
      '/api/v1/auth/login',
      '/api/v1/auth/2fa/verify',
      '/api/v1/auth/2fa/verify'
    ]);
  });

  scenario('invalid saved credentials fail activation and preserve local mode',
      () async {
    await store.saveOnly(cfg);
    reject = true;
    await expectLater(controller.activate(CloudBackendType.beecountCloud),
        throwsA(isA<CloudAuthException>()));
    expect((await store.loadActive()).type, CloudBackendType.local);
    expect(prefs.getBool('auto_sync'), isNull);
    expect(await container.read(beecountCloudProviderInstance.future), isNull);
    reject = false;
    expect(await controller.activate(CloudBackendType.beecountCloud), isTrue);
    expect((await container.read(cloudSharedUserProvider.future))?.id, 'owner');
    expect(requests, ['/api/v1/auth/login', '/api/v1/auth/login']);
  });

  scenario('cancel, error and failed save at same address retain old session',
      () async {
    await controller.saveAndActivate(cfg);
    final old = await container.read(activeCloudRuntimeProvider.future);
    final auth = old!.auth as BeeCountCloudAuthService;
    final persisted = prefs.getString(auth.sessionStorageKey);
    twoFactor = true;
    BeeCountCloudProvider.globalTwoFactorHandler = (_) async => false;
    await expectLater(controller.saveAndActivate(other),
        throwsA(isA<TwoFactorCancelledException>()));
    twoFactor = false;
    reject = true;
    await expectLater(
        controller.saveAndActivate(other), throwsA(isA<CloudAuthException>()));
    reject = false;
    store.fail = true;
    await expectLater(controller.saveAndActivate(other), throwsStateError);
    expect(prefs.getString(auth.sessionStorageKey), persisted);
    expect((await store.loadActive()).beecountCloudEmail, email);
    expect(await container.read(activeCloudRuntimeProvider.future), same(old));
    expect((await container.read(cloudSharedUserProvider.future))?.id, 'owner');
    store.fail = false;
    await controller.saveAndActivate(other);
    expect(await container.read(activeCloudRuntimeProvider.future),
        isNot(same(old)));
    expect(
        (await container.read(cloudSharedUserProvider.future))?.id, 'second');
    expect((await store.loadActive()).beecountCloudEmail,
        other.beecountCloudEmail);
  });

  scenario('legacy session verified in place without resubmitting password',
      () async {
    await expectLater(controller.saveAndActivate(legacy),
        throwsA(isA<CloudConfigurationException>()));
    await controller.saveAndActivate(cfg);
    final runtime = await container.read(activeCloudRuntimeProvider.future);
    await controller.saveOnly(legacy);
    await controller.saveAndActivate(legacy);
    expect(
        await container.read(activeCloudRuntimeProvider.future), same(runtime));
    expect((await container.read(cloudSharedUserProvider.future))?.id, 'owner');
    expect(requests, ['/api/v1/auth/login', '/api/v1/profile/me']);
  });

  scenario('rejected session prompts for 2FA once during reconfiguration',
      () async {
    await controller.saveAndActivate(cfg);
    expired = twoFactor = true;
    BeeCountCloudProvider.globalTwoFactorHandler =
        (request) async => await request.verify('totp', '123456') == null;
    await controller.saveAndActivate(cfg);
    expect((await container.read(cloudSharedUserProvider.future))?.id, 'owner');
    expect(requests, [
      '/api/v1/auth/login',
      '/api/v1/profile/me',
      '/api/v1/auth/refresh',
      '/api/v1/auth/login',
      '/api/v1/auth/2fa/verify'
    ]);
  });

  scenario('explicit logout does not silently recover on a subsequent read',
      () async {
    await controller.saveAndActivate(cfg);
    final auth = await container.read(authServiceProvider.future);
    await auth.signOut();
    expect(await auth.currentUser, isNull);
    expect(requests, ['/api/v1/auth/login', '/api/v1/auth/logout']);
  });

  scenario(
      'device revocation survives a restart until configuration login commits',
      () async {
    await db
        .into(db.ledgers)
        .insert(LedgersCompanion.insert(name: 'Local ledger'));
    await controller.saveAndActivate(cfg);
    final runtime = (await container.read(activeCloudRuntimeProvider.future))!;
    final auth = runtime.auth as BeeCountCloudAuthService;
    final cloud = runtime.provider! as BeeCountCloudProvider;
    revoked = true;
    await expectLater(
        cloud.getMyProfile(), throwsA(isA<CloudNotAuthenticatedException>()));
    expect(auth.cachedCurrentUser, isNull);
    expect(runtime.hasVerifiedLogin, isFalse);
    expect(prefs.getString(auth.sessionStorageKey), isNull);
    expect((await store.loadActive()).beecountCloudEmail, email);
    await unmount();
    mount();
    final restored = (await container.read(authServiceProvider.future))
        as BeeCountCloudAuthService;
    expect(await restored.currentUser, isNull);
    await expectLater(restored.requireAccessToken(),
        throwsA(isA<CloudNotAuthenticatedException>()));
    expect(requests, ['/api/v1/auth/login', '/api/v1/profile/me']);

    revoked = false;
    deviceId = 'replacement';
    store.fail = true;
    await expectLater(controller.saveAndActivate(cfg), throwsStateError);
    expect(await restored.currentUser, isNull);
    expect(prefs.getString(auth.sessionStorageKey), isNull);
    store.fail = false;
    await controller.saveAndActivate(cfg);
    await unmount();
    mount();
    final next = (await container.read(authServiceProvider.future))
        as BeeCountCloudAuthService;
    expect(next.currentDeviceId, 'replacement');
    expect((await next.currentUser)?.id, 'owner');
    expect((await db.select(db.ledgers).getSingle()).name, 'Local ledger');
    expect(
        requests.where((path) => path.endsWith('/auth/login')), hasLength(3));
  });
}
