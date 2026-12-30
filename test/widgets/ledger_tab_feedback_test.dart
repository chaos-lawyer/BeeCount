import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_bar.dart';
import 'package:beecount/providers/avatar_providers.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final targets = find.descendant(
      of: find.byType(LedgerTabBar), matching: find.byType(InkWell));
  final events = <String>[];

  Future<void> mount(WidgetTester tester,
      {bool dark = false,
      bool reduced = false,
      bool skin = false,
      TargetPlatform platform = TargetPlatform.android}) async {
    events.clear();
    var selected = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [avatarPathProvider.overrideWith((_) async => null)],
      child: MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: beeTheme(brightness: dark ? Brightness.dark : Brightness.light)
            .copyWith(platform: platform),
        home: Scaffold(
          bottomNavigationBar: StatefulBuilder(builder: (context, update) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: LedgerTabBar(
                currentIndex: selected,
                primaryColor: Theme.of(context).colorScheme.primary,
                isDark: dark,
                bottomPadding: 0,
                previewPaidSkin: skin,
                l10n: AppLocalizations.of(context),
                onTabTap: (i) {
                  events.add('tap $i');
                  update(() => selected = i);
                },
                onCenterTap: () => events.add('record'),
                onCenterLongPressStart: (_) => events.add('start'),
                onCenterLongPressMoveUpdate: (_) => events.add('move'),
                onCenterLongPressEnd: (_) => events.add('end'),
                onCenterCancel: () => events.add('cancel'),
              ),
            );
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(targets, findsNWidgets(5));
  }

  Color fill(WidgetTester tester, int index) {
    final box = find
        .descendant(of: targets.at(index), matching: find.byType(Container))
        .first;
    expect(tester.getSize(box),
        index == 2 ? const Size(58, 51) : const Size(54, 30));
    final decoration =
        tester.widget<Container>(box).decoration! as BoxDecoration;
    expect(decoration.boxShadow, isNull);
    return decoration.color!;
  }

  for (final dark in [false, true]) {
    testWidgets('安卓底栏整格可按，首帧只点亮图标区域，松开保留选中态 dark=$dark', (tester) async {
      await mount(tester, dark: dark);
      for (final target in tester.widgetList<InkWell>(targets)) {
        expect(target.splashFactory, same(NoSplash.splashFactory));
        expect(target.highlightColor, Colors.transparent);
        expect(target.focusColor, isNull);
        expect(target.hoverColor, isNull);
      }
      final home = fill(tester, 0);
      final assets = fill(tester, 1);
      expect(home.a, 1);
      expect(assets.a, 0);
      final bounds = tester.getRect(targets.at(1));
      expect(bounds.height, 66);
      final finger =
          await tester.startGesture(bounds.topLeft + const Offset(2, 2));
      await tester.pump();
      expect(events, isEmpty);
      expect(fill(tester, 0), home);
      expect(fill(tester, 1).a, closeTo(.10, .01));
      await finger.up();
      await tester.pumpAndSettle();
      expect(events, ['tap 2']);
      expect(fill(tester, 0), assets);
      expect(fill(tester, 1), home);
      expect(tester.getRect(targets.at(1)), bounds);
      expect(
          tester.getSemantics(targets.at(1)).hasFlag(SemanticsFlag.isSelected),
          isTrue);

      final retry = await tester.startGesture(bounds.center);
      await tester.pump();
      expect(fill(tester, 1), isNot(home));
      await retry.cancel();
      await tester.pumpAndSettle();
      expect(fill(tester, 1), home);
      expect(events, ['tap 2']);
    });
  }

  testWidgets('中间加号长按拖出清除按压底色，保留快捷记账和取消手势', (tester) async {
    await mount(tester);
    final initial = fill(tester, 2);
    final center = tester.getCenter(targets.at(2));
    final finger = await tester.startGesture(center);
    await tester.pump();
    expect(fill(tester, 2), isNot(initial));
    await tester.pump(const Duration(milliseconds: 600));
    expect(events, ['start']);
    await finger.moveBy(const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(fill(tester, 2), initial);
    await finger.up();
    await tester.pumpAndSettle();
    expect(events, ['start', 'move', 'end']);
    final second = await tester.startGesture(center);
    await tester.pump();
    await second.cancel();
    await tester.pumpAndSettle();
    expect(events.last, 'cancel');
    expect(fill(tester, 2), initial);
    await tester.tap(targets.at(2));
    await tester.pumpAndSettle();
    expect(events.last, 'record');
  });

  testWidgets('减少动画时松开立即复原，键盘仍可激活标签', (tester) async {
    await mount(tester, reduced: true);
    final initial = fill(tester, 2);
    final finger = await tester.startGesture(tester.getCenter(targets.at(2)));
    await tester.pump();
    expect(fill(tester, 2), isNot(initial));
    await finger.up();
    await tester.pump();
    expect(fill(tester, 2), initial);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(events, ['record', 'tap 0']);
  });

  for (final skin in [false, true]) {
    testWidgets('浮动底栏维持原触控反馈 skin=$skin', (tester) async {
      await mount(tester,
          skin: skin,
          platform: skin ? TargetPlatform.android : TargetPlatform.iOS);
      for (final target in tester.widgetList<InkWell>(targets)) {
        expect(target.splashFactory, isNull);
        expect(target.highlightColor, isNull);
      }
      await tester.tap(targets.at(1));
      await tester.pumpAndSettle();
      expect(events, ['tap 2']);
    });
  }
}
