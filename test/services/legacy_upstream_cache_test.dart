import 'package:beecount/services/system/legacy_upstream_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('升级和再次启动只移除旧提示缓存，保留本地偏好、凭证与同步状态', () async {
    const retained = {
      'welcome_shown': true,
      'app_mode': 'local',
      'cloud_version_dismissed_pairs_v1': ['4.0.0|1.9.0|upgradeCloudRequired'],
      'github_community_pat_v1': 'synthetic',
      'app_update_custom': true,
    };
    SharedPreferences.setMockInitialValues({
      ...retained,
      'app_update_available_v1': '{bad json',
      'app_update_last_check_ms_v1': 123,
      'app_update_snoozed_v1': '{}',
      'cached_apk_path': 'synthetic-path',
      'cached_apk_version': '9.9.9',
      'cached_apk_timestamp': 456,
      'github_mirror_selected': 'direct',
      'voxpop_cached_polls_v1': '[]',
      'github_community_profile_v1': '{}',
    });
    final prefs = await SharedPreferences.getInstance();
    for (var i = 0; i < 2; i++) {
      await clearLegacyUpstreamCache(prefs);
      await prefs.reload();
      expect(
          {for (final key in prefs.getKeys()) key: prefs.get(key)}, retained);
    }
  });
}
