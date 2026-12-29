import 'package:beecount/utils/notification_android.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pluginChannel =
      MethodChannel('dexterous.com/flutter/local_notifications');
  const nativeChannel = MethodChannel('notification_channel');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final scheduled = <Map<dynamic, dynamic>>[];
  final cancelled = <int>[];
  final native = <MethodCall>[];
  late AndroidNotificationUtil notifications;
  late bool exactAllowed;
  late bool failSchedule;
  late List<int> pending;

  setUpAll(tz.initializeTimeZones);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    notifications = AndroidNotificationUtil(FlutterLocalNotificationsPlugin());
    scheduled.clear();
    cancelled.clear();
    native.clear();
    exactAllowed = true;
    failSchedule = false;
    pending = [
      1001,
      for (int id = 1002; id <= 1008; id++) id,
      1009,
      2001,
      2002
    ];
    messenger.setMockMethodCallHandler(pluginChannel, (call) async {
      switch (call.method) {
        case 'canScheduleExactNotifications':
          return exactAllowed;
        case 'zonedSchedule':
          scheduled.add(call.arguments as Map<dynamic, dynamic>);
          if (failSchedule) throw PlatformException(code: 'schedule_failed');
          return null;
        case 'pendingNotificationRequests':
          return [
            for (final id in pending) {'id': id}
          ];
        case 'cancel':
          cancelled.add(call.arguments['id'] as int);
          return null;
        default:
          return true;
      }
    });
    messenger.setMockMethodCallHandler(nativeChannel, (call) async {
      native.add(call);
      return true;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(pluginChannel, null);
    messenger.setMockMethodCallHandler(nativeChannel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> scheduleDaily() => notifications.scheduleDailyReminder(
        id: 1001,
        title: 'QA reminder',
        body: 'Synthetic notification',
        hour: 21,
        minute: 0,
      );

  test('每日提醒只调度一个重复通知，保留角标与点按关闭，并清理旧版备用闹钟', () async {
    await scheduleDaily();
    final request = scheduled.single;
    expect(request['id'], 1001);
    expect(request['matchDateTimeComponents'], DateTimeComponents.time.index);
    expect(request['scheduledDateTime'], isNotEmpty);
    final details = request['platformSpecifics'] as Map<dynamic, dynamic>;
    expect(details['autoCancel'], isTrue);
    expect(details['channelShowBadge'], isTrue);
    expect(
        cancelled, unorderedEquals([1002, 1003, 1004, 1005, 1006, 1007, 1008]));
    expect(native.single.method, 'cancelNotification');
    expect(native.single.arguments['notificationId'], 1101);
  });

  test('关闭每日提醒时只清理仍在排程的旧版备用通知', () async {
    pending = [1001, 1003, 1008, 1009, 2001];
    await notifications.cancelNotification(1001);
    expect(cancelled, unorderedEquals([1001, 1003, 1008]));
    expect(native.single.method, 'cancelNotification');
    expect(native.single.arguments['notificationId'], 1101);
  });

  test('每日提醒插件调度失败时才使用原生闹钟', () async {
    failSchedule = true;
    await scheduleDaily();
    expect(scheduled.single['id'], 1001);
    expect(native.single.method, 'scheduleNotification');
    expect(native.single.arguments['notificationId'], 1101);
    expect(native.single.arguments['title'], 'QA reminder');
    expect(native.single.arguments['body'], 'Synthetic notification');
  });

  for (final exact in [true, false]) {
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    test('信用卡单次提醒使用 ${mode.name}，跨时区保留原定时刻', () async {
      exactAllowed = exact;
      final original = tz.local;
      addTearDown(() => tz.setLocalLocation(original));
      tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
      final year = DateTime.now().year + 1;
      await notifications.scheduleOnceReminder(
        id: 2001,
        title: 'QA card',
        body: 'Payment due today',
        scheduledDate: DateTime.utc(year, 1, 1, 23),
      );

      final request = scheduled.single;
      expect(request['id'], 2001);
      expect(request['matchDateTimeComponents'], isNull);
      expect(request['timeZoneName'], 'Asia/Shanghai');
      expect(request['scheduledDateTime'], '$year-01-02T07:00:00');
      expect(request['platformSpecifics']['scheduleMode'], mode.name);
      expect(native, isEmpty);
    });
  }

  test('关闭一张信用卡的提醒不影响相邻的卡和每日提醒', () async {
    await notifications.cancelNotification(2001);
    expect(cancelled, [2001]);
    expect(native, isEmpty);
  });
}
