import 'package:flutter/material.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../cloud/recurring/cloud_recurring_rules.dart';
import '../../providers.dart';
import 'recurring/bindings/recurring_bill_controls.dart';
import 'recurring/cloud_recurring_page.dart';

class RecurringTransactionPage extends ConsumerWidget {
  const RecurringTransactionPage({super.key, this.initialLedgerId});
  final int? initialLedgerId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeConfig = ref.watch(activeCloudConfigProvider).valueOrNull;
    final modeAsync = ref.watch(cloudRecurringModeProvider);
    final resolved =
        CloudServiceStore.cachedUsesCloudRecurringRulesSync(activeConfig) ??
            modeAsync.asData?.value;
    if (resolved != null) {
      return resolved
          ? CloudRecurringPage(initialLedgerId: initialLedgerId)
          : const RecurringBillsControls();
    }
    return modeAsync.when(
      skipLoadingOnReload: true,
      data: (cloud) => cloud
          ? CloudRecurringPage(initialLedgerId: initialLedgerId)
          : const RecurringBillsControls(),
      error: (error, _) => Scaffold(
          appBar: AppBar(), body: Center(child: Text(error.toString()))),
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}
