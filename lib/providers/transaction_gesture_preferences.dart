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

typedef HorizontalSwipeDistances = ({double short, double long});

/// A null horizontal pair keeps the original adaptive, per-row distances.
class SwipeDistances {
  const SwipeDistances({this.horizontal, this.vertical = 24});
  final HorizontalSwipeDistances? horizontal;
  final double vertical;

  static const minShort = 32.0, maxShort = 80.0;
  static const minLong = 88.0, maxLong = 220.0, gap = 32.0;
  static const minVertical = 20.0, maxVertical = 72.0;

  bool get automatic => horizontal == null && vertical == 24;

  bool get valid {
    final pair = horizontal;
    return vertical >= minVertical &&
        vertical <= maxVertical &&
        (pair == null ||
            (pair.short >= minShort &&
                pair.short <= maxShort &&
                pair.long >= minLong &&
                pair.long <= maxLong &&
                pair.long - pair.short >= gap));
  }
}

final swipeDistancesProvider =
    AsyncNotifierProvider<SwipeDistancePreferences, SwipeDistances>(
        SwipeDistancePreferences.new);

final verticalSwipeDistanceProvider = Provider<double>((ref) =>
    ref.watch(swipeDistancesProvider).valueOrNull?.vertical ??
    const SwipeDistances().vertical);

class SwipeDistancePreferences extends AsyncNotifier<SwipeDistances> {
  static const _key = 'transactionGesture.distances';

  @override
  Future<SwipeDistances> build() async {
    final stored = (await SharedPreferences.getInstance()).get(_key);
    if (stored is! List || stored.any((v) => v is! String)) {
      return const SwipeDistances();
    }
    final values = stored.cast<String>().map(double.tryParse).toList();
    final distances = switch (values) {
      [final double vertical] => SwipeDistances(vertical: vertical),
      [final double vertical, final double short, final double long] =>
        SwipeDistances(
            vertical: vertical, horizontal: (short: short, long: long)),
      _ => const SwipeDistances(),
    };
    return distances.valid ? distances : const SwipeDistances();
  }

  Future<void> save(SwipeDistances distances) async {
    if (!distances.valid) throw ArgumentError.value(distances, 'distances');
    await future;
    final prefs = await SharedPreferences.getInstance();
    final pair = distances.horizontal;
    // Write both horizontal thresholds together. A partial update could
    // otherwise silently turn a short swipe into a destructive long swipe.
    final saved = distances.automatic
        ? await prefs.remove(_key)
        : await prefs.setStringList(_key, [
            distances.vertical.toString(),
            if (pair != null) ...[pair.short.toString(), pair.long.toString()],
          ]);
    if (!saved) throw StateError('Unable to save swipe distances');
    state = AsyncData(distances);
  }
}
