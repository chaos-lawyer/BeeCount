import 'package:beecount/styles/android_theme_polish.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ThemeData androidTheme() => applyAndroidMaterialPolish(
      beeTheme().copyWith(platform: TargetPlatform.android));

  testWidgets('BeePressable 在滚动列表内按下首帧即反馈，滑动即取消且不阻塞滚动',
      (tester) async {
    var taps = 0;
    final controller = ScrollController();
    addTearDown(controller.dispose);
    const feedbackKey = ValueKey('press-feedback');

    await tester.pumpWidget(MaterialApp(
      theme: androidTheme(),
      home: Scaffold(
        body: ListView(
          controller: controller,
          children: [
            BeePressable(
              feedbackKey: feedbackKey,
              pressedScale: 0.97,
              releaseDuration: const Duration(milliseconds: 80),
              onTap: () => taps++,
              child: const SizedBox(height: 64, child: Center(child: Text('项目'))),
            ),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    ));

    Color? fill() => (tester
            .widget<DecoratedBox>(find.byKey(feedbackKey))
            .decoration as BoxDecoration)
        .color;

    expect(fill(), Colors.transparent);

    // 按下首帧立即出现反馈，无需等待 Scrollable 的 100ms kPressTimeout
    final gesture = await tester.startGesture(tester.getCenter(find.text('项目')));
    await tester.pump();
    expect(fill(), isNot(Colors.transparent));

    // 拖动超过 kTouchSlop 后立即开始清除按压态并正常滚动列表
    await gesture.moveBy(const Offset(0, -25));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(fill(), Colors.transparent);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
    expect(controller.offset, greaterThan(0));

    // 滚回顶部后正常点击触发 onTap，并在 releaseDuration 后复位
    controller.jumpTo(0);
    await tester.pump();
    final tapGesture =
        await tester.startGesture(tester.getCenter(find.text('项目')));
    await tester.pump();
    expect(fill(), isNot(Colors.transparent));
    await tapGesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(fill(), Colors.transparent);
    expect(taps, 1);
  });

  testWidgets('RecordingKeypad 与 RecordingKeypadAction 按下即刻反馈且无滞后',
      (tester) async {
    final digits = <String>[];
    var saved = 0;

    await tester.pumpWidget(MaterialApp(
      theme: androidTheme(),
      home: Scaffold(
        body: RecordingKeypad(
          onDigit: digits.add,
          onOperator: (_) {},
          onBackspace: () {},
          onClear: () {},
          deleteLabel: '删除',
          bottomLeft: RecordingKeypadAction(
            buttonKey: const ValueKey('recording-again'),
            label: '再记',
            onPressed: () {},
          ),
          bottomRight: RecordingKeypadAction(
            buttonKey: const ValueKey('recording-save'),
            label: '保存',
            primary: true,
            onPressed: () => saved++,
          ),
        ),
      ),
    ));

    final key5 = find.byKey(const ValueKey('recording-key-5'));
    expect(key5, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(key5));
    await tester.pump();
    final scale = tester.widget<Transform>(
        find.descendant(of: key5, matching: find.byType(Transform)).first);
    expect(scale.transform.storage[0], closeTo(0.97, 0.001));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(digits, ['5']);

    await tester.tap(find.byKey(const ValueKey('recording-save')));
    await tester.pumpAndSettle();
    expect(saved, 1);
  });

  testWidgets('BeeMenuRow、BeeSegmented、BeeCompactTabs、BeeUnderlineTabs 均接入即时按压',
      (tester) async {
    var rowTapped = false;
    var seg = 'a';
    var compact = 'a';
    var underline = 'a';

    await tester.pumpWidget(MaterialApp(
      theme: androidTheme(),
      home: StatefulBuilder(
        builder: (context, setState) => Scaffold(
          body: ListView(
            children: [
              BeeMenuRow(
                title: '设置项',
                onTap: () => rowTapped = true,
              ),
              BeeSegmented<String>(
                items: const [
                  BeeSegment('a', '分段A'),
                  BeeSegment('b', '分段B'),
                ],
                value: seg,
                onChanged: (v) => setState(() => seg = v),
              ),
              BeeCompactTabs<String>(
                items: const [
                  BeeSegment('a', '紧凑A'),
                  BeeSegment('b', '紧凑B'),
                ],
                value: compact,
                onChanged: (v) => setState(() => compact = v),
              ),
              BeeUnderlineTabs<String>(
                items: const [
                  BeeSegment('a', '下划线A'),
                  BeeSegment('b', '下划线B'),
                ],
                value: underline,
                onChanged: (v) => setState(() => underline = v),
              ),
              BeeButton(label: '主按钮', onPressed: () {}),
              BeeIconButton(
                label: '图标按钮',
                icon: const Icon(Icons.add),
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    ));

    expect(find.byType(BeePressable), findsWidgets);
    expect(find.byType(BeePressScale), findsNWidgets(2));

    await tester.tap(find.text('设置项'));
    await tester.tap(find.text('分段B'));
    await tester.tap(find.text('紧凑B'));
    await tester.tap(find.text('下划线B'));
    await tester.pumpAndSettle();

    expect(rowTapped, isTrue);
    expect(seg, 'b');
    expect(compact, 'b');
    expect(underline, 'b');
  });
}
