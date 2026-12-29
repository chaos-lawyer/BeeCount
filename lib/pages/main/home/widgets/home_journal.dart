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

  Future<void> _journalTools(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final action = await showBeeSheet<VoidCallback>(
      context,
      title: l.v4HomeAllTransactions,
      child: Builder(builder: (sheet) {
        Widget tool(String icon, String label, VoidCallback open) => BeeMenuRow(
            title: label,
            leading: BeeLineIcon(icon, size: 20),
            onTap: () => Navigator.pop(sheet, open));
        return ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
          tool('SlidersHorizontal', l.searchFilterTitle, widget.onFilter),
          tool('CalendarDays', l.calendarTitle, widget.onCalendar),
          tool('List', l.v4HomeBatch, widget.onBatch),
        ]);
      }),
    );
    if (mounted) action?.call();
  }

  Widget _periodToggle(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final selected = widget.periodOnly;
    return Semantics(
        toggled: selected,
        child: TextButton.icon(
          key: const ValueKey('home-period-toggle'),
          onPressed: widget.onTogglePeriod,
          style: TextButton.styleFrom(
            backgroundColor: selected
                ? colors.primaryContainer
                : BeeCardTheme.of(context).soft,
            foregroundColor:
                selected ? colors.onPrimaryContainer : colors.onSurface,
            minimumSize: const Size(48, 30),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          ),
          icon: BeeLineIcon(selected ? 'Check' : 'CalendarDays',
              size: 14,
              color: selected ? colors.onPrimaryContainer : colors.onSurface),
          label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 86),
              child: Text(l.reportThisPeriod,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12))),
        ));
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
    final android = widget.scrollBuilder != null &&
        Theme.of(context).platform == TargetPlatform.android;
    final english =
        android && Localizations.localeOf(context).languageCode == 'en';
    final heading = BeeTransactionStreamHeader(
        prominent: android,
        title: english
            ? l10n.mineTotalRecords
            : widget.periodOnly
                ? (android ? l10n.tabHome : l10n.reportThisPeriod)
                : l10n.v4HomeAllTransactions,
        count: widget.periodOnly
            ? ''
            : english
                ? '($count)'
                : l10n.tagTransactionCount(count),
        actions: android
            ? [
                if (widget.onTogglePeriod != null) _periodToggle(context),
                BeeIconButton(
                    key: const ValueKey('home-journal-tools'),
                    label: l10n.searchFilterTitle,
                    icon: const BeeLineIcon('SlidersHorizontal', size: 19),
                    onPressed: () => _journalTools(context)),
              ]
            : [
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
                        minimumSize: const Size(36, 44),
                        padding: EdgeInsets.zero),
                    child: Text(l10n.v4HomeBatch,
                        style: TextStyle(
                            fontSize: 11, color: Theme.of(context).hintColor))),
              ]);
    final scrollBuilder = widget.scrollBuilder;
    if (scrollBuilder != null) {
      if (android) {
        return scrollBuilder(
            BeeSurface(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 6, 0),
                child: heading),
            _onPreviewReady);
      }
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
