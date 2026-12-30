import 'dart:async';

import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/base_repository.dart';
import 'package:beecount/widget/widget_manager.dart';
import 'package:beecount/widget/widget_spec.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

// Hold the first real catalog query. The PNG pipeline has separate coverage.
class _ProbeRepository extends Fake implements BaseRepository {
  final reads = <int>[];

  @override
  Future<Ledger?> getLedgerById(int id) {
    reads.add(id);
    return Completer<Ledger?>().future;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('home_widget');
  late _ProbeRepository repo;
  late WidgetManager manager;
  late bool installed;

  setUp(() {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    repo = _ProbeRepository();
    manager = WidgetManager.forTesting(android: true);
    installed = false;
    PackageInfo.setMockInitialValues(
        appName: 'Warmup',
        packageName: 'widget.qa',
        version: '1',
        buildNumber: '1',
        buildSignature: '');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      expectSync(call.method, 'getInstalledWidgets');
      return [
        if (installed)
          {'androidClassName': WidgetSpec.glanceMedium.androidClassName},
      ];
    });
  });

  Future<void> update(int ledger, {bool warmUp = true}) =>
      manager.updateAllWidgetsLocalized(repo, ledger, Colors.amber,
          explicitLocale: const Locale('zh'),
          themeMode: ThemeMode.dark,
          warmUpAllSpecs: warmUp);

  testWidgets('no widgets: wait for a frame, coalesce changes and resume',
      (tester) async {
    await update(1);
    await tester.pump(const Duration(seconds: 3));
    expect(repo.reads, isEmpty);
    await update(2);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await update(2, warmUp: false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(repo.reads, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(repo.reads, [2]);
  });

  testWidgets('going home before the timer fires starts catalog preparation',
      (tester) async {
    await update(3);
    await tester.pump();
    expect(repo.reads, isEmpty);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.idle();
    expect(repo.reads, [3]);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('installing a widget during the delay refreshes it immediately',
      (tester) async {
    await update(1);
    await tester.pump();
    installed = true;
    unawaited(update(4, warmUp: false));
    await tester.idle();
    expect(repo.reads, [4]);
  });

  testWidgets('ordinary resume with no widget does not warm the catalog',
      (tester) async {
    await update(5, warmUp: false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(repo.reads, isEmpty);
  });

  testWidgets('other platforms still prepare the catalog immediately',
      (tester) async {
    manager = WidgetManager.forTesting(android: false);
    unawaited(update(6));
    await tester.idle();
    expect(repo.reads, [6]);
  });
}
