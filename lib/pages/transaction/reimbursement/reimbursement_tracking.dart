import 'dart:convert';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/db.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/database_providers.dart';
import '../../../providers/reimbursement_provider.dart';
import '../../../services/attachment_service.dart'
    show attachmentListRefreshProvider;

enum FollowUpFilter {
  all,
  unsubmitted,
  submitted,
  partial,
  overdue,
  missing;

  String title(AppLocalizations l) => switch (this) {
        all => l.v4SearchAll,
        unsubmitted => l.reimbursementUnsubmitted,
        submitted => l.reimbursementSubmitted,
        partial => l.reimbursementPartial,
        overdue => l.reimbursementOverdue,
        missing => l.searchMissingAttachment,
      };
}

/// Optional, device-local follow-up. It never changes financial records or
/// injects tracking labels into exports or the other ledger members' notes.
class ReimbursementFollowUp {
  const ReimbursementFollowUp({
    this.project = '',
    this.party = '',
    this.submitted,
    this.expected,
    this.missing = false,
  });
  final String project, party;
  final DateTime? submitted, expected;
  final bool missing;

  String encode() => jsonEncode({
        'project': project,
        'party': party,
        'submitted': submitted?.toIso8601String(),
        'expected': expected?.toIso8601String()
      });

  static ReimbursementFollowUp read(String? value, bool missing) {
    if (value != null) {
      try {
        final raw = jsonDecode(value) as Map<String, dynamic>;
        return ReimbursementFollowUp(
          project: raw['project'] as String? ?? '',
          party: raw['party'] as String? ?? '',
          submitted: DateTime.tryParse(raw['submitted'] ?? ''),
          expected: DateTime.tryParse(raw['expected'] ?? ''),
          missing: missing,
        );
      } catch (_) {/* Ignore damaged optional metadata for this row only. */}
    }
    return ReimbursementFollowUp(missing: missing);
  }

  bool overdue(DateTime now) =>
      expected != null &&
      DateUtils.dateOnly(expected!).isBefore(DateUtils.dateOnly(now));
  int waiting(DateTime now, DateTime created) {
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final days =
        day(now).difference(day(submitted ?? created.toLocal())).inDays;
    return days < 0 ? 0 : days;
  }

  bool matches(FollowUpFilter choice, int received, DateTime now) =>
      switch (choice) {
        FollowUpFilter.all => true,
        FollowUpFilter.submitted => submitted != null,
        FollowUpFilter.unsubmitted => submitted == null,
        FollowUpFilter.partial => received > 0,
        FollowUpFilter.overdue => overdue(now),
        FollowUpFilter.missing => missing,
      };
}

String _storageKey(Ledger ledger, Transaction tx) =>
    'reimbursement.follow-up.v1.${ledger.syncId ?? ledger.id}.${tx.syncId}';

final reimbursementFollowUps = FutureProvider.autoDispose
    .family<Map<int, ReimbursementFollowUp>, int>((ref, id) async {
  final activity = ref.watch(reimbursementActivityProvider(id)).valueOrNull;
  final ledger = ref.watch(currentLedgerProvider).valueOrNull;
  ref.watch(attachmentListRefreshProvider);
  final repo = ref.watch(repositoryProvider);
  if (ledger?.id != id || activity == null || activity.advances.isEmpty) {
    return const {};
  }
  final prefs = await SharedPreferences.getInstance();
  final ids = activity.advances.map((row) => row.t.id).toList();
  final counts = <int, int>{};
  for (var i = 0; i < ids.length; i += 500) {
    counts.addAll(await repo
        .getAttachmentCountsForTransactions(ids.skip(i).take(500).toList()));
  }
  return {
    for (final row in activity.advances)
      row.t.id: ReimbursementFollowUp.read(
          prefs.getString(_storageKey(ledger!, row.t)),
          (counts[row.t.id] ?? 0) == 0)
  };
});

Future<void> followUp(BuildContext context, WidgetRef ref, Ledger ledger,
    Transaction tx, ReimbursementFollowUp entry) async {
  final l = AppLocalizations.of(context);
  var project = entry.project, party = entry.party;
  var submitted = entry.submitted, expected = entry.expected;
  final next = await showDialog<ReimbursementFollowUp>(
    context: context,
    builder: (dialog) => StatefulBuilder(builder: (context, update) {
      Widget dateField(
              String label, DateTime? value, ValueChanged<DateTime?> change) =>
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label),
            subtitle:
                value == null ? null : Text(DateFormat.yMd().format(value)),
            trailing: value == null
                ? const Icon(Icons.calendar_today_outlined)
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => update(() => change(null))),
            onTap: () async {
              final date = await showDatePicker(
                  context: context,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2200),
                  initialDate: value ?? DateTime.now());
              if (date != null && context.mounted) update(() => change(date));
            },
          );
      return AlertDialog(
          title: Text(l.reimbursementTrack),
          content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                    initialValue: project,
                    onChanged: (s) => project = s,
                    decoration:
                        InputDecoration(labelText: l.reimbursementProject)),
                TextFormField(
                    initialValue: party,
                    onChanged: (s) => party = s,
                    decoration:
                        InputDecoration(labelText: l.reimbursementParty)),
                dateField(
                    l.reimbursementSubmitDate, submitted, (d) => submitted = d),
                dateField(
                    l.reimbursementExpectedDate, expected, (d) => expected = d),
                Text(l.reimbursementTrackingHint,
                    style: Theme.of(context).textTheme.bodySmall),
              ]))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(l.commonCancel)),
            FilledButton(
                onPressed: () => Navigator.pop(
                    dialog,
                    ReimbursementFollowUp(
                        project: project.trim(),
                        party: party.trim(),
                        submitted: submitted,
                        expected: expected)),
                child: Text(l.commonSave)),
          ]);
    }),
  );
  if (next == null ||
      !context.mounted ||
      tx.syncId == null ||
      ledger.id != tx.ledgerId) {
    return;
  }
  try {
    final prefs = await SharedPreferences.getInstance();
    final key = _storageKey(ledger, tx);
    final empty = next.project.isEmpty &&
        next.party.isEmpty &&
        next.submitted == null &&
        next.expected == null;
    final saved = empty
        ? await prefs.remove(key)
        : await prefs.setString(key, next.encode());
    if (!saved) throw StateError('Follow-up was not saved');
    if (context.mounted) ref.invalidate(reimbursementFollowUps(ledger.id));
  } catch (_) {
    if (context.mounted) {
      showBeeToast(context, l.commonError, tone: BeeTone.error);
    }
  }
}

class FollowUpActions extends StatelessWidget {
  const FollowUpActions(
      {super.key,
      required this.filter,
      required this.project,
      required this.onChange,
      required this.projects});
  final FollowUpFilter filter;
  final String? project;
  final Map<String, ({int missing, int count})> projects;
  final void Function(FollowUpFilter, String?) onChange;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String label(String value) =>
        value.isEmpty ? l.reimbursementNoProject : value;
    return PopupMenuButton<({FollowUpFilter? filter, String? project})>(
      tooltip: l.reimbursementTrack,
      icon: Icon(Icons.filter_alt_outlined,
          color: filter != FollowUpFilter.all || project != null
              ? Theme.of(context).colorScheme.primary
              : null),
      onSelected: (v) =>
          onChange(v.filter ?? filter, v.filter != null ? project : v.project),
      itemBuilder: (_) => [
        for (final option in FollowUpFilter.values)
          CheckedPopupMenuItem(
              value: (filter: option, project: null),
              checked: filter == option,
              child: Text(option.title(l))),
        const PopupMenuDivider(),
        CheckedPopupMenuItem(
            value: (filter: null, project: null),
            checked: project == null,
            child: Text('${l.reimbursementProject} · ${l.v4SearchAll}')),
        for (final item in projects.entries)
          CheckedPopupMenuItem(
              value: (filter: null, project: item.key),
              checked: item.key == project,
              child: Text(
                  '${label(item.key)} · ${l.searchMissingAttachment} ${item.value.missing}/${item.value.count}')),
      ],
    );
  }
}
