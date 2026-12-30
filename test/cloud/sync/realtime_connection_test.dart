import 'dart:async';
import 'dart:io';

import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import '_fakes/fake_beecount_cloud_provider.dart';

class _Auth extends FakeBeeCountCloudAuthService {
  @override
  Future<String> requireAccessToken() async => 'local-test';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  late HttpServer server;
  late BeeCountCloudRealtimeClient client;
  late List<String> events;
  late StreamIterator<HttpRequest> requests;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    requests = StreamIterator(server);
    final auth = _Auth();
    client = BeeCountCloudRealtimeClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      auth: auth,
    );
    events = [];
    client.events.listen((event) => events.add(event.type));
    addTearDown(() async {
      await client.stop();
      client.dispose();
      auth.dispose();
      await requests.cancel();
      await server.close(force: true);
    });
  });

  test('a refused handshake does not announce connectivity or leak errors',
      () async {
    final started = client.start();
    expect(await requests.moveNext(), isTrue);
    expect(events, isEmpty);
    final response = requests.current.response;
    response.statusCode = HttpStatus.serviceUnavailable;
    await response.close();
    await started;
    expect(events, isEmpty);
    await client.stop();

    final retry = client.start();
    expect(await requests.moveNext(), isTrue);
    expect(events, isEmpty);
    final socket = await WebSocketTransformer.upgrade(requests.current);
    await retry;
    await Future<void>.delayed(Duration.zero);
    expect(events, ['connected']);
    await socket.close();
  });

  test('an obsolete handshake cannot announce connectivity after stop',
      () async {
    final started = client.start();
    expect(await requests.moveNext(), isTrue);
    await client.stop().timeout(const Duration(seconds: 2));
    final socket = await WebSocketTransformer.upgrade(requests.current);
    await started;
    expect(events, isEmpty);
    await socket.close();
  });
}
