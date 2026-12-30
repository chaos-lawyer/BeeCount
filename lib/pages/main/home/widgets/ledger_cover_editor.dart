import 'dart:io';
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

/// A draft with null bytes restores the default artwork. A null draft leaves
/// the existing image untouched.
class LedgerCoverDraft {
  const LedgerCoverDraft(this.bytes);
  final Uint8List? bytes;

  Future<void> save(ProviderContainer container, Ledger ledger) async {
    await container.read(ledgerCoverStoreProvider).save(ledger, bytes);
    container.invalidate(ledgerCoverProvider(ledger));
    // The home card may already be watching the renamed ledger row.
    if (container.read(currentLedgerIdProvider) == ledger.id) {
      final active = container.read(currentLedgerProvider).valueOrNull;
      if (active != null && active.id == ledger.id && active != ledger) {
        container.invalidate(ledgerCoverProvider(active));
      }
    }
  }
}

ImageProvider? ledgerCoverPreviewImage(LedgerCoverDraft? draft, File? file) {
  if (draft != null) {
    final bytes = draft.bytes;
    return bytes == null ? null : MemoryImage(bytes);
  }
  return file == null ? null : FileImage(file);
}

Future<LedgerCoverDraft?> pickLedgerCover(BuildContext context, Ledger ledger,
        {LedgerCoverDraft? initial, String? name}) =>
    showBeeSheet<LedgerCoverDraft>(
      context,
      title: AppLocalizations.of(context).ledgerCoverTitle,
      child:
          _CoverEditor(ledger, initial: initial, name: name, deferSave: true),
    );

Future<void> showLedgerCoverEditor(BuildContext context, Ledger ledger) =>
    showBeeSheet<void>(
      context,
      title: AppLocalizations.of(context).ledgerCoverTitle,
      child: _CoverEditor(ledger),
    );

class _CoverEditor extends ConsumerStatefulWidget {
  const _CoverEditor(this.ledger,
      {this.initial, this.name, this.deferSave = false});
  final Ledger ledger;
  final LedgerCoverDraft? initial;
  final String? name;
  final bool deferSave;

  @override
  ConsumerState<_CoverEditor> createState() => _CoverEditorState();
}

class _CoverEditorState extends ConsumerState<_CoverEditor> {
  late LedgerCoverDraft? _draft = widget.initial;
  bool _busy = false;

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final store = ref.read(ledgerCoverStoreProvider);
      final photo = await ref.read(ledgerCoverPickerProvider)();
      if (photo == null || !mounted) return;
      final bytes = await store.prepare(photo);
      if (!mounted) return;
      setState(() => _draft = LedgerCoverDraft(bytes));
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
    final draft = _draft;
    if (draft == null) return;
    if (widget.deferSave) {
      Navigator.pop(context, draft);
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    try {
      await draft.save(container, widget.ledger);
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
    final image = ledgerCoverPreviewImage(_draft, current.valueOrNull);
    final ready = !_busy && !current.isLoading;
    final changed = _draft != widget.initial &&
        (_draft?.bytes != null ||
            widget.initial?.bytes != null ||
            current.valueOrNull != null);
    final name = widget.name?.trim();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
                translateLedgerName(
                    context, name == null || name.isEmpty ? ledger.name : name),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(l.ledgerCoverHint,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            IgnorePointer(
              child: LedgerCoverPreview(ledger: ledger, image: image),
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
                    ? () =>
                        setState(() => _draft = const LedgerCoverDraft(null))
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
          label: widget.deferSave ? l.commonConfirm : l.commonSave,
          loading: _busy,
          onPressed: ready && changed ? _save : null,
        )),
      ]),
    ]);
  }
}
