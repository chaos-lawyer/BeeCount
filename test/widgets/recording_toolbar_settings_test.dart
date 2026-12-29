import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/settings/recording_toolbar_settings.dart';
import 'package:beecount/providers/recording_toolbar.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const key = RecordingToolbarController.preferenceKey;

  ProviderContainer scope() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  test('未自定义时沿用隐藏标签的旧偏好，恢复默认后以新配置为准', () async {
    SharedPreferences.setMockInitialValues({'hideRecordingTags': true});
    final container = scope();
    final initial = await container.read(recordingToolbarProvider.future);
    expect(initial.order, RecordingTool.values);
    expect(initial.visible, isEmpty);
    await container
        .read(recordingToolbarProvider.notifier)
        .save(const RecordingToolbar());
    final saved = await scope().read(recordingToolbarProvider.future);
    expect(saved.visible, {RecordingTool.tags});
  });

  test('兼容不完整的旧顺序，自动去重、补全并忽略未知项', () async {
    SharedPreferences.setMockInitialValues({
      key: '{"order":["fee","old","fee","tags"],"visible":["fee","old"]}',
    });
    final toolbar = await scope().read(recordingToolbarProvider.future);
    expect(toolbar.order, [
      RecordingTool.fee,
      ...RecordingTool.values.where((tool) => tool != RecordingTool.fee),
    ]);
    expect(toolbar.visible, {RecordingTool.fee});
  });

  Finder control(String name) =>
      find.byKey(ValueKey('recording-toolbar-$name'));

  Future<void> press(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<ProviderContainer> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Locale locale = const Locale('zh'),
    double scale = 1,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = scope();
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: beeTheme().copyWith(platform: TargetPlatform.android),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showRecordingToolbarSettings(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await press(tester, find.text('open'));
    return container;
  }

  testWidgets('支持全部隐藏，取消丢弃草稿，确认后重启仍然有效', (tester) async {
    final container = await open(tester);
    final tags = control('toggle-tags');
    expect(tester.widget<BeeToggleRow>(tags).value, isTrue);
    await press(tester, tags);
    await press(tester, control('cancel'));
    expect(container.read(recordingToolbarProvider).requireValue.visible,
        {RecordingTool.tags});
    expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
    await press(tester, find.text('open'));
    await press(tester, tags);
    await press(tester, control('confirm'));
    expect(
        (await scope().read(recordingToolbarProvider.future)).visible, isEmpty);
  });

  testWidgets('拖动可调整顺序，恢复默认也需确认才保存', (tester) async {
    final container = await open(tester);
    await press(tester, control('toggle-discount'));
    final drag =
        await tester.startGesture(tester.getCenter(control('drag-discount')));
    await drag.moveBy(const Offset(0, -20));
    await tester.pump();
    await drag.moveBy(const Offset(0, -36));
    await tester.pumpAndSettle();
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(control('item-discount')).dy,
        lessThan(tester.getTopLeft(control('item-tags')).dy));
    await press(tester, control('confirm'));
    final saved = await scope().read(recordingToolbarProvider.future);
    expect(saved.order.first, RecordingTool.discount);
    expect(saved.visible, {RecordingTool.tags, RecordingTool.discount});
    await press(tester, find.text('open'));
    await press(tester, control('reset'));
    expect(
        tester.widget<BeeToggleRow>(control('toggle-discount')).value, isFalse);
    expect(container.read(recordingToolbarProvider).requireValue.order.first,
        RecordingTool.discount);
    await press(tester, control('confirm'));
    final reset = await scope().read(recordingToolbarProvider.future);
    expect(reset.order, RecordingTool.values);
    expect(reset.visible, {RecordingTool.tags});
  });

  for (final locale in [const Locale('en'), const Locale('zh', 'TW')]) {
    testWidgets('窄屏大字号可滚动至最后一项并保存 $locale', (tester) async {
      final container = await open(tester,
          size: const Size(320, 568), scale: 1.3, locale: locale);
      final save = control('confirm');
      final initial = tester.getCenter(save);
      await tester.drag(control('list'), const Offset(0, -800));
      await tester.pumpAndSettle();
      expect(tester.getCenter(save), initial);
      await press(tester, control('toggle-debt'));
      await press(tester, save);
      expect(container.read(recordingToolbarProvider).requireValue.visible,
          {RecordingTool.tags, RecordingTool.debt});
      expect(tester.takeException(), isNull);
    });
  }
}
