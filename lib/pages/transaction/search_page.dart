import '../shared/scaffold/widgets/page_scaffold.dart';
import 'dart:async';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import 'search/bindings/search_results.dart';
import 'search/bindings/batch_review.dart';
import 'search/bindings/saved_search.dart';
import '../../data/repositories/local/local_transaction_deletion.dart';
import '../../services/attachment_service.dart';
import '../../services/system/logger_service.dart';
import '../../utils/shared_ledger_picker_filter.dart';
import 'transaction_detail_page.dart';
import 'search/bindings/transaction_batch.dart';
import 'search/bindings/transaction_search.dart';
import 'search/bindings/transaction_search_filter.dart';
import '../../providers.dart';
import '../../providers/budget_providers.dart';
import '../../services/billing/post_processor.dart';
import '../../utils/category_utils.dart';
import '../shared/selectors/category_selector_dialog.dart';
import '../tag/widgets/tag_selector.dart';
import '../../data/repositories/local/local_repository.dart';
import 'transaction_move.dart';

export 'search/bindings/transaction_search.dart' show SearchTransaction;

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage(
      {super.key,
      this.initialBatchMode = false,
      this.initialFilter = const TransactionSearchFilter(),
      this.initialOpenFilter = false,
      this.autofocus = false});
  final bool autofocus;
  final bool initialBatchMode, initialOpenFilter;
  final TransactionSearchFilter initialFilter;
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _text = TextEditingController();
  TransactionSearchController? _data;
  bool _writing = false, _openedFilter = false;
  @override
  void dispose() {
    _text.dispose();
    _data?.dispose();
    super.dispose();
  }

  void _ensureData(int ledgerId, AppLocalizations l) {
    final repo = ref.watch(repositoryProvider);
    if (_data?.ledgerId == ledgerId && identical(_data?.repository, repo)) {
      return;
    }
    _data?.dispose();
    _text.clear();
    _data = TransactionSearchController(
        repository: repo,
        ledgerId: ledgerId,
        initialBatch: widget.initialBatchMode,
        categoryLabel: (c) =>
            CategoryUtils.displayName(c?.name, l, kind: c?.kind ?? 'expense'));
    _data!.filter = widget.initialFilter;
    final controller = _data!;
    final ready = controller.start();
    if (widget.initialOpenFilter && !_openedFilter) {
      _openedFilter = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await ready;
        if (mounted && identical(_data, controller)) await _filters();
      });
    }
  }

  Future<void> _filters() async {
    if (_writing) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final c = _data!;
    final filter = await showDialog<TransactionSearchFilter>(
        context: context,
        builder: (_) => TransactionSearchFilterDialog(
            initial: c.filter,
            accounts: c.accounts,
            tags: c.availableTags,
            ledgerId: c.ledgerId,
            currency: ref.read(currentLedgerProvider).valueOrNull?.currency ??
                'CNY'));
    if (mounted && identical(_data, c) && filter != null) c.applyFilter(filter);
  }

  BatchSelection? _selection(TransactionSearchController c) {
    final ledger = ref.read(currentLedgerProvider).valueOrNull;
    if (ledger == null ||
        ledger.id != c.ledgerId ||
        !canRecordInLedger(ledger) ||
        c.selected.isEmpty ||
        c.error != null ||
        _writing) {
      return null;
    }
    return c.selection(ledger);
  }

  bool _unchanged(TransactionSearchController c, BatchSelection selection) =>
      mounted &&
      identical(_data, c) &&
      c.covers(selection) &&
      identical(c.repository, ref.read(repositoryProvider)) &&
      ref.read(currentLedgerIdProvider) == c.ledgerId &&
      ref.read(currentLedgerProvider).valueOrNull == selection.ledger;

  Future<void> _write(BatchSelection selection, Future<int?> Function() action,
      String Function(int)? success, String Function(String) failure) async {
    final c = _data!;
    if (_writing) return;
    setState(() => _writing = true);
    try {
      final int? count;
      try {
        if (!_unchanged(c, selection)) throw BatchDeletionIssue.stale;
        count = await action();
      } catch (e) {
        if (mounted) {
          final changed = e == BatchDeletionIssue.stale;
          showBeeToast(
              context,
              changed
                  ? AppLocalizations.of(context).searchBatchScopeChanged
                  : failure(e.toString()),
              tone: BeeTone.error);
          if (changed && identical(c, _data)) {
            c.afterWrite();
            await c.refresh();
          }
        }
        return;
      }
      if (!mounted || count == null) return;
      // Rebuilding the list and scheduling sync are outside the local commit.
      ref.invalidate(countsForLedgerProvider(c.ledgerId));
      ref.read(statsRefreshProvider.notifier).state++;
      ref.read(budgetRefreshProvider.notifier).state++;
      ref.read(tagListRefreshProvider.notifier).state++;
      unawaited(PostProcessor.sync(ref, ledgerId: c.ledgerId));
      if (mounted && identical(_data, c)) {
        c.afterWrite();
        await c.refresh();
        if (mounted && success != null) {
          showBeeToast(context, success(count), tone: BeeTone.success);
        }
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _note() async {
    final c = _data!, l = AppLocalizations.of(context);
    final selection = _selection(c);
    if (selection == null) return;
    final ids = selection.rows.keys.toList();
    FocusManager.instance.primaryFocus?.unfocus();
    final note = await showDialog<String>(
        context: context, builder: (_) => _BatchNoteDialog(count: ids.length));
    if (!mounted || !identical(c, _data) || note == null) return;
    await _write(
        selection,
        () => TransactionBatchBinding(c.repository, review: selection)
            .replaceNotes(
                ledgerId: c.ledgerId, transactionIds: ids, note: note),
        l.searchBatchSetNoteSuccess,
        l.searchBatchSetNoteFailed);
  }

  Future<void> _category() async {
    final c = _data!, l = AppLocalizations.of(context);
    final selection = _selection(c);
    if (selection == null) return;
    final ids = selection.rows.keys.toList();
    final kinds = selection.rows.values.map((t) => t.type).toSet();
    if (kinds.contains('transfer') || kinds.length != 1) {
      showBeeToast(
          context,
          kinds.contains('transfer')
              ? l.searchBatchCategoryTransferError
              : l.searchBatchCategoryTypeError,
          tone: BeeTone.error);
      return;
    }
    final category = await showCategorySelector(context,
        type: kinds.single,
        forRecording: true,
        includeParentCategories: true,
        showTransactionCount: true,
        ledgerId: c.ledgerId);
    if (!mounted || !identical(c, _data) || category == null) return;
    await _write(
        selection,
        () => TransactionBatchBinding(c.repository, review: selection)
            .changeCategory(
                ledgerId: c.ledgerId, transactionIds: ids, category: category),
        l.searchBatchChangeCategorySuccess,
        l.searchBatchChangeCategoryFailed);
  }

  Future<void> _tags() async {
    final c = _data!, l = AppLocalizations.of(context);
    final selection = _selection(c);
    if (selection == null) return;
    final ids = selection.rows.keys.toList();
    var mode = BatchTagMode.append;
    final tags = await TagSelector.show(context,
        extraActions: StatefulBuilder(
            builder: (context, setMode) => BeeCompactTabs<BatchTagMode>(
                  value: mode,
                  onChanged: (next) => setMode(() => mode = next),
                  items: [
                    BeeSegment(BatchTagMode.append, l.batchTagAppend),
                    BeeSegment(BatchTagMode.remove, l.commonRemove),
                    BeeSegment(BatchTagMode.replace, l.batchTagReplace),
                  ],
                )));
    if (!mounted || !identical(c, _data) || tags == null) return;
    if (tags.isEmpty && mode != BatchTagMode.replace) {
      showBeeToast(context, l.batchTagChoose, tone: BeeTone.warning);
      return;
    }
    if (mode == BatchTagMode.replace) {
      final removed = {
        for (final id in ids)
          for (final tag in c.tags[id] ?? [])
            if (!tags.contains(tag.id)) tag.name,
      };
      if (removed.isNotEmpty &&
          !await showBeeConfirm(context,
              title: l.batchTagReplace,
              message:
                  '${l.v4SearchSelected(ids.length)}\n${l.batchTagRemoving}\n${removed.join(' · ')}',
              confirmLabel: l.batchTagReplace,
              cancelLabel: l.commonCancel,
              danger: true)) {
        return;
      }
    }
    if (!mounted || !identical(c, _data)) return;
    await _write(
        selection,
        () => TransactionBatchBinding(c.repository, review: selection)
            .replaceTags(
                ledgerId: c.ledgerId,
                transactionIds: ids,
                tagIds: tags,
                mode: mode),
        (_) => l.v4SearchTagsSaved,
        (error) => '${l.commonError}: $error');
  }

  Future<void> _move() async {
    final c = _data!;
    if (_writing || c.selected.isEmpty) return;
    setState(() => _writing = true);
    try {
      final target = await showTransactionMove(context, ref,
          sourceLedgerId: c.ledgerId, transactionIds: c.selected.toSet());
      if (mounted && target != null && identical(_data, c)) {
        c.afterWrite();
        await c.refresh();
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _deleteSelected() async {
    final c = _data!, l = AppLocalizations.of(context);
    final selection = _selection(c);
    final repo = c.repository;
    if (selection == null || repo is! LocalRepository) return;
    final scope = batchScope(c, l, selection.ledger.name);
    BatchDeletionPreview? completed;
    Set<String> files = {};
    Future<bool> review(BatchDeletionPreview preview, BatchReviewStage stage) {
      if (!_unchanged(c, selection)) throw BatchDeletionIssue.stale;
      return reviewBatchDeletion(context,
          preview: preview,
          scope: scope,
          hidden: ref.read(hideAmountsProvider),
          stage: stage,
          onView: (id) => _viewOriginal(id, c.ledgerId));
    }

    await _write(selection, () async {
      final preview = await repo.previewBatchDeletion(selection);
      final subset = preview.blocked.isNotEmpty;
      if (subset && !await review(preview, BatchReviewStage.blocked)) {
        return null;
      }
      if (!await review(preview, BatchReviewStage.confirm)) return null;
      if (!_unchanged(c, selection)) throw BatchDeletionIssue.stale;
      files = await repo.deleteReviewedBatch(preview, onlyEligible: subset);
      completed = preview;
      return preview.eligible.length;
    }, null, (_) => l.searchBatchFailed);

    final preview = completed;
    if (preview == null || !mounted) return;
    if (files.isNotEmpty && identical(repo, ref.read(repositoryProvider))) {
      ref.read(attachmentListRefreshProvider.notifier).state++;
      unawaited(ref
          .read(attachmentServiceProvider)
          .deletePhysicalFilesIfUnreferenced(files)
          .catchError((_) {
        logger.warning(
            'BatchDeletion', 'Could not clean up unreferenced files');
      }));
    }
    if (!identical(_data, c)) return;
    if (preview.blocked.isEmpty) {
      showBeeToast(context, l.searchBatchDeleteSuccess(preview.eligible.length),
          tone: BeeTone.success);
    } else {
      await reviewBatchDeletion(context,
          preview: preview,
          scope: scope,
          hidden: ref.read(hideAmountsProvider),
          stage: BatchReviewStage.result,
          onView: (id) => _viewOriginal(id, c.ledgerId));
    }
  }

  void _viewOriginal(int id, int ledgerId) {
    if (!mounted || ref.read(currentLedgerIdProvider) != ledgerId) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            TransactionDetailPage(transactionId: id, ledgerId: ledgerId)));
  }

  List<Widget> _filterChips(TransactionSearchController c, AppLocalizations l) {
    final f = c.filter;
    final labels = searchFilters(c, l);
    return labels.entries
        .map((e) => BeeChoiceChip(
            compact: true,
            label: e.value,
            selected: false,
            trailing: const BeeLineIcon('X', size: 12),
            onSelected: _writing
                ? null
                : (_) => c.applyFilter(TransactionSearchFilter(
                    category: e.key == 'category' ? null : f.category,
                    directOnly: e.key != 'category' && f.directOnly,
                    accountId: e.key == 'account' ? null : f.accountId,
                    tagId: e.key == 'tag' ? null : f.tagId,
                    kind: e.key == 'kind' ? null : f.kind,
                    basis: f.basis,
                    noAttachment: e.key != 'noAttachment' && f.noAttachment,
                    uncategorized: e.key != 'uncategorized' && f.uncategorized,
                    pending: e.key != 'pending' && f.pending,
                    minimum: e.key == 'amount' ? null : f.minimum,
                    maximum: e.key == 'amount' ? null : f.maximum,
                    start: e.key == 'date' ? null : f.start,
                    end: e.key == 'date' ? null : f.end))))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        ledgerId = ref.watch(currentLedgerIdProvider);
    ref.watch(hideAmountsProvider);
    _ensureData(ledgerId, l);
    final c = _data!;
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    final canWrite =
        ledger != null && ledger.id == ledgerId && canRecordInLedger(ledger);
    final canMove = ledger != null &&
        isPrivateTransactionMoveLedger(ledger) &&
        ref.watch(transactionMoveAvailableProvider).valueOrNull == true;
    return AnimatedBuilder(
        animation: c,
        builder: (context, _) => PopScope(
            canPop: !_writing,
            child: V4PageScaffold(
                backgroundColor: BeeCardTheme.of(context).canvas,
                bottomNavigationBar: !c.batch
                    ? null
                    : BeeBatchActionBar(busy: _writing, actions: [
                        for (final action in [
                          (l.searchBatchSetNote, 'PencilLine', _note),
                          (l.searchBatchChangeCategory, 'Shapes', _category),
                          (l.v4SearchSetTags, 'Tag', _tags),
                          if (canMove)
                            (l.transactionMoveAction, 'BookOpen', _move),
                          (l.commonDelete, 'Trash2', _deleteSelected)
                        ])
                          BeeBatchAction(
                              label: action.$1,
                              icon: BeeLineIcon(action.$2, size: 19),
                              danger: action.$2 == 'Trash2',
                              onPressed: !canWrite || c.selected.isEmpty
                                  ? null
                                  : action.$3),
                      ]),
                body: Column(children: [
                  BeePageHeader(
                      title: c.batch ? l.searchBatchMode : l.v4SearchTitle,
                      leading: BackButton(
                          onPressed: _writing
                              ? null
                              : () {
                                  if (c.batch && !widget.initialBatchMode) {
                                    c.toggleBatch();
                                  } else {
                                    Navigator.pop(context);
                                  }
                                }),
                      actions: [
                        if (!c.batch && ledger != null && ledger.id == ledgerId)
                          IconButton(
                            tooltip: l.searchViews,
                            icon:
                                const Icon(Icons.bookmarks_outlined, size: 20),
                            onPressed: c.loading || _writing
                                ? null
                                : () async {
                                    final view = await showSavedSearches(
                                        context, c, ledger);
                                    if (!mounted ||
                                        !identical(c, _data) ||
                                        view == null) {
                                      return;
                                    }
                                    _text.text = view.query;
                                    c.applyFilter(view.filter);
                                    c.search(view.query);
                                  },
                          ),
                        BeeIconButton(
                            label: c.batch
                                ? l.searchExitBatchMode
                                : l.searchFilterTitle,
                            icon: BeeLineIcon(
                                c.batch ? 'X' : 'SlidersHorizontal',
                                size: 20),
                            onPressed: _writing
                                ? null
                                : c.batch
                                    ? () {
                                        if (widget.initialBatchMode) {
                                          Navigator.pop(context);
                                        } else {
                                          c.toggleBatch();
                                        }
                                      }
                                    : _filters)
                      ]),
                  if (!c.batch)
                    Padding(
                        padding: const EdgeInsets.fromLTRB(17, 0, 17, 8),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              BeeSearchField(
                                  autofocus: widget.autofocus,
                                  controller: _text,
                                  hint: l.v4SearchHint,
                                  clearLabel: l.commonRemove,
                                  enabled: !_writing,
                                  onChanged: c.search,
                                  onSubmitted: (_) => c.remember()),
                              const SizedBox(height: 8),
                              Wrap(spacing: 6, runSpacing: 6, children: [
                                BeeChoiceChip(
                                    compact: true,
                                    label: l.searchFilterTitle,
                                    selected: false,
                                    leading: const BeeLineIcon(
                                        'SlidersHorizontal',
                                        size: 12),
                                    onSelected:
                                        _writing ? null : (_) => _filters()),
                                ..._filterChips(c, l)
                              ]),
                            ])),
                  Expanded(
                      child: SearchResults(
                          data: c,
                          writing: _writing,
                          onScope: _filters,
                          onQuery: (query) {
                            _text.text = query;
                            c.search(query);
                          },
                          onRetry: () => setState(() {
                                c.dispose();
                                _data = null;
                              }))),
                ]))));
  }
}

class _BatchNoteDialog extends StatefulWidget {
  const _BatchNoteDialog({required this.count});
  final int count;
  @override
  State<_BatchNoteDialog> createState() => _BatchNoteState();
}

class _BatchNoteState extends State<_BatchNoteDialog> {
  final text = TextEditingController();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return BeeDialog(
        title: Text(l.searchBatchSetNoteTitle),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l.searchBatchSetNoteMessage(widget.count)),
          const SizedBox(height: 16),
          TextField(
              controller: text,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(hintText: l.searchBatchSetNoteHint)),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l.commonCancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, text.text),
              child: Text(l.commonConfirm))
        ]);
  }
}
