import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/ledger_display_item.dart';
import '../../../providers/ledger_icons_provider.dart';
import '../../../utils/account_type_utils.dart';
import '../../account/widgets/account_icon_picker.dart';

/// A missing icon leaves each surface's default artwork intact.
Widget? ledgerIconArtwork(String? value, {double size = 22}) =>
    value == null || value.isEmpty
        ? null
        : AccountTypeIcon(type: 'other', brandIcon: value, size: size);

class LedgerListIcon extends ConsumerWidget {
  const LedgerListIcon({super.key, required this.syncId, required this.shared});

  LedgerListIcon.forRow(LedgerDisplayItem ledger, {super.key})
      // A remote-only row's numeric id is just a UI hash.
      : syncId = ledger.isRemoteOnly
            ? ledger.remoteSyncId
            : ledgerIconKey(ledger.id, ledger.syncId),
        shared = ledger.isShared;

  final String? syncId;
  final bool shared;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = syncId;
    final icon = id == null || id.isEmpty
        ? null
        : ref.watch(ledgerIconBySyncIdProvider(id));
    return ledgerIconArtwork(icon) ??
        BeeLineIcon(shared ? 'Users' : 'BookOpen', size: 21);
  }
}

Future<void> showLedgerIconPicker(
    BuildContext context, WidgetRef ref, Ledger ledger) async {
  final l = AppLocalizations.of(context);
  final profile = ref.read(ledgerIconSessionProvider)?.key;
  final current = ref.read(ledgerIconProvider(ledger));
  final result = await showAccountIconPicker(
    context,
    title: l.ledgerIconTitle,
    selected: current,
    resetLabel: l.ledgerCoverReset,
    automaticIcon: BeeLineIcon(ledger.isShared ? 'Users' : 'BookOpen'),
  );
  if (result == null || !context.mounted) return;
  final icon = result.isEmpty ? null : result;
  if (icon == current) return;
  try {
    await ref
        .read(ledgerIconsProvider.notifier)
        .save(ledger, icon, expectedProfile: profile);
  } catch (_) {
    if (context.mounted) {
      showBeeToast(context, l.cloudSaveFailed, tone: BeeTone.error);
    }
  }
}
