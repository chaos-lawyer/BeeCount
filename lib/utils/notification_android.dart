import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'app_localizations_resolver.dart';
import 'notification_util.dart' as util;

/// Android 特定的通知实现
class AndroidNotificationUtil implements util.NotificationUtil {
  static const _dailyReminderId = 1001;
  final FlutterLocalNotificationsPlugin _plugin;
  final MethodChannel _channel = const MethodChannel('notification_channel');
  bool _initialized = false;

  AndroidNotificationUtil(this._plugin);

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(initSettings);

    // 初始化后立即请求权限
    await requestPermissions();

    _initialized = true;

    print('[Android] 通知服务初始化完成');
  }

  @override
  Future<bool> requestPermissions() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin == null) return false;

    // 请求基础通知权限
    final granted = await androidPlugin.requestNotificationsPermission();
    print('[Android] 基础通知权限: ${granted ?? false}');

    // 请求精确闹钟权限 (Android 12+)
    try {
      await androidPlugin.requestExactAlarmsPermission();
      final canScheduleExact = await androidPlugin.canScheduleExactNotifications();
      print('[Android] 精确闹钟权限: ${canScheduleExact ?? false}');
    } catch (e) {
      print('[Android] 请求精确闹钟权限失败: $e');
    }

    return granted ?? false;
  }

  /// 确保渠道存在并刷新本地化名字/描述。
  ///
  /// 不用 AndroidNotificationDetails 的 channelAction: update——插件对
  /// 「渠道不存在 + update」直接跳过创建,通知发到不存在的渠道被系统静默
  /// 丢弃(全新安装的首条通知会丢)。createNotificationChannel 无条件执行
  /// setup:缺失时创建,已存在时刷新名字/描述(Android 创建后仅这两项可由
  /// 应用更新),升级用户的旧渠道名由此随应用内语言刷新(#576)。
  Future<void> _ensureChannel(
    String id,
    String name,
    String description, {
    Importance importance = Importance.max,
  }) async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;
    try {
      await androidPlugin.createNotificationChannel(AndroidNotificationChannel(
        id,
        name,
        description: description,
        importance: importance,
        playSound: true,
        enableVibration: true,
        enableLights: true,
      ));
    } catch (e) {
      print('[Android] ⚠️  通知渠道创建失败: $e');
    }
  }

  @override
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (!_initialized) await initialize();

    final scheduledDate = util.calculateNextReminderTime(hour, minute);
    final tzScheduledDate = util.convertToTZDateTime(scheduledDate);

    final l10n = resolveAppLocalizations(null);
    await _ensureChannel(
      'accounting_reminder',
      l10n.reminderTitle,
      l10n.reminderDailyTitle,
    );
    final androidDetails = AndroidNotificationDetails(
      'accounting_reminder',
      l10n.reminderTitle,
      channelDescription: l10n.reminderDailyTitle,
      importance: Importance.max,
      priority: Priority.max,
      ticker: l10n.reminderTitle,
      icon: '@mipmap/ic_launcher',
      enableVibration: true,
      playSound: true,
      enableLights: true,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      autoCancel: true,
      ongoing: false,
      showWhen: true,
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    try {
      // 使用 exactAllowWhileIdle 确保休眠时也能触发
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tzScheduledDate,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time, // 每天重复
      );

      print('[Android] ✅ 每日提醒设置成功: $hour:$minute');
      print('[Android] ✅ 下次提醒时间: $scheduledDate');
      print('[Android] ✅ 使用调度模式: exactAllowWhileIdle');
      print('[Android] ✅ 每日重复: ${DateTimeComponents.time}');

      // 插件接收器已可正常投递。成功时移除旧版在同一时刻触发的备用闹钟。
      await _cancelDailyBackups(id);
    } catch (e) {
      print('[Android] Flutter 通知设置失败: $e');
      // 降级到 AlarmManager
      await _scheduleAlarmManagerBackup(id, title, body, scheduledDate);
    }
  }

  @override
  Future<void> scheduleOnceReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
  }) async {
    if (!_initialized) await initialize();

    // 保留设备本地时间对应的瞬间，即使插件默认时区与设备不同。
    final tzScheduledDate = tz.TZDateTime.from(scheduledDate, tz.local);
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? false;

    final l10n = resolveAppLocalizations(null);
    await _ensureChannel(
      'accounting_reminder',
      l10n.reminderTitle,
      l10n.reminderDailyTitle,
    );
    final androidDetails = AndroidNotificationDetails(
      'accounting_reminder',
      l10n.reminderTitle,
      channelDescription: l10n.reminderDailyTitle,
      importance: Importance.max,
      priority: Priority.max,
      ticker: l10n.reminderTitle,
      icon: '@mipmap/ic_launcher',
      enableVibration: true,
      playSound: true,
      enableLights: true,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tzScheduledDate,
      notificationDetails,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );

    print('[Android] 单次提醒设置成功: $scheduledDate');
  }

  @override
  Future<void> cancelNotification(int id) async {
    if (!_initialized) await initialize();

    await _plugin.cancel(id);
    // 信用卡的通知 ID 连续分配，只有每日记账提醒曾设置备用闹钟。
    if (id == _dailyReminderId) await _cancelDailyBackups(id);
  }

  Future<void> _cancelDailyBackups(int id) async {
    try {
      for (final request in await _plugin.pendingNotificationRequests()) {
        if (request.id > id && request.id <= id + 7) {
          await _plugin.cancel(request.id);
        }
      }
      await _channel.invokeMethod('cancelNotification', {
        'notificationId': id + 100,
      });
    } catch (e) {
      print('[Android] 取消旧版备用提醒失败: $e');
    }
  }

  @override
  Future<void> cancelAllNotifications() async {
    if (!_initialized) await initialize();
    await _plugin.cancelAll();
    print('[Android] 所有通知已取消');
  }

  @override
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_initialized) await initialize();

    final l10n = resolveAppLocalizations(null);
    await _ensureChannel(
      'accounting_reminder',
      l10n.reminderTitle,
      l10n.reminderDailyTitle,
    );
    final androidDetails = AndroidNotificationDetails(
      'accounting_reminder',
      l10n.reminderTitle,
      channelDescription: l10n.reminderDailyTitle,
      importance: Importance.max,
      priority: Priority.max,
      ticker: l10n.reminderTitle,
      icon: '@mipmap/ic_launcher',
      enableVibration: true,
      playSound: true,
      enableLights: true,
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    await _plugin.show(id, title, body, notificationDetails);
    print('[Android] 即时通知已显示: $title');
  }

  @override
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    if (!_initialized) await initialize();
    return await _plugin.pendingNotificationRequests();
  }

  @override
  Future<bool> checkPermissionStatus() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin == null) return false;

    final enabled = await androidPlugin.areNotificationsEnabled();
    return enabled ?? false;
  }

  /// 使用 AlarmManager 作为备用调度（Android 特有）
  Future<void> _scheduleAlarmManagerBackup(
    int id,
    String title,
    String body,
    DateTime scheduledDate,
  ) async {
    try {
      await _channel.invokeMethod('scheduleNotification', {
        'title': title,
        'body': body,
        'scheduledTimeMillis': scheduledDate.millisecondsSinceEpoch,
        'notificationId': id + 100, // 使用不同ID避免冲突
      });

      print('[Android] AlarmManager 备用设置成功');
    } catch (e) {
      print('[Android] AlarmManager 备用设置失败: $e');
    }
  }

  /// 检查电池优化状态（Android 特有）
  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      final result = await _channel.invokeMethod('isIgnoringBatteryOptimizations');
      return result ?? false;
    } catch (e) {
      print('[Android] 检查电池优化状态失败: $e');
      return false;
    }
  }

  /// 请求忽略电池优化（Android 特有）
  Future<bool> requestIgnoreBatteryOptimizations() async {
    try {
      final result = await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
      return result ?? false;
    } catch (e) {
      print('[Android] 请求忽略电池优化失败: $e');
      return false;
    }
  }

  /// 打开应用设置（Android 特有）
  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod('openAppSettings');
    } catch (e) {
      print('[Android] 打开应用设置失败: $e');
    }
  }

  /// 打开通知渠道设置（Android 特有）
  Future<void> openNotificationChannelSettings() async {
    try {
      await _channel.invokeMethod('openNotificationChannelSettings');
    } catch (e) {
      print('[Android] 打开通知渠道设置失败: $e');
    }
  }

  /// 获取电池优化详细信息（Android 特有）
  Future<Map<String, dynamic>> getBatteryOptimizationInfo() async {
    try {
      final result = await _channel.invokeMethod('getBatteryOptimizationInfo');
      return Map<String, dynamic>.from(result ?? {});
    } catch (e) {
      print('[Android] 获取电池优化信息失败: $e');
      return {
        'isIgnoring': false,
        'canRequest': false,
        'manufacturer': 'Unknown',
        'model': 'Unknown',
        'androidVersion': 'Unknown',
      };
    }
  }

  /// 获取通知渠道详细信息（Android 特有）
  Future<Map<String, dynamic>> getNotificationChannelInfo() async {
    try {
      final result = await _channel.invokeMethod('getNotificationChannelInfo');
      return Map<String, dynamic>.from(result ?? {});
    } catch (e) {
      print('[Android] 获取通知渠道信息失败: $e');
      return {
        'isEnabled': false,
        'importance': 'unknown',
        'sound': false,
        'vibration': false,
      };
    }
  }
}
