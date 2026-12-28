import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TransactionGesture {
  tap,
  shortSwipeLeft,
  swipeLeft, // Existing preference key for a long left swipe.
  shortSwipeRight,
  swipeRight, // Existing preference key for a long right swipe.
}

enum TransactionGestureAction {
  pageDefault,
  none,
  details,
  edit,
  copy,
  refund,
  delete
}

final transactionGesturePreferencesProvider = AsyncNotifierProvider<
    TransactionGesturePreferences,
    Map<TransactionGesture, TransactionGestureAction>>(
  TransactionGesturePreferences.new,
);

class TransactionGesturePreferences
    extends AsyncNotifier<Map<TransactionGesture, TransactionGestureAction>> {
  String _key(TransactionGesture gesture) =>
      'transactionGesture.${gesture.name}';

  @override
  Future<Map<TransactionGesture, TransactionGestureAction>> build() async {
    final preferences = await SharedPreferences.getInstance();
    return {
      for (final gesture in TransactionGesture.values)
        gesture: TransactionGestureAction.values.firstWhere(
          (action) =>
              action.name == preferences.getString(_key(gesture)) &&
              (gesture != TransactionGesture.tap ||
                  action != TransactionGestureAction.delete),
          orElse: () => TransactionGestureAction.pageDefault,
        ),
    };
  }

  Future<void> setAction(
      TransactionGesture gesture, TransactionGestureAction action) async {
    if (gesture == TransactionGesture.tap &&
        action == TransactionGestureAction.delete) {
      throw ArgumentError.value(action, 'action');
    }
    await future;
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setString(_key(gesture), action.name)) {
      throw StateError('Unable to save transaction gestures');
    }
    state = AsyncData({...state.requireValue, gesture: action});
  }
}

final compactJournalProvider =
    AsyncNotifierProvider<CompactJournal, bool>(CompactJournal.new);

class CompactJournal extends AsyncNotifier<bool> {
  static const _key = 'journal.compact';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  Future<void> updateDensity(bool compact) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_key, compact)) {
      throw StateError('Unable to save journal density');
    }
    state = AsyncData(compact);
  }
}
