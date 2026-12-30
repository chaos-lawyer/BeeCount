import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../models/home_transaction_preview.dart';

class HomeJournalFrame extends ConsumerStatefulWidget {
  const HomeJournalFrame(
      {super.key,
      this.child,
      this.childBuilder,
      this.scrollBuilder,
      this.initialPreview,
      this.periodOnly = false,
      this.onTogglePeriod,
      required this.onCalendar,
      required this.onFilter,
      required this.onBatch})
      : assert(child != null || childBuilder != null || scrollBuilder != null);
  final Widget? child;
  final bool periodOnly;
  final VoidCallback? onTogglePeriod;
  final HomeTransactionPreview? initialPreview;
  final Widget Function(ValueChanged<HomeTransactionPreview> onPreviewReady)?
      childBuilder;
  final Widget Function(
          Widget heading, ValueChanged<HomeTransactionPreview> onPreviewReady)?
      scrollBuilder;
  final VoidCallback onCalendar, onFilter, onBatch;
  @override
  ConsumerState<HomeJournalFrame> createState() => _HomeJournalFrameState();
}

class _HomeJournalFrameState extends ConsumerState<HomeJournalFrame> {
  int? _countLedger, _displayCount;
  AsyncValue<({int dayCount, int txCount})>? _observedCounts;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPreview;
    if (initial != null &&
        initial.ledgerId == ref.read(currentLedgerIdProvider)) {
      _countLedger = initial.ledgerId;
      _displayCount = initial.totalCount;
      // A cached/in-flight count must not replace the transactional startup
      // total before onPreviewReady invalidates that older generation.
      _observedCounts = ref.read(countsForLedgerProvider(initial.ledgerId));
    }
  }

  void _onPreviewReady(HomeTransactionPreview preview) {
    if (!mounted || preview.ledgerId != ref.read(currentLedgerIdProvider)) {
      return;
    }
    setState(() {
      _countLedger = preview.ledgerId;
      _displayCount = preview.totalCount;
    });
    // A count query started before the preview may complete afterwards with
    // an older snapshot. Replace that pending generation with a fresh COUNT;
    // the preview count covers the header while it runs.
    ref.invalidate(countsForLedgerProvider(preview.ledgerId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = ref.watch(currentLedgerIdProvider);
    if (_countLedger != id) {
      _countLedger = id;
      _displayCount = null;
      _observedCounts = null;
    }
    final counts = ref.watch(countsForLedgerProvider(id));
    if (!identical(counts, _observedCounts)) {
      _observedCounts = counts;
      if (!counts.isLoading &&
          counts is AsyncData<({int dayCount, int txCount})>) {
        _displayCount = counts.value.txCount;
      }
    }
    final count = _displayCount ?? 0;
    final scrollBuilder = widget.scrollBuilder;
    final heading = BeeTransactionStreamHeader(
        title: widget.periodOnly
            ? l10n.reportThisPeriod
            : l10n.v4HomeAllTransactions,
        count: widget.periodOnly ? '' : l10n.tagTransactionCount(count),
        actions: [
          BeeIconButton(
              label: l10n.calendarTitle,
              icon: const BeeLineIcon('CalendarDays', size: 17),
              onPressed: widget.onCalendar),
          BeeIconButton(
              label: l10n.searchFilterTitle,
              icon: const BeeLineIcon('SlidersHorizontal', size: 17),
              onPressed: widget.onFilter),
          TextButton(
              onPressed: widget.onBatch,
              style: TextButton.styleFrom(
                  minimumSize: const Size(36, 44), padding: EdgeInsets.zero),
              child: Text(l10n.v4HomeBatch,
                  style: TextStyle(
                      fontSize: 11, color: Theme.of(context).hintColor))),
        ]);
    if (scrollBuilder != null) {
      return scrollBuilder(
          Padding(
              padding: const EdgeInsets.fromLTRB(17, 5, 17, 0),
              child: BeeSurface(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(22)),
                  padding: const EdgeInsets.fromLTRB(15, 4, 15, 0),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        if (widget.onTogglePeriod != null)
                          Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: widget.onTogglePeriod,
                                style: TextButton.styleFrom(
                                    minimumSize: const Size(44, 36),
                                    padding: EdgeInsets.zero),
                                icon: Icon(
                                    widget.periodOnly
                                        ? Icons.list
                                        : Icons.filter_alt_outlined,
                                    size: 16),
                                label: Text(widget.periodOnly
                                    ? l10n.v4HomeAllTransactions
                                    : l10n.reportThisPeriod),
                              ))
                      ]))),
          _onPreviewReady);
    }
    return Padding(
        padding: const EdgeInsets.fromLTRB(17, 5, 17, 0),
        child: BeeSurface(
            padding: const EdgeInsets.fromLTRB(15, 4, 15, 9),
            child: Column(children: [
              heading,
              Expanded(
                  child: widget.childBuilder?.call(_onPreviewReady) ??
                      widget.child!),
            ])));
  }
}

/// The filter indicator stays visible when narrowing the journal to one cycle.
class HomeJournalToolsButton extends ConsumerWidget {
  const HomeJournalToolsButton({
    super.key,
    required this.periodOnly,
    required this.onTool,
    this.onAI,
  });

  final bool periodOnly;
  final VoidCallback? onAI;
  final ValueChanged<String> onTool;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final ledgerId = ref.read(currentLedgerIdProvider);
    final selected = await showBeeSheet<String>(
      context,
      title: l.homeJournalTools,
      child: Consumer(builder: (sheet, inner, _) {
        final count =
            inner.watch(countsForLedgerProvider(ledgerId)).valueOrNull?.txCount;
        Widget tool(String action, String title, String icon) => BeeMenuRow(
              key: ValueKey('home-tool-$action'),
              title: title,
              leading: BeeLineIcon(icon, size: 20),
              onTap: () => Navigator.pop(sheet, action),
            );
        return ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
          BeeToggleRow(
            key: const ValueKey('home-period-toggle'),
            title: l.reportThisPeriod,
            subtitle: count == null
                ? l.v4HomeAllTransactions
                : [l.v4HomeAllTransactions, l.tagTransactionCount(count)]
                    .join(' · '),
            leading: const BeeLineIcon('CalendarDays', size: 20),
            value: periodOnly,
            onChanged: (_) => Navigator.pop(sheet, 'period'),
          ),
          const Divider(height: 12),
          tool('filter', l.searchFilterTitle, 'SlidersHorizontal'),
          tool('batch', l.v4HomeBatch, 'List'),
          tool('calendar', l.calendarTitle, 'CalendarDays'),
          const Divider(height: 12),
          tool('budget', l.budgetTitle, 'ChartPie'),
          tool('reimbursement', l.recordingReimbursement, 'ReceiptText'),
          if (onAI != null) tool('ai', l.aiChatTitle, 'Sparkles'),
          if (kDebugMode &&
              const bool.fromEnvironment('BEECOUNT_V4_RECORDING')) ...[
            tool('components', 'V4 组件验收', 'Grid2x2'),
            tool('theme', '切换深浅色', 'Palette'),
          ],
        ]);
      }),
    );
    if (context.mounted &&
        selected != null &&
        ledgerId == ref.read(currentLedgerIdProvider)) {
      if (selected == 'ai') {
        onAI?.call();
      } else {
        onTool(selected);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return BeeIconButton(
      key: const ValueKey('home-journal-tools'),
      label: periodOnly
          ? [l.homeJournalTools, l.reportThisPeriod].join(' · ')
          : l.homeJournalTools,
      selected: periodOnly,
      icon: Badge(
        isLabelVisible: periodOnly,
        backgroundColor: Theme.of(context).colorScheme.primary,
        child: const BeeLineIcon('Ellipsis', size: 22),
      ),
      onPressed: () => _open(context, ref),
    );
  }
}
