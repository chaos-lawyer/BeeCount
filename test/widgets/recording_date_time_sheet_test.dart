import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/transaction/recording/bindings/recording_input_sheets.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 31, 23, 45, 31, 450, 123);
  final confirm = find.byKey(const ValueKey('recording-datetime-confirm'));
  final calendar = find.byType(CalendarDatePicker);
  final wheels = find.byType(BeeTimeWheels);
  DateTime? result;

  Future<void> open(
    WidgetTester tester, {
    bool timed = true,
    Size size = const Size(390, 844),
    Locale locale = const Locale('zh'),
    double scale = 1,
    DateTime? lastDate,
  }) async {
    result = null;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 20, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 20, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpWidget(MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: beeTheme(brightness: Brightness.dark)
          .copyWith(platform: TargetPlatform.android),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: Builder(builder: (context) {
        final l = AppLocalizations.of(context);
        return Center(
            child: TextButton(
          onPressed: () async {
            result = await showRecordingDateTimeSheet(context,
                original: timed ? now : DateUtils.dateOnly(now),
                now: now,
                firstDate: DateTime(2000),
                lastDate: lastDate ?? DateTime(2100),
                hadTime: timed,
                relativeDateLabel: (day, today) => switch (day.day) {
                      29 => l.recordingDayBeforeYesterday,
                      30 => l.commonYesterday,
                      31 => l.calendarToday,
                      _ => l.v4RecurringPreviewTomorrow,
                    });
          },
          child: const Text('open'),
        ));
      })),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('日期和时分同屏，快捷键在下方，跨年保留原时间精度', (tester) async {
    await open(tester);
    expect(calendar, findsOneWidget);
    expect(wheels, findsOneWidget);
    final bottom = tester.getBottomLeft(wheels).dy;
    for (final name in ['前天', '昨天', '今天', '明天']) {
      expect(tester.getTopLeft(find.text(name)).dy, greaterThan(bottom));
      expect(find.text(name).hitTestable(), findsOneWidget);
    }
    await press(tester, find.text('明天'));
    expect(tester.widget<CalendarDatePicker>(calendar).initialDate,
        DateTime(2027, 1, 1));
    expect(result, isNull);
    await press(tester, confirm);
    expect(result, DateTime(2027, 1, 1, 23, 45, 31, 450, 123));
  });

  testWidgets('仅日期可以按需添加当前时分，调整后更换日期不重置时分', (tester) async {
    await open(tester, timed: false);
    expect(wheels, findsNothing);
    await press(tester, find.text('添加时间'));
    expect(tester.widget<BeeTimeWheels>(wheels).value,
        TimeOfDay.fromDateTime(now));
    final pickers =
        find.descendant(of: wheels, matching: find.byType(ListWheelScrollView));
    final hour = tester.widget<ListWheelScrollView>(pickers.first).controller!
        as FixedExtentScrollController;
    hour.jumpToItem(13);
    await tester.pumpAndSettle();
    await press(tester, find.text('昨天'));
    await press(tester, find.text('仅保留日期'));
    expect(wheels, findsNothing);
    await press(tester, find.text('添加时间'));
    expect(tester.widget<BeeTimeWheels>(wheels).value,
        const TimeOfDay(hour: 13, minute: 45));
    await press(tester, confirm);
    expect(result, DateTime(2026, 12, 30, 13, 45));
  });

  testWidgets('受限日期不会越界，编辑后取消不提交', (tester) async {
    await open(tester, lastDate: now);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '明天'))
            .onPressed,
        isNull);
    await press(tester, find.text('前天'));
    await press(tester, find.text('仅保留日期'));
    await press(
        tester, find.byKey(const ValueKey('recording-datetime-cancel')));
    expect(find.byType(BottomSheet), findsNothing);
    expect(result, isNull);
  });

  for (final profile in [
    (const Size(320, 568), const Locale('zh', 'TW'), 1.4, '明天'),
    (const Size(360, 640), const Locale('en'), 1.25, 'Tomorrow'),
    (const Size(746, 390), const Locale('zh'), 1.0, '明天'),
  ]) {
    testWidgets('短屏和横屏可选择日期和时间 ${profile.$1} ${profile.$2}', (tester) async {
      await open(tester,
          size: profile.$1, locale: profile.$2, scale: profile.$3);
      expect(calendar, findsOneWidget);
      final picker = find.descendant(
          of: wheels, matching: find.byType(ListWheelScrollView));
      expect(picker.hitTestable(), findsNWidgets(2));
      final day = find.text(profile.$4);
      await tester.ensureVisible(day);
      await tester.pumpAndSettle();
      expect(day.hitTestable(), findsOneWidget);
      await press(tester, day);
      expect(confirm.hitTestable(), findsOneWidget);
      await press(tester, confirm);
      expect(result, DateTime(2027, 1, 1, 23, 45, 31, 450, 123));
      expect(tester.takeException(), isNull);
    });
  }
}
