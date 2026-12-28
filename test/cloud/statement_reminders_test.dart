import 'dart:async';
import 'dart:convert';

import 'package:beecount/cloud/statement_reminders.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _id = '00000000-0000-4000-8000-111111111111';
const _base = 'https://cloud.example.test/finance';
const _signal = {
  'baseUrl': _base,
  'userId': 'owner',
  'apiPrefix': '/api/v1',
  'statementId': _id
};

class _Cloud extends BeeCountCloudProvider {
  final incoming = StreamController<BeeCountCloudRealtimeEvent>.broadcast();
  @override
  Stream<BeeCountCloudRealtimeEvent> get realtimeEvents => incoming.stream;
  @override
  Future<void> dispose() async {
    await incoming.close();
    await super.dispose();
  }
}

Future<_Cloud> _cloud() async {
  final auth = BeeCountCloudAuthService(baseUrl: _base, apiPrefix: '/api/v1');
  SharedPreferences.setMockInitialValues({
    auth.sessionStorageKey: jsonEncode({
      'userId': 'owner',
      'accessToken': 'private-access',
      'refreshToken': 'private-refresh',
      'statementInboxToken': 'private-inbox',
      'accessTokenExpiresAt': DateTime.now()
          .toUtc()
          .add(const Duration(hours: 1))
          .toIso8601String(),
      'deviceId': 'test',
    }),
  });
  auth.dispose();
  final cloud = _Cloud();
  await cloud.initialize({'baseUrl': _base});
  addTearDown(cloud.dispose);
  return cloud;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.beecount.statement_reminders');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late StatementReminders observer;
  late List<Uri> links;
  late List<MethodCall> calls;
  late List<Map<String, String>> taps;

  setUp(() {
    links = [];
    calls = [];
    taps = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'popTap' && taps.isNotEmpty) return taps.removeAt(0);
      if (call.method == 'refresh') return [_id];
      return null;
    });
    observer = StatementReminders(
        channel: channel,
        open: (uri) async {
          links.add(uri);
          return true;
        })
      ..listenForTaps();
  });
  tearDown(() {
    observer.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('uses the configured web base and only a single opaque statement id',
      () {
    expect(statementReviewUri('$_base/', _id).toString(),
        '$_base/app/reconciliation?statement=$_id');
    expect(statementReviewUri(_base).toString(), '$_base/app/reconciliation');
    for (final value in [
      'javascript:alert(1)',
      'https://user:pw@host',
      '$_base#x',
      '$_base?token=x',
      '//host',
      'file:///x'
    ]) {
      expect(statementReviewUri(value, _id), isNull);
    }
    for (final id in [
      '',
      '$_id&token=x',
      'https://example.org',
      '../settings'
    ]) {
      expect(statementReviewUri(_base, id), isNull);
    }
  });

  test('cold tap waits for the active account and launches exactly once',
      () async {
    taps.add(_signal);
    expect(await observer.resume(failLaunch), isTrue);
    expect(links, isEmpty);
    observer.bind(await _cloud());
    await observer.resume(failLaunch);
    expect(links, [statementReviewUri(_base, _id)]);
  });

  test('ignores mismatched accounts, origins, API deployments and invalid IDs',
      () async {
    observer.bind(await _cloud());
    for (final field in _signal.keys) {
      taps.add({..._signal, field: 'other'});
      await observer.resume(failLaunch);
    }
    expect(links, isEmpty);
    await observer.openInbox();
    expect(links, [statementReviewUri(_base)]);
  });

  test('pausing defers a notification until the home has unlocked', () async {
    observer.bind(await _cloud());
    await observer.resume(failLaunch);
    observer.pause();
    taps.add(_signal);
    await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('tapAvailable')),
        (_) {});
    await observer.openInbox();
    expect(links, isEmpty);
    expect(taps, hasLength(1));
    await observer.resume(failLaunch);
    expect(links, [statementReviewUri(_base, _id)]);
  });

  testWidgets(
      'coalesces reconnects, ignores ledger events and clears after logout',
      (tester) async {
    final cloud = await _cloud();
    observer.bind(cloud);
    observer.setSupported(false);
    observer.refresh();
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls.map((e) => e.method), ['clear']);
    observer.setSupported(true);
    for (final name in [
      'connected',
      'statement_inbox_change',
      'statement_inbox_change'
    ]) {
      cloud.incoming.add(BeeCountCloudRealtimeEvent(type: name));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final refresh = calls.singleWhere((e) => e.method == 'refresh');
    expect(jsonEncode(refresh.arguments), isNot(contains('private-')));
    expect(refresh.arguments['sessionKey'],
        (cloud.auth as BeeCountCloudAuthService).sessionStorageKey);
    cloud.incoming.add(const BeeCountCloudRealtimeEvent(type: 'sync_change'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    observer.bind(null);
    await tester.pump();
    expect(calls.map((e) => e.method), ['clear', 'refresh', 'clear']);
    taps.add(_signal);
    await observer.resume(failLaunch);
    expect(links, isEmpty);
  });
}

void failLaunch() => fail('Unexpected browser failure');
