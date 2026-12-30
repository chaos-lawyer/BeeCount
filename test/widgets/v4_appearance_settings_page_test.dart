import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/models/note_history.dart';
import 'package:beecount/pages/settings/appearance/skin_editor.dart';
import 'package:beecount/pages/settings/appearance_settings_page.dart';
import 'package:beecount/pages/settings/language_settings_page.dart';
import 'package:beecount/pages/settings/font_settings_page.dart';
import 'package:beecount/pages/settings/personalize_page.dart';
import 'package:beecount/pages/settings/header_skin_page.dart';
import 'package:beecount/pages/settings/widget_management_page.dart';
import 'package:beecount/pages/settings/app_lock_settings_page.dart';
import 'package:beecount/pages/currency/exchange_rate_page.dart';
import 'package:beecount/dev/component_gallery/bindings/note_history_preview.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/recording_preferences.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart'
    show RecordingKeypad;
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late BeeDatabase db;
  late ProviderContainer container;
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues(
        {'auto_sync': false, 'baseCurrency': 'CNY'});
    prefs = await SharedPreferences.getInstance();
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'外观验收','CNY')");
    container = ProviderContainer(overrides: [
      headerSkinsEnabledProvider.overrideWith((_) => true),
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(LocalRepository(db))
    ]);
    for (final init in [
      themeModeInitProvider,
      compactAmountInitProvider,
      showTransactionTimeInitProvider,
      noteDisplayModeInitProvider,
      noteHistoryPreferencesInitProvider,
      incomeExpenseColorSchemeInitProvider,
      skinAnimationInitProvider
    ]) {
      await container.read(init.future);
    }
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  Future<void> mount(WidgetTester t,
      {bool compact = false,
      Widget? child,
      Locale? locale,
      PreferenceSection section = PreferenceSection.recording}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = compact ? const Size(320, 568) : const Size(398, 844);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: Consumer(
            builder: (context, ref, _) => MaterialApp(
                theme: beeTheme(),
                darkTheme: beeTheme(brightness: Brightness.dark),
                themeMode: ref.watch(themeModeProvider),
                locale: locale ?? Locale(compact ? 'en' : 'zh'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (c, child) => MediaQuery(
                    data: MediaQuery.of(c).copyWith(
                        textScaler: TextScaler.linear(compact ? 1.4 : 1)),
                    child: child!),
                home: child ?? AppearanceSettingsPage(section: section)))));
    await t.pumpAndSettle();
  }

  AppLocalizations l(WidgetTester t) =>
      AppLocalizations.of(t.element(find.byType(AppearanceSettingsPage)));
  Future<void> reveal(WidgetTester t, String label) async {
    final scroll = t.widget<ListView>(find.byType(ListView).first).controller!;
    scroll.jumpTo(0);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text(label), 160,
        scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text(label));
    await t.pumpAndSettle();
  }

  Future<void> choose(WidgetTester t, String entry, String option) async {
    await reveal(t, entry);
    await t.tap(find.text(entry));
    await t.pumpAndSettle();
    expect(find.byType(BeeDialog), findsOneWidget);
    await t.tap(find.descendant(
        of: find.byType(BeeDialog), matching: find.text(option)));
    await t.pumpAndSettle();
    expect(find.byType(BeeDialog), findsNothing);
  }

  testWidgets('Android 记账设置页的退出确认和同分类账户开关默认开启、分别保存并可恢复', (t) async {
    await mount(t);
    final s = l(t);
    await reveal(t, s.recordingToolbarTitle);
    expect(find.widgetWithText(BeeMenuRow, s.recordingToolbarTitle),
        findsOneWidget);
    expect(find.text(s.recordingHideTags), findsNothing);
    for (final (title, hint, setting, key, other) in [
      (
        s.recordingConfirmExit,
        s.recordingConfirmExitHint,
        confirmRecordingExitProvider,
        'confirmRecordingExit',
        preferCategoryAccountProvider,
      ),
      (
        s.recordingUseRecentAccount,
        s.recordingUseRecentAccountHint,
        preferCategoryAccountProvider,
        'preferCategoryAccount',
        confirmRecordingExitProvider,
      ),
    ]) {
      await reveal(t, title);
      final row = find.widgetWithText(BeeToggleRow, title);
      expect(
          find.descendant(of: row, matching: find.text(hint)), findsOneWidget);
      expect(t.widget<BeeToggleRow>(row).value, isTrue);
      expect(prefs.containsKey(key), isFalse);
      for (final enabled in [false, true]) {
        await t.tap(find.text(title));
        await t.pumpAndSettle();
        expect(t.widget<BeeToggleRow>(row).value, enabled);
        expect(container.read(setting).requireValue, enabled);
        expect(container.read(other).requireValue, isTrue);
        expect(prefs.getBool(key), enabled);
        container.invalidate(setting);
        await t.pumpAndSettle();
        expect(t.widget<BeeToggleRow>(row).value, enabled);
      }
    }
    expect(t.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Android 多币种记账默认关闭，开关即时生效并从本机恢复', (t) async {
    await mount(t, section: PreferenceSection.currency);
    final s = l(t);
    final setting = recordingMultiCurrencyEnabledProvider;
    await reveal(t, s.recordingMultiCurrency);
    final row = find.widgetWithText(BeeToggleRow, s.recordingMultiCurrency);
    expect(find.text(s.recordingMultiCurrencyDesc), findsOneWidget);
    expect(t.widget<BeeToggleRow>(row).value, isFalse);
    for (final enabled in [true, false]) {
      await t.tap(find.text(s.recordingMultiCurrency));
      await t.pumpAndSettle();
      expect(container.read(setting).requireValue, enabled);
      expect(prefs.getBool('recordingMultiCurrencyEnabled'), enabled);
      container.invalidate(setting);
      await t.pumpAndSettle();
      expect(t.widget<BeeToggleRow>(row).value, enabled);
    }
    expect(prefs.getString('baseCurrency'), 'CNY');
    expect(t.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  test('记账键盘高度忽略异常旧值，只接受五点档位且按确认顺序持久化', () async {
    final setting = recordingKeypadHeightProvider;
    const key = RecordingKeypadHeight.preferenceKey;
    expect(await container.read(setting.future), 100);
    for (final value in [80, 91, 140]) {
      await prefs.setInt(key, value);
      container.invalidate(setting);
      expect(await container.read(setting.future), 100);
      expect(() => container.read(setting.notifier).setPercent(value),
          throwsArgumentError);
    }
    await prefs.setString(key, '120');
    container.invalidate(setting);
    expect(await container.read(setting.future), 100);
    final notifier = container.read(setting.notifier);
    await Future.wait([notifier.setPercent(85), notifier.setPercent(115)]);
    expect(prefs.getInt(key), 115);
    expect(container.read(setting).requireValue, 115);
    final reopened = ProviderContainer();
    addTearDown(reopened.dispose);
    expect(await reopened.read(setting.future), 115);
  });

  for (final compact in [false, true]) {
    testWidgets(
        'Android 记账键盘高度预览、恢复默认仅确认后保存 ${compact ? '320深色英文140%' : '398中文'}',
        (t) async {
      if (compact) {
        container.read(themeModeProvider.notifier).state = ThemeMode.dark;
      }
      await mount(t, compact: compact);
      final s = l(t);
      final setting = recordingKeypadHeightProvider;
      const key = RecordingKeypadHeight.preferenceKey;
      final row = find.byKey(const ValueKey('recording-keypad-height'));
      final slider =
          find.byKey(const ValueKey('recording-keypad-height-slider'));
      final preview =
          find.byKey(const ValueKey('recording-keypad-height-preview'));
      Future<void> press(Finder button) async {
        await t.tap(button);
        await t.pumpAndSettle();
      }

      Finder action(String name) =>
          find.byKey(ValueKey('recording-keypad-height-$name'));
      double scale() => t.widget<RecordingKeypad>(preview).heightScale;
      await reveal(t, s.recordingKeypadHeight);
      expect(find.descendant(of: row, matching: find.text('100%')),
          findsOneWidget);
      await press(row);
      final control = t.widget<Slider>(slider);
      expect(control.min, 85);
      expect(control.max, 135);
      expect(control.divisions, 10);
      expect(control.value, 100);
      expect(scale(), 1);
      expect(t.widget<RecordingKeypad>(preview).compact, compact);
      final baseline = t.getSize(preview).height;
      final anchor = t.getCenter(slider);
      await t.drag(slider, const Offset(400, 0));
      await t.pumpAndSettle();
      expect(scale(), 1.35);
      expect(t.getSize(preview).height, greaterThan(baseline));
      expect(t.getCenter(slider).dy, closeTo(anchor.dy, .1));
      expect(find.byKey(const ValueKey('keypad-preview-key-1')).hitTestable(),
          findsNothing);
      expect(
          find
              .descendant(of: preview, matching: find.text(s.commonSave))
              .hitTestable(),
          findsNothing);
      expect(container.read(setting).requireValue, 100);
      expect(prefs.containsKey(key), isFalse);
      await press(action('cancel'));
      expect(prefs.containsKey(key), isFalse);
      await press(row);
      expect(scale(), 1);
      await t.drag(slider, const Offset(-400, 0));
      await t.pumpAndSettle();
      expect(scale(), .85);
      expect(t.getSize(preview).height, lessThan(baseline));
      await press(action('confirm'));
      expect(prefs.getInt(key), 85);
      container.invalidate(setting);
      await t.pumpAndSettle();
      expect(
          find.descendant(of: row, matching: find.text('85%')), findsOneWidget);
      await press(row);
      await press(action('reset'));
      expect(scale(), 1);
      expect(prefs.getInt(key), 85);
      await press(find.byType(CloseButton));
      expect(container.read(setting).requireValue, 85);
      await press(row);
      expect(scale(), .85);
      await press(action('reset'));
      await press(action('confirm'));
      expect(container.read(setting).requireValue, 100);
      expect(prefs.getInt(key), 100);
      expect(t.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }

  testWidgets('繁中小屏大字键盘高度预览可滚动，固定底部按钮，系统返回不保存', (t) async {
    await mount(t, compact: true, locale: const Locale('zh', 'TW'));
    final s = l(t);
    expect(s.recordingKeypadHeight, '記帳鍵盤高度');
    await reveal(t, s.recordingKeypadHeight);
    await t.tap(find.text(s.recordingKeypadHeight));
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(320, 430);
    await t.pumpAndSettle();
    final slider = find.byKey(const ValueKey('recording-keypad-height-slider'));
    final confirm =
        find.byKey(const ValueKey('recording-keypad-height-confirm'));
    final before = t.getRect(confirm);
    await t.drag(slider, const Offset(400, 0));
    await t.pumpAndSettle();
    expect(t.widget<Slider>(slider).value, 135);
    final viewport = find
        .ancestor(of: slider, matching: find.byType(SingleChildScrollView))
        .first;
    final firstKey = find.byKey(const ValueKey('keypad-preview-key-1'));
    expect(t.getTopLeft(firstKey).dy, lessThan(t.getTopLeft(viewport).dy));
    await t.drag(viewport, const Offset(0, 150));
    await t.pumpAndSettle();
    expect(t.getTopLeft(firstKey).dy,
        greaterThanOrEqualTo(t.getTopLeft(viewport).dy));
    expect(t.getRect(confirm), before);
    expect(confirm.hitTestable(), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(BeeSheet), findsNothing);
    expect(prefs.containsKey(RecordingKeypadHeight.preferenceKey), isFalse);
    expect(t.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('iOS 保留隐藏标签入口，不显示 Android 专用记账设置', (t) async {
    await mount(t);
    final s = l(t);
    await reveal(t, s.recordingHideTags);
    expect(find.text(s.recordingToolbarTitle), findsNothing);
    expect(find.text(s.recordingConfirmExit), findsNothing);
    expect(find.text(s.recordingUseRecentAccount), findsNothing);
    expect(find.text(s.recordingMultiCurrency), findsNothing);
    expect(find.text(s.recordingKeypadHeight), findsNothing);
    expect(find.text(s.recordingOpenOnLaunch), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('主题、首页和皮肤选项独立成组，保留紧凑间距和即时偏好', (t) async {
    await mount(t, section: PreferenceSection.appearance);
    expect(find.byType(BeeSurface), findsNWidgets(3));
    final homeGroup = find.byType(BeeSurface).at(1);
    for (final title in [l(t).v4HomeSummaryStyle, l(t).homeDefaultBrandIcon]) {
      expect(find.descendant(of: homeGroup, matching: find.text(title)), findsOneWidget);
    }
    expect(t.getSize(find.byType(BeeSurface).first).height, lessThan(360),
        reason: '外观设置保持紧凑间距');
    final s = l(t);
    final adjustment =
        skinAdjustmentTitle(t.element(find.byType(AppearanceSettingsPage)));
    expect(find.text(adjustment), findsOneWidget);
    await reveal(t, adjustment);
    await t.tap(find.text(adjustment));
    await t.pumpAndSettle();
    final editor = t.widget<SkinEditor>(find.byType(SkinEditor));
    expect(editor.editingActive, isTrue);
    await t.tap(find.byType(CloseButton));
    await t.pumpAndSettle();
    expect(find.byType(SkinEditor), findsNothing);
    await choose(t, s.appearanceThemeMode, s.appearanceThemeModeDark);
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(prefs.getString('themeMode'), 'dark');
    expect(Theme.of(t.element(find.byType(AppearanceSettingsPage))).brightness,
        Brightness.dark);
    await choose(t, s.appearanceThemeMode, s.appearanceThemeModeLight);
    await choose(t, s.appearanceThemeMode, s.appearanceThemeModeSystem);
    expect(t.takeException(), isNull);
  });

  testWidgets('账单页金额、备注、收支颜色与时间的显示偏好即时生效', (t) async {
    await mount(t, section: PreferenceSection.journal);
    final s = l(t);
    await choose(t, s.appearanceAmountFormat, s.appearanceAmountFormatCompact);
    expect(container.read(compactAmountProvider), true);
    expect(prefs.getBool('compactAmount'), true);
    await choose(t, s.appearanceAmountFormat, s.appearanceAmountFormatFull);
    await choose(t, s.appearanceNoteDisplay, s.appearanceNoteDisplayNote);
    expect(prefs.getString('noteDisplayMode'), 'note');
    await choose(t, s.appearanceNoteDisplay, s.appearanceNoteDisplayCategory);
    await choose(t, s.appearanceColorScheme, s.appearanceColorSchemeOff);
    expect(container.read(incomeExpenseColorSchemeProvider), false);
    await choose(t, s.appearanceColorScheme, s.appearanceColorSchemeOn);
    await reveal(t, s.appearanceAmountFormat);
    await t.tap(find.text(s.appearanceAmountFormat));
    await t.pumpAndSettle();
    await t.tap(find.byType(CloseButton));
    await t.pumpAndSettle();
    expect(container.read(compactAmountProvider), false);
    for (final pair in [
      (s.appearanceShowTransactionTime, showTransactionTimeProvider)
    ]) {
      await reveal(t, pair.$1);
      final before = container.read(pair.$2);
      await t.tap(find.text(pair.$1));
      await t.pumpAndSettle();
      expect(container.read(pair.$2), !before);
      await t.tap(find.text(pair.$1));
      await t.pumpAndSettle();
      expect(container.read(pair.$2), before);
    }
    expect(await db.customSelect('SELECT * FROM transactions').get(), isEmpty);
    expect(await db.customSelect('SELECT * FROM ledgers').get(), hasLength(1));
    expect(t.takeException(), isNull);
  });
  for (final compact in [false, true]) {
    testWidgets('历史备注即时保存/无效值保护/关闭后位置保持 ${compact ? '320深色英文140%' : '398中文'}',
        (t) async {
      if (compact) {
        container.read(themeModeProvider.notifier).state = ThemeMode.dark;
      }
      await mount(t, compact: compact);
      final s = l(t);
      await reveal(t, s.appearanceNoteHistory);
      final scroll =
          t.widget<ListView>(find.byType(ListView).first).controller!;
      final before = scroll.offset;
      await t.tap(find.text(s.appearanceNoteHistory));
      await t.pumpAndSettle();
      await t.tap(find.text(s.appearanceNoteHistoryScopeCurrentCategory));
      await t.pumpAndSettle();
      expect(prefs.getString('noteHistoryScope'), 'currentCategory');
      await t.ensureVisible(find.text(s.appearanceNoteHistorySortRecent));
      await t.pumpAndSettle();
      await t.tap(find.text(s.appearanceNoteHistorySortRecent));
      await t.pumpAndSettle();
      expect(prefs.getString('noteHistorySort'), 'recent');
      final field = find.byType(TextFormField);
      await t.ensureVisible(field);
      for (final invalid in ['0', '101', '']) {
        await t.enterText(field, invalid);
        await t.pumpAndSettle();
        expect(prefs.getInt('noteHistoryLimit'), 20);
        expect(find.text(s.appearanceNoteHistoryLimitInvalid), findsOneWidget);
      }
      for (final valid in ['1', '100', '37']) {
        await t.enterText(field, valid);
        await t.pumpAndSettle();
        expect(prefs.getInt('noteHistoryLimit'), int.parse(valid));
        expect(find.text(s.appearanceNoteHistoryLimitInvalid), findsNothing);
      }
      await t.tap(find.byType(CloseButton));
      await t.pumpAndSettle();
      expect(scroll.offset, closeTo(before, .01));
      await t.tap(find.text(s.appearanceNoteHistory));
      await t.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, '37'), findsOneWidget);
      await t.tap(find.text(s.commonClose));
      await t.pumpAndSettle();
      expect(container.read(noteHistoryScopeProvider),
          NoteHistoryScope.currentCategory);
      expect(container.read(noteHistorySortProvider), NoteHistorySort.recent);
      expect(t.takeException(), isNull);
    });
  }
  for (final section in [
    PreferenceSection.appearance,
    PreferenceSection.currency,
    PreferenceSection.general
  ]) {
    testWidgets('保留原生产目的页与返回的Provider作用域 $section', (t) async {
      await mount(t, section: section);
      final s = l(t);
      final routes = <String, Type>{
        if (section == PreferenceSection.appearance) ...{
          s.personalizeTitle: PersonalizePage,
          s.headerSkinTitle: HeaderSkinPage,
          s.mineDisplayScale: FontSettingsPage,
        },
        if (section == PreferenceSection.currency)
          s.exchangeRatePageTitle: ExchangeRatePage,
        if (section == PreferenceSection.general) ...{
          s.mineLanguageSettings: LanguageSettingsPage,
          s.widgetManagement: WidgetManagementPage,
          s.appLockTitle: AppLockSettingsPage,
        },
      };
      for (final route in routes.entries) {
        await reveal(t, route.key);
        await t.tap(find.text(route.key));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        expect(find.byType(route.value), findsOneWidget, reason: route.key);
        Navigator.of(t.element(find.byType(route.value))).pop();
        await t.pumpAndSettle();
        expect(find.byType(AppearanceSettingsPage), findsOneWidget);
      }
      expect(
          await db.customSelect('SELECT * FROM ledgers').get(), hasLength(1));
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('真实只读预览与生产配置共享偏好，关闭后更新', (t) async {
    await mount(t,
        child: const Scaffold(
            body: SingleChildScrollView(child: LiveNoteHistoryPreview())));
    expect(find.byType(TextFormField), findsOneWidget);
    expect(t.widget<TextFormField>(find.byType(TextFormField)).enabled, false);
    await t.tap(find.text('打开真实记账设置'));
    await t.pumpAndSettle();
    final s = l(t);
    await reveal(t, s.appearanceNoteHistory);
    await t.tap(find.text(s.appearanceNoteHistory));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text(s.appearanceNoteHistorySortRecent));
    await t.pumpAndSettle();
    await t.tap(find.text(s.appearanceNoteHistorySortRecent));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byType(TextFormField));
    await t.enterText(find.byType(TextFormField), '37');
    await t.pumpAndSettle();
    await t.tap(find.byType(CloseButton));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(container.read(noteHistorySortProvider), NoteHistorySort.recent);
    expect(find.widgetWithText(TextFormField, '37'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
