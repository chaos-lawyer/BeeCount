import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../cloud/recurring/cloud_recurring_rules.dart';
import '../../../../cloud/recurring/recurring_rule_cache.dart';
import '../../../../providers.dart';
import '../../../../services/data/recurring_transaction_service.dart';

final billingReminderStatusProvider = Provider<String?>((ref) {
  final reminder = ref.watch(reminderSettingsProvider);
  return reminder.isEnabled ? reminder.timeString : null;
});

// Opening settings alone must not start a /version probe.
final _storedModeProvider = FutureProvider.autoDispose<bool>((ref) async {
  final store = ref.watch(cloudServiceStoreProvider);
  final config = await ref.watch(activeCloudConfigProvider.future);
  return CloudServiceStore.cachedUsesCloudRecurringRulesSync(config) ??
      await store.usesCloudRecurringRules(allowNetworkProbe: false);
});

typedef RecurringBillingStatus = ({int count, bool paused});

/// Same scope as the destination page. A missing Cloud snapshot is not zero.
final recurringBillingStatusProvider =
    Provider.autoDispose<AsyncValue<RecurringBillingStatus>>((ref) {
  final mode = ref.exists(cloudRecurringModeProvider)
      ? ref.watch(cloudRecurringModeProvider)
      : ref.watch(_storedModeProvider);
  return mode.when(
    loading: () => const AsyncLoading(),
    error: AsyncError.new,
    data: (cloud) => cloud
        ? _cloudStatus(ref)
        : _localCount(ref).whenData((count) => (count: count, paused: false)),
  );
});

AsyncValue<int> _localCount(Ref ref) {
  final rows = ref.watch(allRecurringTransactionsProvider);
  final now = DateTime.now();
  return rows.when(
    loading: () => const AsyncLoading(),
    error: AsyncError.new,
    data: (rules) {
      final pending = rules
          .where((rule) =>
              rule.enabled &&
              rule.cloudHandoffKey == null &&
              rule.cloudRuleId == null &&
              RecurringTransactionService.nextActionDate(rule, now) != null)
          .toList(growable: false);
      if (!pending.any((r) => r.accountId != null || r.toAccountId != null)) {
        return AsyncData(pending.length);
      }
      return ref.watch(allAccountsStreamProvider).whenData((accounts) {
        final visible = {
          for (final a in accounts)
            if (!a.hidden) a.id
        };
        return pending
            .where((r) =>
                (r.accountId == null || visible.contains(r.accountId)) &&
                (r.type != 'transfer' ||
                    r.toAccountId == null ||
                    visible.contains(r.toAccountId)))
            .length;
      });
    },
  );
}

final _preferencesProvider =
    FutureProvider((_) => SharedPreferences.getInstance());

AsyncValue<RecurringBillingStatus> _cloudStatus(Ref ref) {
  final api = ref.watch(beecountCloudProviderInstance).asData?.value;
  final auth = api?.auth;
  if (api == null || auth is! BeeCountCloudAuthService) {
    return const AsyncLoading();
  }
  final user = auth.currentUserId;
  final session = auth.authStateChanges.listen((_) {
    if (auth.currentUserId != user) ref.invalidateSelf();
  });
  ref.onDispose(session.cancel);
  final ledger = ref.watch(currentLedgerProvider).asData?.value;
  if (user == null ||
      ledger == null ||
      ledger.id != ref.watch(currentLedgerIdProvider)) {
    return const AsyncLoading();
  }
  final scope = ruleScope(api, user, ledger.syncId ?? ledger.id.toString());
  final cache = recurringCacheUpdates.listen((event) {
    if (event.scope == scope) ref.invalidateSelf();
  });
  ref.onDispose(cache.cancel);
  final prefs = ref.watch(_preferencesProvider).asData?.value;
  if (prefs == null) return const AsyncLoading();
  try {
    final book = readCachedRuleBook(prefs, api, ledger, scope);
    if (book == null) return const AsyncLoading();
    final count = book.rules
        .where((r) => r.status == 'active' || r.status == 'executing')
        .length;
    // Old cached snapshots may predate the scheduler flag.
    return AsyncData(
        (count: count, paused: book.snapshot['scheduler_enabled'] == false));
  } on TypeError catch (error, stack) {
    // An older or incomplete cache may contain an unreadable rule.
    return AsyncError(error, stack);
  }
}
