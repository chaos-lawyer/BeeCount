import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Device-only preference. The ledger's brand and income colors are independent.
final followAndroidPaletteProvider =
    AsyncNotifierProvider<FollowAndroidPalette, bool>(FollowAndroidPalette.new);

class FollowAndroidPalette extends AsyncNotifier<bool> {
  static const _key = 'followAndroidPalette';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  Future<void> setEnabled(bool value) async {
    state = AsyncData(value);
    await (await SharedPreferences.getInstance()).setBool(_key, value);
  }
}

/// A missing palette (older Android, unsupported host) keeps the default scheme.
/// Re-read it after returning from wallpaper or system color settings.
final androidPaletteSeedProvider =
    FutureProvider.autoDispose<Color?>((ref) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  try {
    final seed = await const MethodChannel('com.beecount.system_palette')
        .invokeMethod<int>('accent');
    return seed == null ? null : Color(seed);
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
});
