import 'package:shared_preferences/shared_preferences.dart';

import 'logger_service.dart';

/// 旧版更新与社区模块已移除。只清理可丢弃的缓存，不读取凭证或按缓存路径删除文件。
Future<void> clearLegacyUpstreamCache(SharedPreferences prefs) async {
  const keys = [
    'app_update_available_v1',
    'app_update_last_check_ms_v1',
    'app_update_snoozed_v1',
    'cached_apk_path',
    'cached_apk_version',
    'cached_apk_timestamp',
    'github_mirror_selected',
    'github_star_count',
    'github_star_count_time',
    'github_community_profile_v1',
    'github_community_supporters_json_v1',
    'voxpop_cached_polls_v1',
    'voxpop_last_fetch_ms_v1',
    'voxpop_dismissed_ids_v1',
    'voxpop_voted_ids_v1',
    'voxpop_banner_cooldown_ms_v1',
  ];
  for (final key in keys) {
    if (!prefs.containsKey(key)) continue;
    try {
      await prefs.remove(key);
    } catch (_) {
      logger.warning('Startup', '清理旧版提示缓存失败，下次启动重试');
    }
  }
}
