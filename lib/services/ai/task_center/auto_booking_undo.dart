import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/db.dart';
import '../../../data/repositories/base_repository.dart';
import '../../../data/repositories/local/local_repository.dart';
import '../../../providers.dart';
import '../../../providers/budget_providers.dart';
import '../../../providers/calendar_providers.dart';
import '../../../utils/shared_ledger_picker_filter.dart';
import '../../attachment_service.dart';
import '../../automation/page_rule_ledger.dart';
import 'ai_task_models.dart';

typedef _Identity = ({String owner, String? user});

/// A notification may outlive an engine, a login or an edit. Bind its action
/// to one original local write and one draft, never to a transaction ID alone.
abstract final class AutoBookingUndo {
  static const _key = '_autoBookingUndoV1';
  static final _token = RegExp(r'^[0-9a-f]{64}$');

  static String _digest(Object value) =>
      sha256.convert(utf8.encode(jsonEncode(value))).toString();

  static Future<_Identity?> _identity() async {
    final prefs = await SharedPreferences.getInstance();
    // SharedPreferences caches are isolate-local. Read changes made by the
    // main engine before honoring a notification in a background engine.
    await prefs.reload();
    if (prefs.getBool('app_lock_enabled') == true) return null;
    final identity = await PageRuleLedger.currentIdentity();
    return identity.owner.isEmpty ? null : identity;
  }

  /// Called immediately after the normal save, before compressing any image.
  /// An unavailable local session only disables undo, never the booking.
  static Future<String?> snapshot(BaseRepository repo, int txId) async {
    try {
      if (repo is! LocalRepository) return null;
      final identity = await _identity();
      if (identity == null) return null;
      return await repo.db.transaction(() => _snapshot(repo, txId, identity));
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _snapshot(
      LocalRepository repo, int txId, _Identity identity,
      {AiRecognitionDraft? draft}) async {
    final tx = await repo.getTransactionById(txId);
    if (tx == null ||
        (tx.syncId?.isEmpty ?? true) ||
        tx.recurringId != null ||
        (tx.createdByUserId != null && tx.createdByUserId != identity.user) ||
        (tx.lastEditedByUserId != null &&
            tx.lastEditedByUserId != identity.user)) {
      return null;
    }
    if (draft != null &&
        (tx.ledgerId != draft.ledgerId ||
            tx.type != draft.type ||
            tx.amount != draft.amount ||
            tx.happenedAt != draft.happenedAt ||
            (tx.note ?? '') != (draft.note ?? ''))) {
      return null;
    }
    final ledger = await repo.getLedgerById(tx.ledgerId);
    if (ledger == null ||
        !canRecordInLedger(ledger) ||
        (ledger.isShared &&
            (identity.user == null ||
                (ledger.syncId?.isEmpty ?? true) ||
                (ledger.myRole == 'owner' &&
                    ledger.ownerUserId != null &&
                    ledger.ownerUserId != identity.user)))) {
      return null;
    }
    final db = repo.db;
    // Tag joins can be rewritten on a pull. Only their identities matter.
    final tags = await (db.select(db.transactionTags)
          ..where((row) => row.transactionId.equals(txId)))
        .get();
    final overrides = await (db.select(db.transactionTagOverrides)
          ..where((row) => row.transactionSyncId.equals(tx.syncId!)))
        .get();
    final files = [...await repo.getAttachmentsByTransaction(txId)]
      ..sort((a, b) => a.id.compareTo(b.id));
    final initial = _digest([
      identity.owner,
      [
        ledger.id,
        ledger.syncId,
        ledger.createdAt.millisecondsSinceEpoch,
        ledger.currency,
        ledger.isShared,
        ledger.myRole,
        ledger.ownerUserId
      ],
      // The server can backfill our own author IDs, already checked above.
      tx.toJson()
        ..remove('createdByUserId')
        ..remove('lastEditedByUserId'),
      tags.map((row) => row.tagId).toList()..sort(),
      overrides.map((row) => row.tagSyncId).toList()..sort(),
    ]);
    return files.fold<String>(initial, withAttachment);
  }

  /// Only the file returned by this booking's attachment save may be added
  /// to its snapshot. Sealing reads the full state again to catch edits made
  /// while the image was being compressed. Upload IDs and hashes arrive later.
  static String withAttachment(String before, TransactionAttachment? file) {
    if (file == null) return before;
    return _digest([
      before,
      file.transactionId,
      file.id,
      file.fileName,
      file.originalName,
      file.fileSize,
      file.width,
      file.height,
      file.sortOrder,
    ]);
  }

  static Future<AiRecognitionTask?> _task(BeeDatabase db, String id) async {
    final task = await (db.select(db.aiRecognitionTasks)
          ..where((row) => row.id.equals(id)))
        .getSingleOrNull();
    if (task == null ||
        task.status != AiTaskStatus.autoBooked ||
        task.landingMode != AiTaskLandingMode.autoBook ||
        PageRuleLedger.isPageId(id) ||
        !(AiTaskSourceType.isImageLike(task.sourceType) ||
            AiTaskSourceType.isAudio(task.sourceType) ||
            AiTaskSourceType.isText(task.sourceType))) {
      return null;
    }
    return task;
  }

  static Map<String, dynamic>? _raw(AiRecognitionDraft draft) {
    if (draft.status != AiDraftStatus.autoBooked ||
        draft.confirmedTransactionId == null) {
      return null;
    }
    try {
      return jsonDecode(draft.rawBillJson) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String? tokenFor(AiRecognitionDraft draft) {
    final token = _raw(draft)?[_key];
    return token is String && _token.hasMatch(token) ? token : null;
  }

  static String _receipt(AiRecognitionTask task, AiRecognitionDraft draft,
          Map<String, dynamic> bill, String snapshot) =>
      _digest([
        _key,
        task.id,
        task.sourceType,
        task.targetLedgerId,
        task.createdAt.millisecondsSinceEpoch,
        task.finishedAt?.millisecondsSinceEpoch,
        draft.toJson()..remove('rawBillJson'),
        bill,
        snapshot,
      ]);

  /// Seal once, using the snapshot from onSaved. In a multi-item task a
  /// previously saved item may already have changed by the time AI finishes.
  static Future<void> seal(BaseRepository repo, String taskId,
      {required Map<int, String> snapshots}) async {
    try {
      if (repo is! LocalRepository || snapshots.isEmpty) return;
      final identity = await _identity();
      if (identity == null) return;
      final db = repo.db;
      await db.transaction(() async {
        final task = await _task(db, taskId);
        if (task == null) return;
        final drafts = await (db.select(db.aiRecognitionDrafts)
              ..where((row) => row.taskId.equals(task.id)))
            .get();
        for (final d in drafts) {
          final hash = snapshots[d.confirmedTransactionId];
          final raw = _raw(d);
          if (hash == null ||
              raw == null ||
              raw.containsKey(_key) ||
              task.targetLedgerId != d.ledgerId ||
              await _snapshot(repo, d.confirmedTransactionId!, identity,
                      draft: d) !=
                  hash) {
            continue;
          }
          raw[_key] = _receipt(task, d, raw, hash);
          await (db.update(db.aiRecognitionDrafts)
                ..where((r) => r.id.equals(d.id)))
              .write(AiRecognitionDraftsCompanion(
                  rawBillJson: Value(jsonEncode(raw))));
        }
      });
    } catch (_) {
      // History is already committed. A missing receipt disables the action.
    }
  }

  /// Returns the affected ledger only after the local deletion and its outbox
  /// write commit together. The caller can schedule sync after this returns.
  static Future<int?> undo(
    ProviderContainer container, {
    required String taskId,
    required String draftId,
    required String token,
  }) async {
    if (!_token.hasMatch(token)) return null;
    final int? ledgerId;
    final files = <String>{};
    try {
      final identity = await _identity();
      if (identity == null) return null;
      // The repository attaches its ChangeTracker from local preferences.
      await container.read(activeCloudConfigProvider.future);
      final repo = container.read(repositoryProvider);
      if (repo is! LocalRepository ||
          (identity.user != null && repo.changeTracker == null)) {
        return null;
      }
      final db = repo.db;
      ledgerId = await db.transaction(() async {
        final task = await _task(db, taskId);
        if (task == null) return null;
        final d = await (db.select(db.aiRecognitionDrafts)
              ..where((r) => r.id.equals(draftId) & r.taskId.equals(task.id)))
            .getSingleOrNull();
        if (d == null || d.ledgerId != task.targetLedgerId) return null;
        final raw = _raw(d);
        if (raw == null || raw.remove(_key) != token) return null;
        final id = d.confirmedTransactionId!;
        final hash = await _snapshot(repo, id, identity, draft: d);
        if (hash == null || _receipt(task, d, raw, hash) != token) return null;
        final tx = (await repo.getTransactionById(id))!;
        if ((await repo.getTransactionBySyncId(tx.syncId!))?.id != id ||
            (await repo.getSettlementReceipts(tx)).isNotEmpty ||
            (tx.type == 'transfer' &&
                (await repo.getDebtPayments(tx)).isNotEmpty)) {
          return null;
        }
        final claimed = await (db.update(db.aiRecognitionDrafts)
              ..where((r) =>
                  r.id.equals(d.id) &
                  r.status.equals(AiDraftStatus.autoBooked) &
                  r.confirmedTransactionId.equals(id)))
            .write(const AiRecognitionDraftsCompanion(
                status: Value(AiDraftStatus.discarded),
                confirmedTransactionId: Value(null)));
        if (claimed != 1) return null;
        final remaining = await (db.select(db.aiRecognitionDrafts)
              ..where((r) =>
                  r.taskId.equals(task.id) &
                  r.status.equals(AiDraftStatus.autoBooked))
              ..limit(1))
            .getSingleOrNull();
        await (db.update(db.aiRecognitionTasks)
              ..where((r) => r.id.equals(task.id)))
            .write(AiRecognitionTasksCompanion(
                status: remaining == null
                    ? const Value(AiTaskStatus.cancelled)
                    : const Value.absent(),
                updatedAt: Value(DateTime.now())));
        await (db.delete(db.transactionTagOverrides)
              ..where((row) => row.transactionSyncId.equals(tx.syncId!)))
            .go();
        // Ordinary deletion would unlink files before SQLite can commit.
        // Detach their rows here so a rollback also preserves the originals.
        files.addAll((await repo.getAttachmentsByTransaction(id))
            .map((row) => row.fileName));
        if (files.isNotEmpty) {
          await (db.delete(db.transactionAttachments)
                ..where((row) => row.transactionId.equals(id)))
              .go();
        }
        await repo.deleteTransaction(id);
        return tx.ledgerId;
      });
    } catch (_) {
      return null;
    }
    if (ledgerId != null) {
      container.read(statsRefreshProvider.notifier).state++;
      container.read(calendarRefreshProvider.notifier).state++;
      container.read(budgetRefreshProvider.notifier).state++;
      container.read(ledgerListRefreshProvider.notifier).state++;
      container.read(syncStatusRefreshProvider.notifier).state++;
      container.read(tagListRefreshProvider.notifier).state++;
      container.read(attachmentListRefreshProvider.notifier).state++;
      container.invalidate(countsForLedgerProvider(ledgerId));
      if (files.isNotEmpty) {
        try {
          await container
              .read(attachmentServiceProvider)
              .deletePhysicalFilesIfUnreferenced(files);
        } catch (_) {
          // The usual orphan cleanup can retry when the file plugin is ready.
        }
      }
    }
    return ledgerId;
  }
}
