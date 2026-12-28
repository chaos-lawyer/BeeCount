import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/repositories/local/local_repository.dart';
import '../../../../data/repositories/local/net_worth_change.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../utils/format_money.dart';

final _changeProvider = FutureProvider.autoDispose
    .family<NetWorthChange?, ({DateTime start, DateTime end})>(
        (ref, range) async {
  final repository = ref.watch(repositoryProvider);
  if (repository is! LocalRepository) return null;
  final base = ref.watch(baseCurrencyProvider).toUpperCase();
  ref.watch(statsRefreshProvider);
  final rates = await ref.watch(effectiveRatesProvider.future);
  return repository.describeNetWorthChange(
      start: range.start, end: range.end, base: base, rates: rates);
});

class NetWorthChangePanel extends ConsumerWidget {
  const NetWorthChangePanel(
      {super.key,
      required this.baseline,
      required this.end,
      required this.currency,
      required this.delta});
  final DateTime baseline, end;
  final String currency;
  final double delta;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final provider = _changeProvider((
      start: DateTime(baseline.year, baseline.month, baseline.day + 1),
      end: DateTime(end.year, end.month, end.day + 1)
    ));
    Widget retry() => TextButton(
        onPressed: () => ref.invalidate(provider),
        child: Text('${l.commonError} · ${l.v4RecordingRetry}'));
    return ref.watch(provider).when(
        loading: () => const LinearProgressIndicator(),
        error: (_, __) => retry(),
        data: (details) {
          if (details == null) return const SizedBox.shrink();
          if ((details.total - delta).abs() > 0.005) return retry();
          Widget metric(String label, double value) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Expanded(child: Text(label)),
                Flexible(
                    child: Text(
                        formatDisplayAmount(value,
                            currencyCode: currency,
                            showCurrency: true,
                            signed: true),
                        textAlign: TextAlign.right))
              ]));
          return ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(l.v4TrendChange),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              children: [
                metric(l.netWorthFlow, details.flows),
                metric(l.netWorthTransfers, details.transfers),
                metric(l.netWorthAdjustments, details.adjustments),
                if (details.used.isNotEmpty)
                  metric(l.netWorthFxChange, details.fx),
                Text(l.netWorthFlowBasis,
                    style: Theme.of(context).textTheme.bodySmall),
                for (final e in details.used.entries)
                  Text(
                      '${e.key} → $currency · ${e.value.rate} · ${details.fallback.contains(e.key) ? l.netWorthRateFallback : ""} ${e.value.manual ? l.rateSourceManual : l.v4DetailRateDate(e.value.rateDate ?? "—")}',
                      style: Theme.of(context).textTheme.bodySmall),
                if (details.missing.isNotEmpty)
                  Text(
                      '${l.netWorthExcludedRate} · ${details.missing.join(", ")}',
                      style: Theme.of(context).textTheme.bodySmall),
              ]);
        });
  }
}
