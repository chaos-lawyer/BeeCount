import 'package:drift/drift.dart' as drift;
import '../../../../models/financial_amounts.dart';
import '../../../../models/reporting_postings.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import '../../../../data/db.dart';
import '../../../../data/repositories/base_repository.dart';
import '../../search/bindings/transaction_search.dart' show SearchTransaction;
import '../../../shared/currency/bindings/detail_currency_totals.dart';

enum CategoryDetailSort { timeAsc, timeDesc, amountAsc, amountDesc }

enum CategoryDetailPeriod { month, year, all, custom }

/// The same repository supplies historical snapshots and hydrated shared IDs.
/// Historical native snapshots are retained; query-time cross-ledger display
/// conversion never changes a transaction.
class CategoryDetailController extends ChangeNotifier {
  CategoryDetailController(
      {required this.repository,
      required this.categoryId,
      required this.ledgerId,
      int? summaryLedgerId,
      this.initialStart,
      this.initialEnd,
      this.initialDirectOnly = false,
      this.fromAnalytics = false,
      DateTime? now})
      : summaryLedgerId = summaryLedgerId ?? ledgerId,
        _requestedDirectOnly = initialDirectOnly,
        _directOnly = initialDirectOnly,
        anchor = initialStart ?? now ?? DateTime.now(),
        period = initialStart != null && initialEnd != null
            ? CategoryDetailPeriod.custom
            : CategoryDetailPeriod.all {
    if (initialStart != null && initialEnd != null) {
      final start = initialStart!, end = initialEnd!;
      if (start == DateTime(start.year) && end == DateTime(start.year + 1)) {
        period = CategoryDetailPeriod.year;
      } else if (start == DateTime(start.year, start.month) &&
          end == DateTime(start.year, start.month + 1)) {
        period = CategoryDetailPeriod.month;
      }
    }
  }
  final BaseRepository repository;
  final int categoryId;
  final int? ledgerId;
  int? summaryLedgerId;
  DetailCurrencyContext? _currencyContext;
  DetailCurrencyProjection? currencyProjection;
  ReportingPostings dayPostings = ReportingPostings(const []);
  bool shareComplete = true;
  bool get summaryComplete => currencyProjection?.complete ?? false;
  String? get summaryCurrency => currencyProjection?.targetCurrency;
  final DateTime? initialStart, initialEnd;
  final bool initialDirectOnly, fromAnalytics;
  bool _requestedDirectOnly, _directOnly;
  bool get directOnly => _directOnly;
  DateTime anchor;
  CategoryDetailPeriod period;
  CategoryDetailSort sort = CategoryDetailSort.timeDesc;
  Category? category, parent;
  List<Category> children = [];
  Map<String, Category> _bySync = {};
  List<SearchTransaction> rows = [], _all = [];
  Map<int, List<Tag>> tags = {};
  Map<int, int> attachments = {};
  Map<int, Ledger> ledgers = {};
  Map<int, double> childAmounts = {};
  Map<int, int> childCounts = {};
  List<double> trend = [];
  List<DateTime> trendDates = [];
  int count = 0, directCount = 0;
  double amount = 0, average = 0, share = 0, directAmount = 0;
  bool loading = true,
      _disposed = false,
      _rowsReady = false,
      _categoryReady = false;
  Object? error;
  int _generation = 0, _resourceGeneration = 0;
  StreamSubscription<List<SearchTransaction>>? _transactions;
  StreamSubscription<Category?>? _category;
  Set<String> get currencies =>
      rows.map((row) => ledgers[row.t.ledgerId]?.currency ?? 'CNY').toSet();

  Future<void> start() async {
    try {
      category = await repository.getCategoryById(categoryId);
      await _resources(++_resourceGeneration);
      if (_disposed) return;
      _category = repository.watchCategory(categoryId).listen((value) {
        category = value;
        unawaited(refreshResources());
      }, onError: _fail);
      _transactions = repository
          .transactionsWithCategoryAll(ledgerId: ledgerId)
          .listen((values) {
        _all = values;
        _rowsReady = true;
        unawaited(_refresh());
      }, onError: _fail);
    } catch (e) {
      _fail(e);
    }
  }

  Future<bool> _resources(int generation) async {
    final categories = await repository.getAllCategoriesIncludingShared();
    final books = await repository.getAllLedgers();
    final currencyContext = await loadDetailCurrencyContext(repository,
        targetLedgerId: summaryLedgerId, sourceLedgers: books);
    if (_disposed || generation != _resourceGeneration) return false;
    _bySync = {
      for (final c in categories)
        if (c.syncId != null) c.syncId!: c
    };
    parent = categories.where((c) => c.id == category?.parentId).firstOrNull;
    children = categories
        .where((c) => c.parentId == categoryId && c.kind == category?.kind)
        .toList();
    ledgers = {for (final book in books) book.id: book};
    _currencyContext = currencyContext;
    return true;
  }

  Future<void> setSummaryLedger(int ledgerId) async {
    if (summaryLedgerId == ledgerId) return;
    summaryLedgerId = ledgerId;
    loading = true;
    await refreshResources();
  }

  Future<void> refreshResources() async {
    final resourceGeneration = ++_resourceGeneration;
    try {
      ++_generation;
      _categoryReady = false;
      final loaded = await _resources(resourceGeneration);
      if (!_disposed && loaded) {
        _categoryReady = true;
        await _refresh();
      }
    } catch (e) {
      if (resourceGeneration == _resourceGeneration) _fail(e);
    }
  }

  ({DateTime? start, DateTime? end}) get range => switch (period) {
        CategoryDetailPeriod.all => (start: null, end: null),
        CategoryDetailPeriod.custom => (start: initialStart, end: initialEnd),
        CategoryDetailPeriod.month => (
            start: DateTime(anchor.year, anchor.month),
            end: DateTime(anchor.year, anchor.month + 1)
          ),
        CategoryDetailPeriod.year => (
            start: DateTime(anchor.year),
            end: DateTime(anchor.year + 1)
          ),
      };
  void choosePeriod(CategoryDetailPeriod value, {DateTime? anchor}) {
    period = value;
    if (anchor != null) this.anchor = DateTime(anchor.year, anchor.month);
    unawaited(_refresh());
  }

  void chooseSort(CategoryDetailSort value) {
    sort = value;
    unawaited(_refresh());
  }

  Future<void> chooseDirectOnly(bool value) {
    _requestedDirectOnly = value;
    return _refresh();
  }

  void chooseAnchor(DateTime value) {
    anchor = DateTime(value.year, value.month);
    unawaited(_refresh());
  }

  Future<void> refreshRows() => _refresh();

  /// Convert only the selected part of a transaction. A refund can be
  /// allocated to one specific category rather than spread proportionally.
  double dayAmount(Transaction tx, double original) {
    final converted = currencyProjection?.amounts[tx.id] ?? 0;
    if (fromAnalytics || tx.amount == original || converted == 0) {
      return converted;
    }
    if (tx.amount == 0) return 0;
    final details = FinancialDetails.fromStorage(tx.financialDetailsJson);
    if (details.splits.isEmpty) return converted * original / tx.amount;
    final gross = tx.nativeAmount ?? tx.amount;
    double selected(double value) {
      var sum = 0.0;
      for (final part in details.categoryAmounts(value, gross: gross).entries) {
        final item = _bySync[part.key];
        if (item?.id == categoryId || (!directOnly && item?.parentId == categoryId)) {
          sum += part.value;
        }
      }
      return sum;
    }

    final full = selected(gross);
    return full == 0 ? 0 : converted * selected(ReportingPostings.native(tx, original)) / full;
  }

  Future<void> _refresh() async {
    if (!_rowsReady ||
        !_categoryReady ||
        _disposed ||
        _currencyContext == null) {
      return;
    }
    final generation = ++_generation;
    try {
      final scope = range;
      final inRange = _all
          .where((r) =>
              (scope.start == null || !r.t.happenedAt.isBefore(scope.start!)) &&
              (scope.end == null || r.t.happenedAt.isBefore(scope.end!)))
          .toList();
      final family = {categoryId, ...children.map((c) => c.id)};
      // Index before narrowing to the selected period. Each bank posting
      // remains one row even when several of its allocations are in scope.
      final postings = ReportingPostings(_all.map((r) => r.t));
      final index = fromAnalytics ? postings : null;
      final showDirectOnly = _requestedDirectOnly;
      final selected = <SearchTransaction>[];
      final parts = <int, Map<int, double>>{};
      final scoped = <Transaction>[];
      final denominatorRows = <Transaction>[];
      Transaction projected(Transaction tx, double native) {
        final gross = tx.nativeAmount ?? tx.amount;
        return tx.copyWith(
            amount: gross == 0 ? 0 : tx.amount * native / gross,
            nativeAmount: drift.Value(tx.nativeAmount == null ? null : native));
      }

      for (final row in inRange) {
        final tx = row.t;
        final transferView = category?.kind == 'transfer';
        if (index != null && !transferView &&
            (ReportingPostings.missingRate(tx, ledgers[tx.ledgerId]?.currency ?? 'CNY') ||
                index.amount(tx) == null)) {
          continue;
        }
        if (tx.type != category?.kind &&
            !(fromAnalytics &&
                category?.kind == 'expense' &&
                tx.type == 'transfer')) {
          continue;
        }
        final net = transferView || index == null
            ? (tx.nativeAmount ?? tx.amount)
            : index.net(tx);
        final detail = FinancialDetails.fromStorage(tx.financialDetailsJson);
        final allocations = tx.type == 'expense'
            ? detail.categoryAmounts(net, gross: tx.nativeAmount ?? tx.amount)
            : const <String, double>{};
        final matches = <int, double>{};
        var base = 0.0;
        var inDenominator = false;
        void include(Category? c, double value) {
          final id = c?.id;
          final related = family.contains(id);
          if (showDirectOnly
              ? related
              : parent == null ||
                  id == parent!.id ||
                  c?.parentId == parent!.id) {
            base += value;
            inDenominator = true;
          }
          if (related && id != null && (!showDirectOnly || id == categoryId)) {
            matches[id] = value;
          }
        }

        if (allocations.isEmpty) {
          include(tx.type == 'transfer' && !transferView ? null : row.category,
              net);
        } else {
          for (final part in allocations.entries) {
            include(_bySync[part.key], part.value);
          }
        }
        if (inDenominator) denominatorRows.add(projected(tx, base));
        if (matches.isEmpty) continue;
        selected.add(row);
        parts[tx.id] = matches;
        scoped.add(projected(
            tx, matches.values.fold<double>(0, (v, item) => v + item)));
      }
      final ids = selected.map((r) => r.t.id).toList();
      final rowTags = await repository.getTagsForTransactions(ids);
      final counts = await repository.getAttachmentCountsForTransactions(ids);
      if (_disposed || generation != _generation) return;
      _directOnly = showDirectOnly;
      selected.sort((a, b) => switch (sort) {
            CategoryDetailSort.timeAsc =>
              a.t.happenedAt.compareTo(b.t.happenedAt),
            CategoryDetailSort.timeDesc =>
              b.t.happenedAt.compareTo(a.t.happenedAt),
            CategoryDetailSort.amountAsc => a.t.amount.compareTo(b.t.amount),
            CategoryDetailSort.amountDesc => b.t.amount.compareTo(a.t.amount),
          });
      rows = selected;
      dayPostings = postings;
      tags = rowTags;
      attachments = counts;
      count = selected.length;
      final currency = _currencyContext!;
      final converted = projectDetailCurrencyTransactions(currency, scoped);
      currencyProjection = converted;
      amount = converted.total(selected.map((row) => row.t)) ?? 0;
      average = count == 0 ? 0 : amount / count;
      final denominatorProjection =
          projectDetailCurrencyTransactions(currency, denominatorRows);
      final base = denominatorProjection.total(denominatorRows);
      shareComplete =
          converted.complete && denominatorProjection.complete && base != null;
      share = shareComplete && base != 0 ? amount / base! : 0;
      childAmounts = {};
      childCounts = {};
      directAmount = 0;
      directCount = 0;
      final buckets = <DateTime, double>{};
      for (final row in selected) {
        final value = converted.amounts[row.t.id] ?? 0;
        final matched = parts[row.t.id]!;
        final total = matched.values.fold<double>(0, (a, b) => a + b);
        for (final part in matched.entries) {
          final id = part.key;
          final share = total == 0 ? 0.0 : value * (part.value / total);
          if (id == categoryId) {
            directCount++;
            directAmount += share;
          } else {
            childCounts.update(id, (count) => count + 1, ifAbsent: () => 1);
            childAmounts.update(id, (v) => v + share, ifAbsent: () => share);
          }
        }
        final date = row.t.happenedAt;
        final key = period == CategoryDetailPeriod.month
            ? DateTime(date.year, date.month, date.day)
            : DateTime(date.year, date.month);
        buckets[key] = (buckets[key] ?? 0) + value;
      }
      final dates = buckets.keys.toList()..sort();
      trendDates = dates;
      var running = 0.0;
      trend = converted.complete
          ? dates.map((date) => running += buckets[date]!).toList()
          : [];
      loading = false;
      error = null;
      notifyListeners();
    } catch (e) {
      if (generation == _generation) _fail(e);
    }
  }

  void _fail(Object e) {
    if (_disposed) return;
    loading = false;
    error = e;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    unawaited(_transactions?.cancel());
    unawaited(_category?.cancel());
    super.dispose();
  }
}
