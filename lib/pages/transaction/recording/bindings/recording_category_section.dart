import 'dart:async';
import 'dart:math' as math;

import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/db.dart';
import '../../../../data/recording_category_usage.dart';
import '../../../../data/ledger_category_preferences.dart';
import '../../../../data/repositories/local/local_repository.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../category/category_edit_page.dart';
import '../../../category/category_manage_page.dart';
import '../../../../providers.dart';
import '../../../../providers/recording_category_sort_provider.dart';
import '../../../../providers/shared_ledger_providers.dart';
import '../../../../services/system/logger_service.dart';
import '../../../../utils/category_utils.dart';
import '../../../../utils/shared_ledger_picker_filter.dart';
import '../../../shared/resources/bindings/recording_category_icon.dart';

typedef RecordingCategoryScope = ({int ledgerId, String kind});

// Coalesce the simultaneous expense/income reads, but let an explicit retry
// or icon edit bypass the old result even when no refresh tick was emitted.
final _readLibrary = Provider((ref) {
  final repo = ref.watch(repositoryProvider);
  ref.watch(categoryListRefreshProvider);
  ref.watch(syncGenerationProvider);
  Future<List<Category>>? reading;
  return () => reading ??= repo.getAllCategories().whenComplete(() {
    reading = null;
  });
});

final recordingCategoriesProvider =
    FutureProvider.family<List<Category>, RecordingCategoryScope>((ref, query) async {
  final repo = ref.watch(repositoryProvider);
  final read = ref.watch(_readLibrary);
  if (repo is! LocalRepository) {
    return (await read()).where((c) => c.kind == query.kind).toList();
  }
  ref.watch(sharedResourceRefreshProvider);
  final rows = await ref.watch(ledgersStreamProvider.future);
  final ledger = rows.where((l) => l.id == query.ledgerId).firstOrNull;
  if (ledger == null) return const [];
  final scope = LedgerPickerContext(
    ledgerSyncId: ledger.syncId,
    isShared: ledger.isShared,
    myRole: ledger.myRole,
    categories: LedgerCategoryPreferences.fromLedger(ledger),
  );
  final library = scope.isEditorInShared ? const <Category>[] : await read();
  return repo.db.filterCategoriesForLedger(
      library.where((c) => c.kind == query.kind).toList(), scope,
      kind: query.kind, topLevelOnly: false, forRecording: true);
});

typedef RecordingCategoryDraft = ({int ledgerId, String kind, Object session});

final _latestUsageProvider = FutureProvider.autoDispose
    .family<List<RecordingCategoryUsage>, (Object, RecordingCategoryScope)>((ref, key) async {
  final (repo, scope) = key;
  ref.watch(statsRefreshProvider);
  ref.watch(syncGenerationProvider);
  ref.watch(categoryListRefreshProvider);
  if (repo is! LocalRepository) return const [];
  try {
    return await repo.db.loadRecordingCategoryUsage(
        ledgerId: scope.ledgerId, kind: scope.kind);
  } catch (error) {
    logger.warning('Recording', '读取分类排序数据失败', error);
    return const [];
  }
});

/// Keep just the current ledger warm. Custom ordering never scans transactions.
final recordingPreloadProvider = Provider.autoDispose.family<void, int>((ref, ledger) {
  final repo = ref.watch(repositoryProvider);
  final sort = ref.watch(recordingCategorySortProvider).valueOrNull;
  for (final kind in const ['expense', 'income']) {
    final scope = (ledgerId: ledger, kind: kind);
    ref.listen(recordingCategoriesProvider(scope), (_, __) {});
    if (sort != null && sort != RecordingCategorySort.custom) {
      ref.listen(_latestUsageProvider((repo, scope)), (_, __) {});
    }
  }
});

// Freeze the warm usage snapshot per draft. A sync may update the next
// draft's ranking without moving tiles beneath the user's finger.
final _categoryUsageProvider = FutureProvider.autoDispose
    .family<List<RecordingCategoryUsage>, RecordingCategoryDraft>((ref, draft) {
  final repo = ref.watch(repositoryProvider);
  final latest = _latestUsageProvider(
      (repo, (ledgerId: draft.ledgerId, kind: draft.kind)));
  ref.listen(latest, (_, __) {});
  // A new draft after Save & Next must include the just-committed bill.
  return ref.read(latest).asData?.value ?? ref.read(latest.future);
});

final orderedRecordingCategoriesProvider = Provider.autoDispose
    .family<AsyncValue<List<Category>>, RecordingCategoryDraft>((ref, draft) {
  final categories = ref.watch(recordingCategoriesProvider(
      (ledgerId: draft.ledgerId, kind: draft.kind)));
  final sort = ref.watch(recordingCategorySortProvider.select(
      (preference) => preference.valueOrNull ?? RecordingCategorySort.custom));
  if (sort == RecordingCategorySort.custom) return categories;
  final usage = ref.watch(_categoryUsageProvider(draft));
  if (usage.isLoading && !categories.hasError) return const AsyncLoading();
  return categories.whenData((all) =>
      orderRecordingCategories(all, usage.valueOrNull ?? const [], sort));
});

// Use the grid's ledger scope, ordering and usage snapshot, including when
// its first parent has children. Parents are valid transaction categories.
final firstRecordingCategoryProvider = Provider.autoDispose
    .family<Category?, RecordingCategoryDraft>((ref, draft) {
  final ordered = ref.watch(orderedRecordingCategoriesProvider(draft));
  if (ordered.hasError) return null;
  return ordered.valueOrNull?.where((c) => c.level == 1).firstOrNull;
});

/// Compact presentation when the viewport cannot accommodate a full grid tile.
class RecordingMoreCategoriesButton extends StatelessWidget {
  const RecordingMoreCategoriesButton({super.key, required this.onPressed});

  final VoidCallback onPressed;
  static const height = 48.0;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).v4RecordingMoreCategories;
    return SizedBox(
      width: 80,
      height: height,
      child: Tooltip(
        message: label,
        child: InkWell(
          key: const ValueKey('recording-more-categories'),
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: BeeCardTheme.of(context).soft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(child: BeeLineIcon('Grid2x2', size: 16)),
              ),
              const SizedBox(width: 4),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      ),
    );
  }
}

/// App binding: shared-ledger filtering and image resolution stay outside the UI package.
class RecordingCategorySection extends ConsumerStatefulWidget {
  const RecordingCategorySection(
      {super.key,
      required this.draft,
      required this.selectedId,
      required this.onSelected,
      this.automatic = false,
      this.shortcuts,
      this.preferredColumns = 4,
      this.moreInDetails,
      this.showAll = false});
  final RecordingCategoryDraft draft;
  int get ledgerId => draft.ledgerId;
  String get kind => draft.kind;
  final int? selectedId;
  final ValueChanged<Category> onSelected;
  final int preferredColumns;
  final bool automatic;
  final Widget? shortcuts;
  final ValueNotifier<VoidCallback?>? moreInDetails;
  final bool showAll;

  @override
  ConsumerState<RecordingCategorySection> createState() =>
      _RecordingCategorySectionState();
}

class _RecordingCategorySectionState
    extends ConsumerState<RecordingCategorySection> {
  int? _expandedId;
  bool _hasExpansionOverride = false;
  final _categoryScroll = ScrollController();
  late int? _promotedParentId = widget.selectedId;
  // Different panels can coexist briefly while fading. Never reparent an
  // anchor or a live scroll controller into an outgoing panel.
  GlobalKey _selectedChildAnchor = GlobalKey();
  (int?, int?)? _panel;
  int? _revealedParent, _revealedChild, _revealedChildIndex;
  bool _fallbackPending = false;
  VoidCallback? _detailsAction;

  void _placeMoreInDetails(bool show) {
    final target = widget.moreInDetails;
    if (target == null) return;
    _detailsAction = show ? _more : null;
    if (_fallbackPending || target.value == _detailsAction) return;
    // LayoutBuilder runs during layout. Update the sibling after this frame.
    _fallbackPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fallbackPending = false;
      if (mounted && widget.moreInDetails == target) {
        target.value = _detailsAction;
      }
    });
  }

  @override
  void dispose() {
    _categoryScroll.dispose();
    super.dispose();
  }

  void _revealChild(int parentId, int childIndex) {
    if (childIndex < 0) {
      _revealedParent = null;
      return;
    }
    if (_revealedParent == parentId &&
        _revealedChild == widget.selectedId &&
        _revealedChildIndex == childIndex) {
      return;
    }
    final anchor = _selectedChildAnchor;
    _revealedParent = parentId;
    _revealedChild = widget.selectedId;
    _revealedChildIndex = childIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || anchor != _selectedChildAnchor) return;
      final target = anchor.currentContext;
      if (target == null) return;
      // A choice restored from “more” can be above or below the visible
      // range. Both policies leave an already visible target untouched.
      for (final edge in [
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ]) {
        unawaited(Scrollable.ensureVisible(target,
            curve: BeeMotion.curve,
            duration: BeeMotion.duration(context, BeeMotion.expand),
            alignmentPolicy: edge));
      }
    });
  }

  @override
  void didUpdateWidget(covariant RecordingCategorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind ||
        oldWidget.ledgerId != widget.ledgerId) {
      _expandedId = null;
      _hasExpansionOverride = false;
      _promotedParentId = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _categoryScroll.hasClients) _categoryScroll.jumpTo(0);
      });
    }
  }

  Future<void> _manage({bool create = false}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => create
            ? CategoryEditPage(kind: widget.kind)
            : CategoryManagePage(
                initialTabIndex: widget.kind == 'expense' ? 0 : 1)));
    if (mounted) {
      ref.invalidate(recordingCategoriesProvider(
          (ledgerId: widget.ledgerId, kind: widget.kind)));
    }
  }

  Future<void> _more({int? initialParent}) async {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final query = (ledgerId: widget.ledgerId, kind: widget.kind);
    final result = await showBeeSheet<Category>(
      context,
      title: l10n.v4RecordingMoreCategories,
      child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .65,
          child: Consumer(
              builder: (sheetContext, ref, _) => ref
                  .watch(orderedRecordingCategoriesProvider(draft))
                  .when(
                      skipLoadingOnReload: true,
                      loading: () => const RecordingDelayedProgress(),
                      error: (_, __) => BeeStatus(
                          label: l10n.v4RecordingCategoriesFailed,
                          tone: BeeTone.error,
                          action: BeeButton(
                              label: l10n.v4RecordingRetry,
                              onPressed: () => ref.invalidate(
                                  recordingCategoriesProvider(query)))),
                      data: (all) {
                        BeeCategoryChoice choice(Category category,
                                {bool withChildren = false}) =>
                            BeeCategoryChoice(
                                id: '${category.id}',
                                label: CategoryUtils.getDisplayName(
                                    category.name, context),
                                icon: RecordingCategoryIcon(
                                    category: category, size: 18),
                                enabled: true,
                                children: withChildren
                                    ? all
                                        .where((c) => c.parentId == category.id)
                                        .map((c) => choice(c))
                                        .toList()
                                    : const []);
                        return Column(children: [
                          Expanded(
                              child: BeeCategoryPicker(
                                  items: all
                                      .where((c) => c.level == 1)
                                      .map((c) => choice(c, withChildren: true))
                                      .toList(),
                                  selected: widget.selectedId?.toString(),
                                  initialParent: initialParent?.toString(),
                                  searchLabel: l10n.searchCategoryHint,
                                  emptyLabel: l10n.categoryEmpty,
                                  confirmLabel: l10n.commonConfirm,
                                  cancelLabel: l10n.commonCancel,
                                  onConfirm: (id) => Navigator.pop(sheetContext,
                                      all.firstWhere((c) => '${c.id}' == id)),
                                  onCancel: () => Navigator.pop(sheetContext))),
                          TextButton.icon(
                              onPressed: _manage,
                              icon: const BeeLineIcon('SlidersHorizontal',
                                  size: 18),
                              label: Text(l10n.mineCategoryManagement)),
                        ]);
                      }))),
    );
    if (result != null && mounted) {
      setState(() {
        _expandedId = result.parentId;
        _revealedParent = null;
        _promotedParentId = result.parentId ?? result.id;
        _hasExpansionOverride = true;
      });
      if (_categoryScroll.hasClients) _categoryScroll.jumpTo(0);
      widget.onSelected(result);
    }
  }

  Widget _categorySurface({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) {
    if (!widget.showAll &&
        !kIsWeb &&
        Theme.of(context).platform == TargetPlatform.android) {
      return Padding(padding: padding, child: child);
    }
    return BeeSurface(padding: padding, child: child);
  }

  Widget _categoryGrid(
    BuildContext context,
    BoxConstraints box,
    List<Category> all,
    List<Category> parents,
    bool narrow,
  ) {
    const denseColumns = 5;
    final android = Theme.of(context).platform == TargetPlatform.android;
    final horizontalPadding = android && box.maxWidth >= 320 ? 2.0 : 13.0;
    const childPadding = 8.0;
    const childGap = 6.0;
    const childChrome = 2 * (childGap + childPadding);
    final l10n = AppLocalizations.of(context);
    final selected = all.where((c) => c.id == widget.selectedId).firstOrNull;
    final activeParent = selected?.parentId ?? selected?.id;
    final expandedId = _hasExpansionOverride ? _expandedId : selected?.parentId;
    final expandedParent = parents.where((c) => c.id == expandedId).firstOrNull;
    final childrenByParent = <int, List<Category>>{};
    for (final category in all) {
      final parentId = category.parentId;
      if (parentId != null) {
        childrenByParent.putIfAbsent(parentId, () => []).add(category);
      }
    }
    String label(Category category) =>
        CategoryUtils.getDisplayName(category.name, context);
    final children = childrenByParent[expandedParent?.id] ?? const [];
    final childChoices = children
        .map((category) => BeeCategoryChoice(
              id: category.id.toString(),
              label: label(category),
              enabled: true,
              icon: RecordingCategoryIcon(
                category: category,
                size: 16,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ))
        .toList();
    final verticalPadding = box.maxHeight < 72 ? 0.0 : (narrow ? 2.0 : 10.0);
    final width = math.max(0.0, box.maxWidth - 2 * horizontalPadding);
    final useFiveColumns = widget.preferredColumns == denseColumns &&
        width >= denseColumns * kMinInteractiveDimension;
    final columns = useFiveColumns ? denseColumns : 4;
    final cellWidth = width / columns;
    final moreLabel =
        useFiveColumns ? l10n.commonMore : l10n.v4RecordingMoreCategories;
    final bound = !widget.showAll && box.hasBoundedHeight;
    final height = box.maxHeight - 2 * verticalPadding;
    var rowHeight = RecordingCategoryTile.heightFor(context, moreLabel,
        width: cellWidth, compact: narrow);
    for (final parent in parents) {
      rowHeight = math.max(
        rowHeight,
        RecordingCategoryTile.heightFor(context, label(parent),
            width: cellWidth, compact: narrow, selected: true),
      );
    }
    rowHeight = rowHeight.ceilToDouble();

    if (bound && height < rowHeight) {
      final inDetails = box.maxHeight < RecordingMoreCategoriesButton.height;
      _placeMoreInDetails(inDetails);
      return inDetails
          ? const SizedBox.shrink()
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Align(
                alignment: Alignment.bottomRight,
                child: RecordingMoreCategoriesButton(onPressed: _more),
              ),
            );
    }
    _placeMoreInDetails(false);

    final childRoom = height - rowHeight - childChrome;
    final canExpand =
        !bound || childRoom >= RecordingSubcategoryGrid.minimumItemHeight;
    final showChildren = canExpand && childChoices.isNotEmpty;
    final childHeight = !showChildren || !bound
        ? 0.0
        : math.min(
            math.min(154.0, childRoom),
            RecordingSubcategoryGrid.recordingHeightFor(
                    context,
                    childChoices,
                    math.max(0.0, width - 2 * childPadding),
                    widget.selectedId?.toString())
                .ceilToDouble(),
          );
    // Reserve “more” from the collapsed layout. A child panel only pushes
    // later rows down, it must never move a parent into a different column.
    final capacity =
        bound ? columns * (height / rowHeight).floor() - 1 : parents.length;
    final leading = parents.take(capacity).toList();
    final promoted = parents
        .where((category) =>
            category.id ==
            (_promotedParentId == widget.selectedId
                ? activeParent
                : _promotedParentId))
        .firstOrNull;
    if (promoted != null && leading.isNotEmpty && !leading.contains(promoted)) {
      leading[leading.length - 1] = promoted;
    }
    final leadingIds = leading.map((category) => category.id).toSet();
    final entries = <Category?>[
      ...leading,
      if (!widget.showAll) null,
      ...parents.where((category) => !leadingIds.contains(category.id)),
    ];

    Widget tile(Category category) {
      final selected = activeParent == category.id;
      final hasChildren = childrenByParent.containsKey(category.id);
      return RecordingCategoryTile(
        compact: narrow,
        key: ValueKey('recording-category-${category.id}'),
        label: label(category),
        selected: selected,
        automatic: widget.automatic && selected,
        hasChildren: hasChildren,
        expanded: showChildren && expandedParent?.id == category.id,
        imageIcon: category.iconType == 'custom',
        icon:
            RecordingCategoryIcon(category: category, size: android ? 22 : 18),
        onTap: () {
          if (!hasChildren) {
            setState(() {
              _expandedId = null;
              _hasExpansionOverride = true;
            });
            widget.onSelected(category);
          } else if (!canExpand) {
            unawaited(_more(initialParent: category.id));
          } else if (widget.selectedId == category.id &&
              expandedId == category.id) {
            setState(() {
              _expandedId = null;
              _hasExpansionOverride = true;
            });
          } else {
            setState(() {
              _expandedId = category.id;
              _hasExpansionOverride = true;
            });
            widget.onSelected(category);
          }
        },
      );
    }

    Widget childGroup() {
      final content = RecordingSubcategoryGrid(
        items: childChoices,
        selected: widget.selectedId?.toString(),
        selectedAnchorKey: _selectedChildAnchor,
        onSelected: (id) => widget
            .onSelected(children.firstWhere((c) => c.id.toString() == id)),
      );
      return Container(
        key: ValueKey(expandedParent!.id),
        margin: const EdgeInsets.symmetric(vertical: childGap),
        padding: const EdgeInsets.all(childPadding),
        decoration: BoxDecoration(
          color: BeeCardTheme.of(context).soft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: widget.showAll
            ? content
            : _ChildViewport(
                maxHeight: bound ? childHeight : 154,
                child: content,
              ),
      );
    }

    Widget moreEntry() {
      final moreTile = RecordingCategoryTile(
        compact: narrow,
        key: const ValueKey('recording-more-categories'),
        label: moreLabel,
        icon: const BeeLineIcon('Grid2x2', size: 18),
        onTap: _more,
      );
      return useFiveColumns
          ? Semantics(
              excludeSemantics: true,
              button: true,
              enabled: true,
              label: l10n.v4RecordingMoreCategories,
              onTap: _more,
              child: moreTile)
          : moreTile;
    }

    final parentIndex = showChildren
        ? entries.indexWhere((c) => c?.id == expandedParent!.id)
        : -1;
    final groupRow = parentIndex < 0 ? -1 : parentIndex ~/ columns * columns;
    final panel = groupRow < 0 ? null : (entries[groupRow]?.id, expandedId);
    if (_panel != panel) {
      _panel = panel;
      _selectedChildAnchor = GlobalKey();
      _revealedParent = null;
    }
    final rows = <Widget>[];
    for (var i = 0; i < entries.length; i += columns) {
      final row = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(
          columns,
          (offset) => Expanded(
              child: i + offset >= entries.length
                  ? const SizedBox.shrink()
                  : entries[i + offset] == null
                      ? moreEntry()
                      : tile(entries[i + offset]!)),
        ),
      );
      final open = i == groupRow;
      rows.add(Column(
        key: ValueKey(entries[i]?.id),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (bound) SizedBox(height: rowHeight, child: row) else row,
          if (bound)
            _SubcategorySlot(
              height: open ? childChrome + childHeight : 0,
              onReady: open
                  ? () => _revealChild(
                      expandedParent!.id,
                      children
                          .indexWhere((child) => child.id == widget.selectedId))
                  : null,
              child: open ? childGroup() : null,
            )
          else if (open)
            childGroup(),
        ],
      ));
    }
    final padding = EdgeInsets.symmetric(
        horizontal: horizontalPadding, vertical: verticalPadding);
    if (bound &&
        widget.shortcuts != null &&
        !narrow &&
        !showChildren &&
        height >= 2 * rowHeight + 48) {
      rows.insert(0, SizedBox(height: 48, child: widget.shortcuts));
    }
    if (bound) {
      return _categorySurface(
        padding: EdgeInsets.zero,
        child: Scrollbar(
          controller: _categoryScroll,
          child: ListView(
            key: const ValueKey('recording-categories-scroll'),
            controller: _categoryScroll,
            cacheExtent: 0,
            padding: padding,
            children: rows,
          ),
        ),
      );
    }
    return _categorySurface(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...rows,
          if (widget.showAll)
            TextButton.icon(
              onPressed: _manage,
              icon: const Icon(Icons.tune, size: 18),
              label: Text(l10n.mineCategoryManagement),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final narrow = MediaQuery.sizeOf(context).width <= 340 &&
        MediaQuery.sizeOf(context).height -
                MediaQuery.viewPaddingOf(context).vertical <
            720;
    final query = (ledgerId: widget.ledgerId, kind: widget.kind);
    final ordered = ref.watch(orderedRecordingCategoriesProvider(widget.draft));
    return ordered.when(
      skipLoadingOnReload: true,
      loading: () {
        _placeMoreInDetails(false);
        return _categorySurface(child: const RecordingDelayedProgress());
      },
      error: (_, __) {
        _placeMoreInDetails(false);
        return _categorySurface(
          child: SingleChildScrollView(
            child: Column(children: [
              Text(l10n.v4RecordingCategoriesFailed),
              TextButton(
                onPressed: () =>
                    ref.invalidate(recordingCategoriesProvider(query)),
                child: Text(l10n.v4RecordingRetry),
              ),
            ]),
          ),
        );
      },
      data: (all) {
        final parents = all.where((category) => category.level == 1).toList();
        if (parents.isEmpty) {
          _placeMoreInDetails(false);
          return _categorySurface(
            child: SingleChildScrollView(
              child: Column(children: [
                Text(l10n.categoryEmpty),
                TextButton.icon(
                  onPressed: () => _manage(create: true),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.categoryNew),
                ),
                TextButton(
                    onPressed: _manage, child: Text(l10n.mineCategoryManagement)),
              ]),
            ),
          );
        }
        return LayoutBuilder(
          builder: (context, box) =>
              _categoryGrid(context, box, all, parents, narrow),
        );
      },
    );
  }
}

/// Keep outgoing panels at their natural height while clipping the opening.
/// Only the incoming panel is exposed to hit testing and accessibility.
class _SubcategorySlot extends StatelessWidget {
  const _SubcategorySlot({required this.height, this.child, this.onReady});
  final double height;
  final Widget? child;
  final VoidCallback? onReady;

  @override
  Widget build(BuildContext context) {
    if (BeeMotion.reduced(context)) {
      onReady?.call();
      return child ?? const SizedBox.shrink();
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(end: height),
      duration: RecordingCategoryTile.expansionDuration(context, height > 0),
      curve: BeeMotion.curve,
      builder: (context, extent, panels) {
        if (extent == height) onReady?.call();
        return SizedBox(
          height: extent,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [Positioned(top: 0, left: 0, right: 0, child: panels!)],
          ),
        );
      },
      child: AnimatedSwitcher(
        duration: BeeMotion.fade,
        switchInCurve: BeeMotion.curve,
        layoutBuilder: (current, outgoing) => Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final panel in [...outgoing, if (current != null) current])
              ExcludeSemantics(
                key: panel.key,
                excluding: panel != current,
                child: IgnorePointer(ignoring: panel != current, child: panel),
              ),
          ],
        ),
        child: child,
      ),
    );
  }
}

class _ChildViewport extends StatefulWidget {
  const _ChildViewport({required this.maxHeight, required this.child});
  final double maxHeight;
  final Widget child;

  @override
  State<_ChildViewport> createState() => _ChildViewportState();
}

class _ChildViewportState extends State<_ChildViewport>
    with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController(keepScrollOffset: false);
  bool _above = false, _below = false;
  void _updateEdges(ScrollMetrics metrics) {
    final top = metrics.extentBefore > 1, bottom = metrics.extentAfter > 1;
    if (top == _above && bottom == _below) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _above = top;
          _below = bottom;
        });
      }
    });
  }

  // Keep the expanded row's nested scroll offset when the parent list moves.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ConstrainedBox(
      key: const ValueKey('recording-subcategory-group'),
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) {
              _updateEdges(n.metrics);
              return false;
            },
            child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  _updateEdges(n.metrics);
                  return false;
                },
                child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, .075, .925, 1],
                          colors: [
                            _above ? Colors.transparent : Colors.black,
                            Colors.black,
                            Colors.black,
                            _below ? Colors.transparent : Colors.black
                          ],
                        ).createShader(bounds),
                    child: SingleChildScrollView(
                      key: const ValueKey('recording-subcategories-scroll'),
                      controller: _scroll,
                      child: widget.child,
                    )))),
      ),
    );
  }
}

class RecordingDelayedProgress extends StatefulWidget {
  const RecordingDelayedProgress({super.key});

  @override
  State<RecordingDelayedProgress> createState() =>
      _RecordingDelayedProgressState();
}

class _RecordingDelayedProgressState extends State<RecordingDelayedProgress> {
  bool _visible = false;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 150),
        () => setState(() => _visible = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _visible
      ? const Center(child: CircularProgressIndicator())
      : const SizedBox.shrink();
}
