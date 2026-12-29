import 'dart:convert';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/automation/android/page_probe_page.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.tntlikely.beecount/page_probe');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late Map<String, Object> state;
  late List<Map<String, Object>> reports;
  late bool available;
  String? clipboard;
  Map<String, Object> receipt() => {
        'capturedAt': 1798500123000,
        'app': 'wechat',
        'sdk': 35,
        'version': '8.0.53',
        'trigger': 'tile',
        'status': 'ok',
        'page': 'success',
        'total': 8,
        'readable': 6,
        'empty': 2,
        'withId': 3,
        'web': true,
        'merged': true,
        'truncated': false,
        'counts': {
          'paid': 1,
          'status': 1,
          'merchant': 1,
          'order': 1,
          'raw': 'not-for-export'
        },
        'hits': [
          {
            'field': 'paid',
            'node': 3,
            'parent': 2,
            'source': 'text',
            'id': true,
            'kind': 'view',
            'via': 'merged',
            'raw': 'not-for-export'
          },
          {'field': 'not-for-export', 'node': 4},
        ],
        'rawText': 'not-for-export',
      };
  setUp(() {
    available = true;
    calls = [];
    clipboard = null;
    reports = [];
    state = {
      'consented': true,
      'enabled': true,
      'connected': true,
      'remainingMs': 0,
      'sdk': 35,
      'reports': reports
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (!available) throw MissingPluginException();
      switch (call.method) {
        case 'status':
          return state;
        case 'grantConsent':
          state['consented'] = true;
        case 'revokeConsent':
          state['consented'] = state['enabled'] = state['connected'] = false;
          reports.clear();
        case 'arm':
          state['remainingMs'] = call.arguments['seconds'] * 1000;
          return true;
        case 'cancel':
          state['remainingMs'] = 0;
        case 'label':
          final report = reports.firstWhere(
              (it) => it['capturedAt'] == call.arguments['capturedAt']);
          report['actualPage'] = call.arguments['actualPage'];
        case 'clear':
          reports.clear();
        case 'addTile':
          return true;
        default:
          break;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = call.arguments['text'];
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });
  Future<AppLocalizations> open(WidgetTester t,
      {Locale locale = const Locale('zh'), double scale = 1.0}) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: beeTheme(brightness: Brightness.dark)
          .copyWith(platform: TargetPlatform.android),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: const PageProbePage(),
    ));
    await t.pumpAndSettle();
    return AppLocalizations.of(t.element(find.byType(PageProbePage)));
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> resume(WidgetTester t) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
  }

  testWidgets('服务已启用也须主动同意，取消无副作用，设置返回后刷新', (t) async {
    state['consented'] = false;
    final l = await open(t);
    expect(find.text(l.pageProbeStart), findsNothing);
    await tap(t, find.text(l.pageProbeEnable));
    expect(find.text(l.pageProbeConsentBody), findsOneWidget);
    await tap(t, find.text(l.commonCancel));
    expect(calls.map((c) => c.method), ['status']);
    state['enabled'] = state['connected'] = false;
    await tap(t, find.text(l.pageProbeEnable));
    await tap(t, find.text(l.pageProbeAgree));
    expect(calls.map((c) => c.method),
        ['status', 'grantConsent', 'openSettings', 'status']);
    expect(find.text(l.pageProbeSettings), findsOneWidget);
    state['enabled'] = state['connected'] = true;
    await resume(t);
    expect(find.text(l.pageProbeReady), findsOneWidget);
    await tap(t, find.text(l.pageProbeTileAdd));
    expect(calls.where((c) => c.method == 'addTile').length, 1);
    expect(calls.where((c) => c.method == 'arm'), isEmpty);
  });
  testWidgets('倒计时可取消，后台返回可见单次报告', (t) async {
    final l = await open(t);
    await tap(t, find.text(l.pageProbeSeconds(20)));
    await tap(t, find.text(l.pageProbeStart));
    expect(
        calls.singleWhere((c) => c.method == 'arm').arguments, {'seconds': 20});
    expect(find.text(l.pageProbeCountdown(20)), findsOneWidget);
    state['remainingMs'] = 19000;
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text(l.pageProbeCountdown(19)), findsOneWidget);
    await tap(t, find.text(l.commonCancel));
    expect(calls.where((c) => c.method == 'cancel').length, 1);
    await tap(t, find.text(l.pageProbeStart));
    state['remainingMs'] = 0;
    reports.add(receipt());
    await resume(t);
    expect(find.text(l.pageProbeReadable(6, 8)), findsOneWidget);
    expect(calls.where((c) => c.method == 'arm').length, 2);
  });
  testWidgets('历史标注、复制单份和全部均只含白名单字段，清空须确认', (t) async {
    reports.addAll([
      receipt(),
      {
        'capturedAt': 1798500122000,
        'app': 'alipay',
        'trigger': 'timer',
        'status': 'blocked'
      }
    ]);
    final l = await open(t, locale: const Locale('zh', 'TW'), scale: 1.35);
    expect(find.text(l.pageProbeBlocked), findsOneWidget);
    await tap(t, find.text(l.pageProbeReadable(6, 8)));
    await tap(t, find.text(l.pageProbeDetailPage));
    expect(reports.first['actualPage'], 'detail');
    await tap(t, find.text(l.pageProbeCopy));
    expect(clipboard, isNot(contains('not-for-export')));
    final report = (jsonDecode(clipboard!)['reports'] as List).single;
    expect(report['app'], 'wechat');
    expect(report['version'], '8.0.53');
    expect(report['actualPage'], 'detail');
    expect(report['page'], 'success');
    expect(report['counts']['paid'], 1);
    expect(report['hits'].single['node'], 3);
    await tap(t, find.text(l.pageProbeCopyAll));
    expect(jsonDecode(clipboard!)['reports'], hasLength(2));
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await tap(t, find.text(l.logCenterClear));
    await tap(t, find.text(l.commonCancel));
    expect(reports, hasLength(2));
    await tap(t, find.text(l.logCenterClear));
    await tap(
        t,
        find.descendant(
            of: find.byType(BeeDialog), matching: find.text(l.logCenterClear)));
    expect(reports, isEmpty);
    expect(find.text(l.pageProbeEmpty), findsOneWidget);
  });
  testWidgets('旧系统隐藏磁贴请求，英文大字可撤回并删除记录', (t) async {
    state['sdk'] = 24;
    reports.add(receipt()..['readable'] = 0);
    final l = await open(t, locale: const Locale('en'), scale: 1.4);
    expect(find.text(l.pageProbeTileAdd), findsNothing);
    expect(find.text(l.pageProbeTileHelp), findsOneWidget);
    expect(find.text(l.pageProbeUnreadable), findsOneWidget);
    state['sdk'] = 23;
    await resume(t);
    expect(find.text(l.pageProbeTileHelp), findsNothing);
    await tap(t, find.text(l.pageProbeRevoke));
    await tap(
        t,
        find.descendant(
            of: find.byType(BeeButton),
            matching: find.text(l.pageProbeRevoke)));
    expect(reports, isEmpty);
    expect(find.text(l.pageProbeEnable), findsOneWidget);
    expect(find.text(l.pageProbeStart), findsNothing);
    await tap(t, find.text(l.pageProbeEnable));
    expect(find.text(l.pageProbeConsentBody), findsOneWidget);
    await tap(t, find.text(l.commonCancel));
  });
  testWidgets('原生不可用时禁用触发，允许重试', (t) async {
    available = false;
    final l = await open(t);
    expect(find.text(l.pageProbeUnavailable), findsOneWidget);
    expect(find.text(l.pageProbeStart), findsNothing);
    available = true;
    await tap(t, find.text(l.helpCenterRetry));
    expect(find.text(l.pageProbeStart), findsOneWidget);
  });
}
