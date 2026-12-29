import 'package:beecount/providers/android_palette_provider.dart';
import 'package:beecount/styles/android_theme_polish.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('使用系统配色需要主动开启，重启后保留设置', () async {
    SharedPreferences.setMockInitialValues({});
    final first = ProviderContainer();
    addTearDown(first.dispose);
    expect(await first.read(followAndroidPaletteProvider.future), false);
    await first.read(followAndroidPaletteProvider.notifier).setEnabled(true);
    final second = ProviderContainer();
    addTearDown(second.dispose);
    expect(await second.read(followAndroidPaletteProvider.future), true);
  });

  test('旧系统缺少配色时回退，支持安卓有符号 ARGB', () async {
    const channel = MethodChannel('com.beecount.system_palette');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final host = ProviderContainer();
    addTearDown(host.dispose);
    expect(await host.read(androidPaletteSeedProvider.future), isNull);
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'accent');
      return 0xff3a7864.toSigned(32);
    });
    host.invalidate(androidPaletteSeedProvider);
    expect(await host.read(androidPaletteSeedProvider.future),
        const Color(0xff3a7864));
  });

  for (final mode in Brightness.values) {
    test('系统配色只调整中性色和选中状态 $mode', () {
      final original =
          ThemeData(platform: TargetPlatform.android, brightness: mode);
      final plain = applyAndroidMaterialPolish(original);
      final system = applyAndroidMaterialPolish(original,
          systemSeed: const Color(0xff2559a2));
      expect(BeeCardTheme.ofTheme(system).canvas,
          isNot(BeeCardTheme.ofTheme(plain).canvas));
      expect(system.colorScheme.primaryContainer,
          isNot(plain.colorScheme.primaryContainer));
      expect(system.colorScheme.primary, plain.colorScheme.primary);
      expect(system.colorScheme.error, plain.colorScheme.error);
      expect(system.colorScheme.secondary, plain.colorScheme.secondary);
    });
  }
}
