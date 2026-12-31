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
  VoidCallback? afterStateRead;

  RuleMap sample(String hash,
          {String app = 'wechat',
          String page = 'success',
          bool inferred = false}) =>
      {
        'app': app,
        'page': page,
        if (inferred) 'inferredDetail': true,
        'sampleHash': hash,
        'candidates': [
          for (final entry in <String, String>{
            'amount': '¥16.80',
            if (!inferred || app == 'wechat') 'merchant': '演示商户',
            if (!inferred) 'channel': '支付方式 A',
            'time': '2026-12-29 09:10',
            if (!inferred) 'order': '••••0789',
          }.entries)
            {
              'field': entry.key,
              'selector': 's-${entry.key}',
              if (entry.key == 'amount' && page == 'success') 'paid': true,
              'label': '',
              'value': entry.value
            },
        ],
      };
  RuleMap picked(String hash,
          {List<String> fields = const ['amount', 'time'],
          bool inferred = false}) =>
      {
        ...sample(hash,
            page: inferred ? 'detail' : 'success', inferred: inferred),
        'capturedAt': DateTime.now().millisecondsSinceEpoch,
        'pickedFields': {for (final field in fields) field: 's-$field'},
        'point': 'private-position',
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
    afterStateRead = null;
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
            {'id': -3, 'name': '工商银行', 'key': 'a'},
            {'id': 9, 'name': '中行卡', 'key': 'bank'}
          ]
        },
      ],
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'state':
          final response = jsonEncode(state);
          final afterRead = afterStateRead;
          afterStateRead = null;
          afterRead?.call();
          return response;
        case 'consent':
          state['consented'] = true;
        case 'revoke':
          state['consented'] = false;
          state['rules'] = [];
        case 'save':
          state.addAll(jsonDecode(call.arguments));
          state.remove('sample');
        case 'preview':
          if (state['sample']?['inferredDetail'] == true) {
            return jsonEncode({
              'amountCents': 1680,
              'safe': false,
              'reason': 'history',
              'occurredAt': 1798500123000,
            });
          }
          final fields = jsonDecode(call.arguments)['fields'];
          final channel = ruleRows(state['sample']?['candidates'])
              .where((e) => e['selector'] == fields['channel'])
              .firstOrNull;
          return jsonEncode({
            'amountCents': 1680,
            'merchant': '演示商户',
            'channel': channel?['value'] ?? '',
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

  Future<void> capture(WidgetTester t, RuleMap? value,
      {bool tile = false, String issue = ''}) async {
    await tap(t, key(tile ? 'rules-tile' : 'rules-capture'));
    expect(
        calls.lastWhere((e) => e.method == 'capture').arguments, tile ? 0 : 10);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    state['capturing'] = false;
    state['sample'] = value;
    state['issue'] = issue;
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

  Future<void> enter(WidgetTester t, String field, String value) async {
    await t.ensureVisible(key(field));
    await t.enterText(key(field), value);
    await t.pumpAndSettle();
  }

  RuleMap withReceiptCategory(RuleMap sample, String category) {
    (sample['candidates'] as List).add({
      'field': 'category',
      'label': '交易分类',
      'selector': 's-category',
      'value': category,
    });
    return sample;
  }

  testWidgets('规则录制前列明回单字段和记账必填项，点选回单分类可映射到本地分类', (t) async {
    final l = await open(t);
    await tap(t, key('rules-add'));
    expect(find.text(l.pageRulesReceiptChecklist), findsOneWidget);
    expect(find.text(l.pageRulesLocalChecklist), findsOneWidget);
    await capture(
        t,
        withReceiptCategory(
            picked('category', fields: ['amount', 'category', 'time']), '美食'),
        tile: true);
    for (final field in [
      'amount',
      'category',
      'merchant',
      'channel',
      'time',
      'order'
    ]) {
      expect(key('field-$field'), findsOneWidget);
    }
    expect(find.text(l.pageRulesReceiptCategoryHint), findsOneWidget);
    expect(find.text('交易分类 · 美食'), findsOneWidget);
    await pick(t, 'category', 2);
    await tap(t, key('rules-save'));
    final saved = ruleRows(state['rules']).single;
    expect(saved['receiptCategory'], '美食');
    expect(saved['fields']['category'], 's-category');
    expect(saved['categoryKey'], 'c');
    expect(find.textContaining('美食 → 午餐'), findsOneWidget);
  });

  testWidgets('回单分类位置相同但值改变时，旧复测失效', (t) async {
    final rule = stored()..['receiptCategory'] = '美食';
    rule['fields']['category'] = 's-category';
    state['rules'] = [rule];
    final l = await open(t);
    await tap(t, key('rules-edit-r'));
    expect(find.text('美食'), findsOneWidget);
    final fields = (rule['fields'] as Map).keys.cast<String>().toList();
    await capture(t, withReceiptCategory(picked('new', fields: fields), '购物'),
        tile: true);
    expect(find.text(l.pageRulesVerified), findsNothing);
    expect(find.text(l.pageRulesVerifyHint), findsOneWidget);
    await capture(t, withReceiptCategory(picked('more', fields: fields), '购物'),
        tile: true);
    expect(find.text(l.pageRulesVerified), findsOneWidget);
  });

  testWidgets('倒计时不自动限定回单分类，切换账本前也能看到所有本地选项', (t) async {
    final ledger = ruleRows(options['ledgers']).first;
    options['ledgers'] = [
      ledger,
      {...ledger, 'id': 2, 'key': 'another'}
    ];
    final l = await open(t);
    await tap(t, key('rules-add'));
    await capture(t, withReceiptCategory(sample('timer'), '购物'));
    expect(find.text(l.pageRulesReceiptCategoryHint), findsNothing);
    for (final field in ['ledger', 'category', 'account']) {
      expect(key('destination-$field'), findsOneWidget);
    }
    await pick(t, 'ledger', 1);
    await pick(t, 'category', 4);
    await tap(t, key('field-category'));
    await tap(t, key('candidate-s-category'));
    expect(find.text(l.pageRulesReceiptCategoryHint), findsOneWidget);
    await tap(t, key('field-category'));
    await tap(t, find.text(l.pageRulesUnbound).last);
    await tap(t, key('rules-save'));
    final saved = ruleRows(state['rules']).single;
    expect(saved['fields'].containsKey('category'), isFalse);
    expect(saved.containsKey('receiptCategory'), isFalse);
    expect(saved['categoryKey'], 'c2');
  });

  testWidgets('复制规则只创建编辑副本，不采集也能修改付款方式，保存后按账户区分', (t) async {
    final source = {
      ...stored(),
      'accountId': 9,
      'accountKey': 'bank',
      'channel': '中国银行（6789）',
      'keyword': 'Shop',
    };
    state['rules'] = [source];
    final l = await open(t);
    expect(find.textContaining('中国银行（6789） → 中行卡'), findsOneWidget);
    await tap(t, key('rules-copy-r'));
    expect(find.text(l.pageRulesCopyHint), findsOneWidget);
    expect(find.textContaining(l.pageRulesCopySuffix), findsWidgets);
    expect(key('rules-delete'), findsNothing);
    expect(find.text(l.pageRulesNoAccount), findsOneWidget);
    expect(find.text(l.pageRulesVerified), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(calls.where((e) => e.method == 'save'), isEmpty);
    expect(state['rules'], [source]);
    await tap(t, key('rules-copy-r'));
    await enter(t, 'rules-name', '工商银行午餐');
    await enter(t, 'rules-channel', '中国银行 (6789)');
    await pick(t, 'account', -3);
    expect(find.text(l.pageRulesDuplicate), findsOneWidget);
    await tap(t, key('rules-save'));
    expect(state['rules'], [source]);
    await enter(t, 'rules-channel', '工商银行（1234）');
    expect(find.text(l.pageRulesNoAccount), findsOneWidget);
    await pick(t, 'account', -3);
    await tap(t, key('rules-save'));
    final saved = ruleRows(state['rules']);
    expect(saved, hasLength(2));
    expect(saved.first, source);
    final copy = saved.last;
    expect(copy['id'], isNot(source['id']));
    expect(copy['name'], '工商银行午餐');
    for (final field in [
      'fields',
      'page',
      'app',
      'ledgerKey',
      'categoryKey',
      'keyword'
    ]) {
      expect(copy[field], source[field]);
    }
    expect(copy['channel'], '工商银行（1234）');
    expect(copy['accountId'], -3);
    expect(copy['mode'], 'notify');
    expect(copy['verified'], isFalse);
    expect(copy['sampleHash'], isEmpty);
    expect(calls.any((c) => c.method == 'capture'), isFalse);
    expect(find.textContaining('工商银行（1234） → 工商银行'), findsOneWidget);
  });

  testWidgets('复制默认规则清除默认账户，相同条件只能保留一条宽泛规则', (t) async {
    final fallback = {
      ...stored(),
      'defaultAccount': true,
      'mode': 'notify',
      'verified': false,
      'sampleHash': '',
      'keyword': 'Shop',
    };
    state['rules'] = [fallback];
    final l = await open(t, locale: const Locale('en'), scale: 1.25);
    await tap(t, key('rules-copy-r'));
    expect(key('rules-default-account'), findsNothing);
    await enter(t, 'rules-keyword', 'shop');
    expect(find.text(l.pageRulesDuplicate), findsOneWidget);
    await tap(t, key('rules-save'));
    expect(state['rules'], [fallback]);
    await enter(t, 'rules-keyword', 'Cafe');
    await tap(t, key('rules-save'));
    final copy = ruleRows(state['rules']).last;
    expect(copy['accountId'], 0);
    expect(copy['accountKey'], isEmpty);
    expect(copy.containsKey('defaultAccount'), isFalse);
    expect(copy['keyword'], 'Cafe');
    expect(copy['name'], contains(l.pageRulesCopySuffix));
  });

  testWidgets('默认规则能与不同渠道并存，旧冲突可直接停用且不能再次启用', (t) async {
    final fallback = {
      ...stored(),
      'id': 'default',
      'defaultAccount': true,
      'mode': 'notify',
      'verified': false,
      'sampleHash': '',
    };
    state['rules'] = [
      fallback,
      stored(),
      {...stored(), 'id': 'b', 'channel': '支付方式 B', 'enabled': false},
      {...stored(), 'id': 'old', 'channel': '支付方式a'},
    ];
    await open(t);
    bool enabled(String id) =>
        ruleRows(state['rules']).singleWhere((r) => r['id'] == id)['enabled'];
    await tap(t, key('rules-active-old'));
    expect(enabled('old'), isFalse);
    await tap(t, key('rules-active-old'));
    expect(enabled('old'), isFalse);
    await tap(t, key('rules-active-b'));
    expect(enabled('b'), isTrue);
    expect(enabled('default'), isTrue);
    expect(enabled('r'), isTrue);
  });

  testWidgets('付款方式输入拒绝完整卡号、长数字、密码、验证码和多行，改名后清除映射与复测', (t) async {
    state['rules'] = [stored()];
    final l = await open(t, locale: const Locale('zh', 'TW'));
    await tap(t, key('rules-edit-r'));
    for (final invalid in [
      '银行 1111 2222 3333 4444',
      '银行１２３４５',
      '密码1234',
      'PIN 1234',
      'https://example.invalid',
      '驗證碼 ABC',
      '银行\n尾号1234',
      '1234',
      ''
    ]) {
      await enter(t, 'rules-channel', invalid);
      expect(find.text(l.pageRulesChannelInvalid), findsOneWidget);
    }
    await tap(t, key('rules-save'));
    expect(calls.where((e) => e.method == 'save'), isEmpty);
    await enter(t, 'rules-channel', '工商银行尾号 9876');
    await tap(t, key('rules-save'));
    final rule = ruleRows(state['rules']).single;
    expect(rule['channel'], '工商银行尾号 9876');
    expect(rule['accountId'], 0);
    expect(rule['verified'], isFalse);
    expect(rule['sampleHash'], isEmpty);
  });

  testWidgets('倒计时重采后仅允许用户主动采用同一元素的新付款方式', (t) async {
    state['rules'] = [stored()];
    await open(t);
    await tap(t, key('rules-edit-r'));
    final next = sample('timer');
    final method = ruleRows(next['candidates'])
        .singleWhere((r) => r['field'] == 'channel');
    method['value'] = '工商银行';
    method['selector'] = 'other';
    await capture(t, next);
    expect(key('rules-use-sample-channel'), findsNothing);
    method['selector'] = 's-channel';
    await capture(t, next);
    String text() => t.widget<BeeField>(key('rules-channel')).controller!.text;
    expect(text(), '支付方式 A');
    await tap(t, key('rules-use-sample-channel'));
    expect(text(), '工商银行');
    await tap(t, key('rules-save'));
    final rule = ruleRows(state['rules']).single;
    expect(rule['channel'], '工商银行');
    expect(rule['accountId'], 0);
  });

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
    expect(find.text(l.pageRulesTileHint), findsOneWidget);
    await tap(t, key('rules-add'));
    await capture(t, sample('first'));
    expect(find.text(l.pageRulesPreview), findsOneWidget);
    expect(find.text(l.pageProbePaid), findsOneWidget);
    expect(find.text(l.pageRulesCheckAmount), findsNothing);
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
    expect(rule.containsKey('inferredDetail'), isFalse);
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

  for (final app in ['wechat', 'alipay']) {
    testWidgets('$app 无标题详情须核对金额，仅待确认，保存后复测不混用有标题详情', (t) async {
      state['mode'] = 'auto';
      final l = await open(t,
          locale: app == 'wechat' ? const Locale('zh') : const Locale('en'),
          scale: 1.25);
      final receipt =
          sample('private', app: app, page: 'detail', inferred: true);
      await tap(t, key('rules-add'));
      await capture(t, receipt, tile: app == 'wechat');
      expect(find.text(l.pageRulesInferredDetailHint), findsOneWidget);
      expect(find.text(l.pageRulesDetailsHint), findsNothing);
      expect(find.text(l.importFieldAmount), findsOneWidget);
      expect(find.text(l.pageProbePaid), findsNothing);
      expect(find.text(l.pageRulesCheckAmount), findsOneWidget);
      expect(find.text(l.pageRulesSilent), findsOneWidget);
      expect(find.text(l.pageRulesVerified), findsNothing);
      await tap(t, key('rules-action'));
      expect(key('mode-auto'), findsNothing);
      await tap(t, key('mode-silent'));
      await pick(t, 'category', 2);
      await tap(t, key('rules-save'));
      final rule = ruleRows(state['rules']).single;
      expect(rule['page'], 'detail');
      expect(rule['inferredDetail'], isTrue);
      expect(rule['mode'], 'silent');
      expect(rule['verified'], isFalse);
      expect(rule['sampleHash'], isEmpty);
      expect(rule['fields'], {
        'amount': 's-amount',
        if (app == 'wechat') 'merchant': 's-merchant',
        'time': 's-time',
      });
      expect(jsonEncode(rule), isNot(contains('16.80')));
      await tap(t, key('rules-edit-${rule['id']}'));
      expect(find.text(l.pageRulesInferredDetailHint), findsOneWidget);
      expect(find.text(l.pageRulesPreview), findsNothing);
      final before = calls.where((call) => call.method == 'preview').length;
      await capture(t, sample('normal', app: app, page: 'detail'));
      expect(find.text(l.pageRulesDifferentPage), findsOneWidget);
      expect(
          calls.where((call) => call.method == 'preview'), hasLength(before));
      await capture(t, receipt);
      expect(find.text(l.pageRulesDifferentPage), findsNothing);
      final preview = calls.lastWhere((call) => call.method == 'preview');
      expect(jsonDecode(preview.arguments)['inferredDetail'], isTrue);
      await tap(t, key('rules-save'));
      expect(ruleRows(state['rules']).single['inferredDetail'], isTrue);
    });
  }

  testWidgets('有标题的详情规则拒绝无标题样本，保留原标记', (t) async {
    final l = await open(t, locale: const Locale('zh', 'TW'));
    await tap(t, key('rules-add'));
    await capture(t, sample('normal', page: 'detail'));
    await pick(t, 'category', 2);
    await capture(t, sample('inferred', page: 'detail', inferred: true));
    expect(find.text(l.pageRulesDifferentPage), findsOneWidget);
    expect(find.text(l.pageRulesInferredDetailHint), findsNothing);
    await tap(t, key('rules-save'));
    expect(
        ruleRows(state['rules']).single.containsKey('inferredDetail'), isFalse);
  });

  testWidgets('从磁贴直接点选后添加规则，仅带入所选字段，无付款方式可主动指定默认账户', (t) async {
    final sample = picked('private');
    state['mode'] = 'auto';
    state['sample'] = sample;
    final snapshot = PageRulesSnapshot(state, includeSample: false);
    expect(snapshot.pickedAt, sample['capturedAt']);
    expect(snapshot.sample, isNull);
    final l = await open(t);
    expect(find.text(l.pageRulesPickedReady), findsOneWidget);
    expect(calls.where((call) => call.method == 'preview'), isEmpty);
    await tap(t, key('rules-add'));
    expect(calls.where((call) => call.method == 'capture'), isEmpty);
    expect(find.text(l.pageRulesPickedApplied), findsOneWidget);
    final first =
        jsonDecode(calls.lastWhere((c) => c.method == 'preview').arguments);
    expect(first['fields'], sample['pickedFields']);
    expect(first['channel'], '');
    await pick(t, 'category', 2);
    await pick(t, 'account', -3);
    expect(find.text(l.pageRulesNoChannel), findsOneWidget);
    expect(t.widget<BeeToggleRow>(key('rules-default-account')).value, isFalse);
    await tap(t, key('rules-save'));
    expect(state['rules'], isEmpty);
    await tap(t, key('rules-default-account'));
    await tap(t, key('rules-action'));
    expect(key('mode-auto'), findsNothing);
    await tap(t, key('mode-inherit'));
    await tap(t, key('rules-save'));
    final rule = ruleRows(state['rules']).single;
    expect(rule['fields'], sample['pickedFields']);
    expect(rule['accountId'], -3);
    expect(rule['accountKey'], 'a');
    expect(rule['defaultAccount'], isTrue);
    expect(rule['verified'], isFalse);
    expect(rule['sampleHash'], isEmpty);
    expect(rule['mode'], 'inherit');
    expect(find.text(l.pageRulesPickedReady), findsNothing);
    for (final raw in [
      'private',
      'pickedFields',
      'capturedAt',
      'candidates',
      '工商银行'
    ]) {
      expect(jsonEncode(rule), isNot(contains(raw)));
    }
    await tap(t, key('rules-edit-${rule['id']}'));
    expect(t.widget<BeeToggleRow>(key('rules-default-account')).value, isTrue);
    expect(find.text('工商银行'), findsOneWidget);
    await tap(t, key('destination-account'));
    await tap(t, find.text(l.pageRulesNoAccount));
    await tap(t, key('rules-save'));
    final cleared = ruleRows(state['rules']).single;
    expect(cleared.containsKey('defaultAccount'), isFalse);
    expect(cleared['accountId'], 0);
  });

  testWidgets('点选中国银行后可不关联，也可映射到中行卡，切至默认账户时不再显示映射', (t) async {
    final receipt =
        picked('bank-sample', fields: ['amount', 'time', 'channel']);
    ruleRows(receipt['candidates'])
        .singleWhere((r) => r['field'] == 'channel')['value'] = '中国银行';
    state['sample'] = receipt;
    final l = await open(t);
    await tap(t, key('rules-add'));
    await pick(t, 'category', 2);
    expect(find.text(l.pageRulesNoAccount), findsOneWidget);
    await tap(t, key('rules-save'));
    final unlinked = ruleRows(state['rules']).single;
    expect(unlinked['channel'], '中国银行');
    expect(unlinked['accountId'], 0);
    expect(unlinked.containsKey('defaultAccount'), isFalse);
    await tap(t, key('rules-edit-${unlinked['id']}'));
    await pick(t, 'account', 9);
    final mapping = find.text(l.pageRulesMappedAccount('中国银行', '中行卡'));
    expect(mapping, findsOneWidget);
    await tap(t, key('rules-default-account'));
    expect(mapping, findsNothing);
    await tap(t, key('rules-default-account'));
    expect(mapping, findsOneWidget);
    await tap(t, key('rules-save'));
    final mapped = ruleRows(state['rules']).single;
    expect(mapped['fields']['channel'], 's-channel');
    expect(mapped['channel'], '中国银行');
    expect(mapped['accountId'], 9);
    expect(mapped['accountKey'], 'bank');
    expect(mapped.containsKey('defaultAccount'), isFalse);
    await tap(t, key('rules-edit-${mapped['id']}'));
    expect(mapping, findsOneWidget);
  });

  Future<void> returnFromTile(WidgetTester t, void Function() update) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    update();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
  }

  testWidgets('空白编辑器返回时带入本次直接点选，不要求先采集，也不覆盖已有编辑', (t) async {
    final l = await open(t);
    await tap(t, key('rules-add'));
    await returnFromTile(t, () => state['sample'] = picked('direct'));
    expect(find.text(l.pageRulesPickedApplied), findsOneWidget);
    expect(calls.any((c) => c.method == 'capture'), isFalse);
    final preview = calls.singleWhere((c) => c.method == 'preview');
    expect(jsonDecode(preview.arguments)['fields'],
        {'amount': 's-amount', 'time': 's-time'});
    await pick(t, 'category', 2);
    final count = calls.length;
    await returnFromTile(t,
        () => state['sample'] = picked('later', fields: ['amount', 'channel']));
    expect(calls, hasLength(count));
    expect(find.text('午餐'), findsOneWidget);
    expect(find.text('2026-12-29 09:10'), findsOneWidget);
  });

  testWidgets('空白编辑器不带入采集失败、已过期、未点选或读取时被替换的样本', (t) async {
    final l = await open(t);
    await tap(t, key('rules-add'));
    await returnFromTile(t, () => state['sample'] = sample('timer'));
    await returnFromTile(
        t,
        () => state['sample'] = picked('expired')
          ..['capturedAt'] = DateTime.now().millisecondsSinceEpoch - 300001);
    await returnFromTile(t, () {
      state['issue'] = 'picker';
      state['sample'] = picked('failed');
    });
    await returnFromTile(t, () {
      state['issue'] = '';
      state['sample'] = picked('original');
      afterStateRead = () => state['sample'] = picked('replacement')
        ..['capturedAt'] = state['sample']['capturedAt'] + 1;
    });
    expect(find.text(l.pageRulesSampleExpired), findsOneWidget);
    expect(find.text(l.pageRulesPickedApplied), findsNothing);
    expect(key('rules-tile'), findsOneWidget);
    expect(calls.any((c) => ['preview', 'save', 'cancel'].contains(c.method)),
        isFalse);
  });

  testWidgets('已有规则编辑器从后台恢复不自动使用新磁贴样本', (t) async {
    state['rules'] = [stored()];
    final l = await open(t);
    await tap(t, key('rules-edit-r'));
    await returnFromTile(t, () => state['sample'] = picked('direct'));
    expect(find.text(l.pageRulesPickedApplied), findsNothing);
    expect(find.text(l.pageRulesVerified), findsOneWidget);
    expect(calls.any((c) => c.method == 'preview'), isFalse);
  });

  testWidgets('放弃点选结果后规则列表不再提示旧样本', (t) async {
    state['sample'] = picked('abandoned');
    final l = await open(t);
    await tap(t, key('rules-add'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, find.widgetWithText(BeeButton, l.commonConfirm));
    expect(state['sample'], isNull);
    expect(state['rules'], isEmpty);
    expect(find.text(l.pageRulesPickedReady), findsNothing);
  });

  testWidgets('重新点选替换原规则字段，保留同渠道映射并重新复测，更换渠道后清除旧映射', (t) async {
    state['rules'] = [stored()];
    final l = await open(t);
    await tap(t, key('rules-edit-r'));
    const fields = ['amount', 'channel', 'time', 'order'];
    await capture(t, picked('second', fields: fields), tile: true);
    expect(find.text(l.pageRulesVerified), findsNothing);
    expect(find.text(l.pageRulesVerifyHint), findsOneWidget);
    expect(find.textContaining('工商银行'), findsWidgets);
    await capture(t, picked('third', fields: fields), tile: true);
    expect(find.text(l.pageRulesVerified), findsOneWidget);
    final next = picked('fourth', fields: fields);
    ruleRows(next['candidates'])
        .singleWhere((r) => r['field'] == 'channel')['value'] = '支付方式 B';
    await capture(t, next, tile: true);
    expect(find.text(l.pageRulesVerified), findsNothing);
    await tap(t, key('rules-save'));
    final rule = ruleRows(state['rules']).single;
    expect(rule['fields'], next['pickedFields']);
    expect(rule['channel'], '支付方式 B');
    expect(rule['accountId'], 0);
    expect(rule['verified'], isFalse);
    expect(rule['sampleHash'], isEmpty);
  });

  testWidgets('已自动入账的规则改用默认账户后，原有复测失效且仅可待确认', (t) async {
    state['rules'] = [stored()];
    final l = await open(t, locale: const Locale('zh', 'TW'));
    await tap(t, key('rules-edit-r'));
    await tap(t, key('rules-default-account'));
    await capture(
        t, picked('same', fields: ['amount', 'time', 'channel', 'order']),
        tile: true);
    expect(find.text(l.pageRulesVerifyHint), findsNothing);
    expect(find.text(l.pageRulesVerified), findsNothing);
    await tap(t, key('rules-save'));
    final rule = ruleRows(state['rules']).single;
    expect(rule['accountId'], -3);
    expect(rule['defaultAccount'], isTrue);
    expect(rule['mode'], 'notify');
    expect(rule['verified'], isFalse);
    expect(rule['sampleHash'], isEmpty);
  });

  testWidgets('无标题详情拒绝无时间或不匹配的选择，金额与交易时间均不可解绑', (t) async {
    final l = await open(t, locale: const Locale('en'));
    await tap(t, key('rules-add'));
    await capture(t, picked('missing', inferred: true, fields: ['amount']),
        tile: true);
    expect(find.text(l.pageRulesCaptureFailed), findsOneWidget);
    await capture(t, picked('bad')..['pickedFields'] = {'amount': 's-merchant'},
        tile: true);
    expect(find.text(l.pageRulesCaptureFailed), findsOneWidget);
    expect(calls.any((c) => c.method == 'preview'), isFalse);
    await capture(t, picked('good', inferred: true), tile: true);
    for (final field in ['amount', 'time']) {
      await tap(t, key('field-$field'));
      expect(
          find.byWidgetPredicate(
              (w) => w is BeeMenuRow && w.title == l.pageRulesUnbound),
          findsNothing);
      await tap(t, key('candidate-s-$field'));
    }
    await pick(t, 'category', 2);
    await tap(t, key('rules-save'));
    expect(ruleRows(state['rules']).single['fields'],
        {'amount': 's-amount', 'time': 's-time'});
  });

  testWidgets('添加规则不使用未点选、过期或已被替换的样本', (t) async {
    state['sample'] = sample('timer');
    final l = await open(t);
    expect(find.text(l.pageRulesPickedReady), findsNothing);
    Future<void> refresh(RuleMap value) async {
      state['sample'] = value;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    await refresh(picked('stale')..['capturedAt'] = now - 300001);
    expect(find.text(l.pageRulesPickedReady), findsNothing);
    await refresh(picked('fresh')..['capturedAt'] = now - 10000);
    expect(find.text(l.pageRulesPickedReady), findsOneWidget);
    state['sample'] = picked('replaced');
    await tap(t, key('rules-add'));
    expect(find.text(l.pageRulesSampleExpired), findsOneWidget);
    expect(calls.any((c) => ['cancel', 'preview', 'save'].contains(c.method)),
        isFalse);
  });

  testWidgets('采集失败显示具体原因，保留重试入口且不产生规则', (t) async {
    final l = await open(t);
    await tap(t, key('rules-add'));
    final messages = {
      'blocked': l.pageProbeBlocked,
      'timeout': l.pageProbeTimedOut,
      'unsupported': l.pageProbeUnsupported,
      'picker': l.pageRulesPickerUnavailable,
      'truncated': l.pageRulesCaptureTruncated,
      'unknownPage': l.pageRulesUnknownPage,
      'amount': l.pageRulesCaptureAmount,
      'currency': l.pageRulesCurrency,
      'ambiguous': l.pageRulesCaptureAmbiguous,
      'missingTime': l.pageRulesCaptureTime,
      'empty': l.pageRulesCaptureEmpty,
    };
    for (final entry in messages.entries) {
      await capture(t, null, issue: entry.key);
      expect(find.text(entry.value), findsOneWidget, reason: entry.key);
      expect(key('field-amount'), findsNothing);
      expect(key('rules-capture'), findsOneWidget);
    }
    expect(calls.any((call) => ['preview', 'save'].contains(call.method)),
        isFalse);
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
