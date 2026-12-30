part of '../../analytics_page.dart';

mixin _AnalyticsActions on ConsumerState<AnalyticsPage> {
  String _scope = 'month', _type = 'expense';
  CustomDateRange? _customRange;
  Object? _queryKey;
  Future<Map<String, AnalyticsResult>>? _query;

  void _selectType(String value) => setState(() => _type = value);

  DateTime get _latestPeriod =>
      labelForDate(DateTime.now(), ref.read(currentMonthStartDayProvider));

  bool get _canGoPrevious {
    final selected = ref.read(selectedMonthProvider);
    return _scope == 'month'
        ? DateTime(selected.year, selected.month).isAfter(DateTime(2000))
        : _scope == 'year' && selected.year > 2000;
  }

  bool get _canGoNext {
    if (_scope == 'all' || _scope == 'custom') return false;
    final selected = ref.read(selectedMonthProvider), latest = _latestPeriod;
    return _scope == 'month'
        ? DateTime(selected.year, selected.month).isBefore(latest)
        : _scope == 'year' && selected.year < latest.year;
  }

  Future<void> _showCustomRangePicker() async {
    final initial = _customRange ?? defaultCustomRange();
    final picked = await showCustomRangeDialog(context, initial: initial);
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _scope = 'custom';
      });
    }
  }

  Future<void> _showPeriodPicker() async {
    if (_scope == 'custom') {
      await _showCustomRangePicker();
      return;
    }
    final selected = ref.read(selectedMonthProvider), latest = _latestPeriod;
    final result = await showWheelDatePicker(context,
        initial: selected,
        mode: _scope == 'year' ? WheelDatePickerMode.y : WheelDatePickerMode.ym,
        maxDate: latest);
    if (result != null && mounted) {
      ref.read(selectedMonthProvider.notifier).state =
          DateTime(result.year, _scope == 'year' ? 1 : result.month, 1);
    }
  }

  void _movePeriod(int delta) {
    if (delta > 0 ? !_canGoNext : !_canGoPrevious) return;
    if (Theme.of(context).platform == TargetPlatform.android) {
      HapticFeedback.selectionClick();
    }
    final selected = ref.read(selectedMonthProvider);
    ref.read(selectedMonthProvider.notifier).state = _scope == 'year'
        ? DateTime(selected.year + delta, 1)
        : DateTime(selected.year, selected.month + delta);
  }

  Future<void> _runRecalcForeignTx(int count) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => BeeDialog(
                title: Text(l.recalcForeignTxAction),
                content: Text(l.recalcSyncCountHint(count)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(l.commonCancel)),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(l.commonConfirm))
                ]));
    if (confirmed != true || !mounted) return;
    final repo = ref.read(repositoryProvider),
        id = ref.read(currentLedgerIdProvider);
    final foreign = await repo.getLedgerForeignCurrencies(id);
    await refreshExchangeRatesFromUi(ref, force: true, extraQuotes: foreign);
    final n = await repo.recomputeForeignTxForLedger(id);
    if (!mounted) return;
    showBeeToast(context, l.recalcForeignTxDone(n), tone: BeeTone.success);
    ref.read(statsRefreshProvider.notifier).state++;
  }

  Future<void> _share() async {
    if (_scope == 'month') return;
    final l = AppLocalizations.of(context),
        id = ref.read(currentLedgerIdProvider),
        month = ref.read(selectedMonthProvider);
    if (id == 0) {
      showBeeToast(context, l.sharePosterNoLedger, tone: BeeTone.warning);
      return;
    }
    try {
      final range =
          _scope == 'custom' ? (_customRange ?? defaultCustomRange()) : null;
      await SharePosterService.showDynamicPosterPreview(context, ref,
          type: _scope == 'year' || _scope == 'custom' ? _scope : 'ledger',
          ledgerId: id,
          year: _scope == 'year' ? month.year : null,
          customStart: range?.start,
          customEnd: range?.end);
    } catch (e) {
      if (mounted) {
        showBeeToast(context, '${l.commonError}: $e', tone: BeeTone.error);
      }
    }
  }
}
