import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../cloud/recurring/cloud_recurring_rules.dart';
import '../../../../cloud/recurring/recurring_rule_cache.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../services/billing/post_processor.dart';
import '../../../../services/data/recurring_occurrence.dart';
import '../../../../services/data/recurring_transaction_service.dart';
import '../../../../services/system/recurring_alerts.dart';
import '../../../transaction/recurring/recurring_inbox.dart';
import '../../../transaction/recurring_transaction_page.dart';

/// Keep Home local-first. Sync also warms the rule caches for other ledgers,
/// so their alarms can be reconciled without starting extra network requests.
class RecurringMonitor extends ConsumerStatefulWidget {
  const RecurringMonitor({super.key, required this.ledgerId});
  final int ledgerId;

  @override
  ConsumerState<RecurringMonitor> createState() => _RecurringMonitorState();
}

class _RecurringMonitorState extends ConsumerState<RecurringMonitor>
    with WidgetsBindingObserver {
  late final Timer _timer;
  Timer? _debounce;
  late final StreamSubscription<RecurringCacheEvent> _cache;
  DateTime _day = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          (ModalRoute.of(context)?.isCurrent == true ||
              DateUtils.dateOnly(DateTime.now()).isAfter(_day))) {
        _refresh();
      }
    });
    _cache = recurringCacheUpdates.listen((event) {
      if (!mounted) return;
      final id = widget.ledgerId;
      if (ref.read(cloudRecurringModeProvider).asData?.value != true) return;
      final book = ref.read(cloudRuleBookProvider(id));
      if (event.fromSync &&
          !book.isLoading &&
          book.valueOrNull?.scope == event.scope) {
        ref.invalidate(cachedCloudRuleBookProvider(id));
        ref.invalidate(cloudRuleBookProvider(id));
      } else {
        _schedule();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _debounce?.cancel();
    _cache.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _refresh() {
    final now = DateUtils.dateOnly(DateTime.now());
    final cloud = ref.read(cloudRecurringModeProvider).asData?.value;
    if (cloud == true) {
      final provider = cloudRuleBookProvider(widget.ledgerId);
      if (!ref.read(provider).isLoading) ref.invalidate(provider);
    } else if (cloud == false && now.isAfter(_day)) {
      // The app may have stayed in the foreground over midnight.
      unawaited(_scan());
    }
    _day = now;
    ref.read(_minuteProvider.notifier).state++;
  }

  Future<void> _scan() async {
    final ids =
        await RecurringTransactionService.generatePendingTransactionsStatic(
            repository: ref.read(repositoryProvider));
    for (final id in ids) {
      if (!mounted) return;
      await PostProcessor.run(ref, ledgerId: id);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _schedule() {
    if (!Platform.isAndroid) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _scheduleAlerts);
  }

  Future<void> _scheduleAlerts() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final cloud = ref.read(cloudRecurringModeProvider).asData?.value;
    if (cloud == null) return;
    final items = <RecurringOccurrence>[];
    if (!cloud) {
      final records = ref.read(allRecurringTransactionsProvider).asData?.value;
      if (records == null) return;
      items.addAll(RecurringOccurrence.forLocal(records, DateTime.now()));
    } else {
      final ledgers = ref.read(ledgersStreamProvider).asData?.value;
      if (ledgers == null) return;
      final state = ref.read(beecountCloudProviderInstance);
      if (state.isLoading || state.hasError) return;
      final api = state.asData?.value;
      final auth = api?.auth;
      final user = auth is BeeCountCloudAuthService ? auth.currentUserId : null;
      if (api != null && user != null) {
        for (final ledger in ledgers) {
          final scope =
              ruleScope(api, user, ledger.syncId ?? ledger.id.toString());
          final book = readCachedRuleBook(prefs, api, ledger, scope);
          if (book != null) items.addAll(RecurringOccurrence.forCloud(book));
        }
      }
    }
    await RecurringAlerts.reconcile(items, AppLocalizations.of(context));
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(cloudRecurringModeProvider).asData?.value;
    if (cloud == true) {
      ref.listen(ledgersStreamProvider, (_, __) => _schedule());
      ref.listen(
          cloudRuleBookProvider(widget.ledgerId), (_, __) => _schedule());
    } else if (cloud == false) {
      ref.listen(allRecurringTransactionsProvider, (_, __) => _schedule());
    }
    _schedule();
    return const SizedBox.shrink();
  }
}

final _minuteProvider = StateProvider<int>((ref) => 0);

class HomeRecurring extends ConsumerWidget {
  const HomeRecurring({super.key, required this.ledgerId});
  final int ledgerId;
  void _open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const RecurringTransactionPage()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_minuteProvider);
    final cloud = ref.watch(cloudRecurringModeProvider).asData?.value;
    if (cloud == null) return const SizedBox.shrink();
    if (!cloud) {
      final rules = ref.watch(allRecurringTransactionsProvider).asData?.value;
      return RecurringInbox.home(
          homeLedger: ledgerId,
          onOpen: () => _open(context),
          rules: rules ?? const []);
    }
    final live = ref.watch(cloudRuleBookProvider(ledgerId));
    final saved = ref.watch(cachedCloudRuleBookProvider(ledgerId));
    final book = live.asData?.value ??
        (live.isLoading && !live.hasError ? saved.asData?.value : null);
    if (book == null) return const SizedBox.shrink();
    return RecurringInbox.home(
        homeLedger: ledgerId, onOpen: () => _open(context), book: book);
  }
}
