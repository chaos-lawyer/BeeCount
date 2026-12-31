import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../data/db.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../utils/category_utils.dart';
import 'recording_category_section.dart';
import 'transfer_inline_accounts.dart';

/// Lives only as long as the current editor and ledger. The next entry has
/// no access to the previous note, amount, attachments or settlement details.
class RecordingBatch {
  bool account = false;
  bool date = true;
  bool tags = false;
  bool configured = false;
  List<int> retained = const [];

  void carry(List<int> selected) {
    retained = tags ? List.unmodifiable(selected) : const [];
  }
}

typedef RecordingPair = ({Account account, Category category});
typedef PairScope = ({int ledger, String? syncId, String kind});

String _key(PairScope scope) =>
    'recording.pairs.v1.${scope.syncId ?? scope.ledger}.${scope.kind}';
String _resource(int id, String? sync) =>
    sync == null || sync.isEmpty ? 'local:$id' : 'sync:$sync';
String _category(Category category) => _resource(category.id, category.syncId);
String _account(Account account) => _resource(account.id, account.syncId);

/// The last ordinary entry is local to the device, ledger and direction.
/// Keep references only. A remote import or backdated edit is not a choice.
class RecordingCategoryMemory {
  RecordingCategoryMemory._(this._prefs);

  final SharedPreferences _prefs;

  static Future<RecordingCategoryMemory?> load() async {
    try {
      return RecordingCategoryMemory._(await SharedPreferences.getInstance());
    } catch (_) {
      return null; // Unavailable preferences must not block recording.
    }
  }

  String _key(Ledger ledger, String kind) {
    final book = _resource(ledger.id, ledger.syncId);
    final local = book.startsWith('local:')
        ? '.${ledger.createdAt.millisecondsSinceEpoch}'
        : '';
    return 'recording.lastCategory.v1.$book$local.$kind';
  }

  Category? read(Ledger ledger, String kind, List<Category> choices) {
    final value = _prefs.get(_key(ledger, kind));
    if (value is! String) return null;
    return choices
        .where((c) => c.kind == kind && _category(c) == value)
        .firstOrNull;
  }

  Future<void> remember(Ledger ledger, Category category) async {
    final key = _key(ledger, category.kind);
    final value = _category(category);
    if (_prefs.get(key) == value) return;
    try {
      // SharedPreferences updates its in-memory cache before the disk write.
      // Save & Next can therefore read this choice immediately.
      await _prefs.setString(key, value);
    } catch (_) {
      // The entry has already committed. Never invite a second submission.
    }
  }
}

String pairLabel(BuildContext context, RecordingPair pair) =>
    '${CategoryUtils.getDisplayName(pair.category.name, context)} · ${pair.account.name}';

/// Keep references only. Removed or hidden accounts, changed ledger scopes
/// and deleted categories must never fall back to an unrelated resource.
final recordingPairsProvider = FutureProvider.autoDispose
    .family<List<RecordingPair>, PairScope>((ref, scope) async {
  final prefs = await SharedPreferences.getInstance();
  final keys = prefs.getStringList(_key(scope)) ?? const [];
  if (keys.isEmpty) return const [];
  final categories = ref.watch(
      recordingCategoriesProvider((ledgerId: scope.ledger, kind: scope.kind))
          .future);
  final accounts = ref.watch(transferInlineAccountsProvider(
      (ledgerId: scope.ledger, fromPin: null, toPin: null)).future);
  final (available, wallet) = await (categories, accounts).wait;
  final result = <RecordingPair>[];
  for (final value in keys.take(3)) {
    try {
      final list = jsonDecode(value) as List;
      final category =
          available.where((c) => _category(c) == list[0]).firstOrNull;
      final account = wallet.where((a) => _account(a) == list[1]).firstOrNull;
      if (category != null && account != null) {
        result.add((category: category, account: account));
      }
    } catch (_) {/* Ignore an obsolete shortcut. */}
  }
  return result;
});

Future<void> saveRecordingPairs(
    PairScope scope, List<RecordingPair> pairs) async {
  if (pairs.length > 3) throw ArgumentError.value(pairs.length);
  final prefs = await SharedPreferences.getInstance();
  final saved = await prefs.setStringList(_key(scope), [
    for (final pair in pairs)
      jsonEncode([_category(pair.category), _account(pair.account)]),
  ]);
  if (!saved) throw StateError('Recording pairs were not saved');
}

Future<({bool account, bool date, bool tags, List<RecordingPair> pairs})?>
    chooseBatchFields(
  BuildContext context,
  RecordingBatch batch,
  List<RecordingPair> saved,
  RecordingPair? current,
  bool accountsEnabled,
  String? accountName,
  List<Tag> selectedTags,
) {
  final l = AppLocalizations.of(context);
  var account = batch.account, date = batch.date, tags = batch.tags;
  final pairs = saved.toList();
  return showDialog<
      ({bool account, bool date, bool tags, List<RecordingPair> pairs})>(
    context: context,
    builder: (dialog) => StatefulBuilder(builder: (context, update) {
      final included = pairs.any((p) =>
          p.account.id == current?.account.id &&
          p.category.id == current?.category.id);
      return AlertDialog(
          title: Text(l.recordingLockBatch),
          content: SizedBox(
              width: 370,
              child: SingleChildScrollView(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    Text(l.recordingLockHint,
                        style: Theme.of(context).textTheme.bodySmall),
                    if (accountsEnabled)
                      CheckboxListTile(
                          key: const ValueKey('recording-lock-account'),
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.exportCsvHeaderAccount),
                          subtitle:
                              accountName == null ? null : Text(accountName),
                          value: account,
                          onChanged: (v) => update(() => account = v!)),
                    CheckboxListTile(
                        key: const ValueKey('recording-lock-date'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(l.importFieldDate),
                        value: date,
                        onChanged: (v) => update(() => date = v!)),
                    CheckboxListTile(
                        key: const ValueKey('recording-lock-tags'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(l.exportCsvHeaderTags),
                        subtitle: selectedTags.isEmpty
                            ? null
                            : Text(selectedTags.map((t) => t.name).join(' · ')),
                        value: tags,
                        onChanged: (v) => update(() => tags = v!)),
                    if (accountsEnabled) ...[
                      const Divider(),
                      ListTile(
                          key: const ValueKey('recording-pin-pair'),
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.recordingPinCombination),
                          subtitle: Text(current == null
                              ? l.recordingPairSelect
                              : !included && pairs.length >= 3
                                  ? l.recordingPairLimit
                                  : pairLabel(context, current)),
                          trailing: Icon(
                              included ? Icons.check : Icons.push_pin_outlined),
                          enabled:
                              current != null && !included && pairs.length < 3,
                          onTap:
                              current == null || included || pairs.length >= 3
                                  ? null
                                  : () => update(() => pairs.add(current))),
                      for (final pair in pairs)
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(pairLabel(context, pair)),
                            trailing: IconButton(
                                tooltip: l.commonRemove,
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () =>
                                    update(() => pairs.remove(pair)))),
                    ],
                  ]))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(l.commonCancel)),
            FilledButton(
                key: const ValueKey('recording-lock-save'),
                onPressed: () => Navigator.pop(dialog,
                    (account: account, date: date, tags: tags, pairs: pairs)),
                child: Text(l.commonSave)),
          ]);
    }),
  );
}
