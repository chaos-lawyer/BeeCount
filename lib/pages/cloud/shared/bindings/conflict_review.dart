import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../cloud/sync/sync_engine.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';

Future<void> openConflictReview(BuildContext context, WidgetRef ref) async {
  final engine = ref.read(syncServiceProvider);
  final ledger = ref.read(currentLedgerIdProvider);
  if (engine is! SyncEngine || ledger <= 0) return;
  final l = AppLocalizations.of(context);
  try {
    final rows = await engine.recentConflicts(ledger);
    if (!context.mounted ||
        rows.isEmpty ||
        ledger != ref.read(currentLedgerIdProvider)) {
      return;
    }
    final id = await showModalBottomSheet<int>(
        context: context,
        useSafeArea: true,
        builder: (context) => SafeArea(
            child: ListView.builder(
                shrinkWrap: true,
                itemCount: rows.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return ListTile(title: Text(l.conflictReview));
                  }
                  final row = rows[index - 1];
                  final wire = jsonDecode(row.wireJson!) as Map;
                  final payload = (wire['change'] as Map?)?['payload'] as Map?;
                  final title = payload?['note'] ??
                      payload?['name'] ??
                      payload?['categoryName'] ??
                      row.entityType;
                  return ListTile(
                    title: Text('$title  ${payload?['amount'] ?? ''}',
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '${row.pushedAt?.toLocal()} · ${wire['conflict'] ?? ''}'),
                    leading: Icon(wire['saved'] == true
                        ? Icons.bookmark
                        : Icons.compare_arrows),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(context, row.id),
                  );
                })));
    if (id == null ||
        !context.mounted ||
        ledger != ref.read(currentLedgerIdProvider)) {
      return;
    }
    final review = await engine.reviewConflict(ledger, id);
    if (!context.mounted) return;
    final selected = <String>{};
    final action = await showDialog<String>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: Text(l.conflictReview),
                  content: SizedBox(
                      width: 400,
                      child: ListView(shrinkWrap: true, children: [
                        Text(l.conflictHelp,
                            style: Theme.of(context).textTheme.bodySmall),
                        for (final key in review.differences)
                          CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(_label(l, key)),
                              subtitle: Text(
                                  '${l.conflictSubmitted} · ${_value(review.submitted[key])}\n'
                                  '${l.conflictCurrent} · ${_value(review.current[key])}'),
                              value: selected.contains(key),
                              onChanged: review.applicable.contains(key)
                                  ? (on) => update(() {
                                        if (on == true) {
                                          selected.add(key);
                                        } else {
                                          selected.remove(key);
                                        }
                                      })
                                  : null),
                      ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l.commonCancel)),
                    TextButton(
                        onPressed: () => Navigator.pop(context, 'keep'),
                        child: Text(l.conflictKeep)),
                    TextButton(
                        onPressed: () => Navigator.pop(context, 'draft'),
                        child: Text(l.conflictDraft)),
                    FilledButton(
                        onPressed: selected.isEmpty
                            ? null
                            : () => Navigator.pop(context, 'apply'),
                        child: Text(l.conflictApply)),
                  ],
                )));
    if (action == null || !context.mounted) return;
    if (action == 'keep') {
      final discard = await showDialog<bool>(
          context: context,
          builder: (context) =>
              AlertDialog(title: Text(l.conflictDiscard), actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.commonCancel)),
                TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l.commonConfirm)),
              ]));
      if (discard != true) return;
    }
    if (!context.mounted ||
        ledger != ref.read(currentLedgerIdProvider) ||
        !identical(engine, ref.read(syncServiceProvider))) {
      return;
    }
    await engine.resolveConflict(ledger, review,
        fields: action == 'apply' ? selected : const {},
        saveDraft: action == 'draft');
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.commonSaved)));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.conflictStale)));
    }
  }
}

String _value(dynamic value) {
  if (value == null || value == '') return '—';
  if (value is String) return value;
  return jsonEncode(value);
}

String _label(AppLocalizations l, String key) => switch (key) {
      'note' => l.conflictNote,
      'amount' => l.conflictMoney,
      'happenedAt' => l.conflictTime,
      'categoryName' => l.categoryNameLabel,
      'accountName' => l.accountNameLabel,
      'excludeFromStats' => l.txFlagExcludeFromStats,
      'excludeFromBudget' => l.txFlagExcludeFromBudget,
      'tags' => l.syncHealthRowTag,
      _ => key,
    };
