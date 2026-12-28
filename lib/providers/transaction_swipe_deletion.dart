import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/repositories/local/local_repository.dart';
import '../services/billing/post_processor.dart';
import '../services/system/logger_service.dart';
import 'budget_providers.dart';
import 'database_providers.dart';
import 'statistics_providers.dart';

const transactionUndoDuration = Duration(seconds: 5);

enum TransactionSwipeDeletionPhase { undoable, committing }

final transactionSwipeDeletionProvider = NotifierProvider<
    TransactionSwipeDeletion, Map<int, TransactionSwipeDeletionPhase>>(
  TransactionSwipeDeletion.new,
);

/// Keep the complete record until the undo window ends. This preserves the ID,
/// tags, attachments and sync identity, and works after the row is unmounted.
class TransactionSwipeDeletion
    extends Notifier<Map<int, TransactionSwipeDeletionPhase>> {
  final _timers = <int, Timer>{};
  bool _disposed = false;

  @override
  Map<int, TransactionSwipeDeletionPhase> build() {
    ref.onDispose(() {
      _disposed = true;
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    });
    return const {};
  }

  void schedule(Transaction transaction, {required void Function() onFailure}) {
    final id = transaction.id;
    if (state.containsKey(id)) return;
    state = {...state, id: TransactionSwipeDeletionPhase.undoable};
    _timers[id] = Timer(transactionUndoDuration, () {
      _timers.remove(id);
      unawaited(_commit(transaction, onFailure));
    });
  }

  void undo(int id) {
    if (state[id] != TransactionSwipeDeletionPhase.undoable) return;
    _timers.remove(id)?.cancel();
    _remove(id);
  }

  void _remove(int id) => state = {...state}..remove(id);

  Future<void> _commit(Transaction expected, void Function() onFailure) async {
    final id = expected.id;
    final ledgerId = expected.ledgerId;
    state = {...state, id: TransactionSwipeDeletionPhase.committing};
    try {
      final repo = ref.read(repositoryProvider);
      Future<void> deleteMatchingTransaction() async {
        final current = await repo.getTransactionById(id);
        if (current == null) return;
        if (current.ledgerId != ledgerId || current.syncId != expected.syncId) {
          throw StateError('Transaction scope changed');
        }
        await repo.deleteTransaction(id);
      }

      if (repo is LocalRepository) {
        await repo.db.transaction(deleteMatchingTransaction);
      } else {
        await deleteMatchingTransaction();
      }
      if (_disposed) return;
      ref.invalidate(countsForLedgerProvider(ledgerId));
      ref.read(budgetRefreshProvider.notifier).state++;
      unawaited(PostProcessor.runR(ref,
          ledgerId: ledgerId, tags: true, attachments: true));
    } catch (error, stack) {
      logger.error('TransactionSwipeDeletion', '滑动删除账目失败', error, stack);
      if (!_disposed) onFailure();
    } finally {
      if (!_disposed) _remove(id);
    }
  }
}
