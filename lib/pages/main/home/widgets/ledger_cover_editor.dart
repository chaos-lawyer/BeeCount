import 'dart:typed_data';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../data/db.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../providers/ledger_cover.dart';
import '../../../../utils/format_utils.dart';
import 'home_overview.dart';

final ledgerCoverPickerProvider =
    Provider<Future<XFile?> Function()>((_) => () => ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 2400,
          maxHeight: 2400,
          requestFullMetadata: false,
        ));

Future<void> showLedgerCoverEditor(BuildContext context, Ledger ledger) =>
    showBeeSheet<void>(
      context,
      title: AppLocalizations.of(context).ledgerCoverTitle,
      child: _CoverEditor(ledger),
    );

class _CoverEditor extends ConsumerStatefulWidget {
  const _CoverEditor(this.ledger);
  final Ledger ledger;

  @override
  ConsumerState<_CoverEditor> createState() => _CoverEditorState();
}

class _CoverEditorState extends ConsumerState<_CoverEditor> {
  Uint8List? _draft;
  bool _reset = false;
  bool _busy = false;

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final store = ref.read(ledgerCoverStoreProvider);
      final photo = await ref.read(ledgerCoverPickerProvider)();
      if (photo == null || !mounted) return;
      final bytes = await store.prepare(photo);
      if (!mounted) return;
      setState(() {
        _draft = bytes;
        _reset = false;
      });
    } catch (_) {
      if (mounted) {
        showBeeToast(context, AppLocalizations.of(context).ledgerCoverReadError,
            tone: BeeTone.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final ledger = widget.ledger;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    try {
      await container.read(ledgerCoverStoreProvider).save(ledger, _draft);
      container.invalidate(ledgerCoverProvider(ledger));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showBeeToast(context, AppLocalizations.of(context).ledgerCoverSaveError,
            tone: BeeTone.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ledger = widget.ledger;
    final current = ref.watch(ledgerCoverProvider(ledger));
    final file = current.valueOrNull;
    final ImageProvider? image = _draft != null
        ? MemoryImage(_draft!)
        : !_reset && file != null
            ? FileImage(file)
            : null;
    final active = ref.watch(currentLedgerIdProvider) == ledger.id;
    final changed = _draft != null || (_reset && file != null);
    final ready = !_busy && !current.isLoading && active;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(translateLedgerName(context, ledger.name),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(l.ledgerCoverHint,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            if (active)
              IgnorePointer(
                child: HomeOverview(
                  showIdentity: false,
                  coverPreview: (image: image),
                  actions: const [],
                  onLedgerTap: () {},
                  onMonthTap: () {},
                ),
              ),
            const SizedBox(height: 16),
            BeeButton(
              key: const ValueKey('ledger-cover-pick'),
              label: l.ledgerCoverPick,
              icon: const BeeLineIcon('ImagePlus', size: 18),
              kind: BeeButtonKind.secondary,
              onPressed: ready ? _pick : null,
            ),
            if (image != null)
              BeeButton(
                key: const ValueKey('ledger-cover-reset'),
                label: l.ledgerCoverReset,
                kind: BeeButtonKind.quiet,
                onPressed: ready
                    ? () => setState(() {
                          _draft = null;
                          _reset = true;
                        })
                    : null,
              ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
            child: BeeButton(
          label: l.commonCancel,
          kind: BeeButtonKind.quiet,
          onPressed: _busy ? null : () => Navigator.pop(context),
        )),
        Expanded(
            child: BeeButton(
          key: const ValueKey('ledger-cover-save'),
          label: l.commonSave,
          loading: _busy,
          onPressed: ready && changed ? _save : null,
        )),
      ]),
    ]);
  }
}
