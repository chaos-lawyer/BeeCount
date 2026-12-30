import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/db.dart';
import '../../providers.dart';

import 'recurring_handoff.dart';
import 'recurring_rule_cache.dart';
export 'recurring_handoff.dart';

final cloudRecurringModeProvider = FutureProvider<bool>((ref) async {
  final config = await ref.watch(activeCloudConfigProvider.future);
  if (config.type != CloudBackendType.beecountCloud) return false;
  // A version response updates the locally stored capability and recomputes
  // the route. Opening the route itself only reads local configuration.
  ref.watch(
      beecountCloudServerInfoProvider.select((state) => state.valueOrNull));
  return ref
      .watch(cloudServiceStoreProvider)
      .usesCloudRecurringRules(allowNetworkProbe: false);
});

final _recurringAuthUserIdProvider = StreamProvider.autoDispose
    .family<String?, BeeCountCloudAuthService>((ref, auth) async* {
  yield* auth.authStateChanges.map((user) => user?.id).distinct();
});

// A welcome row starts without a cloud identity. Follow SQLite until the
// identity is assigned, without ever using a local row number as a remote ID.
final _ruleLedger = Provider.family<Future<Ledger?>, int>((ref, id) =>
    ref.watch(ledgersStreamProvider.selectAsync(
        (rows) => rows.where((row) => row.id == id).firstOrNull)));

final cachedCloudRuleBookProvider =
    FutureProvider.family<CloudRuleBook?, int>((ref, id) async {
  final api = await ref.watch(beecountCloudProviderInstance.future);
  if (api == null) return null;
  final auth = api.auth;
  if (auth is! BeeCountCloudAuthService) return null;
  ref.watch(_recurringAuthUserIdProvider(auth));
  final userId = auth.currentUserId;
  if (userId == null) return null;
  final ledger = await ref.watch(_ruleLedger(id));
  if (ledger == null || (ledger.syncId ?? '').isEmpty) return null;
  final prefs = await SharedPreferences.getInstance();
  if (auth.currentUserId != userId) return null;
  final scope = ruleScope(api, userId, ledger.syncId!);
  return readCachedRuleBook(prefs, api, ledger, scope);
});

final cloudRuleBookProvider =
    FutureProvider.family<CloudRuleBook, int>((ref, id) async {
  final api = await ref.watch(beecountCloudProviderInstance.future);
  if (api == null) throw StateError('BeeCount Cloud');
  final auth = api.auth;
  if (auth is BeeCountCloudAuthService) {
    ref.watch(_recurringAuthUserIdProvider(auth));
  }
  final repo = ref.watch(repositoryProvider);
  final ledger = await ref.watch(_ruleLedger(id));
  final userId =
      (auth is BeeCountCloudAuthService ? auth.currentUserId : null) ??
          (await auth.currentUser)?.id;
  if (ledger == null || userId == null) {
    throw CloudNotAuthenticatedException('BeeCount Cloud');
  }
  if ((ledger.syncId ?? '').isEmpty) {
    return CloudRuleBook(api, ledger, ruleScope(api, userId, ''), const {
      'items': [],
      'accounts': [],
      'categories': [],
      'time_zone': '',
      'can_create': false,
    }, true);
  }
  return refreshRecurringRuleBook(
      api: api, ledger: ledger, repo: repo, userId: userId);
});

final pendingRecurringProvider = StreamProvider.autoDispose
    .family<List<RecurringTransaction>, int>((ref, ledgerId) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.recurringTransactions)
        ..where((r) => r.ledgerId.equals(ledgerId) & r.cloudRuleId.isNull()))
      .watch();
});
