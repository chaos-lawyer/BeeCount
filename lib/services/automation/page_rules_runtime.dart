import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../pages/ai/task_center/ai_task_center_page.dart';
import '../../pages/ai/task_center/ai_task_editor_launcher.dart';
import '../../pages/transaction/transaction_detail_page.dart';
import '../../providers/security_providers.dart';
import '../ai/task_center/ai_task_providers.dart';
import 'page_rule_ledger.dart';

/// Foreground and cold-start rule handlers share the same SQLite transaction
/// and duplicate checks. Only typed fields cross this channel.
abstract final class PageRulesRuntime {
  static const _worker =
      MethodChannel('com.tntlikely.beecount/page_rules_runner');
  static const _settings = MethodChannel('com.tntlikely.beecount/page_rules');
  static bool _opening = false;

  static void connect(ProviderContainer container) {
    final ledger = PageRuleLedger(container);
    String? currentOwner;
    Future<String> owner() async {
      var next = '';
      try {
        await (await SharedPreferences.getInstance()).reload();
        next = await PageRuleLedger.currentOwner();
      } catch (_) {
        // No receipt may be accepted without a verified local session.
      }
      if (currentOwner != null && currentOwner != next) {
        container.invalidate(aiTasksStreamProvider);
      }
      currentOwner = next;
      return next;
    }

    _worker.setMethodCallHandler((call) async {
      if (call.method == 'owner') return owner();
      if (call.method != 'perform') throw MissingPluginException();
      try {
        final data =
            jsonDecode(call.arguments as String) as Map<String, dynamic>;
        if (!const {'bill', 'confirm', 'ignore', 'undo'}.contains(data['op'])) {
          return '{"status":"skipped"}';
        }
        return jsonEncode(await ledger.handle(data));
      } catch (_) {
        return '{"status":"error","reason":"error"}';
      }
    });
    unawaited(owner()
        .then((scope) => _worker.invokeMethod<void>('ready', scope))
        .catchError((Object _) {}));
  }

  static Future<bool> openPending(BuildContext context, WidgetRef ref) async {
    if (appFlavor != 'rules' ||
        _opening ||
        !context.mounted ||
        ref.read(isAppLockedProvider) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return false;
    }
    _opening = true;
    try {
      final id = await _settings.invokeMethod<String>('popOpen');
      if (id == null || !id.startsWith('page-') || !context.mounted) {
        return false;
      }
      final ledger =
          PageRuleLedger(ProviderScope.containerOf(context, listen: false));
      final result = await ledger.handle({'op': 'get', 'taskId': id});
      if (result['taskId'] != id ||
          !context.mounted ||
          ref.read(isAppLockedProvider)) {
        return false;
      }
      final navigator = Navigator.of(context);
      if (result['status'] == 'booked' && result['transactionId'] is int) {
        unawaited(navigator.push<void>(MaterialPageRoute(
            builder: (_) => TransactionDetailPage(
                  transactionId: result['transactionId'] as int,
                  ledgerId: result['ledgerId'] as int?,
                ))));
      } else if (result['status'] == 'pending' &&
          result['canConfirm'] == true) {
        final item =
            await ref.read(aiTaskQueueServiceProvider).getTaskWithDrafts(id);
        if (!context.mounted ||
            item == null ||
            item.pendingDrafts.length != 1 ||
            ref.read(isAppLockedProvider)) {
          return false;
        }
        unawaited(AiTaskEditorLauncher.openDraftInEditor(context, ref,
            item: item, draft: item.pendingDrafts.single));
      } else {
        unawaited(navigator.push<void>(MaterialPageRoute(
            builder: (_) => AiTaskCenterPage(focusTaskId: id))));
      }
      return true;
    } on PlatformException {
      return false;
    } finally {
      _opening = false;
    }
  }
}
