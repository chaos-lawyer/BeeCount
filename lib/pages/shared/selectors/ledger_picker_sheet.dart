import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers.dart';
import '../../main/home/widgets/ledger_cover_editor.dart';
import '../../main/ledgers_page_new.dart';
import 'ledger_icon.dart';

/// App adapter: observes the same local ledger list and current selection as the
/// original dialog. Search and rendering are controlled business components.
class LedgerPickerDialog extends ConsumerWidget {
  const LedgerPickerDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final ledgers = ref.watch(localLedgersProvider);
    final id = ref.watch(currentLedgerIdProvider);
    final ledger = ref.watch(currentLedgerProvider).asData?.value;
    return BeeDialog(
        title: Text(l.homeSwitchLedger),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .38),
              child: ledgers.when(
                  skipLoadingOnReload: true,
                  data: (items) => BeeLedgerPicker(
                      ledgers: items
                          .map((ledger) => BeeLedgerChoice(
                              id: '${ledger.id}',
                              name: ledger.name,
                              icon: LedgerListIcon.forRow(ledger),
                              currency: ledger.currency,
                              detail: l.tagTransactionCount(
                                  ledger.transactionCount)))
                          .toList(),
                      currentId: '$id',
                      searchLabel: l.commonSearch,
                      emptyLabel: l.ledgersEmpty,
                      currentLabel: l.commonCurrent,
                      onSelected: (value) {
                        final selected = int.parse(value);
                        if (selected != id) {
                          ref.read(currentLedgerIdProvider.notifier).state =
                              selected;
                        }
                        Navigator.pop(context);
                      }),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => BeeEmptyState(
                      title: l.commonError,
                      action: BeeButton(
                          label: l.v4RecordingRetry,
                          onPressed: () =>
                              ref.invalidate(localLedgersProvider))))),
          if (Theme.of(context).platform == TargetPlatform.android &&
              ledger != null &&
              ledger.id == id) ...[
            const SizedBox(height: 6),
            BeeMenuRow(
              title: l.ledgerIconTitle,
              leading: const BeeLineIcon('BookOpen'),
              onTap: () => Navigator.pop(context, _LedgerAction.icon),
            ),
            BeeMenuRow(
              title: l.ledgerCoverTitle,
              leading: const BeeLineIcon('ImagePlus'),
              onTap: () => Navigator.pop(context, _LedgerAction.cover),
            ),
          ],
        ]),
        actions: [
          BeeButton(
              label: l.homeManageLedgers,
              kind: BeeButtonKind.secondary,
              icon: const BeeLineIcon('Settings2', size: 18),
              onPressed: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                    MaterialPageRoute(builder: (_) => const LedgersPageNew()));
              })
        ]);
  }
}

enum _LedgerAction { icon, cover }

Future<void> showLedgerPicker(BuildContext context, WidgetRef ref) async {
  final action = await showDialog<_LedgerAction>(
      context: context, builder: (_) => const LedgerPickerDialog());
  if (action == null || !context.mounted) return;
  final ledger = ref.read(currentLedgerProvider).asData?.value;
  if (ledger == null || ledger.id != ref.read(currentLedgerIdProvider)) return;
  switch (action) {
    case _LedgerAction.icon:
      await showLedgerIconPicker(context, ref, ledger);
    case _LedgerAction.cover:
      await showLedgerCoverEditor(context, ledger);
  }
}
