import 'dart:convert';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../data/db.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../utils/month_range.dart';
import 'transaction_search.dart';

typedef SavedQuery = ({TransactionSearchFilter filter, String query});

String _key(int id, String? syncId) =>
    syncId?.isNotEmpty == true ? 's:$syncId' : 'i:$id';

Map<String, Object?> encodeSearch(TransactionSearchController c, bool rolling) {
  final f = c.filter;
  final a = c.accounts.where((a) => a.id == f.accountId).firstOrNull;
  final t = c.availableTags.where((t) => t.id == f.tagId).firstOrNull;
  if ((f.accountId != null && a == null) || (f.tagId != null && t == null)) {
    throw StateError('Selected resource is unavailable');
  }
  return {
    'query': c.query,
    'rolling': rolling,
    'kind': f.kind,
    'category':
        f.category == null ? null : _key(f.category!.id, f.category!.syncId),
    'direct': f.directOnly,
    'account': a == null ? null : _key(a.id, a.syncId),
    'tag': t == null ? null : _key(t.id, t.syncId),
    'basis': f.basis.name,
    'minimum': f.minimum,
    'maximum': f.maximum,
    'start': f.start?.toIso8601String(),
    'end': f.end?.toIso8601String(),
    'noAttachment': f.noAttachment,
    'uncategorized': f.uncategorized,
    'pending': f.pending,
  };
}

SavedQuery? resolveSearch(Map<String, Object?> view,
    TransactionSearchController c, int startDay, DateTime now) {
  final category = c.categories
      .where((a) => _key(a.id, a.syncId) == view['category'])
      .firstOrNull;
  final account = c.accounts
      .where((a) => _key(a.id, a.syncId) == view['account'])
      .firstOrNull;
  final tag = c.availableTags
      .where((a) => _key(a.id, a.syncId) == view['tag'])
      .firstOrNull;
  // Never widen the scope when a previously saved relationship has disappeared.
  if ((view['category'] != null && category == null) ||
      (view['account'] != null && account == null) ||
      (view['tag'] != null && tag == null)) {
    return null;
  }
  final period =
      TransactionSearchFilter.period(labelForDate(now, startDay), startDay);
  final rolling = view['rolling'] == true;
  return (
    query: view['query'] as String,
    filter: TransactionSearchFilter(
      category: category,
      directOnly: view['direct'] == true,
      accountId: account?.id,
      tagId: tag?.id,
      kind: view['kind'] as String?,
      minimum: (view['minimum'] as num?)?.toDouble(),
      maximum: (view['maximum'] as num?)?.toDouble(),
      basis: SearchAmountBasis.values.byName(view['basis'] as String),
      start: rolling
          ? period.start
          : DateTime.tryParse(view['start'] as String? ?? ''),
      end: rolling
          ? period.end
          : DateTime.tryParse(view['end'] as String? ?? ''),
      pending: view['pending'] == true,
      noAttachment: view['noAttachment'] == true,
      uncategorized: view['uncategorized'] == true,
    ),
  );
}

Future<SavedQuery?> showSavedSearches(
    BuildContext context, TransactionSearchController c, Ledger ledger) async {
  final l = AppLocalizations.of(context);
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return null;
  final key = 'v4.searchViews.${_key(ledger.id, ledger.syncId)}';
  final views = <String, Map<String, Object?>>{};
  for (final value in prefs.getStringList(key) ?? const <String>[]) {
    try {
      final data = jsonDecode(value) as Map<String, dynamic>;
      resolveSearch(data, c, ledger.monthStartDay, DateTime.now());
      views[data['name'] as String] = data;
    } catch (_) {
      continue;
    }
  }
  Future<bool> persist() => prefs.setStringList(key, [
        for (final item in views.entries)
          jsonEncode({...item.value, 'name': item.key})
      ]);
  var name = '';
  var rolling = false;
  String? error;
  return showDialog<SavedQuery>(
    context: context,
    builder: (dialog) => StatefulBuilder(
        builder: (dialog, update) => BeeDialog(
              title: Text(l.searchViews),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final entry in views.entries)
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(entry.key),
                      subtitle: entry.value['rolling'] == true
                          ? Text(l.searchRollingPeriod)
                          : null,
                      onTap: () {
                        final query = resolveSearch(entry.value, c,
                            ledger.monthStartDay, DateTime.now());
                        if (query == null) {
                          update(() => error = l.searchSavedViewMissing);
                        } else {
                          Navigator.pop(dialog, query);
                        }
                      },
                      trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: l.commonDelete,
                          onPressed: () async {
                            views.remove(entry.key);
                            final saved = await persist();
                            if (dialog.mounted) {
                              update(
                                  () => error = saved ? null : l.commonError);
                            }
                          })),
                TextField(
                    maxLength: 32,
                    onChanged: (s) => update(() => name = s.trim()),
                    decoration: InputDecoration(labelText: l.searchViewName)),
                CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: rolling,
                    title: Text(l.searchRollingPeriod),
                    onChanged: (v) => update(() => rolling = v == true)),
                if (error != null) Text(error!),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: Text(l.commonCancel)),
                FilledButton(
                    onPressed: name.isEmpty ||
                            views.containsKey(name) ||
                            (!rolling && !c.hasQuery)
                        ? null
                        : () async {
                            try {
                              final data = encodeSearch(c, rolling);
                              views[name] = data;
                              if (!await persist()) {
                                throw StateError('Cannot save view');
                              }
                              if (dialog.mounted) {
                                Navigator.pop(
                                    dialog,
                                    resolveSearch(data, c, ledger.monthStartDay,
                                        DateTime.now()));
                              }
                            } catch (_) {
                              if (dialog.mounted) {
                                update(() => error = l.commonError);
                              }
                            }
                          },
                    child: Text(l.commonSave)),
              ],
            )),
  );
}
