import '../../../../data/category_rollup.dart';
import '../../../../utils/month_range.dart';

/// Compare a complete period to its predecessor, an in-progress period to
/// the same elapsed days, and a custom range to its preceding calendar days.
({DateRange previous, DateRange current}) comparisonPeriods(
    String scope, DateRange range, int startDay) {
  DateTime civil(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final end = range.end;
  final last = DateTime(end.year, end.month, end.day - 1);
  final label = labelForDate(last, startDay);
  final current = scope == 'all'
      ? (start: yearRangeFor(label.year, startDay).start, end: end)
      : range;
  final start = current.start;
  final days = civil(end).difference(civil(start)).inDays;
  if (scope == 'custom') {
    return (
      current: current,
      previous: (
        start: DateTime(start.year, start.month, start.day - days),
        end: start
      )
    );
  }
  final months = scope == 'month' ? 1 : 12;
  final prevStart = DateTime(start.year, start.month - months, start.day);
  final elapsed =
      DateTime(prevStart.year, prevStart.month, prevStart.day + days);
  final full = end == DateTime(start.year, start.month + months, start.day);
  return (
    current: current,
    previous: (
      start: prevStart,
      end: full || elapsed.isAfter(start) ? start : elapsed
    )
  );
}

typedef CategoryChange = ({
  int? id,
  String name,
  String type,
  double previous,
  double current,
  double contribution
});

List<CategoryChange> largestCategoryChanges(
    Map<String, List<CategoryRollup>> previous,
    Map<String, List<CategoryRollup>> current,
    {bool balance = false}) {
  final changes = <CategoryChange>[];
  for (final type in {...previous.keys, ...current.keys}) {
    final before = {
      for (final row in previous[type] ?? const <CategoryRollup>[]) row.id: row
    };
    final after = {
      for (final row in current[type] ?? const <CategoryRollup>[]) row.id: row
    };
    for (final id in {...before.keys, ...after.keys}) {
      final a = before[id]?.total ?? 0.0, b = after[id]?.total ?? 0.0;
      final delta = balance && type == 'expense' ? a - b : b - a;
      if (delta.abs() < 0.005) continue;
      changes.add((
        id: id,
        name: (after[id] ?? before[id]!).name,
        type: type,
        previous: a,
        current: b,
        contribution: delta
      ));
    }
  }
  changes.sort((a, b) {
    final byValue = b.contribution.abs().compareTo(a.contribution.abs());
    return byValue != 0 ? byValue : a.name.compareTo(b.name);
  });
  return changes.take(3).toList();
}
