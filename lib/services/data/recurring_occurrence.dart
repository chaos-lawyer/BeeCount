import 'package:timezone/timezone.dart' as tz;

import '../../cloud/recurring/recurring_handoff.dart';
import '../../data/db.dart';
import 'recurring_transaction_service.dart';

/// One immutable target for a decision. Never recompute which occurrence a tap
/// belongs to after an amount dialog or a network refresh.
class RecurringOccurrence {
  RecurringOccurrence._({
    required this.date,
    required this.mode,
    required this.amount,
    required this.posted,
    required this.days,
    required this.scope,
    this.local,
    this.cloud,
    this.book,
    this.dueAt,
  });

  final RecurringTransaction? local;
  final CloudRule? cloud;
  final CloudRuleBook? book;
  final String mode, scope;
  final String? dueAt;
  final double amount;
  final int? days;
  final DateTime date;
  final bool posted;

  int get ledgerId => local?.ledgerId ?? book!.ledger.id;
  String get id =>
      '$scope/${local?.id ?? cloud!.id}/${dueAt ?? ruleDate(date)}/$posted';
  String get type => local?.type ?? cloud!.tx['tx_type'] as String;
  String? get currency =>
      local?.currencyCode ??
      (posted ? cloud?.data['posted_notice_currency'] as String? : null) ??
      book?.currencyFor(cloud!.tx);

  bool isDue(DateTime now) => !date.isAfter(now);

  DateTime _civilTime(int before, int hour) {
    if (date is tz.TZDateTime) {
      return tz.TZDateTime((date as tz.TZDateTime).location, date.year,
          date.month, date.day - before, hour);
    }
    return DateTime(date.year, date.month, date.day - before, hour);
  }

  bool visible(DateTime now) {
    if (posted) return true;
    if (isDue(now)) return mode != 'auto';
    return days != null && !_civilTime(days!, 0).isAfter(now);
  }

  // Use calendar days in the schedule's zone, including over DST boundaries.
  // Midnight bills get a morning alert rather than waking the user at midnight.
  DateTime alertTime(int before) =>
      before == 0 && date.hour >= 9 ? date : _civilTime(before, 9);

  Map<String, dynamic> cloudAction(String action, {double? amount}) => {
        'action': action,
        'record_id': cloud!.id,
        'expected_revision': cloud!.revision,
        'due_at': dueAt,
        'confirm': true,
        if (amount != null) 'amount': amount,
      };

  static Iterable<RecurringOccurrence> forLocal(
      Iterable<RecurringTransaction> rules, DateTime now) sync* {
    for (final rule in rules) {
      if (rule.cloudHandoffKey != null || rule.cloudRuleId != null) continue;
      RecurringOccurrence item(
              DateTime date, bool posted) =>
          RecurringOccurrence._(
              date: date,
              scope: 'local/${rule.ledgerId}',
              local: rule,
              mode: rule.executionMode,
              posted: posted,
              days: rule.reminderDays,
              amount: posted
                  ? rule.postedNoticeAmount ?? rule.amount
                  : rule.amount);
      if (rule.postedNoticeAt != null) yield item(rule.postedNoticeAt!, true);
      if (!rule.enabled ||
          (rule.executionMode == 'auto' && rule.reminderDays == null)) {
        continue;
      }
      final next = RecurringTransactionService.nextActionDate(rule, now);
      if (next != null) yield item(next, false);
    }
  }

  static Iterable<RecurringOccurrence> forCloud(CloudRuleBook book) sync* {
    if (!book.supportsOccurrenceActions) return;
    for (final rule in book.rules) {
      if (!rule.canEdit) continue;
      final config = rule.config;
      final mode = config['execution_mode'] as String? ?? 'auto';
      final days = config['reminder_days'] as int?;
      for (final posted in [true, false]) {
        if (!posted &&
            (rule.status != 'active' || (mode == 'auto' && days == null))) {
          continue;
        }
        final due = (posted
            ? rule.data['posted_notice_at']
            : rule.json['next_due_at']) as String?;
        if (due == null) continue;
        final instant = DateTime.tryParse(due);
        if (instant == null) continue;
        DateTime local = instant.toLocal();
        try {
          local = tz.TZDateTime.from(instant,
              tz.getLocation(config['time_zone'] as String? ?? book.zone));
        } on tz.LocationNotFoundException {
          // Offline support for a server with newer time zone data.
        }
        final actual =
            posted ? rule.data['posted_notice_amount'] as num? : null;
        yield RecurringOccurrence._(
          date: local,
          scope: book.scope,
          book: book,
          cloud: rule,
          dueAt: due,
          mode: mode,
          posted: posted,
          days: days,
          amount: (actual ?? rule.tx['amount'] as num).toDouble(),
        );
      }
    }
  }
}
