import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/ledger_cover.dart';
import '../../../providers/ledger_icons_provider.dart';
import '../../main/home/widgets/ledger_cover_editor.dart';
import 'ledger_icon.dart';

/// Owned by the ledger form. Unchanged fields keep following local updates.
class LedgerAppearanceDraft {
  const LedgerAppearanceDraft({this.icon, this.cover});

  final LedgerIconDraft? icon;
  final LedgerCoverDraft? cover;

  bool get hasChanges => icon != null || cover != null;

  Future<void> save(ProviderContainer container, Ledger ledger) async {
    if (icon != null) await icon!.save(container, ledger);
    if (cover != null) await cover!.save(container, ledger);
  }
}

class LedgerAppearanceFields extends ConsumerWidget {
  const LedgerAppearanceFields({
    super.key,
    required this.ledger,
    required this.draft,
    required this.onChanged,
    this.name,
  });

  final Ledger ledger;
  final LedgerAppearanceDraft draft;
  final ValueChanged<LedgerAppearanceDraft> onChanged;
  final String? name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final savedIcon = ref.watch(ledgerIconProvider(ledger));
    final icon = draft.icon == null ? savedIcon : draft.icon!.value;
    final file = ref.watch(ledgerCoverProvider(ledger)).valueOrNull;
    final image = ledgerCoverPreviewImage(draft.cover, file);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      BeeMenuRow(
        key: const ValueKey('ledger-appearance-icon'),
        title: l.ledgerIconTitle,
        leading: ledgerIconArtwork(icon) ??
            BeeLineIcon(ledger.isShared ? 'Users' : 'BookOpen', size: 20),
        onTap: () async {
          final choice = await pickLedgerIcon(context, ref, ledger, icon);
          if (choice == null || !context.mounted) return;
          onChanged(LedgerAppearanceDraft(
            icon: choice.value == ref.read(ledgerIconProvider(ledger))
                ? null
                : choice,
            cover: draft.cover,
          ));
        },
      ),
      const Divider(height: 1),
      BeeMenuRow(
        key: const ValueKey('ledger-appearance-cover'),
        title: l.ledgerCoverTitle,
        leading: image == null
            ? const BeeLineIcon('Image', size: 20)
            : ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Image(
                  image: image,
                  height: 22,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) =>
                      const BeeLineIcon('Image', size: 20),
                ),
              ),
        onTap: () async {
          final choice = await pickLedgerCover(context, ledger,
              initial: draft.cover, name: name);
          if (choice == null || !context.mounted) return;
          onChanged(LedgerAppearanceDraft(
            icon: draft.icon,
            cover: choice.bytes == null &&
                    ref.read(ledgerCoverProvider(ledger)).valueOrNull == null
                ? null
                : choice,
          ));
        },
      ),
    ]);
  }
}
