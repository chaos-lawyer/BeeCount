import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const email = 'owner@example.invalid', password = 'local test';
  const url = 'https://qa.invalid';
  const denied = '{"detail":"device_revoked"}';
  late BeeCountCloudAuthService auth;
  late BeeCountCloudStorageService storage;
  late Future<http.Response> Function(http.Request) handle;
  late SharedPreferences prefs;
  final paths = <String>[];
  final logins = <Map<String, dynamic>>[];
  var denyRecovery = false;
  var device = 'original';

  http.Response session({String address = email, int expires = 3600}) =>
      http.Response(
          jsonEncode({
            'access_token': 'token-$device',
            'refresh_token': 'refresh-$device',
            'device_id': device,
            'expires_in': expires,
            'user': {'id': address, 'email': address},
          }),
          200);

  Future<http.Response> respond(http.Request request) async {
    paths.add(request.url.path);
    if (request.url.path.endsWith('/auth/login')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      logins.add(body);
      if (denyRecovery && body['interactive_login'] != true) {
        return http.Response(denied, 401);
      }
      return session(address: body['email'] as String);
    }
    return handle(request);
  }

  Future<void> start({String server = url, String address = email}) async {
    auth = BeeCountCloudAuthService(
        baseUrl: server, apiPrefix: '/api/v1', httpClient: MockClient(respond));
    await auth.initialize();
    auth.setRecoveryCredentials(email: address, password: password);
    storage = BeeCountCloudStorageService(
        baseUrl: server,
        apiPrefix: '/api/v1',
        auth: auth,
        httpClient: MockClient(respond));
  }

  void stop() {
    auth.dispose();
    storage.dispose();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    paths.clear();
    logins.clear();
    denyRecovery = false;
    device = 'original';
    handle = (_) async => http.Response(denied, 401);
    await start();
    await auth.signInWithEmail(email: email, password: password);
    paths.clear();
  });
  tearDown(stop);

  test('silent login rejected for a revoked ID stays blocked after restart',
      () async {
    expect(logins.single['interactive_login'], isTrue);
    stop();
    await prefs.remove(auth.sessionStorageKey);
    denyRecovery = true;
    await start();
    expect(await auth.currentUser, isNull);
    expect(logins.last.containsKey('interactive_login'), isFalse);
    expect(logins.last['device_id'], 'original');
    stop();
    await start();
    expect(await auth.currentUser, isNull);
    expect(paths, ['/api/v1/auth/login']);

    device = 'replacement';
    await auth.signInWithEmail(email: email, password: password);
    expect(logins.last['interactive_login'], isTrue);
    expect(logins.last['device_id'], 'original');
    expect(auth.currentDeviceId, device);
    stop();
    await prefs.remove(auth.sessionStorageKey);
    await start();
    denyRecovery = false;
    expect((await auth.currentUser)?.email, email);
    expect(logins.last['device_id'], device);
    expect(logins.last.containsKey('interactive_login'), isFalse);
  });

  test('cold-start refresh rejection never triggers a recovery login',
      () async {
    stop();
    final key = auth.sessionStorageKey;
    final session = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    session['accessTokenExpiresAt'] = '2000-01-01T00:00:00Z';
    await prefs.setString(key, jsonEncode(session));
    await start();
    expect(await auth.currentUser, isNull);
    expect(await auth.currentUser, isNull);
    expect(paths, ['/api/v1/auth/refresh']);
    expect(prefs.getString(key), isNull);
  });

  test('a partially cleared revoked session stays signed out on startup',
      () async {
    final key = auth.sessionStorageKey;
    final original = prefs.getString(key)!;
    expect(await auth.tryRefreshSession(), isFalse);
    stop();
    await prefs.setString(key, original);
    await start();
    expect(auth.cachedCurrentUser, isNull);
    expect(await auth.currentUser, isNull);
    expect(prefs.getString(key), isNull);
    expect(paths, ['/api/v1/auth/refresh']);
  });

  test('a revoked socket reconnects only after interactive login', () async {
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = overrides);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requests = StreamIterator(server);
    final client = BeeCountCloudRealtimeClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      auth: auth,
    );
    addTearDown(() async {
      await client.stop();
      client.dispose();
      await requests.cancel();
      await server.close(force: true);
    });
    const timeout = Duration(seconds: 2);
    final started = client.start();
    expect(await requests.moveNext().timeout(timeout), isTrue);
    final socket = await WebSocketTransformer.upgrade(requests.current);
    await started;
    final lost = auth.authStateChanges.firstWhere((user) => user == null);
    await socket.close(4401, 'device_revoked');
    await lost.timeout(timeout);
    expect(await auth.currentUser, isNull);
    expect(paths, isEmpty);

    final reconnected = client.events.firstWhere((e) => e.type == 'connected');
    device = 'replacement';
    await auth.signInWithEmail(email: email, password: password);
    expect(await requests.moveNext().timeout(timeout), isTrue);
    expect(requests.current.uri.queryParameters['token'], 'token-replacement');
    final next = await WebSocketTransformer.upgrade(requests.current);
    await reconnected.timeout(timeout);
    await next.close(4401, 'expired');
    expect(auth.currentDeviceId, 'replacement');
  });

  test(
      'revoked refresh blocks all silent recovery paths and survives credential injection',
      () async {
    final lost = auth.authStateChanges.firstWhere((user) => user == null);
    expect(await auth.tryRefreshSession(), isFalse);
    await lost.timeout(const Duration(seconds: 2));
    expect(auth.cachedCurrentUser, isNull);
    expect(prefs.getString(auth.sessionStorageKey), isNull);
    auth.setRecoveryCredentials(email: email.toUpperCase(), password: password);
    await Future.wait([
      expectLater(auth.currentUser, completion(isNull)),
      expectLater(auth.requireAccessToken(),
          throwsA(isA<CloudNotAuthenticatedException>())),
    ]);
    stop();
    await start();
    expect(await auth.currentUser, isNull);
    expect(paths, ['/api/v1/auth/refresh']);
    device = 'replacement';
    await auth.signInWithEmail(email: email, password: password);
    expect(auth.currentDeviceId, device);
    handle = (_) async => http.Response('{"detail":"expired"}', 401);
    expect(await auth.tryRefreshSession(), isFalse);
    expect((await auth.currentUser)?.email, email);
    expect(paths.where((path) => path.endsWith('/auth/login')), hasLength(2));
  });

  test('ordinary 401 refreshes once and also checks the retried request',
      () async {
    var profileCalls = 0;
    handle = (req) async {
      if (req.url.path.endsWith('/auth/refresh')) return session();
      profileCalls++;
      return profileCalls == 1
          ? http.Response('expired', 401)
          : http.Response(denied, 401);
    };
    await expectLater(
        storage.getMyProfile(), throwsA(isA<CloudNotAuthenticatedException>()));
    expect(await auth.currentUser, isNull);
    expect(paths,
        ['/api/v1/profile/me', '/api/v1/auth/refresh', '/api/v1/profile/me']);
  });

  test('5xx and offline refresh failures keep the session and allow retry',
      () async {
    final original = prefs.getString(auth.sessionStorageKey);
    handle = (_) async => http.Response(denied, 503);
    expect(await auth.tryRefreshSession(), isFalse);
    handle = (_) async => throw const SocketException('offline');
    expect(await auth.tryRefreshSession(), isFalse);
    expect(prefs.getString(auth.sessionStorageKey), original);
    expect((await auth.currentUser)?.email, email);
    handle = (_) async => session();
    expect(await auth.tryRefreshSession(), isTrue);
  });

  for (final response in [denied, 'expired']) {
    test('a late 401 ($response) never retries or clears a replacement login',
        () async {
      final dispatched = Completer<void>();
      final rejection = Completer<http.Response>();
      handle = (_) {
        dispatched.complete();
        return rejection.future;
      };
      final request = storage.getMyProfile();
      await dispatched.future;
      device = 'replacement';
      await auth.signInWithEmail(email: email, password: password);
      rejection.complete(http.Response(response, 401));
      await expectLater(
          request, throwsA(isA<CloudNotAuthenticatedException>()));
      expect(paths, ['/api/v1/profile/me', '/api/v1/auth/login']);
      expect(auth.currentDeviceId, 'replacement');
      stop();
      await start();
      expect(auth.currentDeviceId, 'replacement');
      expect((await auth.currentUser)?.email, email);
    });
  }

  test('a delayed refresh cannot resurrect a device revoked by another request',
      () async {
    final dispatched = Completer<void>();
    final refreshing = Completer<http.Response>();
    handle = (req) async {
      if (!req.url.path.endsWith('/auth/refresh')) {
        return http.Response(denied, 401);
      }
      dispatched.complete();
      return refreshing.future;
    };
    final refresh = auth.tryRefreshSession();
    await dispatched.future;
    await expectLater(
        storage.getMyProfile(), throwsA(isA<CloudNotAuthenticatedException>()));
    refreshing.complete(session());
    expect(await refresh, isFalse);
    expect(await auth.currentUser, isNull);
    expect(prefs.getString(auth.sessionStorageKey), isNull);
    expect(paths, ['/api/v1/auth/refresh', '/api/v1/profile/me']);
  });

  test('multipart uploads also reject revocation before refreshing', () async {
    await expectLater(
        storage.uploadMyAvatar(
            bytes: Uint8List.fromList([1]), fileName: 'test.png'),
        throwsA(isA<CloudNotAuthenticatedException>()));
    expect(await auth.currentUser, isNull);
    expect(paths, ['/api/v1/profile/avatar']);
  });

  test('the block is scoped to one account and server', () async {
    expect(await auth.tryRefreshSession(), isFalse);
    stop();
    await start(server: 'https://other.invalid');
    expect((await auth.currentUser)?.email, email);
    stop();
    await start(address: 'second@example.invalid');
    expect((await auth.currentUser)?.email, 'second@example.invalid');
    expect(paths.where((path) => path.endsWith('/auth/login')), hasLength(2));
  });
}
