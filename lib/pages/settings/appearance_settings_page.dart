import 'package:beecount_business_ui/beecount_business_ui.dart'
    show BeeHomeSummaryStyle, RecordingKeypad, RecordingKeypadAction;
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../providers/android_palette_provider.dart';
import '../../providers/insights_preferences.dart';
import '../../providers/recording_preferences.dart';
import '../../providers/feature_highlight_providers.dart';
import 'appearance/bindings/appearance_dialogs.dart';
import 'appearance/skin_editor.dart';
import '../../skins/premium_skins.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import '../../styles/header_skins.dart' show headerSkinById;
import '../../utils/currencies.dart';
import '../shared/selectors/currency_picker_sheet.dart';
import '../shared/widgets/feature_dot.dart';
import '../currency/exchange_rate_page.dart';
import 'app_lock_settings_page.dart';
import 'font_settings_page.dart';
import 'header_skin_page.dart';
import 'language_settings_page.dart';
import 'personalize_page.dart';
import 'widget_management_page.dart';
import 'transaction_gesture_settings.dart';
import 'recording_toolbar_settings.dart';

enum PreferenceSection {
  recording,
  journal,
  currency,
  appearance,
  general;

  String title(AppLocalizations l) => switch (this) {
        recording => l.mineRecordingSettings,
        journal => l.mineJournalSettings,
        currency => l.mineCurrencySettings,
        appearance => l.appearanceSettings,
        general => l.mineGeneralSettings,
      };
}

/// Each destination builds and observes only its own preferences.
class AppearanceSettingsPage extends ConsumerStatefulWidget {
  const AppearanceSettingsPage(
      {super.key, this.section = PreferenceSection.appearance});
  final PreferenceSection section;
  @override
  ConsumerState<AppearanceSettingsPage> createState() =>
      _AppearanceSettingsPageState();
}

class _AppearanceSettingsPageState
    extends ConsumerState<AppearanceSettingsPage> {
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.section == PreferenceSection.appearance) {
        markAnchorVisited(ref, 'personalize');
      }
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final groups = switch (widget.section) {
      PreferenceSection.recording => _recording(l),
      PreferenceSection.journal => _journal(l),
      PreferenceSection.currency => _currency(l),
      PreferenceSection.appearance => _appearance(l),
      PreferenceSection.general => _general(l),
    };
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: widget.section.title(l), leading: const BackButton()),
      Expanded(
          child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(17, 8, 17, 24),
        children: [
          for (final (index, rows) in groups.indexed) ...[
            if (index > 0) const SizedBox(height: 16),
            group(rows),
          ],
        ],
      )),
    ]));
  }

  bool get _android =>
      !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

  void open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  Widget entry(String icon, String title, String subtitle, VoidCallback action,
          {bool dot = false}) =>
      BeeMenuRow(
          title: title,
          subtitle: subtitle,
          leading: dot
              ? FeatureDot(anchor: 'header_skin', child: BeeLineIcon(icon))
              : BeeLineIcon(icon),
          onTap: action);
  Widget group(List<Widget> rows) => BeeSurface(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const BeeDivider(inset: 12, height: .6),
          rows[i]
        ]
      ]));
  Future<void> choose<T>(
      String title,
      T selected,
      List<({T value, String title, String? subtitle, String icon})> options,
      ValueChanged<T> save) async {
    final value = await showAppearanceChoice<T>(context,
        title: title, selected: selected, options: options);
    if (mounted && value != null) save(value);
  }

  List<List<Widget>> _recording(AppLocalizations l) {
    Widget recordingSwitch(
        AsyncNotifierProvider<RecordingSwitch, bool> provider,
        String key,
        String title,
        String hint,
        String icon) {
      final value = ref.watch(provider);
      return BeeToggleRow(
          key: ValueKey(key),
          title: title,
          leading: BeeLineIcon(icon),
          subtitle: hint,
          value: value.valueOrNull ?? true,
          onChanged: value.isLoading
              ? null
              : (enabled) async {
                  try {
                    await ref.read(provider.notifier).setEnabled(enabled);
                  } catch (_) {
                    if (mounted) {
                      showBeeToast(context, l.v4RecordingSaveFailed,
                          tone: BeeTone.error);
                    }
                  }
                });
    }

    return [
      [
        if (!_android)
          BeeToggleRow(
              title: l.recordingHideTags,
              leading: const BeeLineIcon('Tag'),
              value: ref.watch(hideRecordingTagsProvider).valueOrNull ?? false,
              onChanged: ref.read(hideRecordingTagsProvider.notifier).setHidden)
        else ...[
          BeeMenuRow(
              key: const ValueKey('recording-toolbar-settings'),
              title: l.recordingToolbarTitle,
              leading: const BeeLineIcon('SlidersHorizontal'),
              onTap: () => showRecordingToolbarSettings(context)),
          _keypadHeightRow(l),
        ],
        entry('History', l.appearanceNoteHistory, noteHistorySummary(ref, l),
            () => showNoteHistoryPreferences(context)),
      ],
      [
        BeeToggleRow(
            title: l.recordingOpenOnLaunch,
            subtitle: _android
                ? l.recordingOpenOnAndroidEntryDesc
                : l.recordingOpenOnLaunchDesc,
            leading: const BeeLineIcon('Plus'),
            value:
                ref.watch(openRecordingOnLaunchProvider).valueOrNull ?? false,
            onChanged:
                ref.read(openRecordingOnLaunchProvider.notifier).setEnabled),
        if (_android) ...[
          recordingSwitch(
              confirmRecordingExitProvider,
              'recording-confirm-exit',
              l.recordingConfirmExit,
              l.recordingConfirmExitHint,
              'ShieldCheck'),
          recordingSwitch(
              preferCategoryAccountProvider,
              'recording-prefer-category-account',
              l.recordingUseRecentAccount,
              l.recordingUseRecentAccountHint,
              'Wallet'),
        ],
      ],
    ];
  }

  List<List<Widget>> _journal(AppLocalizations l) => [
        [
          if (_android) _homePeriodRow(l),
          BeeToggleRow(
              title: l.appearanceShowTransactionTime,
              leading: const BeeLineIcon('Clock'),
              subtitle: l.appearanceShowTransactionTimeDesc,
              value: ref.watch(showTransactionTimeProvider),
              onChanged: (v) =>
                  ref.read(showTransactionTimeProvider.notifier).state = v),
          entry(
              'PencilLine',
              l.appearanceNoteDisplay,
              ref.watch(noteDisplayModeProvider) == 'note'
                  ? l.appearanceNoteDisplayNote
                  : l.appearanceNoteDisplayCategory,
              () => choose(
                  l.appearanceNoteDisplay,
                  ref.read(noteDisplayModeProvider),
                  [
                    (
                      value: 'category',
                      title: l.appearanceNoteDisplayCategory,
                      subtitle: l.appearanceNoteDisplayCategoryDesc,
                      icon: 'Tag'
                    ),
                    (
                      value: 'note',
                      title: l.appearanceNoteDisplayNote,
                      subtitle: l.appearanceNoteDisplayNoteDesc,
                      icon: 'PencilLine'
                    )
                  ],
                  (v) => ref.read(noteDisplayModeProvider.notifier).state = v)),
          entry(
              'Banknote',
              l.appearanceAmountFormat,
              ref.watch(compactAmountProvider)
                  ? l.appearanceAmountFormatCompact
                  : l.appearanceAmountFormatFull,
              () => choose(
                  l.appearanceAmountFormat,
                  ref.read(compactAmountProvider),
                  [
                    (
                      value: false,
                      title: l.appearanceAmountFormatFull,
                      subtitle: l.appearanceAmountFormatFullDesc,
                      icon: 'List'
                    ),
                    (
                      value: true,
                      title: l.appearanceAmountFormatCompact,
                      subtitle: l.appearanceAmountFormatCompactDesc,
                      icon: 'Minimize'
                    )
                  ],
                  (v) => ref.read(compactAmountProvider.notifier).state = v)),
          entry(
              'Palette',
              l.appearanceColorScheme,
              ref.watch(incomeExpenseColorSchemeProvider)
                  ? l.appearanceColorSchemeOn
                  : l.appearanceColorSchemeOff,
              () => choose(
                  l.appearanceColorScheme,
                  ref.read(incomeExpenseColorSchemeProvider),
                  [
                    (
                      value: true,
                      title: l.appearanceColorSchemeOn,
                      subtitle: l.appearanceColorSchemeOnDesc,
                      icon: 'TrendingUp'
                    ),
                    (
                      value: false,
                      title: l.appearanceColorSchemeOff,
                      subtitle: l.appearanceColorSchemeOffDesc,
                      icon: 'TrendingDown'
                    )
                  ],
                  (v) => ref
                      .read(incomeExpenseColorSchemeProvider.notifier)
                      .state = v)),
          if (_android) _insightsDefaultScopeRow(l),
        ],
        [
          entry(
              'Hand',
              l.transactionGesturesTitle,
              l.transactionGesturesSubtitle,
              () => showTransactionGestureSettings(context)),
        ],
      ];

  Widget _homePeriodRow(AppLocalizations l) {
    final enabled = ref.watch(homePeriodOnlyProvider).valueOrNull;
    return BeeToggleRow(
        key: const ValueKey('home-period-toggle'),
        title: l.reportThisPeriod,
        subtitle: l.homePeriodOnlyDescription,
        leading: const BeeLineIcon('CalendarDays'),
        value: enabled ?? false,
        onChanged: enabled == null
            ? null
            : (value) async {
                try {
                  await ref.read(homePeriodOnlyProvider.notifier).setEnabled(value);
                } catch (_) {
                  if (mounted) {
                    showBeeToast(context, l.commonError, tone: BeeTone.error);
                  }
                }
              });
  }

  Widget _insightsDefaultScopeRow(AppLocalizations l) {
    final scope = ref.watch(insightsDefaultScopeProvider).valueOrNull;
    return BeeMenuRow(
        title: l.insightsDefaultScope,
        leading: const BeeLineIcon('ChartColumn'),
        subtitle: switch (scope) {
          'year' => l.v4InsightsBucketYear,
          'month' => l.v4InsightsBucketMonth,
          _ => '—',
        },
        onTap: scope == null
            ? null
            : () => choose(l.insightsDefaultScope, scope, [
                  (
                    value: 'month',
                    title: l.v4InsightsBucketMonth,
                    subtitle: null,
                    icon: 'CalendarDays'
                  ),
                  (
                    value: 'year',
                    title: l.v4InsightsBucketYear,
                    subtitle: null,
                    icon: 'Calendar'
                  ),
                ], (value) async {
                  try {
                    await ref
                        .read(insightsDefaultScopeProvider.notifier)
                        .setScope(value);
                  } catch (_) {
                    if (mounted) {
                      showBeeToast(context, l.commonError, tone: BeeTone.error);
                    }
                  }
                }));
  }

  List<List<Widget>> _currency(AppLocalizations l) => [
        [
          if (_android)
            BeeToggleRow(
                title: l.recordingMultiCurrency,
                subtitle: l.recordingMultiCurrencyDesc,
                leading: const BeeLineIcon('Coins'),
                value: ref
                        .watch(recordingMultiCurrencyEnabledProvider)
                        .valueOrNull ??
                    false,
                onChanged: ref
                    .read(recordingMultiCurrencyEnabledProvider.notifier)
                    .setEnabled),
          entry(
              'CircleDollarSign',
              l.baseCurrencyLabel,
              displayCurrency(
                  ref.watch(baseCurrencyProvider).toUpperCase(), context),
              _pickCurrency),
          entry(
              'ArrowLeftRight',
              l.exchangeRatePageTitle,
              l.exchangeRateEntrySubtitle,
              () => open(const ExchangeRatePage())),
        ],
      ];

  List<List<Widget>> _appearance(AppLocalizations l) {
    ref.watch(homeBrandPreferenceInitProvider);
    ref.watch(homeSummaryPreferenceInitProvider);
    final summary = ref.watch(homeSummaryStyleProvider);
    final styles = [
      (
        value: BeeHomeSummaryStyle.full,
        title: l.v4HomeSummaryFull,
        subtitle: l.v4HomeSummaryFullDescription,
        icon: 'PanelsTopLeft'
      ),
      (
        value: BeeHomeSummaryStyle.compact,
        title: l.v4HomeSummaryCompact,
        subtitle: l.v4HomeSummaryCompactDescription,
        icon: 'ChartPie'
      ),
      (
        value: BeeHomeSummaryStyle.sliding,
        title: l.v4HomeSummarySliding,
        subtitle: l.v4HomeSummarySlidingDescription,
        icon: 'ArrowLeftRight'
      ),
    ];
    final mode = ref.watch(themeModeProvider),
        skinId = ref.watch(headerSkinProvider);
    final paid = ref.watch(premiumSkinsProvider);
    final paidSkin = paid.selectedSkin;
    final currentSkin = activeSkinId(skinId, paid);
    final modeNames = [
      l.appearanceThemeModeSystem,
      l.appearanceThemeModeLight,
      l.appearanceThemeModeDark
    ];

    return [
      [
        entry(
            'SunMoon',
            l.appearanceThemeMode,
            modeNames[mode.index],
            () => choose(
                l.appearanceThemeMode,
                mode,
                [
                  for (final value in ThemeMode.values)
                    (
                      value: value,
                      title: modeNames[value.index],
                      subtitle: null,
                      icon: ['Settings2', 'Sun', 'Moon'][value.index]
                    )
                ],
                (v) => ref.read(themeModeProvider.notifier).state = v)),
        if (_android &&
            ref.watch(androidPaletteSeedProvider).valueOrNull != null)
          BeeToggleRow(
              title: l.appearanceSystemPalette,
              subtitle: l.appearanceSystemPaletteDescription,
              leading: const BeeLineIcon('Brush'),
              value:
                  ref.watch(followAndroidPaletteProvider).valueOrNull ?? false,
              onChanged:
                  ref.read(followAndroidPaletteProvider.notifier).setEnabled),
        entry('Palette', l.personalizeTitle, l.personalizeSubtitle,
            () => open(const PersonalizePage())),
        entry('Maximize', l.mineDisplayScale, l.mineDisplayScaleSubtitle,
            () => open(const FontSettingsPage())),
      ],
      [
        BeeMenuRow(
          title: l.v4HomeSummaryStyle,
          leading: const BeeLineIcon('PanelsTopLeft'),
          inlineValue:
              Text(styles.firstWhere((item) => item.value == summary).title),
          onTap: () => choose(
              l.v4HomeSummaryStyle,
              summary,
              [
                for (final item in styles)
                  (
                    value: item.value,
                    title: l.v4HomeSummaryStyleOption(item.title),
                    subtitle: item.subtitle,
                    icon: item.icon
                  )
              ],
              (v) => setHomeSummaryStyle(ref, v)),
        ),
        BeeToggleRow(
          title: l.homeDefaultBrandIcon,
          leading: const BeeLineIcon('BookOpen'),
          value: ref.watch(homeBrandVisibleProvider),
          onChanged: (v) => setHomeBrandVisible(ref, v),
        ),
      ],
      if (ref.watch(headerSkinsEnabledProvider))
        [
          entry(
              'Image',
              l.headerSkinTitle,
              paidSkin != null
                  ? premiumSkinName(context, paidSkin)
                  : headerSkinById(currentSkin)?.nameOf(l) ?? l.headerSkinNone,
              () => open(const HeaderSkinPage()),
              dot: true),
          entry(
              'SlidersHorizontal',
              skinAdjustmentTitle(context),
              l.appearanceCardMaterialSummary(
                  ((paidSkin != null
                              ? paid.appearance.transparency
                              : 1 -
                                  BeePageMaterial.normalizeOpacity(
                                      ref.watch(skinCardOpacityProvider))) *
                          100)
                      .round(),
                  (paidSkin != null
                          ? paid.appearance.blur
                          : BeePageMaterial.normalizeBlur(
                              ref.watch(skinCardBlurProvider)))
                      .round()),
              () => showSkinEditor(context, currentSkin, editingActive: true)),
        ],
    ];
  }

  List<List<Widget>> _general(AppLocalizations l) {
    final language = ref.watch(languageProvider);
    final languageName = ref
        .read(languageProvider.notifier)
        .getLanguageDisplayName(context, language);

    return [
      [
        entry('Languages', l.mineLanguageSettings, languageName,
            () => open(const LanguageSettingsPage())),
        entry('Grid2x2', l.widgetManagement, l.widgetManagementDesc,
            () => open(const WidgetManagementPage())),
      ],
      [
        entry('Lock', l.appLockTitle, l.appLockDesc,
            () => open(const AppLockSettingsPage())),
      ],
    ];
  }

  Widget _keypadHeightRow(AppLocalizations l) {
    final percent = ref.watch(recordingKeypadHeightProvider).valueOrNull ??
        RecordingKeypadHeight.defaultPercent;
    return BeeMenuRow(
      key: const ValueKey('recording-keypad-height'),
      title: l.recordingKeypadHeight,
      leading: const BeeLineIcon('Keyboard'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$percent%', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(width: 6),
        const BeeLineIcon('ChevronRight', size: 16),
      ]),
      onTap: () => _pickKeypadHeight(percent),
    );
  }

  Future<void> _pickKeypadHeight(int initial) async {
    final l = AppLocalizations.of(context);
    final compact = MediaQuery.sizeOf(context).height -
            MediaQuery.viewPaddingOf(context).vertical <
        720;
    var percent = initial;
    final selected = await showBeeSheet<int>(
      context,
      title: l.recordingKeypadHeight,
      child: StatefulBuilder(builder: (sheet, update) {
        final theme = Theme.of(sheet);
        final caption =
            theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          // Anchor the slider above the actions as the preview grows upwards.
          Flexible(
            child: SingleChildScrollView(
              reverse: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _keypadPreview(sheet, l, compact, percent),
                const SizedBox(height: 8),
                Slider(
                  key: const ValueKey('recording-keypad-height-slider'),
                  min: RecordingKeypadHeight.minPercent.toDouble(),
                  max: RecordingKeypadHeight.maxPercent.toDouble(),
                  divisions: RecordingKeypadHeight.divisions,
                  value: percent.toDouble(),
                  label: '$percent%',
                  semanticFormatterCallback: (value) => '${value.round()}%',
                  onChanged: (value) => update(() => percent = value.round()),
                ),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${RecordingKeypadHeight.minPercent}%',
                          style: caption),
                      Text('$percent%', style: theme.textTheme.titleMedium),
                      Text('${RecordingKeypadHeight.maxPercent}%',
                          style: caption),
                    ]),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              flex: 3,
              child: BeeButton(
                key: const ValueKey('recording-keypad-height-cancel'),
                kind: BeeButtonKind.quiet,
                label: l.commonCancel,
                onPressed: () => Navigator.pop(sheet),
              ),
            ),
            Expanded(
              flex: 4,
              child: BeeButton(
                key: const ValueKey('recording-keypad-height-reset'),
                kind: BeeButtonKind.secondary,
                label: l.recordingKeypadHeightReset,
                onPressed: () => update(
                    () => percent = RecordingKeypadHeight.defaultPercent),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: BeeButton(
                key: const ValueKey('recording-keypad-height-confirm'),
                label: l.commonConfirm,
                onPressed: () => Navigator.pop(sheet, percent),
              ),
            ),
          ]),
        ]);
      }),
    );
    if (!mounted || selected == null) return;
    try {
      await ref
          .read(recordingKeypadHeightProvider.notifier)
          .setPercent(selected);
    } catch (_) {
      if (mounted) {
        showBeeToast(context, l.v4RecordingSaveFailed, tone: BeeTone.error);
      }
    }
  }

  Widget _keypadPreview(
      BuildContext sheet, AppLocalizations l, bool compact, int percent) {
    return ExcludeSemantics(
      child: ExcludeFocus(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: BeeCardTheme.of(sheet).canvas,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: RecordingKeypad(
                key: const ValueKey('recording-keypad-height-preview'),
                keyPrefix: 'keypad-preview-key-',
                heightScale: percent / 100,
                compact: compact,
                deleteLabel: l.commonDelete,
                onDigit: (_) {},
                onOperator: (_) {},
                onBackspace: () {},
                onClear: () {},
                bottomLeft: RecordingKeypadAction(
                    label: l.recordingSaveNextShort, onPressed: () {}),
                bottomRight: RecordingKeypadAction(
                    label: l.commonSave, primary: true, onPressed: () {}),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickCurrency() async {
    final selected = await showCurrencyPickerSheet(context,
        selected: ref.read(baseCurrencyProvider).toUpperCase(),
        primaryColor: ref.read(primaryColorProvider));
    if (selected != null && mounted) {
      await applyBaseCurrencySelection(context, ref, selected);
    }
  }
}
