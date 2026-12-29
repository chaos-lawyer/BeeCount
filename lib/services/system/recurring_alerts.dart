import 'dart:convert';
import 'dart:io' show Platform;

import 'package:crypto/crypto.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';
import '../data/recurring_occurrence.dart';
import 'logger_service.dart';

enum RecurringAlertKind { soon, due, posted }

typedef RecurringAlert = ({
  String key,
  RecurringAlertKind kind,
  DateTime when,
  int ledgerId
});

/// Reconcile only this app feature's alarms. No merchant, amount, account
/// name or note goes into the Android notification or persisted key.
class RecurringAlerts {
  static const _key = 'recurring.alerts.v1';
  static Future<void> _work = Future.value();

  static Iterable<RecurringAlert> plan(
      Iterable<RecurringOccurrence> items, DateTime now) sync* {
    for (final item in items) {
      RecurringAlert alert(RecurringAlertKind kind, DateTime time) => (
            key: sha256
                .convert(utf8.encode('${item.id}/${kind.name}'))
                .toString(),
            kind: kind,
            when: time,
            ledgerId: item.ledgerId,
          );
      if (item.posted) {
        yield alert(RecurringAlertKind.posted, item.date);
        continue;
      }
      final days = item.days;
      if (days != null && days > 0 && !item.isDue(now)) {
        yield alert(RecurringAlertKind.soon, item.alertTime(days));
      }
      if (item.mode != 'auto' || (days == 0 && !item.isDue(now))) {
        yield alert(RecurringAlertKind.due, item.alertTime(0));
      }
    }
  }

  static Future<void> reconcile(
      List<RecurringOccurrence> items, AppLocalizations l) {
    if (!Platform.isAndroid) return Future.value();
    return _work = _work.then((_) => _apply(items, l)).catchError((Object e) {
      logger.warning('Recurring', '周期通知排程暂不可用 (${e.runtimeType})');
    });
  }

  static Future<void> _apply(
      List<RecurringOccurrence> items, AppLocalizations l) async {
    final plugin = FlutterLocalNotificationsPlugin();
    final prefs = await SharedPreferences.getInstance();
    final before = prefs.getString(_key);
    if (before == null && items.isEmpty) return;
    final previous = jsonDecode(before ?? '{}') as Map<String, dynamic>;
    final next = <String, int>{};
    final now = DateTime.now();
    final enabled = await plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.areNotificationsEnabled() ==
        true;
    final details = NotificationDetails(
        android: AndroidNotificationDetails(
            'recurring_bills', l.recurringTransactionTitle,
            icon: '@mipmap/ic_launcher',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority));
    final alerts = plan(items, now);
    int id(String key) =>
        1000000 + (int.parse(key.substring(0, 8), radix: 16) & 0x3fffffff);
    for (final alert in alerts) {
      if (!enabled) continue;
      final key = alert.key;
      final stamp = alert.when.millisecondsSinceEpoch;
      if (previous[key] != stamp) {
        final body = switch (alert.kind) {
          RecurringAlertKind.posted => l.recurringAlertPosted,
          RecurringAlertKind.soon => l.recurringAlertSoon,
          RecurringAlertKind.due => l.recurringAlertDue,
        };
        final payload =
            'beecount://open?page=recurring&taskId=${alert.ledgerId}';
        if (alert.when.isAfter(now)) {
          await plugin.zonedSchedule(id(key), l.recurringTransactionTitle, body,
              tz.TZDateTime.from(alert.when, tz.UTC), details,
              payload: payload,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime);
        } else {
          await plugin.show(id(key), l.recurringTransactionTitle, body, details,
              payload: payload);
        }
      }
      next[key] = stamp;
    }
    for (final key in previous.keys.where((k) => !next.containsKey(k))) {
      await plugin.cancel(id(key));
    }
    final encoded = jsonEncode(next);
    if (before != encoded) await prefs.setString(_key, encoded);
  }
}
