import 'dart:async';
import 'dart:convert';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:beecount_ui/beecount_ui.dart';

import 'package:beecount/data/db.dart';
import 'package:beecount/data/ledger_category_preferences.dart';
import 'package:beecount/models/financial_amounts.dart';
import 'package:beecount/data/recording_category_usage.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/transaction/transaction_editor_page.dart';
import 'package:beecount/pages/transaction/recording/bindings/recording_category_section.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/recording_category_sort_provider.dart';
import 'package:beecount/providers/recording_preferences.dart';
import 'package:beecount/utils/shared_ledger_picker_filter.dart';
import 'package:beecount/pages/transaction/recording/bindings/amount_editor_sheet.dart';
import 'package:beecount/pages/transaction/recording/bindings/transfer_inline_accounts.dart';
import 'package:beecount/pages/shared/selectors/account_selector.dart';
import 'package:beecount/pages/transaction/recording/bindings/note_picker_dialog.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const captureUi = bool.fromEnvironment('BEECOUNT_CAPTURE_UI');

class RetryRecordingRepository extends LocalRepository {
  RetryRecordingRepository(super.db);
  final started = Completer<void>();
  final release = Completer<void>();
  bool failFirst = true;

  @override
  Future<void> updateTransactionTags(
      {required int transactionId, required List<int> tagIds}) async {
    if (failFirst) {
      started.complete();
      await release.future;
      failFirst = false;
      throw StateError('Synthetic tag write failure');
    }
    await super
        .updateTransactionTags(transactionId: transactionId, tagIds: tagIds);
  }
}

void recordingTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late LocalRepository repo;
  late int foodId;
  late int lunchId;
  late int incomeId;
  final boundaryKey = GlobalKey();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = LocalRepository(db);
    await db.customStatement(
        "INSERT INTO ledgers (id, name, currency) VALUES (1, '日常生活', 'CNY')");
    foodId = await repo.createCategory(
        name: '餐饮', kind: 'expense', icon: 'restaurant', sortOrder: 0);
    lunchId = await repo.createSubCategory(
        parentId: foodId, name: '午餐', kind: 'expense', icon: 'restaurant');
    for (var i = 0; i < 8; i++) {
      await repo.createCategory(
          name: ['饮品', '交通', '购物', '居家', '娱乐', '文教', '医疗', '其他'][i],
          kind: 'expense',
          icon: [
            'coffee',
            'train',
            'shopping_basket',
            'home',
            'movie',
            'menu_book',
            'local_hospital',
            'category'
          ][i],
          sortOrder: i + 1);
    }
    incomeId =
        await repo.createCategory(name: '工资', kind: 'income', icon: 'payments');
  });

  tearDown(() async => db.close());

  Future<void> open(
    WidgetTester tester, {
    TransactionEditorPage page =
        const TransactionEditorPage(initialKind: 'expense', quickAdd: true),
    Size size = const Size(390, 844),
    bool accountsEnabled = false,
    double safeTop = 0,
    double safeBottom = 0,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    String skin = 'none',
    Locale locale = const Locale('zh'),
    TargetPlatform? platform,
    bool? financialDetailsEnabled,
    bool? repaymentEnabled,
    Future<int?>? incomeDefault,
    Future<List<Account>>? transferAccounts,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: safeTop, bottom: safeBottom);
    tester.view.viewPadding = FakeViewPadding(top: safeTop, bottom: safeBottom);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (captureUi) {
      final noto = File('build/v4-recording-fonts/NotoSansSC-400.ttf');
      final font = noto.existsSync()
          ? noto
          : File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
      if (font.existsSync()) {
        final loader = FontLoader('Preview');
        loader.addFont(
            Future.value(ByteData.sublistView(font.readAsBytesSync())));
        await tester.runAsync(loader.load);
      }
    }
    if (captureUi) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(Future.value(ByteData.sublistView(
          File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf')
              .readAsBytesSync())));
      await tester.runAsync(loader.load);
    }
    await tester.pumpWidget(ProviderScope(
        overrides: [
          headerSkinsEnabledProvider.overrideWith((_) => true),
          headerSkinProvider.overrideWith((ref) => skin),
          skinAnimationEnabledProvider.overrideWith((ref) => false),
          databaseProvider.overrideWithValue(db),
          repositoryProvider.overrideWithValue(repo),
          currentLedgerProvider.overrideWith(
              (ref) => repo.watchLedger(ref.watch(currentLedgerIdProvider))),
          beecountCloudProviderInstance.overrideWith((ref) async => null),
          accountFeatureEnabledProvider
              .overrideWith((ref) async => accountsEnabled),
          if (incomeDefault != null)
            defaultIncomeAccountIdProvider.overrideWith((ref) => incomeDefault),
          if (transferAccounts != null)
            transferInlineAccountsProvider
                .overrideWith((ref, query) => transferAccounts),
          if (repaymentEnabled != null)
            transferRepaymentAvailableProvider
                .overrideWith((ref) async => repaymentEnabled),
          if (financialDetailsEnabled != null)
            recordingFinancialDetailsAvailableProvider
                .overrideWith((ref) async => financialDetailsEnabled),
          currencyPickerRatesProvider
              .overrideWith((ref, base) => Stream.value({'USD': 7.2})),
        ],
        child: RepaintBoundary(
            key: boundaryKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                  brightness: brightness,
                  platform: platform,
                  fontFamily: captureUi ? 'Preview' : null,
                  colorScheme: ColorScheme.fromSeed(
                          seedColor: const Color(0xfff8cc15),
                          brightness: brightness)
                      .copyWith(
                          primary: const Color(0xfff8cc15),
                          onPrimary: const Color(0xff262829))),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(textScale)),
                  child: child!),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: locale,
              home: Builder(
                  builder: (context) => Scaffold(
                      body: Center(
                          child: FilledButton(
                              onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                      builder: (_) => page)),
                              child: const Text('打开记账'))))),
            ))));
    await tester.tap(find.text('打开记账'));
    await tester.pumpAndSettle();
  }

  Future<void> key(WidgetTester tester, String digit) async {
    final hold = const {'×': '+', '÷': '-'}[digit];
    final button = find.byKey(ValueKey('recording-key-${hold ?? digit}'));
    await tester.ensureVisible(button);
    if (hold != null) {
      await tester.longPress(button);
    } else {
      await tester.tap(button);
    }
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, String name) async {
    final button = find.byKey(ValueKey(name));
    await tester.ensureVisible(button);
    await tester.tap(button);
  }

  Future<void> openLedgerPicker(WidgetTester tester, String current) async {
    final ledger = find.byKey(const ValueKey('recording-ledger'));
    expect(ledger, findsNothing);
    await tester.tap(find.byTooltip('更多选项'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: ledger, matching: find.text(current)),
        findsOneWidget);
    await tester.tap(ledger);
    await tester.pumpAndSettle();
    expect(find.byType(BeeDialog), findsNothing);
    expect(find.byType(BeeLedgerPicker), findsOneWidget);
  }

  Future<void> category(WidgetTester tester, int id) async {
    final finder = find.byKey(ValueKey('recording-category-$id')).first;
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  void expectFlatEditor(WidgetTester tester, {bool transfer = false}) {
    final keypad = tester.getRect(find.byType(RecordingKeypad));
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(keypad.left, closeTo(16, .1));
    expect(keypad.right, closeTo(width - 16, .1));
    Rect box(String id) =>
        tester.getRect(find.byKey(ValueKey('recording-$id')));
    for (final id in ['content', 'details', 'input-divider', 'toolbar']) {
      expect(box(id).left, closeTo(keypad.left, .1), reason: id);
      expect(box(id).right, closeTo(keypad.right, .1), reason: id);
    }
    expect(box('note').left, closeTo(keypad.left, .1));
    expect(box('amount').right, closeTo(keypad.right, .1));
    expect(box('input-divider').top, closeTo(box('details').top, .1));
    final details = find.byKey(const ValueKey('recording-details'));
    final content = find.byKey(const ValueKey('recording-content'));
    expect(tester.widget<Material>(details).type, MaterialType.transparency);
    final frame = find.ancestor(of: content, matching: find.byType(Material));
    expect(
        tester.widget<Material>(frame.first).type, MaterialType.transparency);
    if (!transfer) {
      expect(find.descendant(of: content, matching: find.byType(BeeSurface)),
          findsNothing);
    }
    expect(find.descendant(of: details, matching: find.byType(Divider)),
        findsOneWidget);
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (!captureUi) return;
    await tester.pumpAndSettle();
    final boundary = boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/v4-recording/$name.png');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  for (final brightness in Brightness.values) {
    recordingTest('安卓记账金额区分收支并响应配色 $brightness', (tester) async {
      await open(tester,
          platform: TargetPlatform.android, brightness: brightness);
      await key(tester, '5');
      final amount = find.byKey(const ValueKey('recording-amount'));
      final container =
          ProviderScope.containerOf(tester.element(amount), listen: false);
      void check(BeeTransactionKind kind, bool incomeIsRed) {
        expect(
            tester.widget<Text>(amount).style?.color,
            beeTransactionColor(tester.element(amount), kind,
                incomeIsRed: incomeIsRed));
      }

      check(BeeTransactionKind.expense, true);
      container.read(incomeExpenseColorSchemeProvider.notifier).state = false;
      await tester.pumpAndSettle();
      check(BeeTransactionKind.expense, false);
      await tester.tap(find.text('收入'));
      await tester.pumpAndSettle();
      check(BeeTransactionKind.income, false);
    });
  }

  recordingTest('分类动效：150 毫秒内的本地查询不闪现进度圈', (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: RecordingDelayedProgress()));
    await tester.pump(const Duration(milliseconds: 149));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester
        .pumpWidget(const MaterialApp(home: RecordingDelayedProgress()));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
  });

  recordingTest('分类动效：按压只缩图标，滚动取消，选中渐变保留热区', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    final tile = find.widgetWithText(RecordingCategoryTile, '饮品');
    final hitBox = tester.getRect(tile);
    double scale() => tester
        .widget<ScaleTransition>(
            find.descendant(of: tile, matching: find.byType(ScaleTransition)))
        .scale
        .value;
    Color? fill() => (tester
            .widget<Container>(
                find.descendant(of: tile, matching: find.byType(Container)))
            .decoration as BoxDecoration)
        .color;
    final before = fill();
    final pointer = await tester.startGesture(hitBox.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(scale(), closeTo(.96, .001));
    expect(tester.getRect(tile), hitBox);
    await pointer.moveBy(const Offset(0, -28));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(scale(), 1);
    await pointer.up();
    await tester.pumpAndSettle();
    expect(fill(), before);
    await tester.tap(tile);
    await tester.pump();
    expect(tester.widget<RecordingCategoryTile>(tile).selected, isTrue);
    await tester.pump(const Duration(milliseconds: 60));
    final halfway = fill();
    expect(halfway, isNot(before));
    await tester.pump(const Duration(milliseconds: 60));
    expect(fill(), isNot(halfway));
    expect(fill(), Theme.of(tester.element(tile)).colorScheme.primaryContainer);
    expect(tester.getRect(tile), hitBox);
  });

  recordingTest('分类动效：展开不换列，箭头与高度同步，途中可反向', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    final first = find.byKey(ValueKey('recording-category-$foodId'));
    final fourth = find.widgetWithText(RecordingCategoryTile, '购物');
    final nextRow = find.widgetWithText(RecordingCategoryTile, '娱乐');
    final more = find.byKey(const ValueKey('recording-more-categories'));
    final dock = find.byKey(const ValueKey('recording-dock'));
    final track = find.byKey(const ValueKey('recording-categories-scroll'));
    final initial = tester.getRect(first);
    final initialFourth = tester.getRect(fourth);
    final initialMoreX = tester.getTopLeft(more).dx;
    final dockRect = tester.getRect(dock);
    final top = tester.getTopLeft(nextRow).dy;
    final state = tester.element(track);
    double offset() => tester.getTopLeft(nextRow).dy - top;
    double progress() =>
        tester
            .widget<RotationTransition>(find.descendant(
                of: first, matching: find.byType(RotationTransition)))
            .turns
            .value *
        2;
    await tester.tap(first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));
    final partialHeight = offset();
    final partialProgress = progress();
    expect(partialHeight, greaterThan(0));
    expect(partialProgress, inExclusiveRange(0, 1));
    expect(tester.getRect(first), initial);
    expect(tester.getRect(fourth), initialFourth);
    await tester.tap(first);
    await tester.pump();
    expect(offset(), closeTo(partialHeight, .01));
    await tester.pump(const Duration(milliseconds: 70));
    expect(offset(), inExclusiveRange(0, partialHeight));
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(progress(), 1);
    expect(partialHeight / offset(), closeTo(partialProgress, .01));
    expect(tester.element(track), same(state));
    expect(tester.getRect(first), initial);
    expect(tester.getRect(fourth), initialFourth);
    expect(tester.getTopLeft(more).dx, initialMoreX);
    expect(tester.getRect(dock), dockRect);
    await category(tester, foodId);
    expect(offset(), 0);
    expect(find.byType(RecordingSubcategoryGrid), findsNothing);
  });

  recordingTest('分类动效：同排换组只允许操作新组，快速切回保留选择', (tester) async {
    final drinks = (await repo.getAllCategories())
        .singleWhere((category) => category.name == '饮品');
    final tea = await repo.createSubCategory(
        parentId: drinks.id, name: '热茶', kind: 'expense');
    await open(tester);
    await category(tester, foodId);
    await category(tester, lunchId);
    final old = find.byKey(ValueKey('recording-category-$lunchId'));
    final next = find.byKey(ValueKey('recording-category-$tea'));
    final fifth = find.widgetWithText(RecordingCategoryTile, '居家');
    final before = tester.getRect(fifth);
    await tester.tap(find.byKey(ValueKey('recording-category-${drinks.id}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 35));
    expect(old, findsOneWidget);
    expect(old.hitTestable(), findsNothing);
    expect(next.hitTestable(), findsOneWidget);
    expect(tester.getRect(fifth), before);
    await tester.tap(next);
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('recording-category-$foodId')));
    await tester.pumpAndSettle();
    expect(old.hitTestable(), findsOneWidget);
    expect(next, findsNothing);
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .categoryId,
        foodId);
  });

  recordingTest('分类动效：减动首帧完成开合，窄屏大字号保留首行', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, size: const Size(320, 568), textScale: 1.4);
    final first = find.byKey(ValueKey('recording-category-$foodId'));
    final last = find.widgetWithText(RecordingCategoryTile, '购物');
    final old = tester.getRect(last);
    final child = find.byKey(ValueKey('recording-category-$lunchId'));
    await tester.tap(first);
    await tester.pump();
    expect(child.hitTestable(), findsOneWidget);
    expect(tester.getRect(last), old);
    await tester.tap(first);
    await tester.pump();
    expect(child, findsNothing);
    expect(tester.getRect(last), old);
  });

  recordingTest('安卓新建默认选中首个一级分类，空白退出无需确认，输入金额即可保存', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    final first = find.byKey(ValueKey('recording-category-$foodId'));
    expect(tester.widget<RecordingCategoryTile>(first).selected, isTrue);
    expect(find.byType(RecordingSubcategoryGrid), findsNothing);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('打开记账'), findsOneWidget);

    await tester.tap(find.text('打开记账'));
    await tester.pumpAndSettle();
    await key(tester, '8');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final row = (await db.select(db.transactions).get()).single;
    expect(row.categoryId, foodId);
    expect(row.amount, 8);
  });

  recordingTest('账本分类控制默认选择，换账本恢复全局，停用父类后不显示子类', (tester) async {
    await repo.createLedger(name: '家庭账本');
    final all = await repo.getAllCategories();
    final food = all.singleWhere((c) => c.id == foodId);
    final travel = all.singleWhere((c) => c.name == '交通');
    await saveLedgerCategoryPreferences(repo, 1, LedgerCategoryPreferences(
        disabled: [food.syncId!], order: [travel.syncId!]));
    await open(tester, platform: TargetPlatform.android);
    int? selected() => tester
        .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
        .categoryId;
    expect(selected(), travel.id);
    expect(find.byKey(ValueKey('recording-category-$foodId')), findsNothing);
    await openLedgerPicker(tester, '日常生活');
    await tester.tap(find.text('家庭账本'));
    await tester.pumpAndSettle();
    expect(selected(), foodId);
    expect(find.byKey(ValueKey('recording-category-$foodId')), findsOneWidget);
  });

  recordingTest('停用分类仍可编辑旧账单的备注且不改变原子分类', (tester) async {
    final id = await repo.addTransaction(ledgerId: 1, type: 'expense',
        amount: 12, categoryId: lunchId, happenedAt: DateTime(2026));
    final food = (await repo.getCategoryById(foodId))!;
    await saveLedgerCategoryPreferences(repo, 1,
        LedgerCategoryPreferences(disabled: [food.syncId!]));
    await open(tester, page: TransactionEditorPage(
        initialKind: 'expense', editingTransactionId: id,
        initialCategoryId: lunchId, initialAmount: 12));
    expect(find.byKey(ValueKey('recording-category-$foodId')), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('recording-note')));
    await tester.enterText(find.byKey(const ValueKey('recording-note')), '新备注');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.note, '新备注');
    expect(saved.categoryId, lunchId);
  });

  recordingTest('复制时不能沿用已停用的子分类', (tester) async {
    final food = (await repo.getCategoryById(foodId))!;
    await saveLedgerCategoryPreferences(repo, 1,
        LedgerCategoryPreferences(disabled: [food.syncId!]));
    await open(tester, platform: TargetPlatform.android, page: TransactionEditorPage(
        initialKind: 'expense', isCopy: true,
        initialCategoryId: lunchId, initialAmount: 12));
    expect(tester.widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
        .categoryId, isNull);
    expect(tester.widget<BeePressable>(
        find.byKey(const ValueKey('recording-save'))).onTap, isNull);
  });

  int? draftCategory(WidgetTester tester) =>
      tester.widget<AmountEditorSheet>(find.byType(AmountEditorSheet)).categoryId;

  Future<void> saveCategory(WidgetTester tester, int id,
      {bool again = false}) async {
    if (id == lunchId) await category(tester, foodId);
    await category(tester, id);
    await key(tester, '6');
    await press(tester, again ? 'recording-save-next' : 'recording-save');
    await tester.pumpAndSettle();
  }

  recordingTest('安卓分类记忆按账本和收支分开，仅首次按使用次数选取', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers (id,name,currency) VALUES(2,'家庭账本','CNY')");
    final shopping =
        (await repo.getAllCategories()).singleWhere((c) => c.name == '购物');
    final bonus = await repo.createCategory(
        name: '奖金', kind: 'income', sortOrder: 1);
    for (var i = 0; i < 2; i++) {
      for (final (kind, id) in [('expense', shopping.id), ('income', incomeId)]) {
        await repo.addTransaction(ledgerId: 1, type: kind, amount: 1,
            categoryId: id, happenedAt: DateTime(2026));
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        RecordingCategorySortPreference.preferenceKey, 'count');

    await open(tester, platform: TargetPlatform.android);
    expect(draftCategory(tester), shopping.id);
    await saveCategory(tester, lunchId, again: true);
    expect(draftCategory(tester), lunchId);
    expect(find.byKey(ValueKey('recording-category-$lunchId')).hitTestable(),
        findsOneWidget);
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(draftCategory(tester), incomeId);
    await saveCategory(tester, bonus, again: true);
    expect(draftCategory(tester), bonus);
    await tester.tap(find.text('支出'));
    await tester.pumpAndSettle();
    expect(draftCategory(tester), lunchId);
    await openLedgerPicker(tester, '日常生活');
    await tester.tap(find.text('家庭账本'));
    await tester.pumpAndSettle();
    expect(draftCategory(tester), foodId);
    await openLedgerPicker(tester, '家庭账本');
    await tester.tap(find.text('日常生活'));
    await tester.pumpAndSettle();
    expect(draftCategory(tester), lunchId);
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(draftCategory(tester), bonus);
  });

  recordingTest('安卓分类记忆仅保存成功后更新，放弃不覆盖，停用父类后回退', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    await saveCategory(tester, lunchId);
    await tester.tap(find.text('打开记账'));
    await tester.pumpAndSettle();
    expect(draftCategory(tester), lunchId);
    final travel =
        (await repo.getAllCategories()).singleWhere((c) => c.name == '交通');
    await category(tester, travel.id);
    await key(tester, '3');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, platform: TargetPlatform.android);
    expect(draftCategory(tester), lunchId);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('打开记账'), findsOneWidget);
    final food = (await repo.getCategoryById(foodId))!;
    await saveLedgerCategoryPreferences(repo, 1, LedgerCategoryPreferences(
        disabled: [food.syncId!], order: [travel.syncId!]));
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, platform: TargetPlatform.android);
    expect(draftCategory(tester), travel.id);
    expect((await db.select(db.transactions).getSingle()).categoryId, lunchId);
  });

  recordingTest('安卓分类记忆让位于编辑、复制和入口预填，编辑复制不改普通新建偏好', (tester) async {
    final id = await repo.addTransaction(ledgerId: 1, type: 'expense',
        amount: 1, categoryId: foodId, happenedAt: DateTime(2026));
    final source = (await repo.getTransactionById(id))!;
    final travel =
        (await repo.getAllCategories()).singleWhere((c) => c.name == '交通');
    await open(tester, platform: TargetPlatform.android);
    await saveCategory(tester, travel.id);
    for (final page in [
      TransactionEditorPage(initialKind: 'expense', initialCategoryId: foodId,
          initialAmount: 1, editingTransactionId: id),
      TransactionEditorPage.copy(source: source, tagIds: const []),
      TransactionEditorPage(initialKind: 'expense', initialCategoryId: lunchId,
          initialAmount: 2),
      const TransactionEditorPage(initialKind: 'expense'),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, platform: TargetPlatform.android, page: page);
      expect(draftCategory(tester), page.initialCategoryId ?? travel.id);
      if (page.initialAmount != null) {
        await press(tester, 'recording-save');
        await tester.pumpAndSettle();
        expect(find.text('打开记账'), findsOneWidget);
      }
    }
  });

  recordingTest('安卓新建保留入口预填的二级分类', (tester) async {
    await open(tester,
        platform: TargetPlatform.android,
        page: TransactionEditorPage(
            initialKind: 'expense', initialCategoryId: lunchId));
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .categoryId,
        lunchId);
  });

  recordingTest('安卓无可用分类时不能提交，分类加载后自动选中', (tester) async {
    await db.customStatement("DELETE FROM categories WHERE kind = 'income'");
    await open(tester,
        platform: TargetPlatform.android,
        page: const TransactionEditorPage(initialKind: 'income'));
    expectFlatEditor(tester);
    await key(tester, '1');
    final save = find.byKey(const ValueKey('recording-save'));
    expect(tester.widget<BeePressable>(save).onTap, isNull);
    final id = await repo.createCategory(name: '年终奖', kind: 'income');
    final editor = find.byType(AmountEditorSheet);
    final container = ProviderScope.containerOf(tester.element(editor));
    container.read(syncGenerationProvider.notifier).state++;
    await tester.pumpAndSettle();
    expectFlatEditor(tester);
    expect(tester.widget<AmountEditorSheet>(editor).categoryId, id);
    expect(tester.widget<BeePressable>(save).onTap, isNotNull);
  });

  for (final kind in ['expense', 'income']) {
    recordingTest('$kind 父类可直接保存，切换父子与折叠保留选中项', (tester) async {
      final parent = kind == 'expense' ? foodId : incomeId;
      final child = kind == 'expense'
          ? lunchId
          : await repo.createSubCategory(
              parentId: parent, name: '基本工资', kind: 'income');
      await open(tester, page: TransactionEditorPage(initialKind: kind));
      await key(tester, '8');
      final editor = find.byType(AmountEditorSheet);
      int? selected() => tester.widget<AmountEditorSheet>(editor).categoryId;
      final parentChip = find.descendant(
          of: find.byType(RecordingSubcategoryGrid),
          matching: find.byKey(ValueKey('recording-category-$parent')));
      final panel = find.byType(RecordingSubcategoryGrid);
      await category(tester, parent);
      expect(selected(), parent);
      expect(panel, findsOneWidget);
      expect(parentChip, findsNothing);
      expect(
          tester
              .widget<BeePressable>(
                  find.byKey(const ValueKey('recording-save')))
              .onTap,
          isNotNull);
      await category(tester, parent);
      expect(selected(), parent);
      expect(panel, findsNothing);
      await category(tester, parent);
      await category(tester, child);
      expect(selected(), child);
      await category(tester, parent);
      expect(selected(), parent);
      expect(panel, findsOneWidget);
      if (kind == 'expense') {
        final leaf = (await repo.getAllCategories())
            .singleWhere((category) => category.name == '居家');
        await category(tester, leaf.id);
        expect(selected(), leaf.id);
        expect(panel, findsNothing);
        await category(tester, parent);
      }
      await press(tester, 'recording-save');
      await tester.pumpAndSettle();
      final saved = (await db.select(db.transactions).get()).single;
      expect(saved.categoryId, parent);
      expect(saved.type, kind);
      expect(saved.amount, 8);
      expect(tester.takeException(), isNull);
    });

    recordingTest('$kind 更多分类可确认父类，也可以通过搜索选择二级', (tester) async {
      final parent = kind == 'expense' ? foodId : incomeId;
      final child = kind == 'expense'
          ? lunchId
          : await repo.createSubCategory(
              parentId: parent, name: '基本工资', kind: 'income');
      final parentName = (await repo.getCategoryById(parent))!.name;
      final childName = (await repo.getCategoryById(child))!.name;
      await open(tester, page: TransactionEditorPage(initialKind: kind));
      await key(tester, '8');
      await tester.ensureVisible(
          find.byKey(const ValueKey('recording-more-categories')));
      await tester.tap(find.byKey(const ValueKey('recording-more-categories')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(BottomSheet), matching: find.byType(TextField)),
          parentName);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet),
          matching: find.widgetWithText(RecordingCategoryTile, parentName)));
      await tester.pumpAndSettle();
      final confirm = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.widgetWithText(BeeButton, '确定'));
      expect(tester.widget<BeeButton>(confirm).onPressed, isNotNull);
      expect(find.widgetWithText(RecordingSubcategoryChip, parentName),
          findsNothing);
      await tester.enterText(
          find.descendant(
              of: find.byType(BottomSheet), matching: find.byType(TextField)),
          childName);
      await tester.pumpAndSettle();
      await tester
          .tap(find.widgetWithText(RecordingSubcategoryChip, childName));
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      await press(tester, 'recording-save');
      await tester.pumpAndSettle();
      final saved = (await db.select(db.transactions).get()).single;
      expect(saved.categoryId, child);
      expect(saved.amount, 8);
      expect(tester.takeException(), isNull);
    });
  }

  final frozenDesign = jsonDecode(
      File('test/fixtures/v4-recording-design-geometry.json')
          .readAsStringSync()) as Map<String, dynamic>;
  for (final entry in frozenDesign['cases'] as List<dynamic>) {
    final id = entry['id'] as String;
    final boxes = entry['geometry'] as Map<String, dynamic>;
    recordingTest('安卓合并金额与备注后分类区不缩小，键盘和保存仍对齐：$id', (tester) async {
      final size = Size((boxes['phone']['w'] as num).toDouble(),
          (boxes['phone']['h'] as num).toDouble());
      final compact = size.height < 720;
      await open(tester,
          size: size,
          accountsEnabled: true,
          safeTop: compact ? 21 : 37,
          safeBottom: compact ? 1 : 12,
          textScale: id == 'usd-large-text' ? 1.4 : 1,
          page: TransactionEditorPage(
              initialKind: 'expense',
              quickAdd: true,
              initialAmount: id.startsWith('usd') ? 12 : 32,
              initialCurrencyCode: id.startsWith('usd') ? 'USD' : 'CNY',
              initialNativeAmount: id.startsWith('usd') ? 85.2 : 32));
      final amount =
          tester.getRect(find.byKey(const ValueKey('recording-amount')));
      final categories =
          tester.getRect(find.byKey(const ValueKey('recording-content')));
      final details =
          tester.getRect(find.byKey(const ValueKey('recording-details')));
      final keypad = tester.getRect(find.byType(RecordingKeypad));
      expect(
          categories.top,
          closeTo(
              (compact ? 21 : 37) + 52 + (size.width <= 340 ? 6.0 : 8.0), .1));
      expect(
          categories.height,
          greaterThanOrEqualTo(
              (boxes['category']['h'] as num).toDouble() - .1));
      expect(categories.bottom, lessThan(details.top));
      expect(details.contains(amount.center), isTrue);
      expect(keypad.top - details.bottom, closeTo(8, .1));
      expect(find.byType(RecordingAmountCard), findsNothing);
      expect(find.byType(RecordingCurrencyControl), findsNothing);
      expect(find.byType(RecordingLedgerControl), findsNothing);
      expect(find.byKey(const ValueKey('recording-time')), findsNothing);
      final l = AppLocalizations.of(
          tester.element(find.byType(TransactionEditorPage)));
      expect(find.text(l.v4RecordingCalculationHint), findsNothing);
      final save = tester.getRect(find.byKey(const ValueKey('recording-save')));
      final previous = boxes['save'] as Map<String, dynamic>;
      final oldBottom = (previous['y'] as num) + (previous['h'] as num);
      expect(keypad.bottom, closeTo(oldBottom, .1));
      expect(save.bottom, closeTo(keypad.bottom, .1));
      expect(keypad.height, closeTo(compact ? 207 : 223, .1));
      expect(save.height, closeTo(compact ? 48 : 52, .1));
      expect(
          categories.height, greaterThan((boxes['category']['h'] as num) + 16));
      await capture(tester, 'design-contract-$id');
      expect(tester.takeException(), isNull);
    });
  }

  recordingTest('固定账户日期和标签后连续记八笔，组合只预填，退出清空本轮选择', (tester) async {
    final card =
        await repo.createAccount(ledgerId: 1, name: '差旅卡', currency: 'CNY');
    final trip = await repo.createTag(name: '出差', color: '#20A1A1');
    final date = DateTime(2026, 1, 2);
    await open(tester,
        platform: TargetPlatform.android,
        accountsEnabled: true,
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialAccountId: card,
            initialDate: date,
            initialTagIds: [trip]));
    final next = find.byKey(const ValueKey('recording-save-next'));
    await tester.longPress(next);
    await tester.pumpAndSettle();
    for (final action in [
      'recording-lock-account',
      'recording-lock-tags',
      'recording-pin-pair',
      'recording-lock-save'
    ]) {
      await press(tester, action);
      await tester.pumpAndSettle();
    }
    await press(tester, 'recording-more-tools');
    await tester.pumpAndSettle();
    expect(find.textContaining('已固定 · 差旅卡 · 出差'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final pair = find.byKey(ValueKey('recording-pair-$foodId-$card'));
    await tester.tap(pair);
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), isEmpty);
    for (var i = 1; i <= 8; i++) {
      final editor =
          tester.widget<AmountEditorSheet>(find.byType(AmountEditorSheet));
      expect(editor.initialAccountId, card);
      expect(editor.initialDate, date);
      expect(editor.initialTagIds, [trip]);
      expect(editor.initialPendingAttachments, isNull);
      expect(editor.initialFinancialDetailsJson, isNull);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('recording-amount')))
              .data,
          '0.00');
      await key(tester, '$i');
      await press(tester, i == 8 ? 'recording-save' : 'recording-save-next');
      await tester.pumpAndSettle();
    }
    final booked = await db.select(db.transactions).get();
    expect(booked, hasLength(8));
    for (final tx in booked) {
      expect(tx.accountId, card);
      expect(tx.happenedAt, date);
      expect((await repo.getTagsForTransaction(tx.id)).single.id, trip);
    }
    await tester.tap(find.text('打开记账'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已固定 · 差旅卡'), findsNothing);
    expect(pair, findsOneWidget);
  });

  for (final receipt in [false, true]) {
    recordingTest('编辑备注保留拆分报销状态及无分类退款原单，到账记录 $receipt', (tester) async {
      final details = receipt
          ? const FinancialDetails(
              settlementKind: 'refund', originalTransactionId: 'origin')
          : const FinancialDetails(
              reimbursable: true,
              reimbursementClosed: true,
              splits: [
                ExpenseSplit('taxi', '交通', 3500),
                ExpenseSplit('meal', '餐费', 6500)
              ],
              payer: 'A',
              shares: [
                (name: 'A', amountMinor: 4000),
                (name: 'B', amountMinor: 6000)
              ],
              refundCategoryId: 'meal');
      if (receipt) {
        await repo.addTransaction(
            ledgerId: 1,
            type: 'expense',
            amount: 100,
            categoryId: foodId,
            happenedAt: DateTime(2026, 1, 1));
        await db.customStatement("UPDATE transactions SET sync_id='origin'");
      }
      final kind = receipt ? 'income' : 'expense';
      final amount = receipt ? 30.0 : 100.0;
      final id = await repo.addTransaction(
          ledgerId: 1,
          type: kind,
          amount: amount,
          categoryId: receipt ? null : foodId,
          happenedAt: DateTime(2026, 1, 2),
          financialDetailsJson: details.toStorage());
      await open(tester,
          platform: TargetPlatform.android,
          financialDetailsEnabled: true,
          page: TransactionEditorPage(
              initialKind: kind,
              quickAdd: true,
              initialCategoryId: receipt ? null : foodId,
              initialAmount: amount,
              editingTransactionId: id,
              initialFinancialDetailsJson: details.toStorage()));
      await tester.tap(find.text('转账'));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
              .transactionKind,
          kind);
      await tester.enterText(
          find.byKey(const ValueKey('recording-note')), '保留原单');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await press(tester, 'recording-save');
      await tester.pumpAndSettle();
      final saved = (await repo.getTransactionById(id))!;
      expect(saved.note, '保留原单');
      expect(saved.categoryId, receipt ? null : foodId);
      expect(saved.financialDetailsJson, details.toStorage());
      expect(saved.amount, amount);
    });
  }

  recordingTest('真实录入：二级分类、四则运算、备注、连续保存和正常退出', (tester) async {
    await open(tester);
    expect(
        tester
            .widget<BeePressable>(find.byKey(const ValueKey('recording-save')))
            .onTap,
        isNull);
    await key(tester, '1');
    await key(tester, '2');
    await key(tester, '+');
    await key(tester, '3');
    await press(tester, 'recording-equals');
    await tester.pump();
    await key(tester, '×');
    await key(tester, '2');
    await category(tester, foodId);
    await category(tester, lunchId);
    final note = find.byKey(const ValueKey('recording-note'));
    await tester.ensureVisible(note);
    await tester.enterText(note, '午间食堂');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    // '=' computes without writing, while Save also supports a pending operation.
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final first = await db.select(db.transactions).get();
    expect(first, hasLength(1));
    expect(first.single.amount, 30);
    expect(first.single.nativeAmount, 30);
    expect(first.single.currencyCode, 'CNY');
    expect(first.single.categoryId, lunchId);
    expect(first.single.note, '午间食堂');
    expect(find.text('打开记账'), findsOneWidget);

    await tester.tap(find.text('打开记账'));
    await tester.pumpAndSettle();
    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '8');
    await press(tester, 'recording-save-next');
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), hasLength(2));
    expect(find.byKey(const ValueKey('recording-amount')), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '0.00');
    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '9');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), hasLength(3));
    expect(tester.takeException(), isNull);
  });

  recordingTest('备注图标保留历史备注，选择后仍可直接修改并保存', (tester) async {
    await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 8,
        categoryId: foodId,
        happenedAt: DateTime.now(),
        note: '历史午餐');
    await open(tester,
        page: TransactionEditorPage(
          initialCategoryId: foodId,
          initialKind: 'expense',
          quickAdd: true,
        ));
    await tester.tap(find.byKey(const ValueKey('recording-note-history')));
    await tester.pumpAndSettle();
    expect(find.byType(NotePickerDialog), findsOneWidget);
    await tester.tap(find.text('历史午餐 · 1'));
    await tester.pumpAndSettle();
    final note = find.byKey(const ValueKey('recording-note'));
    expect(tester.widget<TextField>(note).controller!.text, '历史午餐');
    await tester.enterText(note, '历史午餐修改');
    await key(tester, '9');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    expect((await db.select(db.transactions).get()).map((t) => t.note),
        containsAll(['历史午餐', '历史午餐修改']));
    expect(tester.takeException(), isNull);
  });

  for (final compactNote in [false, true]) {
    recordingTest('真实点击备注请求系统输入连接：紧凑$compactNote', (tester) async {
      await open(tester,
          size: compactNote ? const Size(320, 568) : const Size(390, 844));
      tester.testTextInput.log.clear();
      await tester.tap(find.byKey(const ValueKey('recording-note')));
      await tester.pumpAndSettle();
      final note = find.byKey(const ValueKey('recording-note'));
      final field = tester.widget<TextField>(note);
      expect(field.readOnly, isFalse);
      expect(field.enabled, isNot(false));
      expect(field.focusNode!.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(tester.testTextInput.isVisible, isTrue,
          reason: '真实点击应发送 TextInput.show，不以 enterText 强制焦点替代');
      expect(tester.testTextInput.log.map((call) => call.method),
          contains('TextInput.show'));
      expect(await db.select(db.transactions).get(), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  recordingTest('iOS 保留分类卡片、独立金额卡与原有表单边距', (tester) async {
    await open(tester, platform: TargetPlatform.iOS);
    expect(find.byType(RecordingAmountCard), findsOneWidget);
    expect(find.byType(RecordingCompactBar), findsNothing);
    expect(find.byKey(const ValueKey('recording-input-divider')), findsNothing);
    final details = find.byKey(const ValueKey('recording-details'));
    expect(tester.widget<BeeSurface>(details).padding,
        const EdgeInsets.symmetric(horizontal: 12));
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('recording-content')),
            matching: find.byType(BeeSurface)),
        findsOneWidget);
  });

  recordingTest('安卓两行表单：备注与金额同行、附件位于工具栏、更多选项可达', (tester) async {
    await open(tester, accountsEnabled: true);
    expectFlatEditor(tester);
    final amount =
        tester.widget<Text>(find.byKey(const ValueKey('recording-amount')));
    expect(amount.data, '0.00');
    expect(amount.style!.fontSize, 30);
    final account = find.byKey(const ValueKey('recording-account'));
    final date = find.byKey(const ValueKey('recording-date'));
    expect(tester.getRect(account).left,
        closeTo(tester.getRect(find.byType(RecordingKeypad)).left, .1));
    final tags = find.byKey(const ValueKey('recording-tags'));
    expect(tester.getCenter(account).dy, tester.getCenter(date).dy);
    expect(tester.getCenter(tags).dy, tester.getCenter(date).dy);
    final next = find.byKey(const ValueKey('recording-save-next'));
    final equals = find.byKey(const ValueKey('recording-equals'));
    final save = find.byKey(const ValueKey('recording-save'));
    expect(tester.getCenter(next).dy, tester.getCenter(save).dy);
    expect(equals, findsNothing);
    expect(tester.getSize(save).width, closeTo(tester.getSize(next).width, .1));
    final note = find.byKey(const ValueKey('recording-note'));
    await tester.enterText(note, '直接编辑备注');
    expect(find.byType(Dialog), findsNothing);
    expect(tester.widget<TextField>(note).controller!.text, '直接编辑备注');
    final attachment = find.byKey(const ValueKey('recording-more-tools'));
    expect(tester.getCenter(attachment).dy, tester.getCenter(date).dy);
    final value = find.byKey(const ValueKey('recording-amount'));
    expect(tester.getCenter(value).dy, closeTo(tester.getCenter(note).dy, 1));
    expect(tester.getRect(value).left, greaterThan(tester.getRect(note).right));
    expect(tester.getCenter(attachment).dx,
        greaterThan(tester.getCenter(note).dx));
    final form = find.byKey(const ValueKey('recording-details'));
    final firstKey = find.byKey(const ValueKey('recording-key-1'));
    expect(tester.getSize(form).height, 97);
    expect(tester.getRect(firstKey).top - tester.getRect(form).bottom,
        closeTo(8, .1));
    expect(find.text('清空金额'), findsNothing);
    await tester.tap(find.byTooltip('更多选项'));
    await tester.pumpAndSettle();
    expect(find.text('账单标记'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('安卓四行键盘：长按加减仅执行乘除，等号结算不写入', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    Finder button(String id) => find.byKey(ValueKey('recording-$id'));
    const keys = [
      ['key-1', 'key-2', 'key-3', 'key-⌫'],
      ['key-4', 'key-5', 'key-6', 'key--'],
      ['key-7', 'key-8', 'key-9', 'key-+'],
      ['save-next', 'key-0', 'key-.', 'save'],
    ];
    final pad = tester.getRect(find.byType(RecordingKeypad));
    for (final (r, row) in keys.indexed) {
      for (final (c, id) in row.indexed) {
        final rect = tester.getRect(button(id));
        expect(rect.top, closeTo(pad.top + r * 57, .1));
        expect(rect.left, closeTo(pad.left + c * (pad.width + 5) / 4, .1));
        expect(rect.height, 52);
      }
    }
    expect(button('key-×'), findsNothing);
    expect(button('key-÷'), findsNothing);
    await key(tester, '9');
    await key(tester, '×');
    expect(find.text('9.00 ×'), findsOneWidget);
    expect(button('save-next'), findsNothing);
    await key(tester, '2');
    await key(tester, '÷');
    expect(find.text('18.00 ÷'), findsOneWidget);
    await key(tester, '6');
    expect(tester.getRect(find.text('= 3.00')).right,
        closeTo(tester.getRect(button('amount')).right, .1));
    await tester.tap(button('equals'));
    await tester.pumpAndSettle();
    expect(find.text('3.00'), findsOneWidget);
    expect(button('save-next'), findsOneWidget);
    expect(tester.getRect(find.byType(RecordingKeypad)), pad);
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  recordingTest('安卓工具栏按保存顺序显示，可从更多自定义且保留当前草稿', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('recordingToolbarV1', jsonEncode({
      'order': ['attachments', 'discount', 'tags'],
      'visible': ['discount', 'attachments'],
    }));
    await open(tester, financialDetailsEnabled: true);
    await key(tester, '7');
    Finder item(String key) => find.byKey(ValueKey('recording-$key'));
    expect(tester.getCenter(item('attachments')).dx,
        lessThan(tester.getCenter(item('discount')).dx));
    expect(item('tags'), findsNothing);
    await press(tester, 'recording-more-tools');
    await tester.pumpAndSettle();
    expect(item('tags').hitTestable(), findsOneWidget);
    await press(tester, 'recording-customize-toolbar');
    await tester.pumpAndSettle();
    await press(tester, 'recording-toolbar-reset');
    await tester.pumpAndSettle();
    await press(tester, 'recording-toolbar-confirm');
    await tester.pumpAndSettle();
    expect(item('tags').hitTestable(), findsOneWidget);
    expect(item('discount'), findsNothing);
    expect(item('attachments'), findsNothing);
    expect(tester.widget<Text>(item('amount')).data, '7.00');
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  recordingTest('安卓短屏横滑可用标签、更多菜单可见附件，横滑工具栏不切换交易类型', (tester) async {
    await open(tester,
        size: const Size(320, 568),
        textScale: 1.4,
        accountsEnabled: true,
        financialDetailsEnabled: true,
        page: TransactionEditorPage(
            initialKind: 'expense', initialDate: DateTime(2026, 3, 12, 16, 4)));
    final toolbar = find.byKey(const ValueKey('recording-toolbar'));
    final date = find.byKey(const ValueKey('recording-date'));
    final tag = find.byKey(const ValueKey('recording-tags'));
    final images = find.byKey(const ValueKey('recording-attachments'));
    final more = find.byKey(const ValueKey('recording-more-tools'));
    expect(tester.getSize(more).width, greaterThanOrEqualTo(48));
    await tester.drag(toolbar, const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(tag.hitTestable(), findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(images.hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<RecordingHeader>(find.byType(RecordingHeader))
            .selectedIndex,
        0);
    await tester.drag(toolbar, const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(date.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('切换时过滤只读账本，保存前本机权限改变不写入', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers(id,name,currency,is_shared,my_role) VALUES(2,'只读账本','CNY',1,'viewer')");
    await open(tester);
    await openLedgerPicker(tester, '日常生活');
    expect(find.text('只读账本'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await key(tester, '8');
    await db.customStatement(
        "UPDATE ledgers SET is_shared=1, my_role='viewer' WHERE id=1");
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(find.text('8.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('安卓报销和优惠按钮引用可加载的图标资源', (tester) async {
    await open(tester,
        platform: TargetPlatform.android, financialDetailsEnabled: true);
    await press(tester, 'recording-more-tools');
    await tester.pumpAndSettle();
    for (final action in ['recording-discount', 'recording-reimburse']) {
      final tool = find.byKey(ValueKey(action));
      // The sheet may also contain a trailing navigation icon.
      final icon = tester
          .widgetList<BeeLineIcon>(
              find.descendant(of: tool, matching: find.byType(BeeLineIcon)))
          .first;
      final svg = await tester.runAsync(() => rootBundle
          .loadString('packages/beecount_ui/assets/icons/${icon.name}.svg'));
      expect(svg, contains('<svg'));
    }
    expect(tester.takeException(), isNull);
    await capture(tester, 'android-financial-icons');
  });

  recordingTest('空白、零金额和已有金额切换转账均无弹窗', (tester) async {
    await open(tester);
    await key(tester, '0');
    await tester.tap(find.text('转账'));
    await tester.pumpAndSettle();
    expect(find.text('放弃本次记账？'), findsNothing);
    expect(
        find.byKey(const ValueKey('transfer-empty-accounts')), findsOneWidget);
    final amountCard = tester.getRect(find.byType(RecordingCompactBar));
    final keys = tester.getRect(find.byType(RecordingKeypad));
    expect(keys.top - amountCard.bottom, closeTo(8, .1));
    await tester.tap(find.text('支出'));
    await tester.pumpAndSettle();
    expect(find.text('放弃本次记账？'), findsNothing);
    await key(tester, '8');
    await tester.tap(find.text('转账'));
    await tester.pumpAndSettle();
    expect(find.text('放弃本次记账？'), findsNothing);
    expect(
        find.byKey(const ValueKey('transfer-empty-accounts')), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '8.00');
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  for (final reduced in [false, true]) {
    recordingTest('安卓收支跟手、取消、边缘避让和连续切换，减动 $reduced', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await open(tester,
          platform: TargetPlatform.android,
          page: const TransactionEditorPage(
              initialKind: 'expense', initialAmount: 32));
      RecordingHeader header() =>
          tester.widget<RecordingHeader>(find.byType(RecordingHeader));
      final amount = find.byKey(const ValueKey('recording-amount'));
      final keys = find.byType(RecordingKeypad);
      final origin = tester.getRect(keys);
      final tab = find.byType(BeeSegmented<int>);
      final track = tester.getRect(tab);
      final drag = await tester.startGesture(tester.getCenter(amount));
      await drag.moveBy(const Offset(-28, 0));
      await drag.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(header().selectedIndex, 0);
      expect(header().position!.value,
          reduced ? equals(0.0) : inExclusiveRange(0, 1));
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(header().position!.value, 0);
      await tester.dragFrom(
          Offset(385, tester.getCenter(amount).dy), const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(header().selectedIndex, 0);
      for (final label in ['收入', '转账', '支出', '收入']) {
        await tester.tap(find.text(label));
        await tester.pump();
        expect(tester.getRect(tab), track);
        expect(tester.getRect(keys), origin);
        expect(tester.widget<Text>(amount).data, '32.00');
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('请选择分类'), findsNothing);
        if (reduced) expect(header().position!.value, header().selectedIndex);
        await tester.pump(const Duration(milliseconds: 35));
      }
      await tester.pumpAndSettle();
      expect(header().position!.value, 1);
      expect(header().selectedIndex, 1);
      expect(await db.select(db.transactions).get(), isEmpty);
    });
  }

  recordingTest('安卓左右滑动切换类型，保留预填备注和金额', (tester) async {
    await open(tester,
        platform: TargetPlatform.android,
        page: const TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialNote: '预填的备注',
            initialAmount: 12));
    final amount = find.byKey(const ValueKey('recording-amount'));
    final header = find.byType(RecordingHeader);
    for (final step in [(1, -160.0), (2, -160.0), (1, 160.0), (0, 160.0)]) {
      await tester.drag(amount, Offset(step.$2, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<RecordingHeader>(header).selectedIndex, step.$1);
      expect(find.text('放弃本次记账？'), findsNothing);
      expect(find.text('预填的备注'), findsOneWidget);
      expect(tester.widget<Text>(amount).data, '12.00');
    }
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  for (final percent in [85, 100, 135]) {
    recordingTest('安卓 $percent% 记账键盘随输入法连续避让，收起后完整复位', (tester) async {
      SharedPreferences.setMockInitialValues({
        RecordingKeypadHeight.preferenceKey: percent,
      });
      await open(tester,
          platform: TargetPlatform.android,
          safeTop: 24,
          safeBottom: 16,
          page: const TransactionEditorPage(
              initialKind: 'income', initialAmount: 32, quickAdd: true));
      final note = find.byKey(const ValueKey('recording-note'));
      final pad = find.byType(RecordingKeypad);
      final firstKey = find.byKey(const ValueKey('recording-key-1'));
      final field = tester.widget<TextField>(note);
      final original = tester.getRect(note);
      final keypad = tester.getRect(pad);
      final content = find.byKey(const ValueKey('recording-content'));
      final top = tester.getTopLeft(content);
      final toolbarY =
          tester.getTopLeft(find.byKey(const ValueKey('recording-toolbar'))).dy;
      expect(tester.getSize(firstKey).height, closeTo(52 * percent / 100, .01));
      expect(keypad.height, closeTo(4 * 52 * percent / 100 + 15, .01));
      await tester.enterText(note, '工资补发');
      addTearDown(tester.view.resetViewInsets);
      for (final inset in <double>[
        1,
        48,
        49,
        170,
        260,
        300,
        380,
        240,
        49,
        16,
        0
      ]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        tester.view.padding =
            FakeViewPadding(top: 24, bottom: (16 - inset).clamp(0.0, 16.0));
        await tester.pump(const Duration(milliseconds: 16));
        final overlap = (toolbarY - (844 - inset)).clamp(0.0, inset);
        expect(tester.getRect(note).top, closeTo(original.top - overlap, .1),
            reason: '输入法高度 $inset');
        expect(tester.getRect(note).bottom, lessThanOrEqualTo(844 - inset));
        expect(tester.getTopLeft(content), top);
        expect(tester.getRect(pad).height, closeTo(keypad.height, .1));
        expect(tester.widget<TextField>(note).focusNode, same(field.focusNode));
        expect(find.byType(RecordingActions), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(field.focusNode!.hasFocus, isFalse);
      expect(field.controller!.text, '工资补发');
      expect(tester.getRect(pad), keypad);
      expect(tester.getRect(note), original);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('放弃本次记账？'), findsOneWidget);
    });
  }

  recordingTest('安卓短屏最大高度保留分类操作空间，表单不会溢出', (tester) async {
    SharedPreferences.setMockInitialValues(
        {RecordingKeypadHeight.preferenceKey: 135});
    await open(tester,
        platform: TargetPlatform.android,
        size: const Size(320, 480),
        safeTop: 26,
        safeBottom: 34,
        textScale: 1.4,
        page: const TransactionEditorPage(
            initialKind: 'expense',
            initialAmount: 10,
            initialCurrencyCode: 'USD',
            initialNativeAmount: 72,
            quickAdd: true));
    final pad = find.byType(RecordingKeypad);
    final content = find.byKey(const ValueKey('recording-content'));
    expect(tester.getSize(content).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(pad).height, lessThan(4 * 48 * 1.35 + 15));
    expect(tester.getBottomRight(pad).dy, closeTo(480 - 34 - 12, .1));
    final note = find.byKey(const ValueKey('recording-note'));
    await tester.enterText(note, '短屏');
    tester.view.viewInsets = const FakeViewPadding(bottom: 316);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getRect(note).bottom, lessThanOrEqualTo(480 - 316));
    expect(tester.takeException(), isNull);
  });

  recordingTest('安卓空白备注的首次返回只收起输入法', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    final note = find.byKey(const ValueKey('recording-note'));
    await tester.tap(note);
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(note, findsOneWidget);
    expect(tester.widget<TextField>(note).focusNode!.hasFocus, isFalse);
    expect(find.text('放弃本次记账？'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  recordingTest('原位备注的首次返回收起键盘，第二次返回才确认放弃草稿', (tester) async {
    await open(tester);
    await key(tester, '3');
    await key(tester, '2');
    await category(tester, foodId);
    await category(tester, lunchId);
    final note = find.byKey(const ValueKey('recording-note'));
    await tester.enterText(note, '保留原位备注');
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('放弃本次记账？'), findsNothing);
    expect(find.text('保留原位备注'), findsOneWidget);
    expect(find.byKey(const ValueKey('recording-key-7')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('放弃本次记账？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('保留原位备注'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(tester.takeException(), isNull);
  });

  recordingTest('更多分类返回保留金额；切换收入后保存使用收入分类', (tester) async {
    await open(tester);
    await key(tester, '3');
    await key(tester, '2');
    await tester
        .ensureVisible(find.byKey(const ValueKey('recording-more-categories')));
    await tester.tap(find.byKey(const ValueKey('recording-more-categories')));
    await tester.pumpAndSettle();
    final other = find.descendant(
        of: find.byType(BottomSheet), matching: find.text('其他'));
    expect(other, findsOneWidget);
    await tester.tap(other);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(BottomSheet), matching: find.text('确定')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '32.00');
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .categoryId,
        incomeId);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.type, 'income');
    expect(saved.categoryId, incomeId);
    expect(saved.amount, 32);
    expect(tester.takeException(), isNull);
  });

  recordingTest('记账页切换快捷分类列数并保留草稿与账单标记', (tester) async {
    final home = (await repo.getAllCategories())
        .singleWhere((category) => category.name == '居家');
    SharedPreferences.setMockInitialValues({'recording_category_columns': 4});
    final homeChild = await repo.createSubCategory(
        parentId: home.id, name: '家居用品', kind: 'expense', icon: 'home');
    await open(tester);
    final l = AppLocalizations.of(tester.element(find.byType(RecordingHeader)));
    final first = find.byKey(ValueKey('recording-category-$foodId'));
    final fifth = find.byKey(ValueKey('recording-category-${home.id}'));
    final sixth = find.widgetWithText(RecordingCategoryTile, '娱乐');
    final more = find.byKey(const ValueKey('recording-more-categories'));
    final dialog = find.byType(BeeDialog);
    final amount = find.byKey(const ValueKey('recording-amount'));
    final note = find.byKey(const ValueKey('recording-note'));

    expect(
        tester.getTopLeft(fifth).dy, greaterThan(tester.getTopLeft(first).dy));
    expect(
        find.descendant(
            of: more, matching: find.text(l.v4RecordingMoreCategories)),
        findsOneWidget);
    await key(tester, '3');
    await key(tester, '2');
    await tester.enterText(note, '切换前的备注');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await category(tester, foodId);
    await category(tester, lunchId);
    await category(tester, foodId);

    await tester.tap(find.byTooltip(l.txFlagMoreOptions));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: dialog, matching: find.text(l.v4RecordingCategoryColumns)),
        findsOneWidget);
    expect(find.text(l.v4RecordingCategoryColumnsFour), findsOneWidget);
    await tester
        .tap(find.widgetWithText(SwitchListTile, l.txFlagExcludeFromBudget));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.v4RecordingCategoryColumnsFive));
    await tester.pumpAndSettle();
    expect(
        (await SharedPreferences.getInstance())
            .getInt('recording_category_columns'),
        5);
    await tester
        .tap(find.descendant(of: dialog, matching: find.text(l.commonConfirm)));
    await tester.pumpAndSettle();

    expect(
        tester.getTopLeft(fifth).dy, closeTo(tester.getTopLeft(first).dy, .01));
    expect(
        tester.getTopLeft(sixth).dy, greaterThan(tester.getTopLeft(fifth).dy));
    expect(more.hitTestable(), findsOneWidget);
    expect(find.descendant(of: more, matching: find.text(l.commonMore)),
        findsOneWidget);
    expect(tester.widget<Text>(amount).data, '32.00');
    expect(tester.widget<TextField>(note).controller!.text, '切换前的备注');

    await category(tester, home.id);
    final children =
        find.byKey(const ValueKey('recording-subcategories-scroll'));
    final child = find.byKey(ValueKey('recording-category-$homeChild'));
    expect(child.hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(children).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(fifth).dy));
    expect(tester.getBottomLeft(children).dy,
        lessThanOrEqualTo(tester.getTopLeft(sixth).dy));
    await category(tester, home.id);

    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.amount, 32);
    expect(saved.note, '切换前的备注');
    expect(saved.categoryId, home.id);
    expect(saved.excludeFromBudget, isTrue);
    expect(tester.takeException(), isNull);
  });

  recordingTest('快捷分类在 320 宽大字号下用五列，更窄时回四列，收入共用偏好', (tester) async {
    SharedPreferences.setMockInitialValues({
      'auto_sync': false,
      'recording_category_columns': 5,
    });
    for (var index = 1; index <= 5; index++) {
      await repo.createCategory(
          name: '收入分类$index', kind: 'income', sortOrder: index);
    }
    await open(tester, size: const Size(320, 568), textScale: 1.4);
    final l = AppLocalizations.of(tester.element(find.byType(RecordingHeader)));
    final grid = find.byType(RecordingCategorySection);
    final tiles =
        find.descendant(of: grid, matching: find.byType(RecordingCategoryTile));
    final more = find.byKey(const ValueKey('recording-more-categories'));

    void expectLayout(int columns, String moreLabel) {
      final firstRowTop = tester.getTopLeft(tiles.first).dy;
      final firstRowTiles = tiles.evaluate().where((element) {
        final tile = find.byWidget(element.widget);
        return (tester.getTopLeft(tile).dy - firstRowTop).abs() < .01;
      });
      expect(firstRowTiles, hasLength(columns));
      expect(tester.getSize(tiles.first).width,
          greaterThanOrEqualTo(kMinInteractiveDimension));
      expect(more.hitTestable(), findsOneWidget);
      expect(find.descendant(of: more, matching: find.text(moreLabel)),
          findsOneWidget);
    }

    expectLayout(5, l.commonMore);
    // 九个支出分类加「更多」能填满两行，短屏裁减时也应按整行减。
    expect(tiles.evaluate().length, anyOf(5, 10));
    final semantics = tester.ensureSemantics();
    try {
      await tester.pump();
      expect(
          find.bySemanticsLabel(l.v4RecordingMoreCategories), findsOneWidget);
    } finally {
      semantics.dispose();
    }
    tester.view.physicalSize = const Size(296, 568);
    await tester.pumpAndSettle();
    expectLayout(4, l.v4RecordingMoreCategories);

    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.categoryIncome));
    await tester.pumpAndSettle();
    expect(
        find.byKey(ValueKey('recording-category-$incomeId')), findsOneWidget);
    expectLayout(5, l.commonMore);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.byType(BeeCategoryPicker), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('三种分类排序共用主网格和更多分类，保留草稿并在下一笔更新', (tester) async {
    final categories = await repo.getAllCategories();
    final shopping = categories.singleWhere((c) => c.name == '购物').id;
    final transport = categories.singleWhere((c) => c.name == '交通').id;
    final coffee = await repo.createSubCategory(
        parentId: foodId, name: '咖啡', kind: 'expense');
    Future<void> seed(int categoryId, int day) async {
      await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 1,
        categoryId: categoryId,
        happenedAt: DateTime(2025, 1, day),
      );
    }

    await seed(lunchId, 1);
    await seed(lunchId, 2);
    await seed(coffee, 16);
    for (var day = 3; day < 7; day++) {
      await seed(shopping, day);
    }
    await seed(transport, 20);

    await open(tester);
    final header = find.byType(RecordingHeader);
    final editor = find.byType(AmountEditorSheet);
    final dialog = find.byType(BeeDialog);
    final note = find.byKey(const ValueKey('recording-note'));
    final amount = find.byKey(const ValueKey('recording-amount'));
    final l10n = AppLocalizations.of(tester.element(header));
    final sortControl = find.byType(BeeSegmented<RecordingCategorySort>);

    List<String> parents() => tester
        .widgetList<RecordingCategoryTile>(find.descendant(
            of: find.byType(RecordingCategorySection),
            matching: find.byType(RecordingCategoryTile)))
        .map((tile) => tile.label)
        .toList();
    List<String> children() => tester
        .widget<RecordingSubcategoryGrid>(find.byType(RecordingSubcategoryGrid))
        .items
        .map((item) => item.label)
        .toList();
    Future<void> showOptions() async {
      await tester.tap(find.byTooltip(l10n.txFlagMoreOptions));
      await tester.pumpAndSettle();
      expect(
          find.descendant(
              of: dialog, matching: find.text(l10n.v4RecordingCategorySort)),
          findsOneWidget);
    }

    Future<void> chooseSort(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(
          find.descendant(of: dialog, matching: find.text(l10n.commonConfirm)));
      await tester.pumpAndSettle();
    }

    expect(parents().take(3), ['餐饮', '饮品', '交通']);
    await capture(tester, 'category-sort-custom');
    await key(tester, '3');
    await key(tester, '2');
    await tester.enterText(note, '分类排序前的草稿');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await category(tester, foodId);
    await category(tester, lunchId);

    await showOptions();
    expect(
        tester.widget<BeeSegmented<RecordingCategorySort>>(sortControl).value,
        RecordingCategorySort.custom);
    await capture(tester, 'category-sort-options');
    await chooseSort(l10n.v4RecordingCategorySortCount);
    expect(parents().take(3), ['购物', '餐饮', '交通']);
    expect(children(), ['午餐', '咖啡']);
    await capture(tester, 'category-sort-count');

    await showOptions();
    await chooseSort(l10n.v4RecordingCategorySortRecent);
    expect(parents().take(3), ['交通', '餐饮', '购物']);
    expect(children(), ['咖啡', '午餐']);
    expect(tester.widget<AmountEditorSheet>(editor).categoryId, lunchId);
    expect(tester.widget<Text>(amount).data, '32.00');
    expect(tester.widget<TextField>(note).controller!.text, '分类排序前的草稿');
    await capture(tester, 'category-sort-recent');

    await press(tester, 'recording-more-categories');
    await tester.pumpAndSettle();
    final picker =
        tester.widget<BeeCategoryPicker>(find.byType(BeeCategoryPicker));
    expect(picker.items.take(3).map((item) => item.label), ['交通', '餐饮', '购物']);
    expect(picker.items[1].children.map((item) => item.label), ['咖啡', '午餐']);
    await capture(tester, 'category-sort-full-picker');
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(tester.element(editor));
    await seed(shopping, 31);
    container.read(syncGenerationProvider.notifier).state++;
    await tester.pumpAndSettle();
    expect(parents().take(3), ['交通', '餐饮', '购物']);

    await press(tester, 'recording-save-next');
    await tester.pumpAndSettle();
    expect(parents().take(3), ['餐饮', '购物', '交通']);
    expect(tester.widget<AmountEditorSheet>(editor).categoryId, lunchId);
    await capture(tester, 'category-sort-next');
    final transactions = await db.select(db.transactions).get();
    final saved = transactions.singleWhere((tx) => tx.note == '分类排序前的草稿');
    expect(saved.categoryId, lunchId);
    expect(saved.amount, 32);
    expect(transactions.length, 10);
    expect(
        (await SharedPreferences.getInstance())
            .getString(RecordingCategorySortPreference.preferenceKey),
        'recent');

    await showOptions();
    await chooseSort(l10n.v4RecordingCategorySortCustom);
    expect(parents().take(3), ['餐饮', '饮品', '交通']);
    expect(tester.takeException(), isNull);
  });

  for (final (locale, heading, custom, frequency, recent) in const [
    (Locale('en'), 'Category order', 'Custom', 'By count', 'Recent'),
    (Locale('zh', 'TW'), '分類排序', '自訂', '按筆數', '最近使用'),
  ]) {
    recordingTest('分类排序在 ${locale.toLanguageTag()} 窄屏大字号下可操作', (tester) async {
      SharedPreferences.setMockInitialValues({
        'auto_sync': false,
        RecordingCategorySortPreference.preferenceKey: 'recent',
      });
      await open(
        tester,
        page: const TransactionEditorPage(initialKind: 'income'),
        size: const Size(320, 568),
        textScale: 1.4,
        brightness: Brightness.dark,
        locale: locale,
      );
      final l10n =
          AppLocalizations.of(tester.element(find.byType(RecordingHeader)));
      await tester.tap(find.byTooltip(l10n.txFlagMoreOptions));
      await tester.pumpAndSettle();
      expect(find.text(heading), findsOneWidget);
      final sort = find.byType(BeeSegmented<RecordingCategorySort>);
      expect(tester.widget<BeeSegmented<RecordingCategorySort>>(sort).value,
          RecordingCategorySort.recent);
      for (final label in [custom, frequency, recent]) {
        final choice = find.descendant(of: sort, matching: find.text(label));
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        expect(choice.hitTestable(), findsOneWidget);
      }
      await capture(tester, 'category-sort-${locale.toLanguageTag()}-compact');
      final byCount = find.descendant(of: sort, matching: find.text(frequency));
      await tester.ensureVisible(byCount);
      await tester.tap(byCount);
      await tester.pumpAndSettle();
      expect(tester.widget<BeeSegmented<RecordingCategorySort>>(sort).value,
          RecordingCategorySort.count);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [const Size(398, 844), const Size(320, 568)]) {
    recordingTest('更多分类选中末尾二级后完整露出，表单与键盘保持固定 $size', (tester) async {
      for (var i = 0; i < 6; i++) {
        await repo.createCategory(
            name: '补充分类$i', kind: 'expense', sortOrder: 30 + i);
      }
      final parent = await repo.createCategory(
          name: '末项父类', kind: 'expense', sortOrder: 999);
      final child = await repo.createSubCategory(
          parentId: parent, name: '末项子类', kind: 'expense', icon: 'coffee');
      await open(tester, size: size);
      final details = find.byKey(const ValueKey('recording-details'));
      final save = find.byKey(const ValueKey('recording-save'));
      final detailsRect = tester.getRect(details),
          saveRect = tester.getRect(save);
      await tester.ensureVisible(
          find.byKey(const ValueKey('recording-more-categories')));
      await tester.tap(find.byKey(const ValueKey('recording-more-categories')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(BottomSheet), matching: find.byType(TextField)),
          '末项子类');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(RecordingSubcategoryChip, '末项子类'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet), matching: find.text('确定')));
      await tester.pumpAndSettle();
      final categoryArea =
          tester.getRect(find.byKey(const ValueKey('recording-content')));
      final selected =
          tester.getRect(find.byKey(ValueKey('recording-category-$child')));
      expect(selected.top, greaterThanOrEqualTo(categoryArea.top - .1));
      expect(selected.bottom, lessThanOrEqualTo(categoryArea.bottom + .1));
      expect(tester.getRect(details), detailsRect);
      expect(tester.getRect(save), saveRect);
      expect(tester.takeException(), isNull);
    });
  }

  recordingTest('五列分类区可滚动超过二十五项，键盘和保存固定', (tester) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(RecordingCategoryColumns.preferenceKey, 5);
    for (var i = 0; i < 34; i++) {
      await repo.createCategory(
          name: '补充分类$i', kind: 'expense', sortOrder: 30 + i);
    }
    await open(tester, size: const Size(398, 844), textScale: 1.4);
    final more = find.byKey(const ValueKey('recording-more-categories'));
    final dock = find.byKey(const ValueKey('recording-dock'));
    final viewport = find.descendant(
        of: find.byKey(const ValueKey('recording-categories-scroll')),
        matching: find.byType(Scrollable));
    expect(more.hitTestable(), findsOneWidget);
    final dockPosition = tester.getRect(dock);
    final last = find.widgetWithText(RecordingCategoryTile, '补充分类33');
    await tester.scrollUntilVisible(last, 140, scrollable: viewport);
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(tester.widget<RecordingCategoryTile>(last).selected, isTrue);
    expect(tester.getRect(dock), dockPosition);
    await capture(tester, 'category-grid-scrolled');

    // The integrated bottom row frees another 49 dp before the fallback is needed.
    tester.view.physicalSize = const Size(320, 396);
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('recording-details')),
            matching: more),
        findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.byType(BeeCategoryPicker), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('收入默认账户延迟返回，先点分类输入金额仍存入收入账户', (tester) async {
    final expense =
        await repo.createAccount(ledgerId: 1, name: '支出默认', currency: 'CNY');
    final income =
        await repo.createAccount(ledgerId: 1, name: '收入默认', currency: 'CNY');
    final pending = Completer<int?>();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_expense_account_id', expense);
    await open(tester, accountsEnabled: true, incomeDefault: pending.future);
    expect(find.text('支出默认'), findsOneWidget);
    await tester.tap(find.text('收入'));
    await tester.pump();
    await category(tester, incomeId);
    await key(tester, '7');
    expect(find.text('支出默认'), findsNothing);
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .canSubmit,
        isFalse);
    pending.complete(income);
    await tester.pumpAndSettle();
    expect(find.text('收入默认'), findsOneWidget);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.type, 'income');
    expect(saved.accountId, income);
    expect(saved.amount, 7);
  });

  recordingTest('快速切回支出，迟到的收入默认账户不会覆盖最新选择', (tester) async {
    final expense =
        await repo.createAccount(ledgerId: 1, name: '支出默认', currency: 'CNY');
    final income =
        await repo.createAccount(ledgerId: 1, name: '收入默认', currency: 'CNY');
    final pending = Completer<int?>();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_expense_account_id', expense);
    await open(tester, accountsEnabled: true, incomeDefault: pending.future);
    await tester.tap(find.text('收入'));
    await tester.pump();
    await tester.tap(find.text('支出'));
    await tester.pumpAndSettle();
    pending.complete(income);
    await tester.pumpAndSettle();
    expect(find.text('支出默认'), findsOneWidget);
    expect(find.text('收入默认'), findsNothing);
  });

  recordingTest('转账延迟加载时保留可用金额键盘，失败只替换账户区', (tester) async {
    final pending = Completer<List<Account>>();
    await open(tester, transferAccounts: pending.future);
    await key(tester, '3');
    final keyboard = tester.getRect(find.byType(RecordingKeypad));
    await tester.tap(find.text('转账'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await key(tester, '2');
    pending.completeError(StateError('fixture'));
    await tester.pumpAndSettle();
    expect(find.text('重试'), findsOneWidget);
    expect(tester.getRect(find.byType(RecordingKeypad)), keyboard);
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .canSubmit,
        isFalse);
    await tester.tap(find.text('支出'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '32.00');
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  recordingTest('空白收支切换使用对应默认账户，已有金额草稿保留账户', (tester) async {
    final expenseAccount =
        await repo.createAccount(ledgerId: 1, name: '支出默认', currency: 'CNY');
    final incomeAccount =
        await repo.createAccount(ledgerId: 1, name: '收入默认', currency: 'CNY');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_expense_account_id', expenseAccount);
    await prefs.setInt('default_income_account_id', incomeAccount);
    await open(tester, accountsEnabled: true);
    expect(find.text('支出默认'), findsOneWidget);
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(find.text('收入默认'), findsOneWidget);
    expect(find.byType(BeeDialog), findsNothing);
    await tester.tap(find.text('支出'));
    await tester.pumpAndSettle();
    expect(find.text('支出默认'), findsOneWidget);
    await key(tester, '7');
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(find.text('支出默认'), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '7.00');
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(tester.takeException(), isNull);
  });

  recordingTest('明确选择不设置账户后，空白切换类型也不会补入默认账户', (tester) async {
    final incomeAccount =
        await repo.createAccount(ledgerId: 1, name: '收入默认', currency: 'CNY');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_income_account_id', incomeAccount);
    await open(tester, accountsEnabled: true);
    final l10n =
        AppLocalizations.of(tester.element(find.byType(TransactionEditorPage)));
    await tester.tap(find.text(l10n.accountNone));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.accountNone).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.accountNone), findsOneWidget);
    expect(find.text('收入默认'), findsNothing);
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(tester.takeException(), isNull);
  });

  recordingTest('切换同币种账本保留草稿，跨币种只清空金额', (tester) async {
    await db.customStatement(
        "INSERT INTO ledgers (id,name,currency) VALUES(2,'美元旅行','USD'),(3,'家庭账本','CNY')");
    await open(tester);
    final initial = tester.state<AmountEditorSheetState>(
        find.byType(AmountEditorSheet)).modeDraft.date;
    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '7');
    final note = find.byKey(const ValueKey('recording-note'));
    await tester.enterText(note, '补录午餐');
    await press(tester, 'recording-date');
    await tester.pumpAndSettle();
    await tester.tap(find.text('昨天'));
    await tester.pumpAndSettle();
    await press(tester, 'recording-datetime-confirm');
    await tester.pumpAndSettle();
    final yesterday = DateUtils.addDaysToDate(DateTime.now(), -1);

    Future<void> switchLedger(String from, String to) async {
      await openLedgerPicker(tester, from);
      await tester.tap(find.text(to));
      await tester.pumpAndSettle();
    }

    String? amount() => tester
        .widget<Text>(find.byKey(const ValueKey('recording-amount')))
        .data;
    await switchLedger('日常生活', '家庭账本');
    expect(amount(), '7.00');
    expect(tester.widget<TextField>(note).controller!.text, '补录午餐');
    expect(find.textContaining('昨天'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);

    await switchLedger('家庭账本', '美元旅行');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(amount(), '7.00');
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .ledgerId,
        3);
    await switchLedger('家庭账本', '美元旅行');
    await press(tester, 'recording-ledger-confirm');
    await tester.pumpAndSettle();
    expect(find.text(r'US$'), findsOneWidget);
    expect(amount(), '0.00');
    expect(tester.widget<TextField>(note).controller!.text, '补录午餐');
    expect(find.textContaining('昨天'), findsOneWidget);
    await key(tester, '9');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.ledgerId, 2);
    expect(saved.currencyCode, 'USD');
    expect(saved.amount, 9);
    expect(saved.nativeAmount, 9);
    expect(saved.categoryId, lunchId);
    expect(saved.note, '补录午餐');
    expect(DateUtils.dateOnly(saved.happenedAt), yesterday);
    expect(saved.happenedAt.hour, initial.hour);
    expect(saved.happenedAt.minute, initial.minute);
    expect(tester.takeException(), isNull);
  });

  recordingTest('从日期快捷入口补录，再记一笔沿用日期并清除单笔时间', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    expect(find.byKey(const ValueKey('recording-time')), findsNothing);
    await press(tester, 'recording-date');
    await tester.pumpAndSettle();
    final sheet = tester.element(find.byType(BottomSheet));
    expect(find.byType(BeeTimeWheels), findsOneWidget);
    expect(find.byKey(const ValueKey('recording-datetime-tabs')), findsNothing);
    expect(find.byType(CalendarDatePicker), findsOneWidget);
    await capture(tester, 'date-presets');
    await tester.tap(find.text('昨天'));
    await tester.pumpAndSettle();
    final yesterday = DateUtils.addDaysToDate(DateTime.now(), -1);
    expect(
        tester
            .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
            .initialDate,
        yesterday);

    expect(tester.element(find.byType(BottomSheet)), same(sheet));
    expect(find.byType(BeeTimeWheels), findsOneWidget);
    expect(find.text('仅保留日期'), findsOneWidget);
    final wheels = find.descendant(
        of: find.byType(BeeTimeWheels),
        matching: find.byType(ListWheelScrollView));
    final hours = tester.widget<ListWheelScrollView>(wheels.first).controller!
        as FixedExtentScrollController;
    final minutes = tester.widget<ListWheelScrollView>(wheels.last).controller!
        as FixedExtentScrollController;
    // Always change the value, even when the real clock shows 18:35.
    final hour = hours.selectedItem == 18 ? 17 : 18;
    hours.jumpToItem(hour);
    await tester.pumpAndSettle();
    minutes.jumpToItem(35);
    await tester.pumpAndSettle();
    await capture(tester, 'optional-time');
    expect(
        tester
            .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
            .initialDate,
        yesterday);
    expect(tester.widget<BeeTimeWheels>(find.byType(BeeTimeWheels)).value,
        TimeOfDay(hour: hour, minute: 35));
    expect(tester.element(find.byType(BottomSheet)), same(sheet));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    final date = find.byKey(const ValueKey('recording-date'));
    expect(find.descendant(of: date, matching: find.textContaining('$hour:35')),
        findsOneWidget);

    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '7');
    await press(tester, 'recording-save-next');
    await tester.pumpAndSettle();
    expect(find.text('昨天'), findsOneWidget);
    expect(find.descendant(of: date, matching: find.textContaining('$hour:35')),
        findsNothing);

    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '8');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = await db.select(db.transactions).get();
    expect(saved, hasLength(2));
    expect(saved[0].happenedAt,
        DateTime(yesterday.year, yesterday.month, yesterday.day, hour, 35));
    expect(saved[1].happenedAt, yesterday);
    expect(tester.takeException(), isNull);
  });

  recordingTest('安卓合并日期时间：预填秒数保留，取消不生效，仅日期需确认', (tester) async {
    final original = DateTime(2023, 3, 18, 12, 36, 19, 321);
    await open(tester,
        platform: TargetPlatform.android,
        page: TransactionEditorPage(
            initialKind: 'expense', initialDate: original));
    DateTime draft() => tester
        .state<AmountEditorSheetState>(find.byType(AmountEditorSheet))
        .modeDraft
        .date;
    Future<void> action(String key) async {
      await press(tester, key);
      await tester.pumpAndSettle();
    }

    Future<void> choose(String text) async {
      await tester.tap(find.descendant(
          of: find.byType(BottomSheet), matching: find.text(text)));
      await tester.pumpAndSettle();
    }

    await action('recording-date');
    await action('recording-datetime-confirm');
    expect(draft(), original);
    await action('recording-date');
    await choose('昨天');
    await choose('仅保留日期');
    expect(draft(), original);
    await action('recording-datetime-cancel');
    expect(draft(), original);
    await action('recording-date');
    await choose('昨天');
    await action('recording-datetime-confirm');
    final yesterday = DateUtils.addDaysToDate(DateTime.now(), -1);
    final withTime =
        yesterday.copyWith(hour: 12, minute: 36, second: 19, millisecond: 321);
    expect(draft(), withTime);
    await action('recording-date');
    await choose('仅保留日期');
    expect(draft(), withTime);
    await action('recording-datetime-confirm');
    expect(draft(), yesterday);
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  recordingTest('安卓合并日期时间：减动小屏大字可设置时间，返回不改日期', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester,
        platform: TargetPlatform.android,
        size: const Size(320, 568),
        safeTop: 20,
        safeBottom: 34,
        textScale: 1.4,
        brightness: Brightness.dark);
    final original = tester
        .state<AmountEditorSheetState>(find.byType(AmountEditorSheet))
        .modeDraft
        .date;
    await press(tester, 'recording-date');
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('recording-datetime-confirm'));
    final before = tester.getRect(button);
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(find.text('昨天'));
    await tester.pumpAndSettle();
    expect(find.byType(BeeTimeWheels), findsOneWidget);
    await tester.tap(find.text('仅保留日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加时间'));
    await tester.pumpAndSettle();
    expect(tester.getRect(button), before);
    expect(find.byType(BeeTimeWheels), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(
        tester
            .state<AmountEditorSheetState>(find.byType(AmountEditorSheet))
            .modeDraft
            .date,
        original);
  });

  recordingTest('安卓新建使用当前时间，日期上滑一步到明天且保留时分秒', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    final state =
        tester.state<AmountEditorSheetState>(find.byType(AmountEditorSheet));
    final initial = state.modeDraft.date;
    expect(DateTime.now().difference(initial).abs(),
        lessThan(const Duration(minutes: 1)));
    final date = find.byKey(const ValueKey('recording-date'));
    final bounds = tester.getRect(date);
    final label = find.descendant(of: date, matching: find.byType(Text));
    final y = tester.getCenter(label).dy;
    final finger = await tester.startGesture(bounds.center);
    await finger.moveBy(const Offset(0, -84));
    await tester.pump();
    expect(state.modeDraft.date, initial);
    expect(tester.getRect(date), bounds);
    expect(tester.getCenter(label).dy, lessThan(y));
    await finger.up();
    await tester.pump();
    expect(tester.getCenter(label).dy, greaterThan(y));
    await tester.pumpAndSettle();
    expect(tester.getCenter(label).dy, y);
    expect(state.modeDraft.date, initial.copyWith(day: initial.day + 1));
    expect(find.descendant(of: date, matching: find.textContaining('明天')),
        findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  recordingTest('安卓日期下滑跨月回到闰日，保存保留原时分秒', (tester) async {
    final original = DateTime(2024, 3, 1, 12, 34, 56);
    await open(tester,
        platform: TargetPlatform.android,
        page: TransactionEditorPage(
            initialKind: 'expense', initialDate: original));
    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '9');
    await tester.drag(
        find.byKey(const ValueKey('recording-date')), const Offset(0, 84));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final tx = (await db.select(db.transactions).get()).single;
    expect(tx.amount, 9);
    expect(tx.happenedAt, DateTime(2024, 2, 29, 12, 34, 56));
  });

  recordingTest('非安卓记账保留原日期快捷键和独立时钟', (tester) async {
    await open(tester, platform: TargetPlatform.iOS);
    await press(tester, 'recording-date');
    await tester.pumpAndSettle();
    await tester.tap(find.text('昨天'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('昨天'), findsOneWidget);
    await press(tester, 'recording-time');
    await tester.pumpAndSettle();
    expect(find.byType(BeeTimeWheels), findsOneWidget);
    expect(find.byKey(const ValueKey('recording-datetime-tabs')), findsNothing);
  });

  recordingTest('外币编辑保留原汇率快照；取消返回保留草稿', (tester) async {
    final id = await repo.addTransaction(
        ledgerId: 1,
        type: 'expense',
        amount: 12,
        categoryId: lunchId,
        happenedAt: DateTime(2026, 10, 20),
        note: '原备注',
        currencyCode: 'USD',
        nativeAmount: 86.4);
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            editingTransactionId: id,
            initialCategoryId: lunchId,
            initialAmount: 12,
            initialNote: '原备注',
            initialCurrencyCode: 'USD',
            initialNativeAmount: 86.4,
            initialDate: DateTime(2026, 10, 20)));
    expect(find.textContaining('≈ ¥86.40'), findsOneWidget);
    expect(find.text('USD'), findsOneWidget);
    expect(find.byType(RecordingCurrencyControl), findsNothing);
    await tester.tap(find.byTooltip('更多选项'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recording-ledger')), findsNothing);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('recording-note')));
    await tester.enterText(find.byKey(const ValueKey('recording-note')), '新备注');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('放弃本次记账？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('新备注'), findsOneWidget);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.id, id);
    expect(saved.currencyCode, 'USD');
    expect(saved.nativeAmount, 86.4);
    expect(saved.note, '新备注');
    expect(tester.takeException(), isNull);
  });

  for (final snapshot in [12.0, 85.23456789]) {
    recordingTest('仅编辑备注保留美元历史快照 $snapshot，包括汇率为一的情况', (tester) async {
      final id = await repo.addTransaction(
          ledgerId: 1,
          type: 'expense',
          amount: 12,
          categoryId: lunchId,
          happenedAt: DateTime(2026, 10, 20),
          currencyCode: 'USD',
          nativeAmount: snapshot);
      await open(tester,
          page: TransactionEditorPage(
              initialKind: 'expense',
              editingTransactionId: id,
              initialCategoryId: lunchId,
              initialAmount: 12,
              initialCurrencyCode: 'USD',
              initialNativeAmount: snapshot,
              initialDate: DateTime(2026, 10, 20)));
      await tester.enterText(
          find.byKey(const ValueKey('recording-note')), '只改备注');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await press(tester, 'recording-save');
      await tester.pumpAndSettle();
      final row = (await db.select(db.transactions).get()).single;
      expect(row.id, id);
      expect(row.amount, 12);
      expect(row.nativeAmount, closeTo(snapshot, .00000000001));
      expect(row.note, '只改备注');
      expect(tester.takeException(), isNull);
    });
  }

  recordingTest('共享账本分类使用 Owner 镜像和二级图标，不混入个人分类', (tester) async {
    await db.customStatement(
        "UPDATE ledgers SET is_shared = 1, my_role = 'editor', sync_id = 'shared-1' WHERE id = 1");
    await db.customStatement(
        "INSERT INTO shared_ledger_categories (ledger_sync_id, sync_id, name, kind, icon, level, sort_order, updated_at) VALUES ('shared-1', 'parent', '共享餐饮', 'expense', 'restaurant', 1, 0, 1792713600)");
    await db.customStatement(
        "INSERT INTO shared_ledger_categories (ledger_sync_id, sync_id, name, kind, icon, level, parent_sync_id, sort_order, updated_at) VALUES ('shared-1', 'child', '共享午餐', 'expense', 'restaurant', 2, 'parent', 1, 1792713600)");
    await open(tester);
    expect(find.text('餐饮'), findsNothing);
    expect(
        tester
            .widget<AmountEditorSheet>(find.byType(AmountEditorSheet))
            .categorySyncId,
        'parent');
    await category(tester, syntheticIdForSyncId('parent'));
    expect(find.text('共享午餐'), findsOneWidget);
    await category(tester, syntheticIdForSyncId('child'));
    await key(tester, '5');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.categoryId, isNull);
    expect(saved.categorySyncIdOverride, 'child');
    expect(tester.takeException(), isNull);
  });

  recordingTest('币种弹窗联动账户，横排标签多选与折算真实保存', (tester) async {
    await (await SharedPreferences.getInstance())
        .setBool('recordingMultiCurrencyEnabled', true);
    final cnyAccount =
        await repo.createAccount(ledgerId: 1, name: '人民币现金', currency: 'CNY');
    final usdAccount =
        await repo.createAccount(ledgerId: 1, name: '美元现金', currency: 'USD');
    final work = await repo.createTag(name: '工作日', color: '#C99A12');
    final travel = await repo.createTag(name: '旅行', color: '#20A1A1');
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '7.2');
    await open(tester,
        accountsEnabled: true,
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialAccountId: cnyAccount));
    await key(tester, '1');
    await key(tester, '0');
    await tester.tap(find.text('CNY'));
    await tester.pumpAndSettle();
    final search = find.descendant(
        of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(search, 'USD');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('(USD)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('recording-account')));
    await tester.tap(find.byKey(const ValueKey('recording-account')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<AccountSelector>(find.byType(AccountSelector))
            .selectedAccountId,
        isNull);
    expect(
        tester
            .widget<AccountSelector>(find.byType(AccountSelector))
            .filterCurrency,
        'USD');
    expect(find.textContaining('≈ ¥72.00'), findsOneWidget);
    await tester.ensureVisible(find.text('美元现金'));
    await tester.tap(find.text('美元现金'));
    await tester.pumpAndSettle();
    await category(tester, foodId);
    await category(tester, lunchId);
    await tester.ensureVisible(find.byTooltip('选择标签'));
    await tester.tap(find.byTooltip('选择标签'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('工作日'));
    await tester.tap(find.text('旅行'));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await category(tester, foodId);
    await tester.drag(
        find.byKey(const ValueKey('recording-content')), const Offset(0, 1000));
    await tester.pumpAndSettle();
    await capture(tester, 'foreign-currency-tags');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.currencyCode, 'USD');
    expect(saved.nativeAmount, 72);
    expect(saved.accountId, usdAccount);
    expect((await repo.getTagsForTransaction(saved.id)).map((tag) => tag.id),
        unorderedEquals([work, travel]));
    expect(tester.takeException(), isNull);
  });

  for (final color in <String?>['#CC6600', '80336699', null, 'not-hex']) {
    recordingTest('表单紧凑BeeTag保留真实标签全名及颜色回退 $color', (tester) async {
      const name = '一个需要保留完整语义的很长标签名称';
      final tagId = await repo.createTag(name: name, color: color);
      await open(tester,
          size: const Size(320, 568),
          textScale: 1.4,
          page: TransactionEditorPage(
              initialKind: 'expense', quickAdd: true, initialTagIds: [tagId]));
      final chip = tester.widget<BeeTag>(find.byType(BeeTag).first);
      expect(chip.compact, isTrue);
      expect(chip.tag.label, name);
      expect(chip.tag.id, '$tagId');
      final expected = color == '#CC6600'
          ? const Color(0xffcc6600)
          : color == '80336699'
              ? const Color(0x80336699)
              : Theme.of(tester.element(find.byType(BeeTag).first))
                  .colorScheme
                  .primary;
      expect(chip.tag.color, expected);
      expect(find.byTooltip(name), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('recording-tags')));
      await tester.pumpAndSettle();
      expect(find.byType(BeeTagPicker), findsOneWidget);
      expect((await db.select(db.transactions).get()), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  recordingTest('保存期间防连点，后续写入失败可重试且不重复创建账单', (tester) async {
    final failing = RetryRecordingRepository(db);
    repo = failing;
    final tagId = await repo.createTag(name: '工作日');
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'expense', quickAdd: true, initialTagIds: [tagId]));
    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '8');
    await press(tester, 'recording-save');
    for (var i = 0; i < 30 && !failing.started.isCompleted; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(failing.started.isCompleted, isTrue);
    expect(
        tester
            .widget<BeePressable>(find.byKey(const ValueKey('recording-save')))
            .onTap,
        isNull);
    await tester.tap(find.byKey(const ValueKey('recording-save')),
        warnIfMissed: false);
    failing.release.complete();
    await tester.pumpAndSettle();
    expect(find.text('保存失败，请重试'), findsOneWidget);
    expect(find.byType(AmountEditorSheet), findsOneWidget);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final transactions = await db.select(db.transactions).get();
    expect(transactions, hasLength(1));
    expect((await repo.getTagsForTransaction(transactions.single.id)).single.id,
        tagId);
    expect(find.text('打开记账'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('减法、除法和清空不丢分类选择', (tester) async {
    await open(tester);
    await category(tester, foodId);
    await category(tester, lunchId);
    for (final digit in ['2', '0', '-', '5']) {
      await key(tester, digit);
    }
    await press(tester, 'recording-equals');
    await tester.pump();
    await key(tester, '÷');
    await key(tester, '3');
    await press(tester, 'recording-equals');
    await tester.pump();
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '5.00');
    await tester.longPress(find.byKey(const ValueKey('recording-key-⌫')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '0.00');
    await key(tester, '0');
    await key(tester, '.');
    await key(tester, '1');
    await key(tester, '+');
    await key(tester, '0');
    await key(tester, '.');
    await key(tester, '2');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    expect((await db.select(db.transactions).get()).single.amount, .3);
    expect(tester.takeException(), isNull);
  });

  recordingTest('收入负结果退格后保留符号并提示实际入账，直接保存为正数', (tester) async {
    await open(tester,
        page:
            const TransactionEditorPage(initialKind: 'income', quickAdd: true));
    await category(tester, incomeId);
    final hint = find.text('实际入账：¥7.00');
    for (final token in '5-12'.split('')) {
      await key(tester, token);
    }
    expect(hint, findsOneWidget);
    await key(tester, '+');
    expect(find.text('-7.00 +'), findsOneWidget);
    expect(hint, findsOneWidget);
    await key(tester, '⌫');
    expect(find.text('-7.00'), findsOneWidget);
    expect(hint, findsOneWidget);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();

    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.type, 'income');
    expect(saved.categoryId, incomeId);
    expect(saved.currencyCode, 'CNY');
    expect(saved.amount, 7);
    expect(saved.nativeAmount, 7);
  });

  recordingTest('负数继续连算，零和正数恢复原计算提示', (tester) async {
    await open(tester);
    for (final token in '5-12+⌫+'.split('')) {
      await key(tester, token);
    }
    expect(find.text('实际入账：¥7.00'), findsOneWidget);
    await key(tester, '7');
    expect(find.text('= 0.00'), findsOneWidget);
    expect(find.textContaining('实际入账'), findsNothing);
    await key(tester, '⌫');
    await key(tester, '2');
    await key(tester, '0');
    expect(find.text('-7.00 + 20'), findsOneWidget);
    expect(find.text('= 13.00'), findsOneWidget);
    expect(find.textContaining('实际入账'), findsNothing);
  });

  for (final (locale, hint) in [
    (const Locale('zh'), '实际入账：¥7.00'),
    (const Locale('zh', 'TW'), '實際入帳：¥7.00'),
    (const Locale('en'), 'Recorded amount: ¥7.00'),
  ]) {
    recordingTest('小屏负数显示实际入账金额 $locale', (tester) async {
      await open(tester, size: const Size(320, 568), locale: locale);
      for (final token in '5-12+⌫'.split('')) {
        await key(tester, token);
      }
      expect(find.text(hint).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  recordingTest('小屏外币负数同时显示实际入账金额和本位币折算', (tester) async {
    await open(tester,
        size: const Size(320, 568),
        textScale: 1.4,
        page: const TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialAmount: 5,
            initialCurrencyCode: 'USD',
            initialNativeAmount: 36));
    for (final token in '-12+⌫'.split('')) {
      await key(tester, token);
    }
    expect(find.text(r'实际入账：US$7.00').hitTestable(), findsOneWidget);
    expect(find.text('≈ 50.40 CNY').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<void> closeCoveringIme(WidgetTester tester, double inset) async {
    final note = find.byKey(const ValueKey('recording-note'));
    final save = find.byKey(const ValueKey('recording-save'));
    final top = tester.view.physicalSize.height - inset;
    expect(tester.getRect(note).bottom, lessThanOrEqualTo(top));
    expect(tester.getRect(save).top, greaterThan(top));
    expect(find.byType(RecordingActions), findsNothing);
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(note).focusNode!.hasFocus, isFalse);
  }

  for (final scenario in [
    (name: '默认无安全区284键盘', safeTop: 0.0, insets: 284.0),
    (name: '顶部安全区20+284键盘', safeTop: 20.0, insets: 284.0),
    (name: '真实Android状态栏31+284键盘', safeTop: 31.0, insets: 284.0),
    (name: '无安全区300更高键盘', safeTop: 0.0, insets: 300.0),
  ]) {
    recordingTest('小屏外币备注可见，收起后恢复入账金额、折算和保存 ${scenario.name}', (tester) async {
      await open(tester,
          size: const Size(320, 568),
          safeTop: scenario.safeTop,
          textScale: 1.4,
          page: TransactionEditorPage(
              initialKind: 'expense',
              quickAdd: true,
              initialCategoryId: foodId,
              initialAmount: 5,
              initialCurrencyCode: 'USD',
              initialNativeAmount: 36));
      for (final token in '-12'.split('')) {
        await key(tester, token);
      }
      await tester.tap(find.byKey(const ValueKey('recording-note')));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(bottom: scenario.insets);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      final noteField = find.byKey(const ValueKey('recording-note'));
      expect(tester.widget<TextField>(noteField).focusNode!.hasFocus, isTrue);
      await tester.enterText(noteField, '小屏外币备注');
      await tester.pump();
      expect(tester.widget<TextField>(noteField).controller!.text, '小屏外币备注');

      await closeCoveringIme(tester, scenario.insets);

      expect(find.text(r'实际入账：US$7.00').hitTestable(), findsOneWidget);
      final conversion = find.byKey(const ValueKey('recording-conversion'));
      expect(find.text('≈ 50.40 CNY').hitTestable(), findsOneWidget);
      expect(conversion.hitTestable(), findsOneWidget);

      await tester.tap(conversion);
      await tester.pumpAndSettle();
      expect(find.byType(BeeDialog), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  recordingTest('小屏 JPY 账本录入 CNY 负数打开备注键盘时保留可区分的本位币代码', (tester) async {
    await db
        .customStatement("UPDATE ledgers SET currency = 'JPY' WHERE id = 1");
    await open(tester,
        size: const Size(320, 568),
        safeTop: 20,
        textScale: 1.4,
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialCategoryId: foodId,
            initialAmount: 5,
            initialCurrencyCode: 'CNY',
            initialNativeAmount: 100));
    for (final token in '-12'.split('')) {
      await key(tester, token);
    }
    await tester.tap(find.byKey(const ValueKey('recording-note')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 284);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await closeCoveringIme(tester, 284);

    expect(find.text('实际入账：¥7.00').hitTestable(), findsOneWidget);
    final conversionValue =
        find.byKey(const ValueKey('recording-conversion-value'));
    expect(find.text('≈ 140.00 JPY').hitTestable(), findsOneWidget);
    expect(tester.widget<Text>(conversionValue).overflow, TextOverflow.visible);
    expect(tester.takeException(), isNull);
  });

  recordingTest('小屏英文缺失汇率与负数同显打开备注键盘零溢出且右箭头完整', (tester) async {
    await open(tester,
        size: const Size(320, 568),
        safeTop: 20,
        textScale: 1.4,
        locale: const Locale('en'),
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialCategoryId: foodId,
            initialAmount: 5,
            initialCurrencyCode: 'USD',
            initialNativeAmount: 0));
    for (final token in '-12'.split('')) {
      await key(tester, token);
    }
    await tester.tap(find.byKey(const ValueKey('recording-note')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 284);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await closeCoveringIme(tester, 284);

    expect(
        find.text(r'Recorded amount: US$7.00').hitTestable(), findsOneWidget);
    final rateValue = find.byKey(const ValueKey('recording-conversion-value'));
    expect(find.text('Rate CNY').hitTestable(), findsOneWidget);
    expect(tester.widget<Text>(rateValue).overflow, TextOverflow.visible);
    expect(
        find
            .byKey(const ValueKey('recording-conversion-chevron'))
            .hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('小屏外币转账负数打开备注键盘零溢出，收起后保存可达', (tester) async {
    final usdFrom =
        await repo.createAccount(ledgerId: 1, name: '美元储蓄', currency: 'USD');
    final usdTo =
        await repo.createAccount(ledgerId: 1, name: '美元钱包', currency: 'USD');
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '7.2');
    await open(tester,
        size: const Size(320, 568),
        safeTop: 20,
        textScale: 1.4,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: usdFrom,
            initialToAccountId: usdTo,
            initialAmount: 5));
    for (final token in '-12'.split('')) {
      await key(tester, token);
    }
    await tester.tap(find.byKey(const ValueKey('recording-note')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 284);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await closeCoveringIme(tester, 284);

    expect(find.text(r'实际入账：US$7.00').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('小屏外币超大精度异常金额打开备注键盘同显实际入账与折算零溢出', (tester) async {
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '7.2');
    await open(tester,
        size: const Size(320, 568),
        safeTop: 20,
        textScale: 1.4,
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialCategoryId: foodId,
            initialCurrencyCode: 'USD',
            initialAmount: 0,
            initialNativeAmount: 0));
    for (final digit in '9007199254740993'.split('')) {
      await key(tester, digit);
    }
    await tester.tap(find.byKey(const ValueKey('recording-note')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 284);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await closeCoveringIme(tester, 284);

    expect(find.text(r'实际入账：US$9007199254740992.00').hitTestable(),
        findsOneWidget);
    final expectedConverted =
        '≈ ${(9007199254740992.0 * 7.2).toStringAsFixed(2)} CNY';
    expect(find.text(expectedConverted).hitTestable(), findsOneWidget);
    expect(
        tester
            .widget<Text>(
                find.byKey(const ValueKey('recording-conversion-value')))
            .overflow,
        TextOverflow.visible);
    expect(tester.takeException(), isNull);
  });

  recordingTest('短屏含上下安全区展开备注并收起键盘后录入精度异常外币仍零溢出', (tester) async {
    await repo.setOverride(base: 'CNY', quote: 'USD', rate: '7.2');
    await open(tester,
        size: const Size(360, 568),
        safeTop: 24,
        safeBottom: 48,
        textScale: 1.4,
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialCategoryId: foodId,
            initialCurrencyCode: 'USD',
            initialAmount: 0,
            initialNativeAmount: 0));
    await tester.tap(find.byKey(const ValueKey('recording-note')));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    for (final digit in '9007199254740993'.split('')) {
      await key(tester, digit);
    }
    expect(find.byKey(const ValueKey('recording-note')), findsOneWidget);
    expect(find.text(r'实际入账：US$9007199254740992.00').hitTestable(),
        findsOneWidget);
    final expectedConverted =
        '≈ ${(9007199254740992.0 * 7.2).toStringAsFixed(2)} CNY';
    expect(find.text(expectedConverted).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('recording-save')).hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('超短屏本位币展开备注并收起键盘后录入精度异常金额仍零溢出', (tester) async {
    await open(tester,
        size: const Size(320, 480),
        safeTop: 20,
        textScale: 1.4,
        page: TransactionEditorPage(
            initialKind: 'expense', quickAdd: true, initialCategoryId: foodId));
    await tester.tap(find.byKey(const ValueKey('recording-note')));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    for (final digit in '9007199254740993'.split('')) {
      await key(tester, digit);
    }
    expect(
        find.text('实际入账：¥9007199254740992.00').hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('recording-save')).hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('超短屏含上下安全区且备注收起时录入精度异常金额仍零溢出', (tester) async {
    await open(tester,
        size: const Size(320, 480),
        safeTop: 24,
        safeBottom: 32,
        textScale: 1.4,
        page: TransactionEditorPage(
            initialKind: 'expense', quickAdd: true, initialCategoryId: foodId));
    for (final digit in '9007199254740993'.split('')) {
      await key(tester, digit);
    }
    expect(
        find.text('实际入账：¥9007199254740992.00').hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('recording-save')).hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('436px 临界高度展开备注录入精度异常金额零溢出，精度归零表达式不误提示入账', (tester) async {
    // 360×522 含 safeTop=40（扣除 46px Header 后 RecordingFrame 恰为 436px）
    await open(tester,
        size: const Size(360, 522),
        safeTop: 40,
        textScale: 1.4,
        page: TransactionEditorPage(
            initialKind: 'expense', quickAdd: true, initialCategoryId: foodId));
    await tester.tap(find.byKey(const ValueKey('recording-note')));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    for (final digit in '9007199254740992'.split('')) {
      await key(tester, digit);
    }
    await key(tester, '-');
    for (final digit in '9007199254740993'.split('')) {
      await key(tester, digit);
    }
    // 精度舍入归零且保存按钮禁用时，不提示“实际入账：¥0.00”
    expect(find.textContaining('实际入账'), findsNothing);
    expect(
        tester
            .widget<BeePressable>(find.byKey(const ValueKey('recording-save')))
            .onTap,
        isNull);

    // 清空后输入 9007199254740993，临界 436px 高度触发紧缩零溢出
    await tester.longPress(find.byKey(const ValueKey('recording-key-⌫')));
    await tester.pumpAndSettle();
    for (final digit in '9007199254740993'.split('')) {
      await key(tester, digit);
    }
    expect(
        find.text('实际入账：¥9007199254740992.00').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('VND 账本超大整数超出 double 精度时保存前展示实际入账值并与落库一致', (tester) async {
    await db
        .customStatement("UPDATE ledgers SET currency = 'VND' WHERE id = 1");
    await open(tester);
    await category(tester, foodId);
    await category(tester, lunchId);
    for (final digit in '9007199254740993'.split('')) {
      await key(tester, digit);
    }
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '9007199254740993.00');
    expect(find.text('实际入账：₫9007199254740992.00'), findsOneWidget);

    await press(tester, 'recording-save');
    await tester.pumpAndSettle();

    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.currencyCode, 'VND');
    expect(saved.amount, 9007199254740992.0);
    expect(saved.nativeAmount, 9007199254740992.0);
    expect(tester.takeException(), isNull);
  });

  recordingTest('VND 账本保存并读回完整的 13 位金额', (tester) async {
    await db
        .customStatement("UPDATE ledgers SET currency = 'VND' WHERE id = 1");
    await open(tester);
    await category(tester, foodId);
    await category(tester, lunchId);
    for (final digit in '1234567890123'.split('')) {
      await key(tester, digit);
    }
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();

    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.currencyCode, 'VND');
    expect(saved.amount, 1234567890123);
    expect(saved.nativeAmount, 1234567890123);
  });

  recordingTest('运算溢出时禁止保存，退格后可恢复', (tester) async {
    await open(tester,
        page: const TransactionEditorPage(
            initialKind: 'expense', initialAmount: 1e308, quickAdd: true));
    await category(tester, foodId);
    await category(tester, lunchId);
    final save = find.byKey(const ValueKey('recording-save'));
    expect(tester.widget<BeePressable>(save).onTap, isNotNull);
    await key(tester, '×');
    await key(tester, '9');
    expect(tester.widget<BeePressable>(save).onTap, isNull);
    await key(tester, '⌫');
    expect(tester.widget<BeePressable>(save).onTap, isNotNull);
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  recordingTest('超大乘积在锁定态保留指数展示，退格进入编辑时展开为十进制并逐位退格', (tester) async {
    await open(tester);
    for (final token in '100000000000×100000000000+'.split('')) {
      await key(tester, token);
    }
    expect(find.text('1e+22 +'), findsOneWidget);
    expect(find.text('= 1e+22'), findsOneWidget);
    await key(tester, '⌫');
    expect(find.text('10000000000000000000000.00'), findsOneWidget);
    await key(tester, '⌫');
    expect(find.text('1000000000000000000000.00'), findsOneWidget);
    await key(tester, '+');
    expect(find.text('1e+21 +'), findsOneWidget);
    expect(find.text('= 1e+21'), findsOneWidget);
  });

  recordingTest('计算器切换运算符不归零、退格删除运算符及显式输入 0 与小数点补全', (tester) async {
    String amountText() => tester
        .widget<Text>(find.byKey(const ValueKey('recording-amount')))
        .data!;
    bool saveEnabled() =>
        tester
            .widget<BeePressable>(find.byKey(const ValueKey('recording-save')))
            .onTap !=
        null;

    await open(tester);
    await category(tester, foodId);
    await category(tester, lunchId);

    // 1. 输入 12 ×：不补假 0，提示 = 12.00，保存按钮保持可用
    await key(tester, '1');
    await key(tester, '2');
    await key(tester, '×');
    expect(amountText(), '12.00 ×');
    expect(find.text('= 12.00'), findsOneWidget);
    expect(saveEnabled(), isTrue);

    // 2. 未输入右操作数直接切换运算符：不把 12 × 0 算成 0
    await key(tester, '+');
    expect(amountText(), '12.00 +');
    expect(find.text('= 12.00'), findsOneWidget);
    await key(tester, '÷');
    expect(amountText(), '12.00 ÷');
    await key(tester, '×');
    expect(amountText(), '12.00 ×');

    // 3. 显式输入 0 参与乘法：12 × 0 = 0，保存禁用；退格后恢复 12.00 × 与保存可用
    await key(tester, '0');
    expect(amountText(), '12.00 × 0');
    expect(find.text('= 0.00'), findsOneWidget);
    expect(saveEnabled(), isFalse);
    await key(tester, '⌫');
    expect(amountText(), '12.00 ×');
    expect(find.text('= 12.00'), findsOneWidget);
    expect(saveEnabled(), isTrue);

    // 4. 输入右操作数 3 后连续退格：删右操作数 -> 删运算符 -> 删左操作数
    await key(tester, '3');
    expect(amountText(), '12.00 × 3');
    await key(tester, '⌫');
    expect(amountText(), '12.00 ×');
    await key(tester, '⌫');
    expect(amountText(), '12.00');
    await key(tester, '⌫');
    expect(amountText(), '1.00');

    // 5. 空右操作数直接按小数点自动补全 0.，如 1 + .5 = 1.5
    await key(tester, '+');
    await key(tester, '.');
    expect(amountText(), '1.00 + 0.');
    await key(tester, '5');
    expect(amountText(), '1.00 + 0.5');
    expect(find.text('= 1.50'), findsOneWidget);

    // 6. 悬空运算符直接保存：先等号收敛为 1.5，再按 × 悬空直接点保存仍存 1.5
    await press(tester, 'recording-equals');
    await tester.pump();
    expect(amountText(), '1.5');
    await key(tester, '×');
    expect(amountText(), '1.50 ×');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();

    final saved = await db.select(db.transactions).get();
    expect(saved, hasLength(1));
    expect(saved.single.amount, 1.5);
    expect(tester.takeException(), isNull);
  });

  recordingTest('编辑已有金额输入运算符后退格还原不触发放弃草稿弹窗', (tester) async {
    await open(tester,
        page: TransactionEditorPage(
          initialCategoryId: foodId,
          initialKind: 'expense',
          initialAmount: 12.5,
          quickAdd: true,
        ));
    await key(tester, '×');
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '12.50 ×');
    await key(tester, '⌫');
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '12.5');
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('打开记账'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('二级分类自定义图片使用真实图片，缺失图片可回退', (tester) async {
    final temporary = Directory.systemTemp.createTempSync('beecount-v4-icon-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => temporary.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (temporary.existsSync()) temporary.deleteSync(recursive: true);
    });
    final icons = Directory('${temporary.path}/custom_icons')..createSync();
    File('assets/logo2.png').copySync('${icons.path}/lunch.png');
    await db.customStatement(
        "UPDATE categories SET icon_type = 'custom', custom_icon_path = 'custom_icons/lunch.png' WHERE id = ?",
        [lunchId]);
    await open(tester);
    await category(tester, foodId);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    final tile = find.byKey(ValueKey('recording-category-$lunchId'));
    expect(find.descendant(of: tile, matching: find.byType(Image)),
        findsOneWidget);
    final raw = find.descendant(of: tile, matching: find.byType(RawImage));
    for (var frame = 0;
        frame < 20 &&
            (raw.evaluate().isEmpty ||
                tester.widget<RawImage>(raw).image == null);
        frame++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      });
      await tester.pump();
    }
    expect(tester.widget<RawImage>(raw).image, isNotNull);
    await category(tester, lunchId);
    await capture(tester, 'custom-category-image');
    await db.customStatement(
        "UPDATE categories SET custom_icon_path = 'custom_icons/missing.png' WHERE id = ?",
        [lunchId]);
    ProviderScope.containerOf(tester.element(find.byType(AmountEditorSheet)))
        .invalidate(
            recordingCategoriesProvider((ledgerId: 1, kind: 'expense')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    final fallback = find.descendant(
        of: tile,
        matching: find
            .byWidgetPredicate((w) => w is BeeLineIcon && w.name == 'Shapes'));
    for (var frame = 0; frame < 10 && fallback.evaluate().isEmpty; frame++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      });
      await tester.pump();
    }
    expect(fallback, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(398, 844), const Size(320, 568)]) {
    for (final scale in [1.0, 1.4]) {
      recordingTest('折算金额与箭头固定右侧 $size 字号$scale', (tester) async {
        await open(tester,
            size: size,
            textScale: scale,
            page: TransactionEditorPage(
                initialKind: 'expense',
                quickAdd: true,
                initialCategoryId: foodId,
                initialAmount: 12,
                initialCurrencyCode: 'USD',
                initialNativeAmount: 85.2));
        final summary = find.byKey(const ValueKey('recording-conversion'));
        final value = find.byKey(const ValueKey('recording-conversion-value'));
        final arrow =
            find.byKey(const ValueKey('recording-conversion-chevron'));
        void aligned() {
          expect(tester.getRect(arrow).right,
              closeTo(tester.getRect(summary).right, .1));
          expect(tester.getRect(value).right,
              closeTo(tester.getRect(arrow).left - 4, .1));
        }

        aligned();
        expect(find.text('≈ ¥85.20'), findsOneWidget);
        await tester.tap(summary);
        await tester.pumpAndSettle();
        final rate = find.descendant(
            of: find.byType(BeeDialog), matching: find.byType(TextField));
        await tester.enterText(rate, '71000');
        await tester.pump();
        await tester.tap(find.text('确定'));
        await tester.pumpAndSettle();
        expect(find.text('≈ ¥852000.00'), findsOneWidget);
        aligned();
        expect(tester.takeException(), isNull);
      });
    }
  }

  recordingTest('缺失汇率阻止写入，可在弹窗补汇率继续保存', (tester) async {
    await open(tester,
        page: TransactionEditorPage(
            initialKind: 'expense',
            quickAdd: true,
            initialCategoryId: foodId,
            initialAmount: 10,
            initialCurrencyCode: 'USD',
            initialNativeAmount: 0));
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    expect(await db.select(db.transactions).get(), isEmpty);
    final hint = find.text('请手动填写本笔汇率后保存').first;
    await tester.ensureVisible(hint);
    await tester.tap(hint);
    await tester.pumpAndSettle();
    final rate = find.descendant(
        of: find.byType(BeeDialog), matching: find.byType(TextField));
    for (final invalid in ['0', '-1', 'NaN', 'Infinity']) {
      await tester.enterText(rate, invalid);
      await tester.pump();
      expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, '确定'))
              .onPressed,
          isNull);
      expect(find.text('请输入大于 0 的有效汇率'), findsOneWidget);
      expect(await db.select(db.transactions).get(), isEmpty);
    }
    await tester.enterText(rate, '7.2');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.textContaining('≈ ¥72.00'), findsOneWidget);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.amount, 10);
    expect(saved.nativeAmount, 72);
    expect(saved.currencyCode, 'USD');
    expect(tester.takeException(), isNull);
  });

  recordingTest('原有默认入口直接进入新版完整记账并保存二级分类', (tester) async {
    await open(tester,
        page: const TransactionEditorPage(initialKind: 'expense'));
    expect(find.byKey(const ValueKey('recording-amount')), findsOneWidget);
    await category(tester, foodId);
    await category(tester, lunchId);
    await key(tester, '8');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.amount, 8);
    expect(saved.categoryId, lunchId);
    expect(find.text('打开记账'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  recordingTest('大量二级分类限高自适应，内部滚动可选末项且保存区不移动', (tester) async {
    var lastId = lunchId;
    for (var i = 0; i < 16; i++) {
      lastId = await repo.createSubCategory(
          parentId: foodId, name: '子类$i', kind: 'expense', icon: 'restaurant');
    }
    await open(tester);
    final save = find.byKey(const ValueKey('recording-save'));
    final bottom = tester.getBottomRight(save).dy;
    await category(tester, foodId);
    final scroll = find.byKey(const ValueKey('recording-subcategories-scroll'));
    expect(tester.getSize(scroll).height, 154);
    await tester.drag(scroll, const Offset(0, -500));
    await tester.pumpAndSettle();
    final last = find.byKey(ValueKey('recording-category-$lastId'));
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(save).dy, bottom);
    await key(tester, '1');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.categoryId, lastId);
    expect(tester.takeException(), isNull);
  });

  for (final skin in ['none', 'anniversary', 'anniv_cake']) {
    recordingTest('键盘间隙显示画布或整页皮肤 $skin，固定保存区仍可操作', (tester) async {
      await open(tester, skin: skin);
      expectFlatEditor(tester);
      final dock = find.byKey(const ValueKey('recording-dock'));
      final material = tester.widget<Material>(
          find.ancestor(of: dock, matching: find.byType(Material)).first);
      final cards = BeeCardTheme.of(tester.element(dock));
      expect(
          material.color, skin == 'none' ? cards.canvas : Colors.transparent);
      if (skin == 'none') expect(material.color, isNot(cards.surface));
      final save = find.byKey(const ValueKey('recording-save'));
      final before = tester.getRect(save);
      await category(tester, foodId);
      await category(tester, lunchId);
      await key(tester, '1');
      expect(tester.getRect(save), before);
      await press(tester, 'recording-save');
      await tester.pumpAndSettle();
      expect((await repo.getTransactionsByLedger(1)).single.amount, 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    recordingTest('键盘与保存固定底部，分类展开和滚动不移动 $size', (tester) async {
      await open(tester, size: size);
      final save = find.byKey(const ValueKey('recording-save'));
      final keypad = find.byKey(const ValueKey('recording-key-7'));
      final bottom = tester.getBottomRight(save).dy;
      final keypadY = tester.getCenter(keypad).dy;
      expect(bottom, closeTo(size.height - 12, .01));
      await category(tester, foodId);
      await tester.drag(find.byKey(const ValueKey('recording-content')),
          const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(save).dy, bottom);
      expect(tester.getCenter(keypad).dy, keypadY);
      final note = find.byKey(const ValueKey('recording-note'));
      await tester.ensureVisible(note);
      await tester.tap(note);
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 1);
      await tester.pumpAndSettle();
      expect(keypad, findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(keypad, findsOneWidget);
      expect(tester.getCenter(keypad).dy, keypadY);
      expect(tester.getBottomRight(save).dy, bottom);
      expect(
          tester.getBottomRight(note).dy, lessThanOrEqualTo(size.height - 250));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(keypad, findsOneWidget);
      expect(tester.getBottomRight(save).dy, bottom);
      expect(tester.takeException(), isNull);
    });
  }

  for (final profile in [
    (size: const Size(375, 667), scale: 1.0),
    (size: const Size(320, 568), scale: 1.0),
    (size: const Size(375, 667), scale: 1.4),
    (size: const Size(320, 568), scale: 1.4)
  ]) {
    final size = profile.size;
    recordingTest('短屏含安全区 $size 字号${profile.scale}：金额常驻及快捷入口可达',
        (tester) async {
      await open(tester,
          size: size,
          safeTop: 20,
          accountsEnabled: true,
          textScale: profile.scale);
      expectFlatEditor(tester);
      await key(tester, '3');
      await key(tester, '2');
      await category(tester, foodId);
      if (find.byType(BeeCategoryPicker).evaluate().isNotEmpty) {
        expect(find.widgetWithText(RecordingSubcategoryChip, '午餐'),
            findsOneWidget);
        await tester.tap(find.descendant(
            of: find.byType(BeeCategoryPicker), matching: find.text('取消')));
        await tester.pumpAndSettle();
      }
      final amount = find.byKey(const ValueKey('recording-amount'));
      final amountRect = tester.getRect(amount);
      final area = find.byKey(const ValueKey('recording-content'));
      await tester.drag(area, const Offset(0, -140));
      await tester.pumpAndSettle();
      expect(tester.getRect(amount), amountRect);
      expect(amountRect.top, greaterThan(tester.getRect(area).bottom));
      expect(amountRect.bottom,
          lessThan(tester.getRect(find.byType(RecordingKeypad)).top));
      await capture(tester,
          'short-${size.width.toInt()}x${size.height.toInt()}-${profile.scale}-initial');
      final save = find.byKey(const ValueKey('recording-save'));
      final bottom = tester.getBottomRight(save).dy;
      final date = find.byKey(const ValueKey('recording-date'));
      await tester.ensureVisible(date);
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(save).dy, bottom);
      await capture(tester,
          'short-${size.width.toInt()}x${size.height.toInt()}-${profile.scale}-metadata');
      await tester.tap(date);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [const Size(398, 844), const Size(320, 568)]) {
    recordingTest('暗黑模式三种记账类型的金额均位于键盘上方 $size', (tester) async {
      await open(tester,
          size: size, brightness: Brightness.dark, accountsEnabled: true);
      final header = find.byType(RecordingHeader);
      final labels = ['支出', '收入', '转账'];
      for (final label in labels) {
        await tester
            .tap(find.descendant(of: header, matching: find.text(label)));
        await tester.pumpAndSettle();
        final amount =
            tester.getRect(find.byKey(const ValueKey('recording-amount')));
        final keypad = tester.getRect(find.byType(RecordingKeypad));
        final bar = tester.getRect(find.byType(RecordingCompactBar));
        expectFlatEditor(tester, transfer: label == '转账');
        expect(keypad.top - bar.bottom, closeTo(8, .1),
            reason: '$label 输入区紧邻键盘');
        expect(bar.contains(amount.center), isTrue);
        expect(
            tester
                .getBottomRight(find.byKey(const ValueKey('recording-save')))
                .dy,
            lessThanOrEqualTo(size.height));
        await capture(tester, 'header-gap-${size.width.toInt()}-$label');
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final config in [
    (name: 'light', size: const Size(390, 844), brightness: Brightness.light),
    (name: 'dark', size: const Size(390, 844), brightness: Brightness.dark),
    (name: 'compact', size: const Size(320, 568), brightness: Brightness.light),
  ]) {
    recordingTest('布局与日期面板 ${config.name}', (tester) async {
      await open(tester, size: config.size, brightness: config.brightness);
      await key(tester, '3');
      await key(tester, '2');
      await capture(tester, '${config.name}-unselected');
      await category(tester, foodId);
      await capture(tester, '${config.name}-subcategory');
      await category(tester, foodId);
      await tester.drag(find.byKey(const ValueKey('recording-content')),
          const Offset(0, 1000));
      await tester.pumpAndSettle();
      await capture(tester, config.name);
      final date = find.byKey(const ValueKey('recording-date'));
      await tester.ensureVisible(date);
      await tester.tap(date);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      await capture(tester, '${config.name}-date');
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> adjustmentTap(WidgetTester tester, String name) async {
    if (const {'recording-discount', 'recording-fee'}.contains(name) &&
        find.byKey(ValueKey(name)).evaluate().isEmpty) {
      await press(tester, 'recording-more-tools');
      await tester.pumpAndSettle();
    }
    await press(tester, name);
    await tester.pumpAndSettle();
  }

  Future<void> adjustmentInput(WidgetTester tester, String sequence) async {
    for (final digit in sequence.split('')) {
      final key = find.byKey(ValueKey('adjustment-key-$digit'));
      await tester.tap(key);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  String? adjustmentAmount(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('adjustment-amount'))).data;

  recordingTest('调整键盘：优惠预填可替换、取消不改草稿、计算后实际入账', (tester) async {
    SharedPreferences.setMockInitialValues(
        {RecordingKeypadHeight.preferenceKey: 115});
    await open(tester,
        platform: TargetPlatform.android,
        financialDetailsEnabled: true,
        page: TransactionEditorPage(
          initialKind: 'expense',
          initialCategoryId: lunchId,
          initialAmount: 8.75,
          initialFinancialDetailsJson: '{"discount_minor":125}',
        ));
    int discount() => tester
        .state<AmountEditorSheetState>(find.byType(AmountEditorSheet))
        .modeDraft
        .discount;
    tester.testTextInput.log.clear();
    await adjustmentTap(tester, 'recording-discount');
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.byType(RecordingKeypad)),
        findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.byType(EditableText)),
        findsNothing);
    expect(find.byKey(const ValueKey('recording-key-3')).hitTestable(),
        findsNothing);
    expect(
        tester.getSize(find.byKey(const ValueKey('adjustment-key-1'))).height,
        closeTo(52 * 1.15, .1));
    expect(adjustmentAmount(tester), '1.25');
    await adjustmentInput(tester, '3');
    expect(adjustmentAmount(tester), '3.00');
    await tester
        .tap(find.descendant(of: sheet, matching: find.byType(CloseButton)));
    await tester.pumpAndSettle();
    expect(discount(), 125);
    await adjustmentTap(tester, 'recording-discount');
    await adjustmentInput(tester, '.459');
    expect(adjustmentAmount(tester), '0.45');
    await adjustmentInput(tester, '+1');
    expect(find.text('= 1.45'), findsOneWidget);
    await capture(tester, 'android-discount-keypad');
    await adjustmentTap(tester, 'adjustment-confirm');
    expect(discount(), 145);
    expect(tester.testTextInput.log.map((call) => call.method),
        isNot(contains('TextInput.show')));
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('recording-amount')))
            .data,
        '10.00');
    await adjustmentTap(tester, 'recording-save');
    final saved = (await db.select(db.transactions).get()).single;
    expect(saved.amount, 8.55);
    expect(jsonDecode(saved.financialDetailsJson!)['discount_minor'], 145);
  });

  recordingTest('调整键盘：负数、未完成算式、除零和超限均不可确认，零与清除有效', (tester) async {
    await open(tester,
        platform: TargetPlatform.android, financialDetailsEnabled: true);
    int discount() => tester
        .state<AmountEditorSheetState>(find.byType(AmountEditorSheet))
        .modeDraft
        .discount;
    void enabled(String action, bool value) {
      expect(
          tester
                  .widget<BeePressable>(
                      find.byKey(ValueKey('adjustment-$action')))
                  .onTap !=
              null,
          value);
    }

    Future<void> hold(String digit) async {
      await tester.longPress(find.byKey(ValueKey('adjustment-key-$digit')));
      await tester.pumpAndSettle();
    }

    await adjustmentTap(tester, 'recording-discount');
    enabled('confirm', true);
    await adjustmentInput(tester, '2-');
    enabled('confirm', false);
    await adjustmentInput(tester, '3');
    enabled('confirm', false);
    enabled('equals', false);
    await adjustmentInput(tester, '+');
    expect(adjustmentAmount(tester), '2.00 − 3');
    await hold('⌫');
    await adjustmentInput(tester, '90071992547409');
    enabled('confirm', true);
    await adjustmentInput(tester, '.01');
    enabled('confirm', false);
    await hold('⌫');
    await adjustmentInput(tester, '1');
    await hold('-');
    await adjustmentInput(tester, '0');
    enabled('confirm', false);
    enabled('equals', false);
    await adjustmentInput(tester, '3');
    await adjustmentTap(tester, 'adjustment-equals');
    expect(adjustmentAmount(tester), '0.33');
    await adjustmentTap(tester, 'adjustment-confirm');
    expect(discount(), 33);
    await adjustmentTap(tester, 'recording-discount');
    await adjustmentInput(tester, '0');
    await adjustmentTap(tester, 'adjustment-confirm');
    expect(discount(), 0);
    await adjustmentTap(tester, 'recording-discount');
    await adjustmentInput(tester, '5');
    await adjustmentTap(tester, 'adjustment-confirm');
    expect(discount(), 500);
    await adjustmentTap(tester, 'recording-discount');
    await adjustmentTap(tester, 'adjustment-clear');
    expect(discount(), 0);
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  recordingTest('调整键盘：接近上限的已有优惠和直接输入均保留精确分位', (tester) async {
    await open(tester,
        platform: TargetPlatform.android,
        financialDetailsEnabled: true,
        page: const TransactionEditorPage(
            initialKind: 'expense',
            initialFinancialDetailsJson:
                '{"discount_minor":9007199254740899}'));
    int discount() => tester
        .state<AmountEditorSheetState>(find.byType(AmountEditorSheet))
        .modeDraft
        .discount;
    await adjustmentTap(tester, 'recording-discount');
    expect(adjustmentAmount(tester), '90071992547408.99');
    await adjustmentTap(tester, 'adjustment-confirm');
    expect(discount(), 9007199254740899);
    await adjustmentTap(tester, 'recording-discount');
    await adjustmentInput(tester, '90071992547407.99');
    await adjustmentTap(tester, 'adjustment-confirm');
    expect(discount(), 9007199254740799);
  });

  final repayment = find.byKey(const ValueKey('transfer-repayment'));
  bool paymentChecked(WidgetTester tester) =>
      tester.widget<BeeCheckTile>(repayment).value;

  Future<TransactionEditorPage> transferPage(
      {bool credit = true,
      FinancialDetails? details,
      bool edit = false,
      bool copy = false}) async {
    final from =
        await repo.createAccount(ledgerId: 1, name: '工资卡', type: 'bank_card');
    final to = await repo.createAccount(
        ledgerId: 1,
        name: credit ? '日常信用卡' : '储蓄卡',
        type: credit ? 'credit_card' : 'bank_card');
    final id = edit || copy
        ? await repo.addTransaction(
            ledgerId: 1,
            type: 'transfer',
            accountId: from,
            toAccountId: to,
            amount: 520,
            happenedAt: DateTime(2026, 12, 25),
            financialDetailsJson: details?.toStorage())
        : null;
    if (copy) {
      return TransactionEditorPage.copy(
          source: (await repo.getTransactionById(id!))!, tagIds: const []);
    }
    return TransactionEditorPage(
        initialKind: 'transfer',
        initialAccountId: from,
        initialToAccountId: to,
        initialAmount: 520,
        editingTransactionId: id,
        initialFinancialDetailsJson: details?.toStorage());
  }

  Future<FinancialDetails> saveTransfer(WidgetTester tester) async {
    await adjustmentTap(tester, 'recording-save');
    expect(tester.takeException(), isNull);
    final tx = (await db.select(db.transactions).get()).last;
    expect(tx.type, 'transfer');
    expect(tx.amount, 520);
    return FinancialDetails.fromStorage(tx.financialDetailsJson);
  }

  recordingTest('转账还款：信用卡默认勾选，保存为还款且保留优惠和手续费', (tester) async {
    await open(tester,
        platform: TargetPlatform.android,
        page: await transferPage(
            details: const FinancialDetails(
                fee: 200, discount: 100, feeDeducted: true)));
    expect(paymentChecked(tester), isTrue);
    expect(find.text('标记为还款').hitTestable(), findsOneWidget);
    expect(find.text('转入信用卡时默认勾选，可取消。').hitTestable(), findsOneWidget);
    await capture(tester, 'android-transfer-repayment');
    final saved = await saveTransfer(tester);
    expect(saved.isRepayment, isTrue);
    expect(saved.fee, 200);
    expect(saved.discount, 100);
    expect(saved.feeDeducted, isTrue);
  });

  recordingTest('转账还款：主动取消后切换收支再返回，信用卡保留普通转账', (tester) async {
    await open(tester,
        platform: TargetPlatform.android, page: await transferPage());
    await adjustmentTap(tester, 'transfer-repayment');
    expect(paymentChecked(tester), isFalse);
    final container =
        ProviderScope.containerOf(tester.element(repayment), listen: false);
    container.invalidate(transferInlineAccountsProvider);
    await tester.pumpAndSettle();
    expect(paymentChecked(tester), isFalse);
    await capture(tester, 'android-transfer-unchecked');
    await tester.tap(find.text('支出').first);
    await tester.pumpAndSettle();
    expect(repayment, findsNothing);
    await tester.tap(find.text('转账').first);
    await tester.pumpAndSettle();
    expect(paymentChecked(tester), isFalse);
    expect((await saveTransfer(tester)).isRepayment, isFalse);
  });

  recordingTest('转账还款：普通账户保持原有空标记，短屏大字可滚动查看', (tester) async {
    await open(tester,
        size: const Size(320, 568),
        textScale: 1.4,
        platform: TargetPlatform.android,
        locale: const Locale('en'),
        page: await transferPage(credit: false));
    await tester.ensureVisible(repayment);
    await tester.pumpAndSettle();
    expect(repayment.hitTestable(), findsOneWidget);
    expect(paymentChecked(tester), isFalse);
    expect((await saveTransfer(tester)).isRepayment, isNull);
  });

  recordingTest('转账还款：普通转入账户可勾选，换目标或对调后重新按目标默认', (tester) async {
    final page = await transferPage(credit: false);
    await repo.createAccount(ledgerId: 1, name: '工行信用卡', type: 'credit_card');
    await open(tester, platform: TargetPlatform.android, page: page);
    expect(paymentChecked(tester), isFalse);
    await adjustmentTap(tester, 'transfer-repayment');
    expect(paymentChecked(tester), isTrue);
    await adjustmentTap(tester, 'transfer-swap-accounts');
    expect(paymentChecked(tester), isFalse);
    await tester.tap(find.text('工资卡').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('工行信用卡').last);
    await tester.pumpAndSettle();
    expect(paymentChecked(tester), isTrue);
    await adjustmentTap(tester, 'transfer-repayment');
    await adjustmentTap(tester, 'transfer-swap-accounts');
    expect(paymentChecked(tester), isFalse);
    await adjustmentTap(tester, 'transfer-repayment');
    expect((await saveTransfer(tester)).isRepayment, isTrue);
  });

  for (final copy in [false, true]) {
    for (final flag in [false, true]) {
      recordingTest('转账还款：${copy ? "复制" : "编辑"}保留与默认相反的明确选择 $flag',
          (tester) async {
        await open(tester,
            platform: TargetPlatform.android,
            page: await transferPage(
                credit: !flag,
                edit: !copy,
                copy: copy,
                details: FinancialDetails(isRepayment: flag)));
        expect(paymentChecked(tester), flag);
        expect((await saveTransfer(tester)).isRepayment, flag);
        expect(await db.select(db.transactions).get(), hasLength(copy ? 2 : 1));
      });
    }
  }

  recordingTest('转账还款：转为借入时不沿用还款标记', (tester) async {
    await open(tester,
        platform: TargetPlatform.android,
        financialDetailsEnabled: true,
        page: await transferPage(credit: false));
    await adjustmentTap(tester, 'transfer-repayment');
    await adjustmentTap(tester, 'recording-more-tools');
    await adjustmentTap(tester, 'recording-debt');
    await tester.tap(find.text('借入'));
    await tester.pumpAndSettle();
    expect(repayment, findsNothing);
    final saved = await saveTransfer(tester);
    expect(saved.debtKind, 'borrow');
    expect(saved.isRepayment, isNull);
  });

  recordingTest('转账还款：切成支出再记一笔不带入上次标记', (tester) async {
    await open(tester,
        platform: TargetPlatform.android,
        page: await transferPage(credit: false));
    await adjustmentTap(tester, 'transfer-repayment');
    await tester.tap(find.text('支出').first);
    await tester.pumpAndSettle();
    await category(tester, foodId);
    await category(tester, lunchId);
    await adjustmentTap(tester, 'recording-save-next');
    final tx = await db.select(db.transactions).getSingle();
    expect(tx.type, 'expense');
    expect(FinancialDetails.fromStorage(tx.financialDetailsJson).isRepayment,
        isNull);
    await tester.tap(find.text('转账').first);
    await tester.pumpAndSettle();
    expect(repayment, findsNothing);
    expect(find.text('0.00'), findsOneWidget);
  });

  for (final edit in [false, true]) {
    recordingTest('转账还款：旧服务端${edit ? "保留已有取消标记" : "不新增信用卡标记"}', (tester) async {
      await open(tester,
          platform: TargetPlatform.android,
          repaymentEnabled: false,
          page: await transferPage(
              edit: edit,
              details:
                  edit ? const FinancialDetails(isRepayment: false) : null));
      expect(repayment, findsNothing);
      expect((await saveTransfer(tester)).isRepayment, edit ? false : null);
    });
  }

  recordingTest('调整键盘：短屏大字转账扣除手续费，保留已有优惠', (tester) async {
    SharedPreferences.setMockInitialValues(
        {RecordingKeypadHeight.preferenceKey: 135});
    final from = await repo.createAccount(ledgerId: 1, name: '钱包');
    final to = await repo.createAccount(ledgerId: 1, name: '储蓄');
    await open(tester,
        platform: TargetPlatform.android,
        size: const Size(320, 568),
        safeTop: 20,
        safeBottom: 34,
        brightness: Brightness.dark,
        textScale: 1.4,
        financialDetailsEnabled: true,
        page: TransactionEditorPage(
            initialKind: 'transfer',
            initialAccountId: from,
            initialToAccountId: to,
            initialAmount: 20,
            initialFinancialDetailsJson: '{"discount_minor":200}'));
    await adjustmentTap(tester, 'recording-fee');
    expect(
        tester
            .widget<RecordingKeypad>(find.descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(RecordingKeypad)))
            .compact,
        isTrue);
    expect(
        tester.getSize(find.byKey(const ValueKey('adjustment-key-1'))).height,
        closeTo(48 * 1.35, .1));
    final checkbox = find.byKey(const ValueKey('adjustment-fee-deducted'));
    expect(tester.widget<CheckboxListTile>(checkbox).value, isFalse);
    await adjustmentInput(tester, '3.25');
    await adjustmentTap(tester, 'adjustment-fee-deducted');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await adjustmentTap(tester, 'recording-fee');
    expect(tester.widget<CheckboxListTile>(checkbox).value, isFalse);
    expect(adjustmentAmount(tester), '0.00');
    await adjustmentInput(tester, '3.25');
    await adjustmentTap(tester, 'adjustment-fee-deducted');
    expect(find.byKey(const ValueKey('adjustment-confirm')).hitTestable(),
        findsOneWidget);
    await capture(tester, 'android-transfer-fee-keypad');
    await adjustmentTap(tester, 'adjustment-confirm');
    await adjustmentTap(tester, 'recording-save');
    final saved = (await db.select(db.transactions).get()).single;
    final details = jsonDecode(saved.financialDetailsJson!);
    expect(saved.amount, 16.75);
    expect(details['fee_minor'], 325);
    expect(details['fee_mode'], 'deducted');
    expect(details['discount_minor'], 200);
    expect(tester.takeException(), isNull);
  });

  int? draftAccount(WidgetTester tester) => tester
      .state<AmountEditorSheetState>(find.byType(AmountEditorSheet))
      .modeDraft
      .accountId;

  Future<int> rememberAccount(int categoryId, int? accountId,
          {int ledgerId = 1, int day = 1, String currency = 'CNY'}) =>
      repo.addTransaction(
          ledgerId: ledgerId,
          type: categoryId == incomeId ? 'income' : 'expense',
          amount: 1,
          accountId: accountId,
          categoryId: categoryId,
          currencyCode: currency,
          nativeAmount: currency == 'CNY' ? 1 : 7.2,
          happenedAt: DateTime(2026, 1, day));

  recordingTest('安卓同分类按录入顺序沿用本账本账户，二级分类独立记忆，无历史回默认账户', (tester) async {
    final wallet = await repo.createAccount(ledgerId: 1, name: '钱包');
    final card = await repo.createAccount(ledgerId: 1, name: '餐卡');
    final bank = await repo.createAccount(ledgerId: 1, name: '银行卡');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_expense_account_id', wallet);
    await db.customStatement(
        "INSERT INTO ledgers (id,name,currency) VALUES (2,'第二账本','CNY')");
    await rememberAccount(foodId, wallet, day: 20);
    await rememberAccount(foodId, card, day: 2);
    await rememberAccount(foodId, wallet, ledgerId: 2);
    await rememberAccount(lunchId, bank);
    await open(tester, platform: TargetPlatform.android, accountsEnabled: true);
    expect(draftAccount(tester), card);
    expect(find.text('餐卡'), findsOneWidget);
    await tester.tap(find.text('饮品'));
    await tester.pumpAndSettle();
    expect(draftAccount(tester), wallet);
    await category(tester, foodId);
    expect(draftAccount(tester), card);
    await category(tester, lunchId);
    expect(draftAccount(tester), bank);
    await key(tester, '8');
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).last;
    expect(saved.categoryId, lunchId);
    expect(saved.accountId, bank);
    expect(saved.amount, 8);
  });

  recordingTest('安卓同分类最近一笔隐藏、不同币种或未设账户，不沿用更早的记录', (tester) async {
    final wallet = await repo.createAccount(ledgerId: 1, name: '钱包');
    final old = await repo.createAccount(ledgerId: 1, name: '旧卡');
    final hidden = await repo.createAccount(ledgerId: 1, name: '隐藏卡');
    final usd =
        await repo.createAccount(ledgerId: 1, name: '美元卡', currency: 'USD');
    final drinkId =
        (await repo.getAllCategories()).singleWhere((c) => c.name == '饮品').id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_expense_account_id', wallet);
    for (final id in [foodId, lunchId, drinkId]) {
      await rememberAccount(id, old);
    }
    await rememberAccount(foodId, hidden);
    await rememberAccount(lunchId, usd, currency: 'USD');
    await rememberAccount(drinkId, null);
    await db
        .customStatement('UPDATE accounts SET hidden=1 WHERE id=?', [hidden]);
    await open(tester, platform: TargetPlatform.android, accountsEnabled: true);
    expect(draftAccount(tester), wallet);
    await category(tester, foodId);
    await category(tester, lunchId);
    expect(draftAccount(tester), wallet);
    await category(tester, drinkId);
    expect(draftAccount(tester), wallet);
  });

  recordingTest('安卓同分类收到迟到的收入默认账户时，收入分类最近账户优先', (tester) async {
    final salary = await repo.createAccount(ledgerId: 1, name: '工资卡');
    final bank = await repo.createAccount(ledgerId: 1, name: '收入默认');
    final pending = Completer<int?>();
    await rememberAccount(incomeId, salary);
    await open(tester,
        platform: TargetPlatform.android,
        accountsEnabled: true,
        incomeDefault: pending.future);
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    await key(tester, '8');
    pending.complete(bank);
    await tester.pumpAndSettle();
    expect(draftAccount(tester), salary);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).last;
    expect(saved.type, 'income');
    expect(saved.amount, 8);
    expect(saved.accountId, salary);
  });

  recordingTest('安卓同分类手选账户或明确不设置后，分类切换和迟到推荐不再覆盖', (tester) async {
    final card = await repo.createAccount(ledgerId: 1, name: '餐卡');
    final wallet = await repo.createAccount(ledgerId: 1, name: '手选钱包');
    await rememberAccount(foodId, card);
    await rememberAccount(lunchId, card);
    final available = Completer<List<Account>>();
    await open(tester,
        platform: TargetPlatform.android,
        accountsEnabled: true,
        transferAccounts: available.future);
    await press(tester, 'recording-account');
    await tester.pumpAndSettle();
    await tester.tap(find.text('手选钱包'));
    await tester.pumpAndSettle();
    available.complete(await repo.getAllAccounts());
    await tester.pumpAndSettle();
    expect(draftAccount(tester), wallet);
    await category(tester, foodId);
    await category(tester, lunchId);
    expect(draftAccount(tester), wallet);
    await press(tester, 'recording-account');
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(AccountSelector)));
    await tester.tap(find.text(l.accountNone).last);
    await tester.pumpAndSettle();
    await category(tester, foodId);
    expect(draftAccount(tester), isNull);
  });

  recordingTest('安卓同分类关闭后只使用默认账户', (tester) async {
    final wallet = await repo.createAccount(ledgerId: 1, name: '钱包');
    final card = await repo.createAccount(ledgerId: 1, name: '餐卡');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_expense_account_id', wallet);
    await prefs.setBool('preferCategoryAccount', false);
    await rememberAccount(foodId, card);
    await rememberAccount(lunchId, card);
    await open(tester, platform: TargetPlatform.android, accountsEnabled: true);
    expect(draftAccount(tester), wallet);
    await category(tester, foodId);
    await category(tester, lunchId);
    expect(draftAccount(tester), wallet);
  });

  recordingTest('安卓记账平铺和滑动沿用资产分组及组内顺序，预选与近期使用不置顶', (tester) async {
    final cash = await repo.createAccount(
        ledgerId: 1, name: '零钱', syncId: 'cash');
    final bank = await repo.createAccount(
        ledgerId: 1, name: '银行卡', type: 'bank_card', syncId: 'bank');
    final wallet = await repo.createAccount(
        ledgerId: 1, name: '旅行钱包', type: 'wechat', syncId: 'wallet');
    final loan = await repo.createAccount(
        ledgerId: 1, name: '贷款', type: 'loan', syncId: 'loan');
    final hidden = await repo.createAccount(
        ledgerId: 1, name: '旧卡', syncId: 'hidden');
    await db
        .customStatement('UPDATE accounts SET hidden=1 WHERE id=?', [hidden]);
    await repo.createAccount(
        ledgerId: 1, name: '美元', currency: 'USD', syncId: 'usd');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('account_lru_1', jsonEncode([bank, cash, loan]));
    await prefs.setString('account_groups.v1.local', jsonEncode({
      'version': 1,
      'groups': [
        {
          'id': 'travel',
          'name': '旅费',
          'account_ids': ['bank', 'hidden', 'usd', 'wallet'],
        }
      ],
      'group_order': ['liability', 'travel', '@ungrouped'],
      'account_order': ['hidden', 'usd', 'wallet', 'bank'],
      'removed_defaults': ['daily'],
    }));
    await open(tester,
        page: TransactionEditorPage(initialKind: 'expense', initialAccountId: bank),
        platform: TargetPlatform.android, accountsEnabled: true);
    await press(tester, 'recording-account');
    await tester.pumpAndSettle();
    final picker = tester.widget<BeeAccountPicker>(find.byType(BeeAccountPicker));
    expect(picker.selected, '$bank');
    expect(picker.accounts.map((a) => a.id), ['$loan', '$wallet', '$bank', '$cash']);
    expect(picker.accounts.map((a) => a.groupId),
        ['liability', 'travel', 'travel', '@ungrouped']);
    expect(picker.accounts[1].groupTitle, '旅费');
    await tester.enterText(find.byType(TextField).last, '旅费');
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('account-grid-item-$bank')), findsOneWidget);
    expect(find.byKey(ValueKey('account-grid-item-$cash')), findsNothing);
    await tester.tap(find.byKey(ValueKey('account-grid-item-$wallet')));
    await tester.pumpAndSettle();
    expect(draftAccount(tester), wallet);
    final field = find.byKey(const ValueKey('recording-account'));
    for (final (dy, target) in [(-84.0, bank), (-84.0, cash), (-84.0, loan), (84.0, cash)]) {
      final y = tester.getCenter(field).dy;
      await tester.drag(field, Offset(0, dy));
      await tester.pump();
      final control = tester.widget<RecordingAccountControl>(field);
      expect(control.label, {bank: '银行卡', cash: '零钱', loan: '贷款'}[target]);
      final text = find.descendant(of: field, matching: find.text(control.label));
      expect((tester.getCenter(text).dy - y).sign, -dy.sign);
      await tester.pumpAndSettle();
      expect(draftAccount(tester), target);
    }
  });

  recordingTest('安卓账户上下滑动首尾循环，跳过隐藏和不同币种，切分类后保留并保存', (tester) async {
    final first = await repo.createAccount(ledgerId: 1, name: '现金');
    final hidden = await repo.createAccount(ledgerId: 1, name: '隐藏卡');
    await db
        .customStatement('UPDATE accounts SET hidden=1 WHERE id=?', [hidden]);
    await repo.createAccount(ledgerId: 1, name: '美元卡', currency: 'USD');
    final last = await repo.createAccount(ledgerId: 1, name: '银行卡');
    await rememberAccount(lunchId, first);
    await open(tester, platform: TargetPlatform.android, accountsEnabled: true);
    final account = find.byKey(const ValueKey('recording-account'));
    Future<void> step(double dy, int? expected) async {
      await tester.drag(account, Offset(0, dy));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(draftAccount(tester), expected);
    }

    expect(draftAccount(tester), isNull);
    await key(tester, '6');
    await step(-21, null);
    await step(-84, first);
    await step(-120, last);
    await step(-84, first);
    await step(84, last);
    await category(tester, foodId);
    await category(tester, lunchId);
    expect(draftAccount(tester), last);
    await press(tester, 'recording-save');
    await tester.pumpAndSettle();
    final saved = (await db.select(db.transactions).get()).last;
    expect(saved.accountId, last);
    expect(saved.amount, 6);
    expect(saved.categoryId, lunchId);
  });

  for (final confirm in [true, false]) {
    recordingTest('安卓退出提示${confirm ? "默认开启" : "关闭后直接退出"}，返回键与标题栏一致且不落库',
        (tester) async {
      if (!confirm) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('confirmRecordingExit', false);
      }
      await open(tester, platform: TargetPlatform.android);
      await key(tester, '9');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      if (confirm) {
        expect(find.text('放弃本次记账？'), findsOneWidget);
        await tester.tap(find.text('取消'));
      } else {
        expect(find.text('放弃本次记账？'), findsNothing);
        await tester.tap(find.text('打开记账'));
      }
      await tester.pumpAndSettle();
      if (!confirm) await key(tester, '9');
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      if (confirm) {
        expect(find.text('放弃本次记账？'), findsOneWidget);
        await tester.tap(find.text('确定'));
        await tester.pumpAndSettle();
      }
      expect(find.text('打开记账'), findsOneWidget);
      expect(await db.select(db.transactions).get(), isEmpty);
    });
  }

  recordingTest('调整键盘：iOS 继续使用原优惠输入对话框', (tester) async {
    await open(tester,
        platform: TargetPlatform.iOS, financialDetailsEnabled: true);
    await adjustmentTap(tester, 'recording-discount');
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.byKey(const ValueKey('adjustment-amount')), findsNothing);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    recordingTest('备注回车直接保存账单且不再显示本应用键盘 ($platform)', (tester) async {
      await open(tester,
          platform: platform,
          page: TransactionEditorPage(
              initialKind: 'expense',
              quickAdd: true,
              initialCategoryId: foodId));
      await key(tester, '2');
      await key(tester, '5');
      final note = find.byKey(const ValueKey('recording-note'));
      await tester.tap(note);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(note, '回车直接保存');
      await tester.pump();

      await tester.testTextInput.receiveAction(TextInputAction.done);
      tester.view.resetViewInsets();
      await tester.pump();
      // 保存过程中以及收起系统键盘时不再显示本应用键盘
      expect(find.byType(RecordingKeypad), findsNothing);
      await tester.pumpAndSettle();

      expect(find.text('打开记账'), findsOneWidget);
      final saved = (await db.select(db.transactions).get()).single;
      expect(saved.amount, 25);
      expect(saved.note, '回车直接保存');
      expect(saved.categoryId, foodId);
    });
  }

  recordingTest('未输入金额时备注回车不保存，保留应用键盘继续输金额', (tester) async {
    await open(tester, platform: TargetPlatform.android);
    final note = find.byKey(const ValueKey('recording-note'));
    await tester.tap(note);
    await tester.pumpAndSettle();
    await tester.enterText(note, '先写备注');
    await tester.pump();

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.byType(RecordingKeypad), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);
  });
}
