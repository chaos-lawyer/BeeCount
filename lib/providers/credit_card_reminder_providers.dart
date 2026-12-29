import 'dart:ui' show Locale;

import 'package:shared_preferences/shared_preferences.dart';

import '../services/system/logger_service.dart';
import '../utils/app_localizations_resolver.dart';
import '../utils/credit_card_statement.dart';
import '../utils/notification_factory.dart';
import 'language_provider.dart';

/// 信用卡还款提醒服务
///
/// 使用 SharedPreferences 存储设置，通知 ID 为 2000 + accountId
class CreditCardReminderService {
  static Set<int> enabledAccountIds(SharedPreferences prefs) {
    const prefix = 'cc_reminder_enabled_';
    return prefs
        .getKeys()
        .where((key) => key.startsWith(prefix) && prefs.get(key) == true)
        .map((key) => int.tryParse(key.substring(prefix.length)))
        .whereType<int>()
        .toSet();
  }

  /// 本期已记过还款就跳过本期提醒，不要求账面余额归零。
  /// 先确定实际还款日（含短月），再按日历计算提前日期。
  static DateTime nextReminderDate({
    required int paymentDueDay,
    required int daysBefore,
    required DateTime now,
    CreditCardStatement? statement,
    int hour = 10,
    int minute = 0,
  }) =>
      _plan(
              paymentDueDay: paymentDueDay,
              daysBefore: daysBefore,
              now: now,
              statement: statement,
              hour: hour,
              minute: minute)
          .scheduled;

  static ({DateTime scheduled, DateTime due}) _plan({
    required int paymentDueDay,
    required int daysBefore,
    required DateTime now,
    required CreditCardStatement? statement,
    required int hour,
    required int minute,
  }) {
    final due = statement?.cycle.dueDate;
    final anchor = due ?? now;
    var offset = due != null &&
            (statement!.isPaidOff || statement.hasRepaymentSinceStatement)
        ? 1
        : 0;
    while (true) {
      final date = clampCreditCalendarDay(
          anchor.year, anchor.month + offset, paymentDueDay);
      final scheduled =
          DateTime(date.year, date.month, date.day - daysBefore, hour, minute);
      if (scheduled.isAfter(now)) return (scheduled: scheduled, due: date);
      // If the advance notice has passed, a newly enabled unpaid
      // statement can still receive its due-day notice.
      if (offset == 0 && due != null) {
        final onDue = DateTime(date.year, date.month, date.day, hour, minute);
        if (onDue.isAfter(now)) return (scheduled: onDue, due: date);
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
    Locale? locale,
  }) async {
    try {
      final notificationUtil = NotificationFactory.getInstance();
      final notificationId = 2000 + accountId;
      final plan = _plan(
        now: DateTime.now(),
        statement: statement,
        paymentDueDay: paymentDueDay,
        daysBefore: daysBefore,
        hour: hour,
        minute: minute,
      );

      // 提前提醒错过后也可能回退到到期日，按实际调度日期决定文案。
      final scheduledDate = plan.scheduled;
      final onDueDay = scheduledDate.day == plan.due.day &&
          scheduledDate.month == plan.due.month;
      final l10n = resolveAppLocalizations(locale);
      await notificationUtil.scheduleOnceReminder(
        id: notificationId,
        title: onDueDay
            ? accountName
            : l10n.creditCardReminderDueSoonTitle(accountName),
        body: onDueDay
            ? l10n.creditCardReminderDueTodayBody
            : l10n.creditCardReminderDueBody(plan.due.day),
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
      final enabledIds = enabledAccountIds(prefs);
      if (enabledIds.isEmpty) return;
      final accounts = await getCreditCardAccounts();
      // 同步删除或转为其他账户类型时，本地也要撤销旧卡的闹钟。
      final currentIds = accounts.map((a) => a.id as int).toSet();
      for (final id in enabledIds.difference(currentIds)) {
        await cancelReminder(id);
      }
      Map<int, CreditCardStatement> statements = const {};
      if (loadStatements != null) {
        try {
          statements = await loadStatements();
        } catch (e) {
          logger.warning('CreditCardReminder', '无法读取账期，按配置的还款日提醒');
        }
      }

      // 冷启动时语言 Provider 可能尚未加载。
      final language = prefs.getString(LanguageNotifier.languagePrefKey);
      final locale = language == null
          ? null
          : Locale(language,
              prefs.getString(LanguageNotifier.languagePrefCountryKey));
      for (final account in accounts) {
        final accountId = account.id as int;
        final enabled =
            prefs.getBool('cc_reminder_enabled_$accountId') ?? false;
        if (!enabled) continue;

        final paymentDueDay = account.paymentDueDay as int?;
        if (paymentDueDay == null) {
          await cancelReminder(accountId);
          continue;
        }

        final daysBefore = prefs.getInt('cc_reminder_days_$accountId') ?? 3;
        final accountName = account.name as String;

        await scheduleReminder(
          accountId: accountId,
          accountName: accountName,
          locale: locale,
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
