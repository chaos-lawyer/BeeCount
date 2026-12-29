import 'dart:io' show Platform;

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../l10n/app_localizations.dart';
import 'bindings/recurring_editor_pickers.dart';

String recurringModeLabel(AppLocalizations l, String mode) => switch (mode) {
      'confirm' => l.recurringConfirm,
      'remind' => l.recurringRemind,
      _ => l.recurringAuto,
    };

class RecurringOptions {
  const RecurringOptions({this.mode = 'auto', this.days, this.after = false});

  factory RecurringOptions.fromJson(Map<String, dynamic> config) =>
      RecurringOptions(
        mode: config['execution_mode'] as String? ?? 'auto',
        days: config['reminder_days'] as int?,
        after: config['notify_after'] == true,
      );

  final String mode;
  final int? days;
  final bool after;
  bool get hasAlerts => days != null || after || mode != 'auto';
  Map<String, dynamic> toJson() => {
        'execution_mode': mode,
        'reminder_days': days,
        'notify_after': after,
      };

  // A denied notification permission must never prevent saving the rule.
  Future<void> requestAlerts(BuildContext context) async {
    if (!Platform.isAndroid || !hasAlerts) return;
    try {
      final android = FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (await android?.areNotificationsEnabled() == true) return;
      final allowed = await android?.requestNotificationsPermission();
      if (allowed == false && context.mounted) {
        showBeeToast(
            context, AppLocalizations.of(context).recurringAlertDenied);
      }
    } catch (_) {
      // An in-app reminder is always available.
    }
  }
}

class RecurringOptionsPanel extends StatelessWidget {
  const RecurringOptionsPanel(
      {super.key, required this.value, required this.onChanged});
  final RecurringOptions value;
  final ValueChanged<RecurringOptions>? onChanged;

  Future<void> _chooseDays(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final days = await showBeeSheet<int>(context,
        title: l.recurringLead,
        child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final n in [-1, if (value.mode != 'auto') 0, 1, 3, 7, -2])
            BeeMenuRow(
              title: n == -2
                  ? l.recurringLeadCustom
                  : _leadLabel(l, n < 0 ? null : n),
              trailing: n == -2
                  ? const BeeLineIcon('ChevronRight')
                  : n == (value.days ?? -1)
                      ? const BeeLineIcon('Check')
                      : const SizedBox.shrink(),
              onTap: () => Navigator.pop(context, n),
            ),
        ])));
    if (days == null || !context.mounted) return;
    final result = days == -2
        ? await showRecurringEditorWheel<int>(context,
            initial: (value.days ?? 1).clamp(1, 365),
            items: List.generate(365, (i) => i + 1),
            labelBuilder: l.recurringLeadDays,
            title: l.recurringLeadCustom)
        : days;
    if (result != null && context.mounted) {
      onChanged?.call(RecurringOptions(
          mode: value.mode,
          days: result == -1 ? null : result,
          after: value.after));
    }
  }

  String _leadLabel(AppLocalizations l, int? days) => switch (days) {
        null => l.recurringLeadOff,
        0 => l.recurringLeadToday,
        _ => l.recurringLeadDays(days),
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final enabled = onChanged != null;
    return BeeSurface(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.recurringMode,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  BeeSegmented<String>(
                    items: [
                      for (final m in const ['auto', 'confirm', 'remind'])
                        BeeSegment(m, recurringModeLabel(l, m))
                    ],
                    value: value.mode,
                    onChanged: !enabled
                        ? null
                        : (mode) => onChanged!(RecurringOptions(
                            mode: mode,
                            days: mode == 'auto' && value.days == 0
                                ? null
                                : value.days,
                            after: mode == 'auto' && value.days == 0 ||
                                mode != 'remind' && value.after)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                      switch (value.mode) {
                        'confirm' => l.recurringConfirmHint,
                        'remind' => l.recurringRemindHint,
                        _ => l.recurringAutoHint,
                      },
                      style: TextStyle(
                          fontSize: 12,
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant)),
                ])),
        const BeeDivider(),
        BeeMenuRow(
            key: const ValueKey('recurring-lead'),
            title: l.recurringLead,
            trailing: Expanded(
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Flexible(
                  child: Text(_leadLabel(l, value.days),
                      textAlign: TextAlign.end,
                      style: TextStyle(
                          fontSize: 13,
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant))),
              const BeeLineIcon('ChevronRight', size: 16),
            ])),
            onTap: enabled ? () => _chooseDays(context) : null),
        if (value.mode != 'remind') ...[
          const BeeDivider(),
          BeeMenuRow(
              title: l.recurringNotifyAfter,
              trailing: Switch.adaptive(
                  key: const ValueKey('recurring-after'),
                  value: value.after,
                  onChanged: !enabled
                      ? null
                      : (after) => onChanged!(RecurringOptions(
                          mode: value.mode, days: value.days, after: after)))),
        ]
      ]),
    );
  }
}
