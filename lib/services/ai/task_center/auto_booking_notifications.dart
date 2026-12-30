import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers.dart';
import '../../../providers/security_providers.dart';
import '../../billing/post_processor.dart';
import '../../system/logger_service.dart';
import 'ai_task_models.dart';
import 'auto_booking_undo.dart';

/// Only the private native notification action reaches this handler. An
/// external app link can open the task, but cannot invoke a deletion.
abstract final class AutoBookingNotifications {
  static const channel = MethodChannel('com.tntlikely.beecount/auto_booking');

  static Future<void> connect(ProviderContainer container,
      {void Function(String taskId)? onOpen}) async {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'open' && call.arguments is String) {
        onOpen?.call(call.arguments as String);
        return true;
      }
      if (call.method != 'undo') throw MissingPluginException();
      final args = call.arguments;
      if (args is! Map ||
          args['taskId'] is! String ||
          args['draftId'] is! String ||
          args['token'] is! String ||
          container.read(isAppLockedProvider) ||
          container.read(appLockEnabledProvider)) {
        return false;
      }
      try {
        final ledgerId = await AutoBookingUndo.undo(container,
            taskId: args['taskId'] as String,
            draftId: args['draftId'] as String,
            token: args['token'] as String);
        if (ledgerId == null) return false;
        // The local write already queued the delete. Never block the
        // notification receiver on the availability of a server.
        unawaited(PostProcessor.syncC(container, ledgerId: ledgerId)
            .catchError((Object _) {}));
        return true;
      } catch (_) {
        return false;
      }
    });
    try {
      await channel.invokeMethod<bool>('ready');
    } on MissingPluginException {
      // Test engines and non-mobile platforms have no system action bridge.
    } on PlatformException {
      logger.warning('AutoBilling', '自动记账通知操作暂不可用');
    }
  }

  /// Publish one independent receipt for each saved entry, including when
  /// the foreground caller is already waiting for the recognition result.
  static Future<void> show(AiRecognitionDraft draft, AppLocalizations l,
      String ledgerCurrency) async {
    if (draft.status != AiDraftStatus.autoBooked ||
        draft.confirmedTransactionId == null) {
      return;
    }
    final type = switch (draft.type) {
      'income' => l.appLinkTypeIncome,
      'transfer' => l.appLinkTypeTransfer,
      _ => l.appLinkTypeExpense,
    };
    final code = draft.currencyCode?.isNotEmpty == true
        ? draft.currencyCode!
        : ledgerCurrency;
    final amount =
        '${code == 'CNY' ? '¥' : '$code '}${draft.amount.abs().toStringAsFixed(2)}';
    final description = [
      draft.categoryName,
      draft.note,
      draft.accountName,
      draft.toAccountName,
    ]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .join(' · ');
    try {
      await channel.invokeMethod<bool>('show', <String, String>{
        'taskId': draft.taskId,
        'draftId': draft.id,
        'token': AutoBookingUndo.tokenFor(draft) ?? '',
        'title': '${l.aiTaskStatusAutoBookedBadge} · $type $amount',
        'body': description.isEmpty
            ? l.autoBillingNotifySuccessSingleBodyDefault
            : description,
        'channelName': l.aiTaskNotifyChannelName,
        'channelDescription': l.aiTaskNotifyChannelDesc,
        'undoLabel': l.pageRuleUndo,
        'privateTitle': l.aiTaskStatusAutoBookedBadge,
        'privateBody': l.autoBillingNotifySuccessSingleBodyDefault,
        'undoneMessage': l.autoBookingUndone,
        'failedMessage': l.pageRuleUndoFailed,
        'unlockMessage': l.autoBookingUnlock,
      });
    } on MissingPluginException {
      // There is no system notification bridge on desktop.
    } catch (_) {
      logger.warning('AutoBilling', '发送入账通知失败，账单已保留');
    }
  }

  /// A parameterized shortcut saves directly, without running an AI task.
  /// Give it the same local receipt and undo checks as the recognition queue.
  static Future<void> recordShortcut(
      ProviderContainer container, AppLocalizations l, int transactionId,
      {String? category, String? account, String? toAccount}) async {
    try {
      final db = container.read(databaseProvider);
      final repo = container.read(repositoryProvider);
      final tx = await repo.getTransactionById(transactionId);
      if (tx == null) return;
      final ledger = await repo.getLedgerById(tx.ledgerId);
      if (ledger == null) return;
      final snapshot = await AutoBookingUndo.snapshot(repo, transactionId);
      final taskId = const Uuid().v4();
      final draftId = const Uuid().v4();
      await db.transaction(() async {
        await db
            .into(db.aiRecognitionTasks)
            .insert(AiRecognitionTasksCompanion.insert(
              id: taskId,
              sourceType: AiTaskSourceType.shortcutText,
              status: AiTaskStatus.autoBooked,
              landingMode: AiTaskLandingMode.autoBook,
              targetLedgerId: tx.ledgerId,
              targetLedgerName: Value(ledger.name),
              autoAddAttachment: const Value(false),
              finishedAt: Value(DateTime.now()),
            ));
        await db
            .into(db.aiRecognitionDrafts)
            .insert(AiRecognitionDraftsCompanion.insert(
              id: draftId,
              taskId: taskId,
              status: AiDraftStatus.autoBooked,
              ledgerId: tx.ledgerId,
              type: tx.type,
              amount: tx.amount,
              happenedAt: tx.happenedAt,
              categoryName: Value(category),
              accountName: Value(account),
              toAccountName: Value(toAccount),
              note: Value(tx.note),
              currencyCode: Value(tx.currencyCode),
              attachSourceImage: const Value(false),
              confirmedTransactionId: Value(transactionId),
            ));
      });
      await AutoBookingUndo.seal(repo, taskId, snapshots: {
        if (snapshot != null) transactionId: snapshot,
      });
      final draft = await (db.select(db.aiRecognitionDrafts)
            ..where((d) => d.id.equals(draftId)))
          .getSingle();
      await show(draft, l, ledger.currency);
    } catch (_) {
      // The shortcut has already committed. Reporting an error would invite
      // a retry and a second transaction.
      logger.warning('AutoBilling', '快捷记账通知不可用，账单已保留');
    }
  }
}
