import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:beecount/data/db.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/main/home/widgets/ledger_cover_editor.dart';
import 'package:beecount/pages/shared/selectors/ledger_appearance.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/ledger_cover.dart';
import 'package:beecount/providers/ledger_icons_provider.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');

class _Covers extends LedgerCoverStore {
  final directory = Directory.systemTemp.createTempSync('appearance-draft-');
  final files = <int, File>{};
  final writes = <int>[];

  @override
  Future<Uint8List> prepare(XFile input) => input.readAsBytes();

  @override
  Future<File?> load(Ledger ledger) async => files[ledger.id];

  @override
  Future<void> save(Ledger ledger, Uint8List? bytes) async {
    writes.add(ledger.id);
    if (bytes == null) {
      files.remove(ledger.id);
    } else {
      files[ledger.id] = File('${directory.path}/${ledger.id}.png')
        ..writeAsBytesSync(bytes);
    }
  }
}

void main() {
  final ledger = Ledger(
    id: 2,
    name: '旅行',
    currency: 'USD',
    type: 'personal',
    createdAt: DateTime(2026),
    syncId: 'travel',
    myRole: 'owner',
    memberCount: 1,
    isShared: false,
    monthStartDay: 1,
  );
  final session = StateProvider<LedgerIconSession?>((_) => null);
  late ProviderContainer container;
  late _Covers covers;
  late LedgerAppearanceDraft draft;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    draft = const LedgerAppearanceDraft();
    covers = _Covers();
    container = ProviderContainer(overrides: [
      currentLedgerIdProvider.overrideWith((_) => 1),
      currentLedgerProvider.overrideWith(
        (_) => Stream.value(ledger.copyWith(name: '新名称')),
      ),
      ledgerIconSessionProvider.overrideWith((ref) => ref.watch(session)),
      ledgerCoverStoreProvider.overrideWithValue(covers),
      ledgerCoverPickerProvider
          .overrideWithValue(() async => XFile.fromData(_png)),
    ]);
    addTearDown(container.dispose);
    addTearDown(() => covers.directory.deleteSync(recursive: true));
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(350, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: beeTheme().copyWith(platform: TargetPlatform.android),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: StatefulBuilder(builder: (_, setState) {
          return LedgerAppearanceFields(
            ledger: ledger,
            draft: draft,
            onChanged: (value) => setState(() => draft = value),
          );
        })),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final thumbnail = find.descendant(
      of: find.byKey(const ValueKey('ledger-appearance-cover')),
      matching: find.byType(Image));

  testWidgets('非当前账本预览不引用首页金额，二次取消保留草稿，退出表单不落盘', (tester) async {
    await open(tester);
    await tap(tester, 'ledger-appearance-icon');
    await tap(tester, 'account-icon-gift');
    await tap(tester, 'ledger-appearance-cover');
    final summary = tester.widget<BeeSummaryCard>(find.byType(BeeSummaryCard));
    expect(summary.hidden, isTrue);
    expect(summary.currencyLabel, 'USD');
    expect([summary.amount, summary.income, summary.expense],
        everyElement(isEmpty));
    expect(summary.budget, isNull);
    await tap(tester, 'ledger-cover-pick');
    await tap(tester, 'ledger-cover-save');
    expect(tester.widget<Image>(thumbnail).image, isA<MemoryImage>());
    final staged = draft;

    await tap(tester, 'ledger-appearance-cover');
    expect(find.byKey(const ValueKey('ledger-cover-image')), findsOneWidget);
    await tap(tester, 'ledger-cover-reset');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(draft, same(staged));
    expect(tester.widget<Image>(thumbnail).image, isA<MemoryImage>());
    await tap(tester, 'ledger-appearance-icon');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(draft, same(staged));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(container.read(ledgerIconProvider(ledger)), isNull);
    expect(covers.writes, isEmpty);
    expect(container.read(currentLedgerIdProvider), 1);
  });

  testWidgets('保存与恢复只写入编辑的账本，图标和封面都延迟到表单提交', (tester) async {
    await open(tester);
    await tap(tester, 'ledger-appearance-cover');
    await tap(tester, 'ledger-cover-pick');
    await tap(tester, 'ledger-cover-save');
    await tap(tester, 'ledger-appearance-icon');
    await tap(tester, 'account-icon-gift');
    expect(draft.hasChanges, isTrue);
    expect(covers.writes, isEmpty);
    expect(container.read(ledgerIconProvider(ledger)), isNull);
    await draft.save(container, ledger);
    expect(covers.writes, [2]);
    expect(covers.files[2]!.readAsBytesSync(), _png);
    expect(
        container.read(ledgerIconsProvider).requireValue, {'travel': 'gift'});

    draft = const LedgerAppearanceDraft();
    await open(tester);
    expect(tester.widget<Image>(thumbnail).image, FileImage(covers.files[2]!));
    await tap(tester, 'ledger-appearance-icon');
    await tap(tester, 'account-icon-auto');
    await tap(tester, 'ledger-appearance-cover');
    await tap(tester, 'ledger-cover-reset');
    await tap(tester, 'ledger-cover-save');
    expect(thumbnail, findsNothing);
    expect(container.read(ledgerIconProvider(ledger)), 'gift');
    expect(covers.writes, [2]);
    await draft.save(container, ledger);
    expect(container.read(ledgerIconProvider(ledger)), isNull);
    expect(covers.writes, [2, 2]);
    expect(covers.files, isEmpty);
    expect(container.read(currentLedgerIdProvider), 1);
  });

  test('同时改名和设置封面时刷新首页已订阅的新账本行', () async {
    container.read(currentLedgerIdProvider.notifier).state = ledger.id;
    final renamed = (await container.read(currentLedgerProvider.future))!;
    final cover = ledgerCoverProvider(renamed);
    final subscription = container.listen(cover, (_, __) {});
    addTearDown(subscription.close);
    expect(await container.read(cover.future), isNull);
    await LedgerAppearanceDraft(cover: LedgerCoverDraft(_png))
        .save(container, ledger);
    expect(await container.read(cover.future), same(covers.files[ledger.id]));
  });

  testWidgets('选图后切换账号，保存时拒绝将旧草稿写入新账号', (tester) async {
    await open(tester);
    await tap(tester, 'ledger-appearance-icon');
    await tap(tester, 'account-icon-gift');
    container.read(session.notifier).state =
        LedgerIconSession('other', (_) async => fail('Unexpected upload'));
    await tester.pumpAndSettle();
    await expectLater(draft.save(container, ledger), throwsStateError);
    expect(container.read(ledgerIconsProvider).requireValue, isEmpty);
  });
}
