import 'dart:async';

import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/cloud/sync/sync_engine.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_fakes/fake_beecount_cloud_provider.dart';

// Hold the response after the server took its snapshot. Later changes can
// only be observed by a fresh pull, never by joining the original request.
class _SlowCloud extends FakeBeeCountCloudProvider {
  final started = Completer<void>();
  final release = Completer<void>();
  bool failFirst = false;

  @override
  Future<BeeCountCloudPullResult> pullChanges({
    int? since,
    int limit = 1000,
    int recentLimit = 0,
    bool persistCursor = true,
  }) async {
    final page = await super.pullChanges(
      since: since,
      limit: limit,
      recentLimit: recentLimit,
      persistCursor: persistCursor,
    );
    if (pullCalls.length == 1) {
      started.complete();
      await release.future;
      if (failFirst) throw Exception('interrupted');
    }
    return page;
  }

  void addTag(String name) => pushFakeChange(
        entityType: 'tag',
        entitySyncId: name,
        payload: {'name': name},
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> pastDebounce() =>
      Future<void>.delayed(const Duration(milliseconds: 1100));
  const change =
      BeeCountCloudRealtimeEvent(type: 'sync_change', ledgerId: 'L1');
  const restore = BeeCountCloudRealtimeEvent(type: 'backup_restore');
  late BeeDatabase db;
  late _SlowCloud cloud;
  late SyncEngine engine;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    final tracker = ChangeTracker(db);
    cloud = _SlowCloud()..addTag('before');
    engine = SyncEngine(
      db: db,
      repo: LocalRepository(db, changeTracker: tracker),
      changeTracker: tracker,
      provider: cloud,
    )..startListeningRealtime();
  });

  tearDown(() async {
    if (!cloud.release.isCompleted) cloud.release.complete();
    await engine.dispose();
    await db.close();
  });

  for (final manual in [false, true]) {
    test(
        'WS burst during ${manual ? "manual" : "automatic"} pull '
        'runs once from the committed cursor', () async {
      final latest = engine.events.firstWhere(
          (event) => event is PullCompleted && event.ledgerId == 'L2');
      if (manual) {
        unawaited(engine.pull(''));
      } else {
        cloud.emitRealtimeEvent(change);
      }
      await cloud.started.future;
      cloud
        ..addTag('after')
        ..emitRealtimeEvent(change)
        ..emitRealtimeEvent(const BeeCountCloudRealtimeEvent(
            type: 'sync_change', ledgerId: 'L2'));
      if (manual) cloud.emitRealtimeEvent(restore);
      await pastDebounce();
      expect(cloud.pullCalls, hasLength(1));
      cloud.release.complete();
      final event = await latest.timeout(const Duration(seconds: 2));
      expect(cloud.pullCalls.map((call) => call.since), [0, 1]);
      expect(await engine.appCursor.read(), 2);
      expect((await db.select(db.tags).get()).map((tag) => tag.syncId),
          unorderedEquals(['before', 'after']));
      expect((event as PullCompleted).applied, 1);
    });
  }

  test('backup_restore without a ledger survives a failed pull', () async {
    final completed =
        engine.events.firstWhere((event) => event is PullCompleted);
    cloud
      ..failFirst = true
      ..emitRealtimeEvent(change);
    await cloud.started.future;
    cloud.emitRealtimeEvent(restore);
    await pastDebounce();
    cloud.release.complete();
    await completed.timeout(const Duration(seconds: 2));
    expect(cloud.pullCalls.map((call) => call.since), [0, 0]);
    expect(await engine.appCursor.read(), 1);
  });

  test('stopListeningRealtime discards already debounced events', () async {
    final completed =
        engine.events.firstWhere((event) => event is PullCompleted);
    cloud.emitRealtimeEvent(change);
    await cloud.started.future;
    cloud.emitRealtimeEvent(change);
    await pastDebounce();
    engine.stopListeningRealtime();
    cloud.release.complete();
    await completed.timeout(const Duration(seconds: 2));
    await pastDebounce();
    expect(cloud.pullCalls, hasLength(1));
  });
}
