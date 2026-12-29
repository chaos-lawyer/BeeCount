import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/home/widgets/home_pull_search.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final hint = find.byKey(const ValueKey('home-pull-search-hint'));
  final month = find.byKey(const ValueKey('month'), skipOffstage: false);
  late FlutterListViewController controller;
  late int searches;
  late int months;

  Future<void> open(WidgetTester tester,
      {int count = 1,
      Locale locale = const Locale('zh'),
      bool reduced = false,
      bool navigate = false}) async {
    searches = months = 0;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    controller = FlutterListViewController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      locale: locale,
      theme: beeTheme(brightness: reduced ? Brightness.dark : Brightness.light)
          .copyWith(platform: TargetPlatform.android),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          textScaler: TextScaler.linear(reduced ? 1.8 : 1),
        ),
        child: child!,
      ),
      home: Scaffold(body: Builder(builder: (context) {
        return HomePullSearch(
          onSearch: () {
            searches++;
            if (navigate) {
              Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('Search opened'))));
            }
          },
          child: FlutterListView(
            controller: controller,
            physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            delegate: FlutterListViewDelegate((context, index) {
              if (index != 0) {
                return SizedBox(height: 100, child: Text('$index'));
              }
              return Column(children: [
                BeeVerticalStepper(
                  key: const ValueKey('month'),
                  hint: 'month',
                  onStep: (step) => months += step,
                  child: const SizedBox(height: 48, width: 100),
                ),
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: const [SizedBox(width: 1200)],
                  ),
                ),
                const SizedBox(height: 160),
              ]);
            }, childCount: count),
          ),
        );
      })),
    ));
    await tester.pumpAndSettle();
  }

  Future<TestGesture> pull(WidgetTester tester, double dy) async {
    final gesture = await tester.startGesture(const Offset(160, 160));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    await gesture.moveBy(Offset(0, dy));
    await tester.pump();
    return gesture;
  }

  testWidgets('短列表跟随下拉显示提示，松手即打开一次，回弹与返回均不重复', (tester) async {
    await open(tester, navigate: true);
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final gesture = await pull(tester, 42);
    expect(find.text('下拉搜索'), findsOneWidget);
    expect(tester.getRect(hint).bottom,
        lessThanOrEqualTo(tester.getRect(month).top));
    expect(calls, isEmpty);
    await gesture.moveBy(const Offset(0, 105));
    await tester.pumpAndSettle();
    expect(find.text('松开搜索'), findsOneWidget);
    expect(calls, hasLength(1));
    expect(searches, 0);
    await gesture.moveBy(const Offset(0, 25));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(searches, 1);
    expect(calls, hasLength(1));
    await tester.pumpAndSettle();
    expect(find.text('Search opened'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(searches, 1);
    expect(hint, findsNothing);
    expect(controller.offset, closeTo(0, .5));
  });

  testWidgets('短拉、取消和过线后回撤都不打开搜索', (tester) async {
    await open(tester);
    await (await pull(tester, 42)).up();
    await tester.pumpAndSettle();
    expect(searches, 0);
    final cancelled = await pull(tester, 104);
    expect(find.text('松开搜索'), findsOneWidget);
    await cancelled.cancel();
    await tester.pumpAndSettle();
    expect(hint, findsNothing);
    expect(searches, 0);
    final reversed = await pull(tester, 104);
    await reversed.moveBy(const Offset(0, -125));
    await tester.pump();
    expect(find.text('松开搜索'), findsNothing);
    await reversed.up();
    await tester.pumpAndSettle();
    expect(searches, 0);
  });

  testWidgets('滑动月份、横滑、程序跳转、从明细中段滑回顶部均不触发', (tester) async {
    await open(tester, count: 32);
    await tester.drag(month, const Offset(0, 165));
    await tester.pumpAndSettle();
    expect(months, -1);
    await tester.dragFrom(const Offset(250, 70), const Offset(-180, 5));
    await tester.pumpAndSettle();
    controller.jumpTo(-105);
    await tester.pump();
    expect(hint, findsNothing);
    await tester.pumpAndSettle();
    controller.jumpTo(100);
    await tester.pumpAndSettle();
    final returning = await pull(tester, 225);
    expect(controller.offset, lessThan(-68));
    expect(hint, findsNothing);
    await returning.up();
    await tester.pumpAndSettle();
    expect(searches, 0);
    final gesture = await pull(tester, 105);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(searches, 1);
  });

  testWidgets('多指触摸使当前下拉失效，下一次单指操作保持可用', (tester) async {
    await open(tester);
    final one = await pull(tester, 104);
    final two = await tester.startGesture(const Offset(100, 210));
    await two.up();
    await one.up();
    await tester.pumpAndSettle();
    expect(searches, 0);
    await (await pull(tester, 104)).up();
    await tester.pumpAndSettle();
    expect(searches, 1);
  });

  for (final locale in [const Locale('zh', 'TW'), const Locale('en')]) {
    testWidgets('窄屏、深色、减动与大字 $locale', (tester) async {
      await open(tester, reduced: true, locale: locale);
      final gesture = await pull(tester, 104);
      final l =
          AppLocalizations.of(tester.element(find.byType(HomePullSearch)));
      expect(find.text(l.homeReleaseSearch), findsOneWidget);
      expect(tester.widget<AnimatedContainer>(hint).duration, Duration.zero);
      expect(tester.getRect(hint).bottom,
          lessThanOrEqualTo(tester.getRect(month).top));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(searches, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
