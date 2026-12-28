import '../utils/credit_card_statement.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/system/logger_service.dart';
import '../utils/app_localizations_resolver.dart';
import '../utils/notification_factory.dart';

/// 信用卡还款提醒服务
///
/// 使用 SharedPreferences 存储设置，通知 ID 为 2000 + accountId
class CreditCardReminderService {
  /// A paid statement suppresses its own reminder only. Anchor to the
  /// clamped due day before subtracting a lead time across month boundaries.
  static DateTime nextReminderDate({
    required int paymentDueDay,
    required int daysBefore,
    required DateTime now,
    CreditCardStatement? statement,
    int hour = 10,
    int minute = 0,
  }) {
    final due = statement?.cycle.dueDate;
    final anchor = due ?? now;
    var offset = due != null && statement!.isPaidOff ? 1 : 0;
    while (true) {
      final date = clampCreditCalendarDay(
          anchor.year, anchor.month + offset, paymentDueDay);
      final scheduled =
          DateTime(date.year, date.month, date.day - daysBefore, hour, minute);
      if (scheduled.isAfter(now)) return scheduled;
      // If the advance notice has passed, a newly enabled unpaid
      // statement can still receive its due-day notice.
      if (offset == 0 && due != null) {
        final onDue = DateTime(date.year, date.month, date.day, hour, minute);
        if (onDue.isAfter(now)) return onDue;
      }
      offset++;
    }
  }

  /// 调度还款提醒
  static Future<void> scheduleReminder({
    required int accountId,
    required String accountName,
    CreditCardStatement? statement,
    required int paymentDueDay,
    required int daysBefore,
    int hour = 10,
    int minute = 0,
  }) async {
    try {
      final notificationUtil = NotificationFactory.getInstance();
      final notificationId = 2000 + accountId;
      final scheduledDate = nextReminderDate(
        now: DateTime.now(),
        statement: statement,
        paymentDueDay: paymentDueDay,
        daysBefore: daysBefore,
        hour: hour,
        minute: minute,
      );

      final l10n = resolveAppLocalizations(null);
      await notificationUtil.scheduleOnceReminder(
        id: notificationId,
        title: l10n.creditCardReminderDueSoonTitle(accountName),
        body: l10n.creditCardReminderDueBody(paymentDueDay),
        scheduledDate: scheduledDate,
      );

      logger.info('CreditCardReminder',
          '已调度提醒: accountId=$accountId, 时间=$scheduledDate');
    } catch (e, stack) {
      logger.error('CreditCardReminder', '调度提醒失败', e, stack);
    }
  }

  /// 取消还款提醒
  static Future<void> cancelReminder(int accountId) async {
    try {
      final notificationUtil = NotificationFactory.getInstance();
      final notificationId = 2000 + accountId;
      await notificationUtil.cancelNotification(notificationId);
      logger.info('CreditCardReminder', '已取消提醒: accountId=$accountId');
    } catch (e, stack) {
      logger.error('CreditCardReminder', '取消提醒失败', e, stack);
    }
  }

  /// 恢复所有信用卡提醒（应用启动时调用）
  static Future<void> restoreAllReminders({
    required Future<List<dynamic>> Function() getCreditCardAccounts,
    Future<Map<int, CreditCardStatement>> Function()? loadStatements,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.getKeys().any((k) =>
          k.startsWith('cc_reminder_enabled_') && prefs.get(k) == true)) {
        return;
      }
      final accounts = await getCreditCardAccounts();
      Map<int, CreditCardStatement> statements = const {};
      if (loadStatements != null) {
        try {
          statements = await loadStatements();
        } catch (e) {
          logger.warning('CreditCardReminder', '无法读取账期，按配置的还款日提醒');
        }
      }

      for (final account in accounts) {
        final accountId = account.id as int;
        final enabled =
            prefs.getBool('cc_reminder_enabled_$accountId') ?? false;
        if (!enabled) continue;

        final paymentDueDay = account.paymentDueDay as int?;
        if (paymentDueDay == null) continue;

        final daysBefore = prefs.getInt('cc_reminder_days_$accountId') ?? 3;
        final accountName = account.name as String;

        await scheduleReminder(
          accountId: accountId,
          accountName: accountName,
          statement: statements[accountId],
          paymentDueDay: paymentDueDay,
          daysBefore: daysBefore,
        );
      }

      logger.info('CreditCardReminder', '已恢复所有信用卡提醒');
    } catch (e, stack) {
      logger.error('CreditCardReminder', '恢复提醒失败', e, stack);
    }
  }
}
