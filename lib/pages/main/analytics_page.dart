import '../ai/ai_chat_page.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../providers/insights_preferences.dart';
import '../../providers/local_day_provider.dart';
import '../../providers/shared_ledger_providers.dart';
import '../../data/repositories/base_repository.dart';
import '../shared/pickers/wheel_date_picker.dart';
import '../../services/export/share_poster_service.dart';
import '../../utils/month_range.dart';
import 'analytics/bindings/analytics_data.dart';
import 'analytics/widgets/analytics_content.dart';
import 'analytics/widgets/custom_range_dialog.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
part 'analytics/bindings/analytics_actions.dart';
part 'analytics/bindings/insights_cache.dart';

class AnalyticsPage extends ConsumerStatefulWidget {
  const AnalyticsPage({super.key, this.showBack = false});
  final bool showBack;
  @override
  ConsumerState<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends ConsumerState<AnalyticsPage>
    with _AnalyticsActions {
  bool _scopeReady = false;

  @override
  void initState() {
    super.initState();
    // The tab stays mounted while settings are open. Apply an explicit
    // preference change, but never persist temporary tab selections.
    ref.listenManual(insightsDefaultScopeProvider, (_, value) {
      if (value.isLoading) return;
      setState(() {
        _scope = value.valueOrNull ?? 'month';
        _scopeReady = true;
      });
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_scopeReady) {
      return const V4PageScaffold(body: SizedBox.shrink());
    }
    final compact = MediaQuery.sizeOf(context).width < 350;
    final l = AppLocalizations.of(context),
        cache = ref.watch(_insightsCacheProvider),
        id = ref.watch(currentLedgerIdProvider),
        ledger = ref.watch(currentLedgerProvider),
        month = ref.watch(selectedMonthProvider);
    // A previous ledger can remain in the StreamProvider while its replacement
    // loads. Do not compute the new ledger using the old period or currency.
    if (ledger.isLoading && ledger.valueOrNull?.id != id) {
      return const V4PageScaffold(body: SizedBox.shrink());
    }
    final period = _period(
        id: id,
        currency: ref.watch(currentLedgerCurrencyProvider),
        startDay: ref.watch(currentMonthStartDayProvider),
        today: ref.watch(localDayProvider),
        month: month,
        scope: _scope,
        range: _scope == 'custom' ? _customRange : null);
    final request = cache.load(period, ref.watch(_insightsRevisionProvider));
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: l.tabInsights,
          compact: true,
          padding:
              EdgeInsets.symmetric(horizontal: compact ? 17 : 20, vertical: 8),
          leading: widget.showBack ? const BackButton() : null,
          actions: [
            TextButton.icon(
                label: const Text('AI', style: TextStyle(fontSize: 13)),
                icon: const BeeLineIcon('Sparkles', size: 17),
                onPressed: () async {
                  final type = _type,
                      scope = _scope,
                      customRange = _customRange;
                  final views = await request.future
                      .onError((_, __) => <String, AnalyticsResult>{});
                  if (!context.mounted ||
                      id != ref.read(currentLedgerIdProvider) ||
                      type != _type ||
                      scope != _scope ||
                      customRange != _customRange ||
                      month != ref.read(selectedMonthProvider)) {
                    return;
                  }
                  final data = views[type];
                  await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => AIChatPage(view: {
                                if (data != null) ...{
                                  'source': 'insights',
                                  'ledgerId': id,
                                  'scope': scope,
                                  'flow': type,
                                  'start': data.start.toIso8601String(),
                                  'end': data.end.toIso8601String(),
                                }
                              })));
                }),
            if (_scope != 'month')
              BeeIconButton(
                  label: l.sharePosterShare,
                  icon: const BeeLineIcon('Share2'),
                  onPressed: _share)
          ]),
      Padding(
          padding:
              EdgeInsets.fromLTRB(compact ? 15 : 19, 0, compact ? 15 : 19, 2),
          child: Row(children: [
            Expanded(
                child: BeeCompactTabs<String>(
                    trackHeight: compact ? 33 : 35,
                    fontSize: compact ? 12 : 13,
                    value: _scope,
                    items: [
                      BeeSegment('month', l.analyticsMonth),
                      BeeSegment('year', l.analyticsYear),
                      BeeSegment('all', l.analyticsAll)
                    ],
                    onChanged: (v) => setState(() => _scope = v))),
            SizedBox(width: compact ? 6 : 8),
            _CustomRangeIconButton(
                active: _scope == 'custom',
                compact: compact,
                tooltip: l.v4InsightsCustomRangeTitle,
                onPressed: _showCustomRangePicker)
          ])),
      Expanded(
          child: FutureBuilder<Map<String, AnalyticsResult>>(
              // Retain the date control and its gesture animation across
              // adjacent periods. The cache below is still keyed by date.
              key: ValueKey((
                cache,
                id,
                _scope,
                period.range,
                period.startDay,
                period.currency
              )),
              future: request.future,
              builder: (context, snapshot) {
                final done = snapshot.connectionState == ConnectionState.done;
                if (done && snapshot.hasError) {
                  return BeeEmptyState(
                      title: l.commonError,
                      message: '${snapshot.error}',
                      action: BeeButton(
                          label: l.v4RecordingRetry,
                          onPressed: () => setState(() {})));
                }
                final views = done ? snapshot.data : request.data;
                if (views == null && !snapshot.hasData) {
                  return Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: compact ? 12 : 16),
                          child: BeeSurface(
                              child: SizedBox(
                                  height: 100,
                                  child: Center(
                                      child: Semantics(
                                          label: l.sharedMembersStatsLoading,
                                          child: const BeeActivityIndicator(
                                              size: 20)))))));
                }
                final isPaged = _scope == 'month' || _scope == 'year';
                return AnalyticsContent(
                    data: (views ?? snapshot.requireData)[_type]!,
                    changingPeriod: views == null,
                    scope: _scope,
                    type: _type,
                    month: month,
                    onTypeChanged: _selectType,
                    onPeriod: _scope == 'all' ? null : _showPeriodPicker,
                    onRecalculate: _runRecalcForeignTx,
                    onPrevious: isPaged && _canGoPrevious
                        ? () => _movePeriod(-1)
                        : null,
                    onNext: _canGoNext ? () => _movePeriod(1) : null);
              }))
    ]));
  }
}

class _CustomRangeIconButton extends StatelessWidget {
  const _CustomRangeIconButton({
    required this.active,
    required this.compact,
    required this.tooltip,
    required this.onPressed,
  });

  final bool active, compact;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cards = BeeCardTheme.of(context);
    final size = compact ? 33.0 : 35.0;
    return Semantics(
      button: true,
      selected: active,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: const ValueKey('analytics-custom-range-button'),
          borderRadius: BorderRadius.circular(11),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: 40,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: active ? cards.surface : cards.soft,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: active
                      ? const [
                          BoxShadow(
                            color: Color(0x0b202a36),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    BeeLineIcon(
                      'CalendarDays',
                      size: compact ? 15 : 16,
                      color: active
                          ? theme.colorScheme.onSurface
                          : theme.hintColor,
                    ),
                    if (active)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
