import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sync_providers.dart';

final hideRecordingTagsProvider =
    AsyncNotifierProvider<HideRecordingTags, bool>(HideRecordingTags.new);

class HideRecordingTags extends AsyncNotifier<bool> {
  static const _key = 'hideRecordingTags';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  Future<void> setHidden(bool value) async {
    state = AsyncData(value);
    await (await SharedPreferences.getInstance()).setBool(_key, value);
  }
}

/// Local entry preference only. Ledger currencies and saved transactions are unchanged.
final recordingMultiCurrencyEnabledProvider =
    AsyncNotifierProvider<RecordingMultiCurrencyEnabled, bool>(
        RecordingMultiCurrencyEnabled.new);

class RecordingMultiCurrencyEnabled extends AsyncNotifier<bool> {
  static const _key = 'recordingMultiCurrencyEnabled';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  Future<void> setEnabled(bool value) async {
    state = AsyncData(value);
    await (await SharedPreferences.getInstance()).setBool(_key, value);
  }
}

final openRecordingOnLaunchProvider =
    AsyncNotifierProvider<OpenRecordingOnLaunch, bool>(
        OpenRecordingOnLaunch.new);

class OpenRecordingOnLaunch extends AsyncNotifier<bool> {
  static const _key = 'openRecordingOnLaunch';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  Future<void> setEnabled(bool value) async {
    state = AsyncData(value);
    await (await SharedPreferences.getInstance()).setBool(_key, value);
  }
}

final recordingFinancialDetailsAvailableProvider = FutureProvider<bool>((ref) async {
  const capability = 'recording_financial_details_v1';
  final config = await ref.watch(activeCloudConfigProvider.future);
  if (config.type == CloudBackendType.local) return true;
  if (config.type != CloudBackendType.beecountCloud) return false;
  final cloud = await ref.watch(beecountCloudProviderInstance.future);
  if (cloud == null) return false;
  final info = ref.watch(beecountCloudServerInfoProvider).valueOrNull;
  if (info != null) return info.capabilities.contains(capability);
  return (await loadPersistedCloudCapabilities(cloud)).contains(capability);
});
