import 'package:beecount/pages/settings/support/bindings/support_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  test('About keeps CI fallback dev-version and build number', () async {
    PackageInfo.setMockInitialValues(
        appName: 'QA',
        packageName: 'qa.beecount',
        version: '9.2.0',
        buildNumber: '123',
        buildSignature: 'qa');
    expect(await const SupportPlatform().version(), 'dev-9.2.0 (123)');
  });
  test(
      'shortcut copy writes the complete original deep link to native clipboard',
      () async {
    String? value;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      expect(call.method, 'Clipboard.setData');
      value = (call.arguments as Map)['text'] as String;
      return null;
    });
    try {
      await const SupportPlatform().copy('beecount://new?type=transfer');
      expect(value, 'beecount://new?type=transfer');
    } finally {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    }
  });
  test('About shows the build version without querying a release feed', () {
    final info = PackageInfo(
        appName: 'QA',
        packageName: 'qa.beecount',
        version: '0.0.1',
        buildNumber: '412');
    expect(supportVersionLabel(info, ciVersion: '4.0.1'), '4.0.1');
    expect(supportVersionLabel(info, ciVersion: '4.0.1+412'), '4.0.1+412');
    expect(supportVersionLabel(info, ciVersion: ''), 'dev-0.0.1 (412)');
  });
}
