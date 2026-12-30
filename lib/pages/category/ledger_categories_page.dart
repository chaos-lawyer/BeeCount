import 'dart:async';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart' as db;
import '../../data/ledger_category_preferences.dart';
import '../../data/repositories/local/local_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../services/billing/post_processor.dart';
import '../../services/system/logger_service.dart';
import '../../utils/category_utils.dart';
import '../shared/resources/bindings/recording_category_icon.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';

/// Legacy imports can predate category sync IDs. Never persist a local integer
/// ID (or a category name) as a cross-device preference.
final _libraryProvider =
    FutureProvider.autoDispose<List<db.Category>>((ref) async {
  final repo = ref.watch(repositoryProvider) as LocalRepository;
  final all = await ref.watch(categoriesProvider.future);
  if (all.any((c) => c.kind != 'transfer' && (c.syncId ?? '').isEmpty)) {
    await ensureCategorySyncIds(repo);
    return repo.getAllCategories();
  }
  return all;
});

class LedgerCategoriesPage extends ConsumerStatefulWidget {
  const LedgerCategoriesPage({super.key, this.initialTabIndex = 0});
  final int initialTabIndex;

  @override
  ConsumerState<LedgerCategoriesPage> createState() => _LedgerCategoriesState();
}

class _LedgerCategoriesState extends ConsumerState<LedgerCategoriesPage> {
  late int _ledgerId = ref.read(currentLedgerIdProvider);
  late int _tab = widget.initialTabIndex;
  final _expanded = <int>{};
  LedgerCategoryPreferences? _draft, _base;
  bool _saving = false;

  AppLocalizations get l => AppLocalizations.of(context);

  bool _same(LedgerCategoryPreferences a, LedgerCategoryPreferences b) =>
      listEquals(a.order, b.order) &&
      setEquals(a.disabled.toSet(), b.disabled.toSet());

  void _edit(db.Ledger ledger, LedgerCategoryPreferences next) {
    setState(() {
      _base ??= LedgerCategoryPreferences.fromLedger(ledger);
      if (_same(_base!, next)) {
        _draft = _base = null;
      } else {
        _draft = next;
      }
    });
  }

  Future<bool> _canDiscard() async =>
      _draft == null ||
      await showBeeConfirm(context,
          title: l.ledgerCategoriesDiscard,
          message: l.ledgerCategoriesDiscardHint,
          cancelLabel: l.commonCancel,
          confirmLabel: l.commonConfirm);

  Future<void> _pickLedger(List<db.Ledger> ledgers) async {
    final selected = await showBeeDialog<int>(context,
        title: l.ledgerSelect,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final ledger in ledgers)
            BeeMenuRow(
              title: ledger.name,
              selected: ledger.id == _ledgerId,
              subtitle:
                  ledger.myRole == 'owner' ? null : l.ledgerCategoriesOwnerOnly,
              onTap: ledger.myRole != 'owner'
                  ? null
                  : () => Navigator.pop(context, ledger.id),
            ),
        ]));
    if (!mounted || selected == null || selected == _ledgerId) return;
    if (!await _canDiscard() || !mounted) return;
    setState(() {
      _ledgerId = selected;
      _expanded.clear();
      _draft = _base = null;
    });
  }

  Future<void> _save(db.Ledger ledger) async {
    final draft = _draft;
    if (_saving || draft == null || ledger.myRole != 'owner') return;
    if (!_same(_base!, LedgerCategoryPreferences.fromLedger(ledger))) {
      final replace = await showBeeConfirm(context,
          title: l.ledgerCategoriesTitle,
          message: l.ledgerCategoriesConflict,
          cancelLabel: l.commonCancel,
          confirmLabel: l.commonSave);
      if (!mounted || !replace) return;
    }
    setState(() => _saving = true);
    try {
      await saveLedgerCategoryPreferences(
          ref.read(repositoryProvider) as LocalRepository, ledger.id, draft);
      if (!mounted) return;
      _draft = _base = null;
      ref.read(categoryListRefreshProvider.notifier).state++;
      ref.invalidate(ledgerByIdProvider(ledger.id));
      unawaited(PostProcessor.sync(ref, ledgerId: ledger.id));
      showBeeToast(context, l.commonSaved, tone: BeeTone.success);
    } catch (error, stack) {
      logger.error('LedgerCategories', '保存账本分类失败', error, stack);
      if (mounted) showBeeToast(context, l.commonFailed, tone: BeeTone.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(ledgersStreamProvider);
    final ledgers = books.valueOrNull ?? const <db.Ledger>[];
    final ledger = ledgers.where((v) => v.id == _ledgerId).firstOrNull;
    final owner = ledger?.myRole == 'owner';
    final library = owner ? ref.watch(_libraryProvider) : null;

    final failed = books.hasError || library?.hasError == true;
    final all = library?.valueOrNull;
    final canSave = owner && !failed && all != null && _draft != null;
    Widget content() {
      if (failed) {
        return Center(
            child: BeeStatus(
                label: l.commonFailed,
                tone: BeeTone.error,
                action: BeeButton(
                  label: l.helpCenterRetry,
                  onPressed: () {
                    ref.invalidate(ledgersStreamProvider);
                    ref.invalidate(categoriesProvider);
                  },
                )));
      }
      if (books.valueOrNull == null || (owner && all == null)) {
        return const Center(child: CircularProgressIndicator());
      }
      if (ledger == null) {
        return Center(
            child: BeeStatus(
                label: ledgers.isEmpty ? l.ledgersEmpty : l.ledgerSelect));
      }
      if (!owner) {
        return Center(child: BeeStatus(label: l.ledgerCategoriesOwnerOnly));
      }
      return _categories(ledger, all!);
    }

    return PopScope<void>(
      canPop: !_saving && _draft == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && !_saving && await _canDiscard() && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: V4PageScaffold(
        body: AbsorbPointer(
          absorbing: _saving,
          child: Column(children: [
            BeePageHeader(
              title: l.ledgerCategoriesTitle,
              leading: const BackButton(),
              actions: [
                BeeButton(
                  label: l.commonSave,
                  compact: true,
                  loading: _saving,
                  onPressed: canSave ? () => _save(ledger!) : null,
                ),
              ],
            ),
            if (ledgers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(17, 0, 17, 8),
                child: BeeSurface(
                  padding: EdgeInsets.zero,
                  child: BeeMenuRow(
                    key: const ValueKey('ledger-category-picker'),
                    title: ledger?.name ?? l.ledgerSelect,
                    leading: const BeeLineIcon('BookOpen'),
                    trailing: const BeeLineIcon('ChevronDown', size: 17),
                    onTap: () => _pickLedger(ledgers),
                  ),
                ),
              ),
            if (owner)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: BeeSegmented<int>(
                  items: [
                    BeeSegment(0, l.categoryExpense),
                    BeeSegment(1, l.categoryIncome),
                  ],
                  value: _tab,
                  onChanged: (tab) => setState(() => _tab = tab),
                ),
              ),
            Expanded(child: content()),
          ]),
        ),
      ),
    );
  }

  Widget _categories(db.Ledger ledger, List<db.Category> all) {
    final prefs = _draft ?? LedgerCategoryPreferences.fromLedger(ledger);
    final kind = _tab == 0 ? 'expense' : 'income';
    final roots = <db.Category>[];
    final groups = <int, List<db.Category>>{};
    for (final c in prefs.apply(all, includeDisabled: true)) {
      if (c.kind != kind) continue;
      if (c.parentId == null || c.level == 1) {
        roots.add(c);
      } else {
        (groups[c.parentId!] ??= []).add(c);
      }
    }

    void reorder(List<db.Category> items, int from, int to) {
      if (to > from) to--;
      if (from == to) return;
      final ids = [for (final item in items) item.syncId!];
      ids.insert(to, ids.removeAt(from));
      // Only pin the siblings the user actually reordered. New groups keep
      // following global edits and IDs not yet present on this device survive.
      final groupIds = ids.toSet();
      _edit(
          ledger,
          LedgerCategoryPreferences(disabled: prefs.disabled, order: [
            ...prefs.order.where((id) => !groupIds.contains(id)),
            ...ids,
          ]));
    }

    Widget row(List<db.Category> siblings, int index, {bool locked = false}) {
      final c = siblings[index];
      final name = CategoryUtils.getDisplayName(c.name, context);
      final children = groups[c.id];
      final expanded = _expanded.contains(c.id);
      return Row(key: ValueKey(c.id), children: [
        Expanded(
          child: BeeToggleRow(
            key: ValueKey('ledger-category-toggle-${c.id}'),
            title: name,
            subtitle: children == null
                ? null
                : '${children.length} ${l.categorySubCategoryTitle}',
            leading: RecordingCategoryIcon(category: c, size: 19),
            value: !locked && !prefs.isDisabled(c),
            onChanged: locked
                ? null
                : (enabled) {
                    final disabled = prefs.disabled.toSet();
                    if (enabled) {
                      disabled.remove(c.syncId);
                    } else {
                      disabled.add(c.syncId!);
                    }
                    _edit(
                        ledger,
                        LedgerCategoryPreferences(
                            disabled: disabled.toList(), order: prefs.order));
                  },
          ),
        ),
        if (children != null)
          BeeIconButton(
            key: ValueKey('ledger-category-expand-${c.id}'),
            label: '${l.categoryManageChildren} $name',
            icon: RotatedBox(
                quarterTurns: expanded ? 2 : 0,
                child: const BeeLineIcon('ChevronDown', size: 16)),
            onPressed: () => setState(
                () => expanded ? _expanded.remove(c.id) : _expanded.add(c.id)),
          ),
        if (siblings.length > 1)
          Semantics(
            label: '${l.categoryDetailSortTitle} $name',
            child: ReorderableDragStartListener(
              key: ValueKey('ledger-category-drag-${c.id}'),
              index: index,
              enabled: !locked,
              child: SizedBox(
                width: 48,
                height: 56,
                child: ColoredBox(
                  color: Colors.transparent,
                  child: Center(
                      child: BeeLineIcon('GripVertical',
                          size: 20, color: Theme.of(context).hintColor)),
                ),
              ),
            ),
          ),
      ]);
    }

    return ReorderableListView.builder(
      key: ValueKey('ledger-categories-${ledger.id}-$kind'),
      padding: EdgeInsets.fromLTRB(
          17, 6, 17, 24 + MediaQuery.paddingOf(context).bottom),
      header: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        BeeSectionLabel(l.ledgerCategoriesHint),
        BeeButton(
          kind: BeeButtonKind.quiet,
          label: l.ledgerCategoriesReset,
          compact: true,
          icon: const BeeLineIcon('RotateCcw', size: 15),
          onPressed: prefs.isDefault
              ? null
              : () => _edit(ledger, const LedgerCategoryPreferences()),
        ),
        const SizedBox(height: 6),
        if (roots.isEmpty) Center(child: BeeStatus(label: l.categoryEmpty)),
      ]),
      buildDefaultDragHandles: false,
      itemCount: roots.length,
      onReorder: (from, to) => reorder(roots, from, to),
      itemBuilder: (_, index) {
        final parent = roots[index];
        final children = groups[parent.id];
        return BeeSurface(
          key: ValueKey(parent.id),
          padding: EdgeInsets.zero,
          borderRadius: BorderRadius.vertical(
            top: index == 0 ? const Radius.circular(20) : Radius.zero,
            bottom: index == roots.length - 1
                ? const Radius.circular(20)
                : Radius.zero,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            row(roots, index),
            if (children != null && _expanded.contains(parent.id))
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: ReorderableListView.builder(
                  primary: false,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: children.length,
                  itemBuilder: (_, i) =>
                      row(children, i, locked: prefs.isDisabled(parent)),
                  onReorder: (from, to) => reorder(children, from, to),
                ),
              ),
          ]),
        );
      },
    );
  }
}
