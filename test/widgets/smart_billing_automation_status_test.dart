import 'package:beecount/pages/settings/smart_billing/bindings/automation_status.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const rules = MethodChannel('com.tntlikely.beecount/page_rules');
  const screenshot = MethodChannel('com.tntlikely.beecount/screenshot');
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  const screenshotKey = 'screenshot_monitor_enabled';
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    container = ProviderContainer();
  });

  tearDown(() {
    container.dispose();
    for (final channel in [rules, screenshot, permissions]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  test('页面规则只读总开关和无障碍状态，刷新时不请求详情、样本或授权', () async {
    final calls = <MethodCall>[];
    var enabled = false, connected = false;
    messenger.setMockMethodCallHandler(rules, (call) async {
      calls.add(call);
      return {'enabled': enabled, 'connected': connected};
    });
    container.listen(pageRulesStatusProvider, (_, __) {});
    expect(await container.read(pageRulesStatusProvider.future),
        BillingAutomationStatus.disabled);
    enabled = true;
    expect(await container.refresh(pageRulesStatusProvider.future),
        BillingAutomationStatus.missingPermission);
    connected = true;
    expect(await container.refresh(pageRulesStatusProvider.future),
        BillingAutomationStatus.enabled);
    enabled = false;
    expect(await container.refresh(pageRulesStatusProvider.future),
        BillingAutomationStatus.disabled);
    expect(calls, hasLength(4));
    expect(calls.map((c) => c.method), everyElement('status'));
    expect(calls.map((c) => c.arguments), everyElement(isNull));
  });

  test('页面规则通道不可用或结果不完整时保留错误，不误报开关已关闭', () async {
    container.listen(pageRulesStatusProvider, (_, __) {});
    await expectLater(container.read(pageRulesStatusProvider.future),
        throwsA(isA<MissingPluginException>()));
    messenger.setMockMethodCallHandler(
        rules, (call) async => {'enabled': true});
    await expectLater(container.refresh(pageRulesStatusProvider.future),
        throwsFormatException);
    expect(container.read(pageRulesStatusProvider).hasError, isTrue);
  });

  test('截图记账复用持久化开关，读取和刷新均不操作监听器或权限', () async {
    final calls = <MethodCall>[];
    for (final channel in [screenshot, permissions]) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
    }
    final prefs = await SharedPreferences.getInstance();
    container.listen(screenshotBillingStatusProvider, (_, __) {});
    expect(await container.read(screenshotBillingStatusProvider.future),
        BillingAutomationStatus.disabled);
    expect(prefs.getKeys(), isEmpty);
    await prefs.setBool(screenshotKey, true);
    expect(
        await container.refresh(screenshotBillingStatusProvider.future),
        const bool.fromEnvironment('GOOGLE_PLAY')
            ? BillingAutomationStatus.disabled
            : BillingAutomationStatus.enabled);
    expect(prefs.getBool(screenshotKey), isTrue);
    await prefs.setBool(screenshotKey, false);
    expect(await container.refresh(screenshotBillingStatusProvider.future),
        BillingAutomationStatus.disabled);
    expect(prefs.getBool(screenshotKey), isFalse);
    expect(calls, isEmpty);
  });
}
