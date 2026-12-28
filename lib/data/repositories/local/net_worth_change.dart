import 'package:drift/drift.dart' as d;

import '../../../services/currency/rate_math.dart';
import 'local_repository.dart';

/// Both endpoints of the chart are valued at current rates. Revalue only the
/// period flows here: the opening holdings have no FX gain on that basis.
class NetWorthChange {
  double flows = 0, adjustments = 0, transfers = 0, fx = 0;
  double get total => flows + adjustments + transfers + fx;
  final missing = <String>{};
  final fallback = <String>{};
  final used = <String, EffectiveRate>{};
}

extension NetWorthChangeRepository on LocalRepository {
  Future<NetWorthChange> describeNetWorthChange({
    required DateTime start,
    required DateTime end,
    required String base,
    required Map<String, EffectiveRate> rates,
  }) async {
    final result = NetWorthChange();
    final accounts = await getAllAccounts();
    final currencies = <int, String>{};
    final current = <String, double>{base: 1};
    for (final account in accounts) {
      if (account.excludeFromTotal) continue;
      final code = account.currency.toUpperCase();
      if (code != base) {
        final source = rates[code];
        final value = double.tryParse(source?.rate ?? '');
        if (value == null || !value.isFinite || value <= 0) {
          result.missing.add(code);
          continue;
        }
        result.used[code] = source!;
        current[code] = value;
      }
      currencies[account.id] = code;
    }
    if (currencies.isEmpty) return result;
    // Date-specific quotes come from the local cache only. Read them with
    // the matching postings, never by a per-row lookup or a network request.
    final rows = await db.customSelect("""
      SELECT t.type, t.account_id, t.to_account_id, t.amount, t.native_amount,
        COALESCE(json_extract(t.financial_details_json, '\$.fee_minor'), 0) -
        COALESCE(json_extract(t.financial_details_json, '\$.discount_minor'), 0) AS charge,
        l.currency AS ledger_currency, c.name AS category, r.rate AS daily_rate
      FROM transactions t
      LEFT JOIN ledgers l ON t.ledger_id=l.id
      LEFT JOIN accounts a ON a.id=t.account_id
      LEFT JOIN categories c ON c.id=t.category_id
      LEFT JOIN exchange_rates r ON r.base_currency=?3
        AND r.quote_currency=UPPER(a.currency)
        AND r.rate_date=date(t.happened_at,'unixepoch','localtime')
      WHERE t.happened_at>=?1 AND t.happened_at<?2
        AND t.ledger_id NOT IN (SELECT id FROM ledgers WHERE is_shared=1 AND my_role!='owner')
      """, variables: [
      d.Variable<DateTime>(start),
      d.Variable<DateTime>(end),
      d.Variable<String>(base)
    ], readsFrom: {
      db.transactions,
      db.ledgers,
      db.accounts,
      db.categories,
      db.exchangeRates
    }).get();
    for (final row in rows) {
      final data = row.data;
      final amount = (data['amount'] as num).toDouble();
      final from = currencies[data['account_id']];
      final to = currencies[data['to_account_id']];
      if (data['type'] == 'transfer') {
        final debit = amount + (data['charge'] as num) / 100;
        result.transfers +=
            amount * (current[to] ?? 0) - debit * (current[from] ?? 0);
        continue;
      }
      if (from == null ||
          (data['type'] != 'income' && data['type'] != 'expense')) {
        continue;
      }
      final sign = data['type'] == 'income' ? 1 : -1;
      final valued = sign * amount * current[from]!;
      var booked = valued;
      if (from != base) {
        final historical = double.tryParse(data['daily_rate'] as String? ?? '');
        if (data['ledger_currency'] == base && data['native_amount'] != null) {
          booked = sign * (data['native_amount'] as num).toDouble();
        } else if (historical != null &&
            historical.isFinite &&
            historical > 0) {
          booked = sign * amount * historical;
        } else {
          result.fallback.add(from);
        }
      }
      result.fx += valued - booked;
      if (data['category'] == '平账') {
        result.adjustments += booked;
      } else {
        result.flows += booked;
      }
    }
    return result;
  }
}
