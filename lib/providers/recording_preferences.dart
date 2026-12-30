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

final confirmRecordingExitProvider =
    AsyncNotifierProvider<RecordingSwitch, bool>(
        () => RecordingSwitch('confirmRecordingExit'));

final preferCategoryAccountProvider =
    AsyncNotifierProvider<RecordingSwitch, bool>(
        () => RecordingSwitch('preferCategoryAccount'));

/// Local recording preferences. Keep the safer default until disk is ready.
class RecordingSwitch extends AsyncNotifier<bool> {
  RecordingSwitch(this._key);
  final String _key;

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? true;

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    if (await prefs.setBool(_key, enabled)) {
      state = AsyncData(enabled);
    } else {
      await prefs.reload();
      throw StateError('Recording preference was not saved');
    }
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

/// A local display preference. Values are whole percentages in five-point steps.
final recordingKeypadHeightProvider =
    AsyncNotifierProvider<RecordingKeypadHeight, int>(
        RecordingKeypadHeight.new);

final recordingKeypadScaleProvider = Provider<double>((ref) =>
    (ref.watch(recordingKeypadHeightProvider).valueOrNull ??
        RecordingKeypadHeight.defaultPercent) / 100);

class RecordingKeypadHeight extends AsyncNotifier<int> {
  static const preferenceKey = 'recordingKeypadHeightPercent';
  static const minPercent = 85;
  static const maxPercent = 135;
  static const defaultPercent = 100;
  static const step = 5;
  static const divisions = (maxPercent - minPercent) ~/ step;

  static bool _valid(int value) =>
      value >= minPercent &&
      value <= maxPercent &&
      (value - minPercent) % step == 0;

  Future<void> _pendingWrite = Future<void>.value();

  @override
  Future<int> build() async {
    final saved = (await SharedPreferences.getInstance()).get(preferenceKey);
    return saved is int && _valid(saved) ? saved : defaultPercent;
  }

  Future<void> setPercent(int value) {
    if (!_valid(value)) throw ArgumentError.value(value, 'value');
    final write = _pendingWrite.then((_) async {
      final preferences = await SharedPreferences.getInstance();
      try {
        if (!await preferences.setInt(preferenceKey, value)) {
          throw StateError('Could not save recording keypad height');
        }
      } catch (_) {
        // SharedPreferences updates its in-memory cache before the disk write.
        await preferences.reload();
        rethrow;
      }
      state = AsyncData(value);
    });
    _pendingWrite =
        write.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return write;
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

final recordingFinancialDetailsAvailableProvider =
    _localOrCapability('recording_financial_details_v1');
final transferRepaymentAvailableProvider =
    _localOrCapability('transfer_repayment_v1');
final reimbursementBatchesAvailableProvider =
    _localOrCapability('reimbursement_batches_v1');

FutureProvider<bool> _localOrCapability(String capability) =>
    FutureProvider<bool>((ref) async {
      final config = await ref.watch(activeCloudConfigProvider.future);
      if (config.type == CloudBackendType.local) return true;
      if (config.type != CloudBackendType.beecountCloud) return false;
      final cloud = await ref.watch(beecountCloudProviderInstance.future);
      if (cloud == null) return false;
      final info = ref.watch(beecountCloudServerInfoProvider).valueOrNull;
      if (info != null) return info.capabilities.contains(capability);
      return (await loadPersistedCloudCapabilities(cloud)).contains(capability);
    });
