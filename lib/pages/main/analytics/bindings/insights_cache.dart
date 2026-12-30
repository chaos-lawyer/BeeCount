part of '../../analytics_page.dart';

typedef _Views = Map<String, AnalyticsResult>;
typedef _Period = ({
  int ledger,
  String currency,
  int startDay,
  DateTime today,
  DateTime month,
  String scope,
  CustomDateRange? range,
});

final _insightsCacheProvider =
    Provider((ref) => _InsightsCache(ref.watch(repositoryProvider)));

final _insightsRevisionProvider = Provider((ref) => (
      ref.watch(reportingRevisionProvider),
      ref.watch(categoryListRefreshProvider),
      ref.watch(sharedResourceRefreshProvider),
      // Recent bills can arrive before the final statistics refresh.
      ref.watch(syncGenerationProvider),
    ));

class _InsightsRequest {
  _InsightsRequest(this.revision, this.data);
  final (Object, int, int, int) revision;
  _Views? data;
  late final Future<_Views> future;
}

/// Bounded, repository-scoped snapshots and in-flight reads. No subscriptions
/// to historical periods. A late completion can update only its own request.
class _InsightsCache {
  _InsightsCache(this.repo);
  final BaseRepository repo;
  final _entries = <_Period, _InsightsRequest>{};

  _InsightsRequest load(_Period period, (Object, int, int, int) revision) {
    final old = _entries.remove(period);
    if (old != null && old.revision == revision) {
      return _entries[period] = old;
    }
    final request = _entries[period] = _InsightsRequest(revision, old?.data);
    if (_entries.length > 8) _entries.remove(_entries.keys.first);
    request.future = _read(period, request);
    return request;
  }

  Future<_Views> _read(_Period period, _InsightsRequest request) async {
    try {
      return request.data = await loadAnalyticsViews(repo,
          ledgerId: period.ledger,
          scope: period.scope,
          selMonth: period.month,
          startDay: period.startDay,
          customRange: period.range,
          clock: period.today);
    } catch (_) {
      if (identical(_entries[period], request)) _entries.remove(period);
      rethrow;
    }
  }
}

_Period _period({
  required int id,
  required String currency,
  required int startDay,
  required DateTime today,
  required DateTime month,
  required String scope,
  CustomDateRange? range,
}) =>
    (
      ledger: id,
      currency: currency,
      startDay: startDay,
      today: today,
      month: switch (scope) {
        'month' => DateTime(month.year, month.month),
        'year' => DateTime(month.year),
        _ => today,
      },
      scope: scope,
      range: range,
    );

/// Called after Home's first frame. A concurrent visit joins this read.
Future<void> prewarmInsights(WidgetRef ref) async {
  try {
    final scope = await ref.read(insightsDefaultScopeProvider.future);
    if (!ref.context.mounted) return;
    final ledger = await ref.read(currentLedgerProvider.future);
    if (!ref.context.mounted ||
        ledger == null ||
        ledger.id != ref.read(currentLedgerIdProvider)) {
      return;
    }
    final period = _period(
        id: ledger.id,
        currency: ref.read(currentLedgerCurrencyProvider),
        startDay: ref.read(currentMonthStartDayProvider),
        today: DateUtils.dateOnly(DateTime.now()),
        month: ref.read(selectedMonthProvider),
        scope: scope);
    await ref
        .read(_insightsCacheProvider)
        .load(period, ref.read(_insightsRevisionProvider))
        .future;
  } catch (_) {
    // Optional prefetch. Failed entries are evicted so opening Insights retries.
  }
}
