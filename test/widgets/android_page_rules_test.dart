import 'dart:convert';

import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/automation/android/bindings/page_rules_channel.dart';
import 'package:beecount/pages/automation/android/page_rules_page.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.tntlikely.beecount/page_rules');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late RuleMap state, options;
  late List<MethodCall> calls;
  late List<RuleMap> history;
  late List<RuleMap> ops;

  RuleMap sample(String hash,
          {String app = 'wechat', String page = 'success'}) =>
      {
        'app': app,
        'page': page,
        'sampleHash': hash,
        'candidates': [
          for (final entry in <String, String>{
            'amount': '¥16.80',
            'merchant': '演示商户',
            'channel': '支付方式 A',
            'time': '2026-12-29 09:10',
            'order': '••••0789',
          }.entries)
            {
              'field': entry.key,
              'selector': 's-${entry.key}',
              'label': '',
              'value': entry.value
            },
        ],
      };
  RuleMap stored() => {
        'id': 'r',
        'owner': 'local',
        'ledgerId': 1,
        'ledgerKey': 'l',
        'categoryId': 2,
        'categoryKey': 'c',
        'accountId': -3,
        'accountKey': 'a',
        'channel': '支付方式 A',
        'keyword': '',
        'enabled': true,
        'app': 'wechat',
        'page': 'success',
        'name': '微信午餐',
        'mode': 'auto',
        'verified': true,
        'sampleHash': 'hash1',
        'fields': {
          for (final e in ruleRows(sample('hash1')['candidates']))
            e['field']: e['selector']
        }
      };

  setUp(() {
    calls = [];
    ops = [];
    history = [];
    state = {
      'connected': true,
      'consented': true,
      'capturing': false,
      'notifications': true,
      'enabled': false,
      'mode': 'notify',
      'notifySuccess': true,
      'hideOnLock': true,
      'rules': [],
    };
    options = {
      'owner': 'local',
      'reviewRequired': false,
      'ledgers': [
        {
          'id': 1,
          'name': '日常',
          'key': 'l',
          'currency': 'CNY',
          'categories': [
            {'id': 2, 'name': '午餐', 'key': 'c'},
            {'id': 4, 'name': '其他', 'key': 'c2'}
          ],
          'accounts': [
            {'id': -3, 'name': '工资卡', 'key': 'a'}
          ]
        },
      ],
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'state':
          return jsonEncode(state);
        case 'consent':
          state['consented'] = true;
        case 'revoke':
          state['consented'] = false;
          state['rules'] = [];
        case 'save':
          state.addAll(jsonDecode(call.arguments));
        case 'preview':
          return jsonEncode({
            'amountCents': 1680,
            'merchant': '演示商户',
            'channel': '支付方式 A',
            'safe': true,
            'occurredAt': 1798500123000,
            'orderHash': 'example',
          });
        case 'capture':
          state['capturing'] = true;
          state.remove('sample');
        case 'cancel':
          state['capturing'] = false;
          state.remove('sample');
      }
      return true;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<RuleMap> handle(RuleMap input) async {
    ops.add(input);
    return switch (input['op']) {
      'options' => options,
      'history' => {'items': history},
      'undo' || 'confirm' || 'ignore' => history.single
        ..['status'] = {
          'undo': 'undone',
          'ignore': 'ignored',
          'confirm': 'booked'
        }[input['op']]
        ..['canUndo'] = false,
      _ => throw UnsupportedError(input['op']),
    };
  }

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
      home: PageRulesPage(operation: handle),
    ));
    await t.pumpAndSettle();
    return AppLocalizations.of(t.element(find.byType(PageRulesPage)));
  }

  Finder key(String key) => find.byKey(ValueKey(key));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> capture(WidgetTester t, RuleMap value,
      {bool tile = false}) async {
    await tap(t, key(tile ? 'rules-tile' : 'rules-capture'));
    expect(
        calls.lastWhere((e) => e.method == 'capture').arguments, tile ? 0 : 10);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    state['capturing'] = false;
    state['sample'] = value;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 280));
  }

  Future<void> pick(WidgetTester t, String field, int value) async {
    await tap(t, key('destination-$field'));
    await tap(t, key('choose-$field-$value'));
    await t.pump(const Duration(milliseconds: 240));
    await t.pumpAndSettle();
  }

  testWidgets('独立授权，取消不采集，授权后可跳到系统设置并撤回', (t) async {
    state['connected'] = state['consented'] = false;
    final l = await open(t, locale: const Locale('zh', 'TW'), scale: 1.3);
    expect(key('rules-add'), findsNothing);
    await tap(t, key('rules-consent'));
    await tap(t, find.text(l.commonCancel));
    expect(calls.any((e) => e.method == 'consent'), isFalse);
    await tap(t, key('rules-consent'));
    await tap(t, find.text(l.pageProbeAgree));
    expect(calls.any((e) => e.method == 'accessibility'), isTrue);
    expect(find.text(l.pageRulesPermission), findsOneWidget);
    await tap(t, find.text(l.pageRulesRevoke));
    await tap(t, find.widgetWithText(BeeButton, l.pageRulesRevoke));
    expect(state['consented'], false);
  });

  testWidgets('全局设置四种模式、自动入账确认和前台刷新均不保存临时样本', (t) async {
    state['sample'] = sample('private');
    options['reviewRequired'] = true;
    final l = await open(t, locale: const Locale('en'), scale: 1.25);
    expect(find.text(l.pageRulesGlobalReview), findsOneWidget);
    for (final mode in ['popup', 'silent', 'notify', 'auto']) {
      await tap(t, key('rules-mode'));
      await tap(t, key('mode-$mode'));
      if (mode == 'auto') await tap(t, find.text(l.commonConfirm));
      expect(state['mode'], mode);
    }
    await tap(t, find.text(l.pageRulesPrivate));
    expect(state['hideOnLock'], isFalse);
    expect(
        calls
            .where((e) => e.method == 'save')
            .every((e) => !(e.arguments as String).contains('private')),
        isTrue);
  });

  testWidgets('倒计时和磁贴各采一张回单，字段试算、同笔拒绝、不同付款复测、保存和启用', (t) async {
    final l = await open(t);
    await tap(t, key('rules-add'));
    await capture(t, sample('first'));
    expect(find.text(l.pageRulesPreview), findsOneWidget);
    await tap(t, key('field-merchant'));
    await tap(t, key('candidate-s-merchant'));
    await pick(t, 'category', 2);
    await pick(t, 'account', -3);
    expect(find.text(l.pageRulesVerifyHint), findsOneWidget);
    await capture(t, sample('first'), tile: true);
    expect(find.text(l.pageRulesSameSample), findsOneWidget);
    await capture(t, sample('next'));
    expect(find.text(l.pageRulesVerified), findsOneWidget);
    await tap(t, key('rules-action'));
    await tap(t, key('mode-auto'));
    await tap(t, key('rules-save'));
    await tap(t, find.text(l.commonConfirm));
    final rule = ruleRows(state['rules']).single;
    expect(rule['accountId'], -3);
    expect(rule['accountKey'], 'a');
    expect(rule['ledgerKey'], 'l');
    expect(rule['categoryKey'], 'c');
    expect(rule['sampleHash'], 'next');
    expect(rule['mode'], 'auto');
    expect(rule['verified'], isTrue);
    expect(rule['fields']['merchant'], 's-merchant');
    for (final raw in ['演示商户', '16.80', '0789', 'candidates', 'orderHash']) {
      expect(jsonEncode(rule), isNot(contains(raw)));
    }
    await tap(t, key('rules-enable'));
    expect(state['enabled'], isTrue);
    expect(ops.every((o) => o['op'] == 'options'), isTrue);
  });

  testWidgets('不可见其他用户的规则，手动改分类取消自动资格，支持暂停删除', (t) async {
    state['rules'] = [
      stored(),
      {...stored(), 'owner': 'other', 'id': 'b', 'name': '其他用户'}
    ];
    final l = await open(t);
    expect(find.text('其他用户'), findsNothing);
    await tap(t, key('rules-edit-r'));
    await pick(t, 'category', 4);
    await tap(t, key('rules-save'));
    final row = ruleRows(state['rules']).singleWhere((e) => e['id'] == 'r');
    expect(row['verified'], false);
    expect(row['sampleHash'], '');
    expect(row['categoryKey'], 'c2');
    await tap(t, key('rules-active-r'));
    expect(
        ruleRows(state['rules']).singleWhere((e) => e['id'] == 'r')['enabled'],
        false);
    await tap(t, key('rules-edit-r'));
    await tap(t, key('rules-delete'));
    await tap(t, find.widgetWithText(BeeButton, l.commonDelete));
    expect(ruleRows(state['rules']).single['id'], 'b');
  });

  testWidgets('详情默认静默，保存前重新校验账本与分类，失效时保留编辑页', (t) async {
    final l = await open(t);
    await tap(t, key('rules-add'));
    await capture(t, sample('details', app: 'alipay', page: 'detail'));
    expect(find.text(l.pageRulesSilent), findsOneWidget);
    await tap(t, key('rules-action'));
    expect(key('mode-auto'), findsNothing);
    await tap(t, key('mode-silent'));
    await pick(t, 'category', 2);
    options = {'owner': 'local', 'ledgers': []};
    await tap(t, key('rules-save'));
    expect(state['rules'], isEmpty);
    expect(key('rules-save'), findsOneWidget);
  });

  testWidgets('历史支持确认、忽略与二次确认撤销', (t) async {
    history = [
      {
        'taskId': 'abc',
        'status': 'pending',
        'amountCents': 2800,
        'app': 'wechat',
        'page': 'success',
        'canConfirm': true,
        'category': '餐饮',
        'account': '现金',
        'merchant': '测试咖啡',
      }
    ];
    final l = await open(t);
    await tap(t, find.text(l.pageRulesHistory));
    await tap(t, find.text(l.pageRulesConfirm));
    expect(history.single['status'], 'booked');
    history.single['canUndo'] = true;
    await tap(t, find.byTooltip(l.pageProbeRefresh));
    await tap(t, find.text(l.pageRuleUndo));
    expect(history.single['status'], 'booked');
    await tap(t, find.widgetWithText(BeeButton, l.pageRuleUndo));
    expect(history.single['status'], 'undone');
    history.single['status'] = 'pending';
    await tap(t, find.byTooltip(l.pageProbeRefresh));
    await tap(t, find.text(l.pageRulesIgnore));
    expect(history.single['status'], 'ignored');
  });
}
