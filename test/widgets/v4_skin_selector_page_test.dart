import 'dart:convert';
import 'dart:io';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/settings/appearance/skin_editor.dart';
import 'package:beecount/pages/settings/appearance_settings_page.dart';
import 'package:beecount/pages/settings/header_skin_page.dart';
import 'package:beecount/pages/settings/appearance/bindings/skin_choices.dart';
import 'package:beecount/pages/shared/navigation/ledger_tab_bar.dart';
import 'package:beecount/dev/component_gallery/bindings/skin_preview.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/skins/premium_skin_canvas.dart';
import 'package:beecount/skins/premium_skins.dart';
import 'package:beecount/styles/header_skins.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestPremiumSkins extends PremiumSkins {
  static const id = 'test-premium', otherId = 'test-new-skin';
  static const firstPack = 'legacy-pack', secondPack = 'second-pack';
  static const accent = Colors.deepPurple;
  static PremiumSkinCollection catalog(
          String packId, String skinId, String cn, String tw) =>
      PremiumSkinCollection(
        id: packId,
        name: cn,
        traditionalName: tw,
        englishName: packId,
        skins: [
          PremiumSkin(
            id: skinId,
            name: '$cn样本',
            traditionalName: '$tw樣本',
            englishName: skinId,
            preview: (context) => ColoredBox(
              key: ValueKey('thumbnail-$skinId-${TickerMode.of(context)}'),
              color: accent,
            ),
            colors: (_) => (accent: accent, onAccent: Colors.white),
            scene: (context, _, child, __) => ColoredBox(
              key: ValueKey(
                  'test-scene-$skinId-${Theme.of(context).brightness.name}'),
              color: accent,
              child: child,
            ),
          )
        ],
      );
  @override
  final collections = [
    catalog(firstPack, id, '第一套', '第一套'),
    catalog(secondPack, otherId, '冬季测试', '冬季測試'),
  ];
  final grants = <String>{};
  final recoverable = {firstPack};
  final prices = <String, String?>{firstPack: '¥12', secondPack: '¥18'};
  String? lastPurchase;
  SkinAppearance _appearance = const SkinAppearance();

  @override
  bool ownsPack(String packId) => grants.contains(packId);
  @override
  String? priceForPack(String packId) => prices[packId];
  @override
  bool get canMakePayments => true;
  @override
  bool salesEnabledForPack(String packId) => true;
  @override
  SkinAppearance get appearance => _appearance;

  @override
  Future<SkinPurchaseResult> purchasePack(String packId) async {
    lastPurchase = packId;
    return SkinPurchaseResult.pending;
  }

  @override
  Future<bool> restore() async {
    grants
      ..clear()
      ..addAll(recoverable);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> select(String id, SkinAppearance value) async {
    final pack = collectionForSkin(id);
    if (pack == null || !ownsPack(pack.id)) return false;
    _appearance = value;
    notifyListeners();
    return true;
  }

  @override
  Widget navigationArtwork(BuildContext context) => const ColoredBox(
      key: ValueKey('test-navigation-artwork'), color: Colors.deepOrange);

  @override
  Future<void> clearSelection() async {
    _appearance = const SkinAppearance();
    notifyListeners();
  }
}

void main() {
  final legacy =
      (jsonDecode(File('test/fixtures/v4-skins-legacy.json').readAsStringSync())
          as Map)['options'] as List;
  late BeeDatabase db;
  late ProviderContainer container;
  late SharedPreferences prefs;
  Future<ProviderContainer> makeContainer({PremiumSkins? premium}) async {
    final instance = ProviderContainer(overrides: [
      headerSkinsEnabledProvider.overrideWith((_) => true),
      databaseProvider.overrideWithValue(db),
      repositoryProvider.overrideWithValue(LocalRepository(db)),
      if (premium != null) premiumSkinsProvider.overrideWith((_) => premium),
    ]);
    await instance.read(primaryColorInitProvider.future);
    await instance.read(headerSkinInitProvider.future);
    await instance.read(skinAnimationInitProvider.future);
    return instance;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'auto_sync': false,
      'primaryColor': 0xff123456,
      'userChosenPrimaryColor': 0xff123456
    });
    prefs = await SharedPreferences.getInstance();
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency) VALUES(1,'皮肤验收','CNY')");
    container = await makeContainer();
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  Future<void> mount(WidgetTester t,
      {bool compact = false,
      bool reduceMotion = true,
      Locale? locale,
      Widget child = const HeaderSkinPage()}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = compact ? const Size(320, 568) : const Size(398, 844);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: Consumer(
            builder: (c, ref, _) => MaterialApp(
                theme: beeTheme(
                    accent: ref.watch(displaySkinPrimaryColorProvider),
                    brightness: compact ? Brightness.dark : Brightness.light),
                locale: locale ?? Locale(compact ? 'en' : 'zh'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (c, w) => MediaQuery(
                    data: MediaQuery.of(c).copyWith(
                        textScaler: TextScaler.linear(compact ? 1.4 : 1),
                        disableAnimations: reduceMotion,
                        padding: const EdgeInsets.only(top: 24)),
                    child: PremiumSkinCanvas(child: w!)),
                home: Scaffold(body: child)))));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  }

  List<Rect> checkTabGeometry(WidgetTester t, Finder dock) {
    final bar = t.widget<LedgerTabBar>(dock);
    final capsule = find.descendant(of: dock, matching: find.byType(ClipRRect));
    final clip = t.renderObject<RenderBox>(capsule);
    final root = t.renderObject<RenderBox>(dock);
    final inset = root.globalToLocal(clip.localToGlobal(Offset.zero));
    expect(inset.dx, closeTo(16, .001));
    expect(inset.dy, closeTo(0, .001));
    expect(clip.size.width, closeTo(root.size.width - 32, .001));
    expect(clip.size.height, 56);
    expect(root.size.height - inset.dy - clip.size.height,
        closeTo(12 + bar.bottomPadding, .001));
    expect(
        t.widget<ClipRRect>(capsule).borderRadius, BorderRadius.circular(28));
    final targets =
        find.descendant(of: dock, matching: find.byType(InkWell));
    expect(targets, findsNWidgets(5));
    final regions = <Rect>[];
    final labels = [
      bar.l10n.tabHome,
      bar.l10n.tabAssets,
      bar.l10n.tabRecord,
      bar.l10n.tabInsights,
      bar.l10n.tabMine
    ];
    for (var i = 0; i < 5; i++) {
      final target = t.renderObject<RenderBox>(targets.at(i));
      final rect =
          clip.globalToLocal(target.localToGlobal(Offset.zero)) & target.size;
      regions.add(rect);
      expect(rect.center.dx, closeTo(clip.size.width * (i + .5) / 5, .001));
      expect(rect.center.dy, closeTo(28, .001));
      expect(rect.height, 56);
      expect(rect.width, closeTo(clip.size.width / 5, .001));
      final label = t.widget<Text>(
          find.descendant(of: targets.at(i), matching: find.text(labels[i])));
      expect(label.style?.fontSize, 10);
      expect(
          label.style?.fontWeight, i == 0 ? FontWeight.w600 : FontWeight.w400);
    }
    return regions;
  }

  AppLocalizations l(WidgetTester t) =>
      AppLocalizations.of(t.element(find.byType(HeaderSkinPage)));
  Finder tile(String id) => find.byKey(ValueKey('skin-card-$id'));

  Future<void> tapVisible(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    expect(target.hitTestable(), findsOneWidget);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> applyPreview(WidgetTester t, String id) async {
    final preview = find.byType(SkinEditor);
    expect(preview, findsOneWidget);
    expect(t.widget<SkinEditor>(preview).skinId, id);
    expect(t.widget<SkinEditor>(preview).editingActive, isFalse);
    await tapVisible(t, find.byKey(const ValueKey('official-apply')));
    expect(preview, findsNothing);
    expect(container.read(headerSkinProvider), id);
    expect(prefs.getString('headerSkin'), id);
  }

  testWidgets('保留两款静态和两款周年动态，名称、系列与固定色沿用原版', (t) async {
    await mount(t);
    final loc = l(t);
    final semantics = t.ensureSemantics();
    final none = tile('none');
    final node = t.getSemantics(none);
    expect(node.label, contains(loc.headerSkinNone));
    expect(node.hasFlag(SemanticsFlag.isSelected), isTrue);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(node.rect.width, t.getSize(none).width);
    semantics.dispose();
    final ids = ['none', ...kVisibleHeaderSkins.map((s) => s.id)];
    expect(ids, [
      'none',
      'anniversary',
      'anniv_cake',
      'aurora',
      'mountains',
    ]);
    for (final row in legacy.where((o) => ids.contains(o['id']))) {
      final id = row['id'] as String;
      final item = skinChoice(t.element(find.byType(HeaderSkinPage)),
          id: id, primary: const Color(0xff123456));
      expect(item.name, row['name']);
      expect(item.animated, row['animated']);
      expect(item.fixedPalette, row['fixed']);
      expect(item.cornerBadge, row['badge']);
      expect(find.descendant(of: tile(id), matching: find.text(item.name)),
          findsOneWidget);
    }
    expect(loc.headerSkinTitle, isNotEmpty);
    expect(t.takeException(), isNull);
  });

  for (final compact in [false, true]) {
    testWidgets('统一筛选与试穿保留绑定色恢复、只读与真实入口 ${compact ? '320英文深色140%' : '398中文'}',
        (t) async {
      await mount(t, compact: compact);
      final loc = l(t);
      final original = container.read(primaryColorProvider);
      await tapVisible(t, find.text(loc.headerSkinTabAnimated));
      for (final id in ['none', 'aurora', 'mountains']) {
        expect(tile(id), findsNothing);
      }
      for (final id in ['anniversary', 'anniv_cake']) {
        final current = container.read(headerSkinProvider);
        final stored = prefs.getString('headerSkin');
        final color = container.read(primaryColorProvider);
        await tapVisible(t, tile(id));
        expect(container.read(headerSkinProvider), current);
        expect(container.read(primaryColorProvider), color);
        expect(prefs.getString('headerSkin'), stored);
        await applyPreview(t, id);
        expect(container.read(primaryColorProvider),
            headerSkinById(id)!.boundPrimary);
        expect(t.takeException(), isNull);
      }
      await tapVisible(t, find.text(loc.headerSkinTabStatic));
      for (final id in ['anniversary', 'anniv_cake']) {
        expect(tile(id), findsNothing);
      }
      expect(tile('none'), findsOneWidget);
      expect(tile('aurora'), findsOneWidget);
      expect(tile('mountains'), findsOneWidget);
      expect(container.read(headerSkinProvider), 'anniv_cake');
      await tapVisible(t, tile('none'));
      await applyPreview(t, 'none');
      expect(container.read(primaryColorProvider), original);
      await t.ensureVisible(tile('mountains'));
      await t.pumpAndSettle();
      expect(tile('mountains').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);

      await mount(t, compact: compact, child: const LiveSkinPreview());
      expect(t.widget<BeeSkinCard>(find.byType(BeeSkinCard)).onTap, isNull);
      await tapVisible(t, find.text('打开真实皮肤设置'));
      expect(find.byType(HeaderSkinPage), findsOneWidget);
      expect(container.read(headerSkinProvider), 'none');
      expect(
          await db.customSelect('SELECT * FROM transactions').get(), isEmpty);
      expect(
          await db.customSelect('SELECT * FROM ledgers').get(), hasLength(1));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('缩略图和文字均可打开试穿，取消时保留原皮肤', (t) async {
    await mount(t);
    final loc = l(t);
    await tapVisible(t, find.text(loc.headerSkinTabAnimated));
    final thumbnail = find.descendant(
        of: tile('anniversary'), matching: find.byType(AspectRatio));
    await tapVisible(t, thumbnail);
    expect(find.byType(SkinEditor), findsOneWidget);
    expect(t.widget<SkinEditor>(find.byType(SkinEditor)).skinId, 'anniversary');
    expect(container.read(headerSkinProvider), 'none');
    await tapVisible(t, find.byType(CloseButton));
    expect(find.byType(SkinEditor), findsNothing);
    expect(container.read(headerSkinProvider), 'none');
    await tapVisible(t, find.text(headerSkinById('anniv_cake')!.nameOf(loc)));
    expect(container.read(headerSkinProvider), 'none');
    await applyPreview(t, 'anniv_cake');
    expect(t.takeException(), isNull);
  });

  testWidgets('外观设置的动效开关随当前动态皮肤调节页保存', (t) async {
    container.read(headerSkinProvider.notifier).state = 'anniversary';
    await mount(t, child: const AppearanceSettingsPage());
    final page = find.byType(AppearanceSettingsPage);
    final context = t.element(page);
    final loc = AppLocalizations.of(context);
    final adjustment = find.text(skinAdjustmentTitle(context));
    final before = container.read(skinAnimationEnabledProvider);
    for (final value in [!before, before]) {
      await tapVisible(t, adjustment);
      expect(
          t.widget<SkinEditor>(find.byType(SkinEditor)).skinId, 'anniversary');
      await tapVisible(t, find.text('动效'));
      await tapVisible(t, find.text(loc.appearanceSkinAnimation));
      expect(container.read(skinAnimationEnabledProvider), !value);
      await tapVisible(t, find.byKey(const ValueKey('official-apply')));
      expect(container.read(skinAnimationEnabledProvider), value);
      expect(prefs.getBool('skinAnimationEnabled'), value);
    }
    expect(t.takeException(), isNull);
  });

  for (final owned in [false, true]) {
    testWidgets('已加载的付费合集不显示购买或试穿入口，已购状态 $owned', (t) async {
      final runtime = _TestPremiumSkins();
      if (owned) runtime.grants.add(_TestPremiumSkins.firstPack);
      container.dispose();
      container = await makeContainer(premium: runtime);
      await mount(t);
      final loc = l(t);
      for (final tab in [
        loc.headerSkinTabStatic,
        loc.headerSkinTabAnimated,
        loc.headerSkinTabAll,
      ]) {
        await tapVisible(t, find.text(tab));
        for (final pack in runtime.collections) {
          expect(find.byKey(ValueKey('skin-collection-${pack.id}')), findsNothing);
          for (final skin in pack.skins) {
            expect(tile(skin.id), findsNothing);
          }
        }
        expect(find.textContaining('¥'), findsNothing);
      }
      expect(tile('aurora'), findsOneWidget);
      expect(runtime.ownsPack(_TestPremiumSkins.firstPack), owned);
      expect(runtime.lastPurchase, isNull);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('安卓默认底栏与冬日胶囊皮肤均有五个可用点击区域', (t) async {
    final runtime = _TestPremiumSkins();
    container.dispose();
    container = await makeContainer(premium: runtime);
    final taps = <int>[];
    await mount(t,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Builder(
              builder: (context) => LedgerTabBar(
                    currentIndex: 0,
                    primaryColor: Theme.of(context).colorScheme.primary,
                    isDark: false,
                    bottomPadding: 34,
                    l10n: AppLocalizations.of(context),
                    onTabTap: taps.add,
                    onCenterTap: () => taps.add(-1),
                  )),
        ));
    final dock = find.byType(LedgerTabBar);
    final art = find.byKey(const ValueKey('test-navigation-artwork'));
    final plain = find.descendant(of: dock, matching: find.byType(InkWell));
    expect(plain, findsNWidgets(5));
    expect(find.bySemanticsLabel(t.widget<LedgerTabBar>(dock).l10n.tabRecord),
        findsOneWidget);
    for (var i = 0; i < 5; i++) {
      expect(t.getSize(plain.at(i)).height, greaterThanOrEqualTo(48));
      await t.tap(plain.at(i));
    }
    expect(taps, [0, 2, -1, 1, 3]);
    taps.clear();
    expect(art, findsNothing);
    runtime.grants.add(_TestPremiumSkins.secondPack);
    await runtime.select(_TestPremiumSkins.otherId,
        const SkinAppearance(skinId: _TestPremiumSkins.otherId));
    await t.pumpAndSettle();
    checkTabGeometry(t, dock);
    expect(art, findsOneWidget);
    expect(t.getSize(art),
        t.getSize(find.descendant(of: dock, matching: find.byType(ClipRRect))));
    final targets =
        find.descendant(of: dock, matching: find.byType(InkWell));
    for (var i = 0; i < 5; i++) {
      await t.tap(targets.at(i));
    }
    final l10n = t.widget<LedgerTabBar>(dock).l10n;
    expect(t.getCenter(find.text(l10n.tabAssets)).dx,
        lessThan(t.getCenter(find.text(l10n.tabInsights)).dx));
    expect(taps, [0, 2, -1, 1, 3]);
    expect(t.takeException(), isNull);
  });

  for (final compact in [false, true]) {
    testWidgets('内置皮肤在移除商店后仍能预览和取消，窄屏 $compact', (t) async {
      await mount(t,
          compact: compact,
          locale: compact ? const Locale('en') : const Locale('zh', 'TW'));
      await tapVisible(t, tile('anniv_cake'));
      expect(find.byType(SkinEditor), findsOneWidget);
      expect(find.byKey(const ValueKey('official-apply')), findsOneWidget);
      await tapVisible(t, find.byType(CloseButton));
      expect(find.byType(SkinEditor), findsNothing);
      expect(container.read(headerSkinProvider), 'none');
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('原预览实际绑定色、暗底、移除状态栏留白，纯组件回调不写真实偏好', (t) async {
    await mount(t);
    final context = t.element(find.byType(HeaderSkinPage));
    final choice =
        skinChoice(context, id: 'anniv_cake', primary: const Color(0xff123456));
    final media = choice.preview as MediaQuery;
    expect(media.data.padding.top, 0);
    expect((media.child as ColoredBox).color, const Color(0xffff7a45));
    await mount(t, compact: true);
    final dark = skinChoice(t.element(find.byType(HeaderSkinPage)),
        id: 'anniv_cake', primary: const Color(0xff123456));
    expect(
        ((dark.preview as MediaQuery).child as ColoredBox).color, Colors.black);
    expect(t.takeException(), isNull);
  });

  testWidgets('暗黑模式启用整页皮肤时，皮肤卡片标签底色保持深色可读而非纯白', (t) async {
    applyHeaderSkinWith(container.read, 'community_starlit_hive');
    await mount(t, compact: true);
    final loc = l(t);
    final badgeText = find.descendant(
      of: tile('anniversary'),
      matching: find.text(loc.headerSkinAnimatedBadge),
    );
    await t.ensureVisible(badgeText);
    await t.pumpAndSettle();
    final box = t.widget<DecoratedBox>(
      find.ancestor(of: badgeText, matching: find.byType(DecoratedBox)).first,
    );
    final color = (box.decoration as BoxDecoration).color!;
    expect(color.a, 1.0);
    expect(color.computeLuminance(), lessThan(0.25));
    expect(t.takeException(), isNull);
  });
}
