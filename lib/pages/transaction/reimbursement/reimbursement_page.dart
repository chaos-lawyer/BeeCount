import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/home_transaction_preview.dart';
import '../../../providers/database_providers.dart';
import '../../../providers/reimbursement_provider.dart';
import '../../../providers/theme_providers.dart';
import '../../../providers/ui_state_providers.dart';
import '../../../styles/tokens.dart';
import '../../../utils/category_utils.dart';
import '../../../utils/currencies.dart';
import '../../../utils/format_money.dart';
import '../../../utils/month_range.dart';
import '../../shared/resources/category_icon_adapter.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';
import '../../shared/transactions/transaction_list_item.dart';
import '../transaction_detail_page.dart';

String _summaryAmounts(
    Map<String, double> amounts, String currency, bool hidden) {
  if (hidden) return '•••';
  String format(String code, double amount) =>
      '${getDistinctCurrencySymbol(code)}${formatMoneyCompact(amount, trimZeros: false)}';
  return amounts.isEmpty
      ? format(currency, 0)
      : amounts.entries
          .map((entry) => format(entry.key, entry.value))
          .join(' · ');
}

class HomeReimbursementEntry extends ConsumerWidget {
  const HomeReimbursementEntry({super.key, required this.ledgerId});

  final int ledgerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    if (ledger == null || ledger.id != ledgerId) return const SizedBox.shrink();
    final activity =
        ref.watch(reimbursementActivityProvider(ledgerId)).valueOrNull;
    final l = AppLocalizations.of(context);
    final month = ref.watch(selectedMonthProvider);
    final hidden = ref.watch(hideAmountsProvider);
    final currency = ledger.currency;
    final period =
        periodForLabel(month.year, month.month, ledger.monthStartDay);
    final outstanding = activity?.outstanding(currency);
    final received =
        activity?.receivedBetween(period.start, period.end, currency);

    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 0, 17, 8),
      child: Material(
        color: BeeCardTheme.of(context).surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: const ValueKey('home-reimbursement-entry'),
          iconColor: BeeTokens.textSecondary(context),
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text(l.recordingReimbursement),
          subtitle: outstanding == null || received == null
              ? null
              : Text(
                  '${l.reimbursementOutstanding} ${_summaryAmounts(outstanding, currency, hidden)}\n'
                  '${l.reimbursementMonthReceived} ${_summaryAmounts(received, currency, hidden)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ReimbursementPage(ledgerId: ledgerId))),
        ),
      ),
    );
  }
}

enum _ReimbursementTab { pending, closed, receipts }

class ReimbursementPage extends ConsumerStatefulWidget {
  const ReimbursementPage({super.key, required this.ledgerId});

  final int ledgerId;

  @override
  ConsumerState<ReimbursementPage> createState() => _ReimbursementPageState();
}

class _ReimbursementPageState extends ConsumerState<ReimbursementPage> {
  _ReimbursementTab _tab = _ReimbursementTab.pending;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final activityProvider = reimbursementActivityProvider(widget.ledgerId);
    final activity = ref.watch(activityProvider);
    final ledger = ref.watch(currentLedgerProvider).valueOrNull;
    final currency = ledger?.id == widget.ledgerId ? ledger!.currency : 'CNY';
    final hidden = ref.watch(hideAmountsProvider);
    final surface = BeeCardTheme.of(context).surface;
    final values = activity.valueOrNull;
    final monthFormat =
        DateFormat.yMMMM(Localizations.localeOf(context).toString());
    final rows = switch (_tab) {
      _ReimbursementTab.receipts => values?.receipts,
      _ReimbursementTab.pending || _ReimbursementTab.closed => values?.advances
          .where((row) =>
              values.balances[row.t.id]!.closed ==
              (_tab == _ReimbursementTab.closed)),
    };
    final items = <({DateTime? month, TransactionRowData? row})>[];
    DateTime? previousMonth;
    for (final row in rows ?? const <TransactionRowData>[]) {
      final happenedAt = row.t.happenedAt.toLocal();
      final category = CategoryUtils.getDisplayName(row.category?.name, context,
          kind: row.t.type);
      final searchTerms = [
        row.t.note ?? '',
        row.account?.name ?? '',
        category,
        DateFormat.yMd().format(happenedAt),
        if (!hidden) row.t.amount.toStringAsFixed(2),
      ];
      if (!searchTerms.any((term) => term.toLowerCase().contains(_query))) {
        continue;
      }
      final month = DateTime(happenedAt.year, happenedAt.month);
      if (month != previousMonth) {
        items.add((month: month, row: null));
        previousMonth = month;
      }
      items.add((month: null, row: row));
    }

    return V4PageScaffold(
      body: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: const BackButton(),
              title: Text(l.recordingReimbursement,
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            if (values != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  tileColor: surface,
                  title: Text(l.reimbursementOutstanding),
                  subtitle: Text(
                    _summaryAmounts(
                        values.outstanding(currency), currency, hidden),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final (tab, label) in [
                      (_ReimbursementTab.pending, l.reimbursementPending),
                      (_ReimbursementTab.closed, l.reimbursementClosed),
                      (_ReimbursementTab.receipts, l.reimbursementReceipts),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _tab == tab,
                        onSelected: (_) => setState(() => _tab = tab),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: TextField(
                autocorrect: false,
                onChanged: (query) =>
                    setState(() => _query = query.trim().toLowerCase()),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: l.commonSearch,
                ),
              ),
            ),
            Expanded(
              child: values == null
                  ? Center(
                      child: activity.hasError
                          ? TextButton(
                              onPressed: () => ref.invalidate(activityProvider),
                              child: Text(l.v4RecordingRetry))
                          : const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2)))
                  : items.isEmpty
                      ? Center(child: Text(l.reimbursementNoResults))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final month = item.month;
                            final endsGroup = index + 1 == items.length ||
                                items[index + 1].month != null;
                            return Padding(
                              padding:
                                  EdgeInsets.only(bottom: endsGroup ? 12 : 0),
                              child: Material(
                                color: surface,
                                borderRadius: BorderRadius.vertical(
                                  top: month == null
                                      ? Radius.zero
                                      : const Radius.circular(18),
                                  bottom: endsGroup
                                      ? const Radius.circular(18)
                                      : Radius.zero,
                                ),
                                child: month == null
                                    ? _ReimbursementRow(
                                        row: item.row!, currency: currency)
                                    : Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            16, 12, 16, 4),
                                        child: Text(monthFormat.format(month)),
                                      ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReimbursementRow extends StatelessWidget {
  const _ReimbursementRow({required this.row, required this.currency});

  final TransactionRowData row;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final transaction = row.t;
    final categoryName = CategoryUtils.getDisplayName(
        row.category?.name, context,
        kind: transaction.type);
    return TransactionListItem(
      reimbursementTransaction: transaction,
      icon: getCategoryIconData(
          category: row.category, categoryName: categoryName),
      category: row.category,
      categoryName: categoryName,
      title: transaction.note ?? '',
      amount: transaction.amount,
      currencyCode: transaction.currencyCode,
      baseCurrencyCode: currency,
      nativeAmount: transaction.nativeAmount,
      isExpense: transaction.type == 'expense',
      accountName: row.account?.name,
      happenedAt: transaction.happenedAt,
      showFullDate: true,
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TransactionDetailPage(
            transactionId: transaction.id, ledgerId: transaction.ledgerId),
      )),
    );
  }
}
