import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final insightsDefaultScopeProvider =
    AsyncNotifierProvider<InsightsDefaultScope, String>(
        InsightsDefaultScope.new);

/// The preferred starting view is independent of in-session period changes.
class InsightsDefaultScope extends AsyncNotifier<String> {
  static const _key = 'insights.defaultScope';

  @override
  Future<String> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.get(_key) == 'year' ? 'year' : 'month';
  }

  Future<void> setScope(String scope) async {
    if (scope != 'month' && scope != 'year') {
      throw ArgumentError.value(scope, 'scope');
    }
    if (await future == scope) return;
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, scope)) {
      throw StateError('Unable to save the default Insights view');
    }
    state = AsyncData(scope);
  }
}
