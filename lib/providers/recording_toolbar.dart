import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';

enum RecordingTool {
  tags,
  discount,
  reimburse,
  allocate,
  attachments,
  batch,
  fee,
  debt
}

extension RecordingToolPresentation on RecordingTool {
  String label(AppLocalizations l) => switch (this) {
        RecordingTool.tags => l.tagSelectTitle,
        RecordingTool.discount => l.recordingDiscount,
        RecordingTool.reimburse => l.recordingReimbursement,
        RecordingTool.allocate => l.allocationTitle,
        RecordingTool.attachments => l.attachmentAdd,
        RecordingTool.batch => l.recordingLockBatch,
        RecordingTool.fee => l.recordingTransferFee,
        RecordingTool.debt => l.recordingDebtType,
      };

  String get icon => switch (this) {
        RecordingTool.tags => 'Tag',
        RecordingTool.discount => 'BadgePercent',
        RecordingTool.reimburse => 'ReceiptText',
        RecordingTool.allocate => 'Network',
        RecordingTool.attachments => 'ImagePlus',
        RecordingTool.batch => 'Lock',
        RecordingTool.fee => 'Coins',
        RecordingTool.debt => 'ArrowLeftRight',
      };
}

class RecordingToolbar {
  const RecordingToolbar({
    this.order = RecordingTool.values,
    this.visible = const {RecordingTool.tags},
  });

  final List<RecordingTool> order;
  final Set<RecordingTool> visible;

  // Newly added tools appear at the end, available from More until pinned.
  RecordingToolbar _snapshot() => RecordingToolbar(
        order: List.unmodifiable({...order, ...RecordingTool.values}),
        visible: Set.unmodifiable(visible),
      );

  static RecordingToolbar? _decode(Object? value) {
    if (value is! String) return null;
    try {
      final data = jsonDecode(value);
      if (data is! Map || data['order'] is! List || data['visible'] is! List) {
        return null;
      }
      final known = RecordingTool.values.asNameMap();
      Iterable<RecordingTool> tools(List names) =>
          names.map((name) => known[name]).whereType<RecordingTool>();
      return RecordingToolbar(
        order: tools(data['order']).toList(),
        visible: tools(data['visible']).toSet(),
      )._snapshot();
    } on FormatException {
      return null;
    }
  }

  String _encode() => jsonEncode({
        'order': order.map((tool) => tool.name).toList(),
        'visible':
            order.where(visible.contains).map((tool) => tool.name).toList(),
      });
}

final recordingToolbarProvider =
    AsyncNotifierProvider<RecordingToolbarController, RecordingToolbar>(
        RecordingToolbarController.new);

/// Device-local Android toolbar. The old tag preference still serves other
/// platforms and is only consulted until the first toolbar configuration.
class RecordingToolbarController extends AsyncNotifier<RecordingToolbar> {
  static const preferenceKey = 'recordingToolbarV1';
  Future<void> _pendingWrite = Future.value();

  @override
  Future<RecordingToolbar> build() async {
    final prefs = await SharedPreferences.getInstance();
    return RecordingToolbar._decode(prefs.get(preferenceKey)) ??
        (prefs.get('hideRecordingTags') == true
            ? const RecordingToolbar(visible: {})
            : const RecordingToolbar());
  }

  Future<void> save(RecordingToolbar value) {
    final snapshot = value._snapshot();
    final write = _pendingWrite.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      try {
        if (!await prefs.setString(preferenceKey, snapshot._encode())) {
          throw StateError('Could not save the recording toolbar');
        }
      } catch (_) {
        // Restore the in-memory preferences cache after a failed write.
        await prefs.reload();
        rethrow;
      }
      state = AsyncData(snapshot);
    });
    _pendingWrite = write.catchError((Object _) {});
    return write;
  }
}
