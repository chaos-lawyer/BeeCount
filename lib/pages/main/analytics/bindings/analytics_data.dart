import '../../../../data/category_rollup.dart';
import '../../../../data/repositories/base_repository.dart';
import '../../../../utils/month_range.dart';
import '../../../../utils/analytics_average.dart';

typedef CustomDateRange = ({DateTime start, DateTime end});

CustomDateRange defaultCustomRange({DateTime? clock}) {
  final now = clock ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return (start: today.subtract(const Duration(days: 29)), end: today);
}

/// 根据自定义区间的起止日期（含两端）决定趋势图分桶粒度：
/// ≤ 60 天按天，≤ 24 个月按月，更长按年。
String customRangeBucket(DateTime start, DateTime endInclusive) {
  final s = DateTime(start.year, start.month, start.day);
  final e = DateTime(endInclusive.year, endInclusive.month, endInclusive.day);
  final days = e.difference(s).inDays + 1;
  if (days <= 60) return 'day';
  final months = (e.year - s.year) * 12 + (e.month - s.month) + 1;
  if (months <= 24) return 'month';
  return 'year';
}

String formatCustomRangeLabel(DateTime start, DateTime endInclusive,
    {DateTime? now}) {
  final ref = now ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  final sameCurrentYear =
      start.year == endInclusive.year && start.year == ref.year;
  if (sameCurrentYear) {
    return '${two(start.month)}.${two(start.day)} - ${two(endInclusive.month)}.${two(endInclusive.day)}';
  }
  final y1 = (start.year % 100).toString().padLeft(2, '0');
  final y2 = (endInclusive.year % 100).toString().padLeft(2, '0');
  return '$y1.${two(start.month)}.${two(start.day)} - $y2.${two(endInclusive.month)}.${two(endInclusive.day)}';
}

typedef AnalyticsCategory = CategoryRollup;

class AnalyticsResult {
  const AnalyticsResult(
      {required this.categories,
      required this.series,
      required this.start,
      required this.end,
      required this.count,
      required this.total,
      required this.average,
      required this.empty,
      this.incomeTotal = 0,
      this.expenseTotal = 0,
      this.elapsedDays = 0,
      double? chartAverage})
      : _chartAverage = chartAverage;
  final List<AnalyticsCategory> categories;
  final dynamic series;
  final DateTime start, end;
  final int count, elapsedDays;
  final double total, average, incomeTotal, expenseTotal;
  final double? _chartAverage;
  final bool empty;
  double get chartAverage => _chartAverage ?? average;
  List<double> get values => analyticsSeriesValues(series);
}

/// A period has three views of the same data. Load them together so changing
/// the selected view never tears down the page or labels stale expense values
/// as income while another request is in flight.
Future<Map<String, AnalyticsResult>> loadAnalyticsViews(BaseRepository repo,
    {required int ledgerId,
    required String scope,
    required DateTime selMonth,
    required int startDay,
    CustomDateRange? customRange,
    DateTime? clock}) async {
  // A single clock and a single read of each flow keep the balance in sync
  // with the two visible summaries, even across midnight or a sync write.
  final now = clock ?? DateTime.now();
  final flows = await Future.wait([
    for (final type in ['expense', 'income'])
      loadAnalyticsData(repo,
          ledgerId: ledgerId,
          scope: scope,
          type: type,
          selMonth: selMonth,
          startDay: startDay,
          customRange: customRange,
          clock: now),
  ]);
  final expense = flows.first, income = flows.last;
  final series = _calculateBalanceSeries(income.series, expense.series);
  final seriesAverage = computeSeriesAverage(series);
  final balance = income.total - expense.total;
  return Map.unmodifiable({
    'expense': expense,
    'income': income,
    'balance': AnalyticsResult(
        categories: expense.categories,
        series: series,
        start: expense.start,
        end: expense.end,
        count: expense.count + income.count,
        total: balance,
        average: expense.elapsedDays > 0
            ? balance / expense.elapsedDays
            : seriesAverage,
        chartAverage: seriesAverage,
        elapsedDays: expense.elapsedDays,
        incomeTotal: income.total,
        expenseTotal: expense.total,
        empty: expense.empty && income.empty),
  });
}

Future<AnalyticsResult> loadAnalyticsData(BaseRepository repo,
    {required int ledgerId,
    required String scope,
    required String type,
    required DateTime selMonth,
    required int startDay,
    CustomDateRange? customRange,
    DateTime? clock}) async {
  if (type == 'balance') {
    final views = await loadAnalyticsViews(repo,
        ledgerId: ledgerId,
        scope: scope,
        selMonth: selMonth,
        startDay: startDay,
        customRange: customRange,
        clock: clock);
    return views['balance']!;
  }
  // 时间范围
  late DateTime start;
  late DateTime end;
  final now = clock ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  var customBucket = 'day';
  var elapsedDays = 0;

  final sd = startDay;
  if (scope == 'month') {
    final range = periodForLabel(selMonth.year, selMonth.month, sd);
    start = range.start;
    final nowLabel = labelForDate(now, sd);
    final isCurrentPeriod =
        selMonth.year == nowLabel.year && selMonth.month == nowLabel.month;
    end = isCurrentPeriod
        ? DateTime(today.year, today.month, today.day + 1)
        : range.end;
  } else if (scope == 'year') {
    final range = yearRangeFor(selMonth.year, sd);
    start = range.start;
    // 当前年度周期：只到今天；历史：到年度周期末
    final isCurrentYear = !now.isBefore(range.start) && now.isBefore(range.end);
    end = isCurrentYear
        ? DateTime(today.year, today.month, today.day + 1)
        : range.end;
  } else if (scope == 'custom') {
    final r = customRange ?? defaultCustomRange(clock: now);
    final rawStart = DateTime(r.start.year, r.start.month, r.start.day);
    final rawEnd = DateTime(r.end.year, r.end.month, r.end.day);
    final endInclusive = rawEnd.isAfter(today) ? today : rawEnd;
    start = rawStart.isAfter(endInclusive) ? endInclusive : rawStart;
    end = DateTime(endInclusive.year, endInclusive.month, endInclusive.day + 1);
    elapsedDays = DateTime.utc(end.year, end.month, end.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
    customBucket = customRangeBucket(start, endInclusive);
  } else {
    start = DateTime(1970, 1, 1);
    end = DateTime(today.year, today.month, today.day + 1);
  }

  Future<dynamic> seriesFor(String flow) {
    if (scope == 'month') {
      return repo.totalsByDay(
          ledgerId: ledgerId, type: flow, start: start, end: end);
    }
    if (scope == 'year') {
      return repo.totalsByMonth(
          ledgerId: ledgerId,
          type: flow,
          year: selMonth.year,
          endExclusive: end);
    }
    if (scope == 'custom') {
      return switch (customBucket) {
        'day' => repo.totalsByDay(
            ledgerId: ledgerId, type: flow, start: start, end: end),
        'month' => repo.totalsByMonthInRange(
            ledgerId: ledgerId, type: flow, start: start, end: end),
        _ => repo.totalsByYearInRange(
            ledgerId: ledgerId, type: flow, start: start, end: end),
      };
    }
    return repo.totalsByYearSeries(
        ledgerId: ledgerId, type: flow, endExclusive: end);
  }

  final results = await Future.wait<dynamic>([
    repo.categoryRollups(
        ledgerId: ledgerId, type: type, start: start, end: end),
    seriesFor(type),
    repo.countByTypeInRange(
        ledgerId: ledgerId, type: type, start: start, end: end),
  ]);
  final catData = results[0] as List<AnalyticsCategory>;
  dynamic seriesRaw = results[1];
  final txCount = results[2] as int;
  final sum = catData.fold<double>(0, (a, b) => a + b.total);
  final empty = txCount == 0;
  if (scope == 'year' && seriesRaw is List<({DateTime month, double total})>) {
    final label = labelForDate(now, sd);
    if (selMonth.year == label.year) {
      seriesRaw = seriesRaw.where((e) => e.month.month <= label.month).toList();
    }
  } else if (scope == 'all' && seriesRaw is List<({int year, double total})>) {
    seriesRaw = seriesRaw.where((e) => e.year <= now.year).toList();
  }
  final seriesAvg = computeSeriesAverage(seriesRaw);
  final summaryAvg = scope == 'custom'
      ? (elapsedDays > 0 ? sum / elapsedDays : 0.0)
      : seriesAvg;
  return AnalyticsResult(
      categories: catData,
      series: seriesRaw,
      start: start,
      end: end,
      count: txCount,
      total: sum,
      average: summaryAvg,
      chartAverage: seriesAvg,
      elapsedDays: elapsedDays,
      incomeTotal: type == 'income' ? sum : 0,
      expenseTotal: type == 'expense' ? sum : 0,
      empty: empty);
}

List<double> analyticsSeriesValues(dynamic series) {
  if (series is List<({DateTime day, double total})>) {
    return series.map((e) => e.total).toList();
  }
  if (series is List<({DateTime month, double total})>) {
    return series.map((e) => e.total).toList();
  }
  if (series is List<({int year, double total})>) {
    return series.map((e) => e.total).toList();
  }
  return const [];
}

// 计算结余序列（收入 - 支出）
dynamic _calculateBalanceSeries(dynamic incomeData, dynamic expenseData) {
  if (incomeData is List<({DateTime day, double total})> &&
      expenseData is List<({DateTime day, double total})>) {
    final Map<DateTime, double> incomeMap = {
      for (var e in incomeData) e.day: e.total
    };
    final Map<DateTime, double> expenseMap = {
      for (var e in expenseData) e.day: e.total
    };
    final allDays = {...incomeMap.keys, ...expenseMap.keys}.toList()..sort();
    return allDays.map((day) {
      final income = incomeMap[day] ?? 0.0;
      final expense = expenseMap[day] ?? 0.0;
      return (day: day, total: income - expense);
    }).toList();
  }
  if (incomeData is List<({DateTime month, double total})> &&
      expenseData is List<({DateTime month, double total})>) {
    final Map<DateTime, double> incomeMap = {
      for (var e in incomeData) e.month: e.total
    };
    final Map<DateTime, double> expenseMap = {
      for (var e in expenseData) e.month: e.total
    };
    final allMonths = {...incomeMap.keys, ...expenseMap.keys}.toList()..sort();
    return allMonths.map((month) {
      final income = incomeMap[month] ?? 0.0;
      final expense = expenseMap[month] ?? 0.0;
      return (month: month, total: income - expense);
    }).toList();
  }
  if (incomeData is List<({int year, double total})> &&
      expenseData is List<({int year, double total})>) {
    final Map<int, double> incomeMap = {
      for (var e in incomeData) e.year: e.total
    };
    final Map<int, double> expenseMap = {
      for (var e in expenseData) e.year: e.total
    };
    final allYears = {...incomeMap.keys, ...expenseMap.keys}.toList()..sort();
    return allYears.map((year) {
      final income = incomeMap[year] ?? 0.0;
      final expense = expenseMap[year] ?? 0.0;
      return (year: year, total: income - expense);
    }).toList();
  }
  return [];
}
