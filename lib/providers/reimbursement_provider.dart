import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/local/local_repository.dart';
import '../models/reimbursement_activity.dart';
import 'database_providers.dart';

final refundTotalsProvider =
    StreamProvider.autoDispose.family<Map<String, int>, int>((ref, ledgerId) {
  final repository = ref.watch(repositoryProvider);
  return repository is LocalRepository
      ? repository.watchRefundTotals(ledgerId)
      : Stream.value(const {});
});

final reimbursementActivityProvider = StreamProvider.autoDispose
    .family<ReimbursementActivity, int>((ref, ledgerId) {
  final repository = ref.watch(repositoryProvider);
  if (repository is! LocalRepository) {
    return Stream.value(ReimbursementActivity([]));
  }
  return repository.watchReimbursementTransactions(ledgerId).map(
        ReimbursementActivity.new,
      );
});
