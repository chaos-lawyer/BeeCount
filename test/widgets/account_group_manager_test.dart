import 'dart:convert';

import 'package:beecount/data/db.dart';
import 'package:beecount/l10n/app_localizations.dart';
import 'package:beecount/pages/account/overview/widgets/account_group_views.dart';
import 'package:beecount/pages/account/widgets/account_group_manager.dart';
import 'package:beecount/providers.dart';
import 'package:beecount/providers/account_groups_provider.dart';
import 'package:beecount/services/currency/rate_math.dart';
import 'package:beecount/utils/account_type_utils.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Account _account(int id, String type,
        {bool hidden = false,
        bool excluded = false,
        String currency = 'CNY'}) =>
    Account(
        id: id,
        ledgerId: 1,
        type: type,
        name: '账户$id',
        currency: currency,
        syncId: 'a$id',
        initialBalance: 0,
        sortOrder: id,
        hidden: hidden,
        excludeFromTotal: excluded);

void main() {
  final items = [
    _account(1, 'cash'),
    _account(2, 'credit_card'),
    _account(3, 'cash', hidden: true),
    _account(4, 'cash', excluded: true),
    _account(5, 'cash', currency: 'USD'),
    _account(6, 'cash', currency: 'EUR'),
    _account(7, 'cash'),
  ];
  final byType = {
    'cash': items.where((a) => a.type == 'cash').toList(),
    'credit_card': [items[1]],
  };
  const layout = AccountGroupLayout(
    groups: [
      CustomAccountGroup(
          id: 'groupA',
          name: '旅行',
          icon: 'emoji:🍜',
          accountIds: ['a1', 'a2', 'a3', 'a4', 'a5', 'a6'])
    ],
    defaultIcons: {'fixed_receivable': 'emoji:🚗'},
  );

  test('混合分组按账户自身类型筛选，独立保留隐藏区、默认图标和未分配账户', () {
    final views = accountGroupViews(layout, byType);
    expect(views.first.accounts.map((a) => a.id), [1, 4, 5, 6, 2]);
    expect(views.first.icon, 'emoji:🍜');
    expect(
        views
            .firstWhere((g) => g.builtIn == AccountGroup.daily)
            .accounts
            .single
            .id,
        7);
    expect(views.last.icon, 'emoji:🚗');
    expect(
        accountGroupViews(layout, byType, filter: 'assets')
            .first
            .accounts
            .map((a) => a.id),
        [1, 4, 5, 6]);
    expect(
        accountGroupViews(layout, byType, filter: 'liabilities')
            .first
            .accounts
            .single
            .id,
        2);
    final moved = putAccountGroup(layout,
        const CustomAccountGroup(id: 'groupB', name: '租房', accountIds: ['a2']));
    expect(moved.groups.first.accountIds, isNot(contains('a2')));
    expect(moved.groups.last.accountIds, ['a2']);
    final restored =
        accountGroupViews(moved.copyWith(groups: [moved.groups.first]), byType);
    expect(
        restored
            .firstWhere((g) => g.builtIn == AccountGroup.liability)
            .accounts
            .single
            .id,
        2);
  });

  test('分组构成保留隐藏余额、溢缴款与跨币种折算，剔除不计入账户和缺汇率币种', () {
    final composition = accountGroupComposition(
        layout,
        byType,
        {
          for (final account in items)
            account.id: (
              balance: account.id.toDouble(),
              income: 0.0,
              expense: 0.0
            )
        },
        base: 'CNY',
        rates: const {'USD': EffectiveRate(rate: '7', manual: true)});
    expect({
      for (final item in composition)
        (item.group.id, item.type): item.totalBalance
    }, {
      ('groupA', 'cash'): 39.0,
      ('groupA', 'credit_card_overpayment'): 2.0,
      ('daily', 'cash'): 7.0,
    });
  });

  testWidgets('分组管理可添加、移动、改名、选择及还原图标，并保留账户身份', (t) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      accountGroupSessionProvider.overrideWithValue(null),
      allAccountsStreamProvider
          .overrideWith((ref) => Stream.value(items.take(2).toList())),
    ]);
    addTearDown(container.dispose);
    await container.read(accountGroupsProvider.future);
    await container.read(accountGroupsProvider.notifier).save(layout);
    await t.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: beeTheme(brightness: Brightness.dark),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AccountGroupManager(),
        )));
    await t.pumpAndSettle();
    AccountGroupLayout current() =>
        container.read(accountGroupsProvider).requireValue;
    Finder key(String name) => find.byKey(ValueKey(name));
    Future<void> tap(Finder finder) async {
      await t.ensureVisible(finder);
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    Future<void> setEmoji() async {
      await t.enterText(key('account-icon-emoji'), '🍜');
      await t.pump();
      await tap(key('account-icon-emoji-confirm'));
    }

    await tap(key('default-group-daily'));
    await setEmoji();
    expect(current().defaultIcons['daily'], 'emoji:🍜');
    await tap(key('default-group-daily'));
    await tap(key('account-icon-auto'));
    expect(current().defaultIcons, layout.defaultIcons);
    await tap(key('create-account-group'));
    await t.enterText(find.byType(TextField), '旅行');
    await tap(find.text('保存'));
    expect(current().groups, hasLength(1));
    await t.enterText(find.byType(TextField), '  临时账户  ');
    await tap(find.text('分组图标'));
    await setEmoji();
    await tap(key('assign-account-2'));
    await tap(find.text('保存'));
    final group = current().groups.last;
    expect(group.name, '临时账户');
    expect(group.icon, 'emoji:🍜');
    expect(group.accountIds, ['a2']);
    expect(current().groups.first.accountIds, ['a1', 'a3', 'a4', 'a5', 'a6']);
    await tap(key('manage-group-${group.id}'));
    await t.enterText(find.byType(TextField), '工作');
    await tap(find.text('保存'));
    expect(current().groups.last.name, '工作');
    await tap(key('manage-group-${group.id}'));
    await tap(find.byTooltip('删除分组'));
    await tap(find.text('删除'));
    expect(current().groups.single.id, 'groupA');
    expect(
        accountGroupViews(current(), byType)
            .firstWhere((g) => g.builtIn == AccountGroup.liability)
            .accounts
            .single
            .id,
        2);
    expect(t.takeException(), isNull);
  });

  testWidgets('删除全部默认分组后保留账户、顺序和图标，可以逐个恢复', (t) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      accountGroupSessionProvider.overrideWithValue(null),
      allAccountsStreamProvider.overrideWith((ref) => Stream.value(items)),
    ]);
    addTearDown(container.dispose);
    await container.read(accountGroupsProvider.future);
    final before = layout.copyWith(
      groupOrder: ['daily', 'groupA', 'fixed_receivable'],
      accountOrder: ['a2', 'a7', 'a3', 'a1'],
      defaultIcons: {'daily': 'gift'},
    );
    await container.read(accountGroupsProvider.notifier).save(before);
    await t.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: beeTheme(),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AccountGroupManager(),
      ),
    ));
    await t.pumpAndSettle();
    AccountGroupLayout current() =>
        container.read(accountGroupsProvider).requireValue;
    Future<void> tap(Finder target) async {
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Finder key(String name) => find.byKey(ValueKey(name));
    await tap(key('remove-default-daily'));
    await tap(find.text('取消'));
    expect(current().sameContent(before), isTrue);
    for (final group in AccountGroup.values) {
      await tap(key('remove-default-${defaultGroupKey(group)}'));
      await tap(find.text('删除'));
      expect(key('default-group-${group.name}'), findsNothing);
    }
    expect(current().groupOrder, ['groupA']);
    expect(current().removedDefaults, hasLength(4));
    expect(current().accountOrder, before.accountOrder);
    expect(current().defaultIcons, before.defaultIcons);
    final views = accountGroupViews(current(), byType);
    expect(views.map((g) => g.id), ['groupA', '@ungrouped']);
    expect(views.first.accounts.map((a) => a.id), [2, 1, 4, 5, 6]);
    expect(views.last.accounts.single.id, 7);
    final legacy = current()
        .copyWith(groups: [current().groups.single.copyWith(id: 'ungrouped')]);
    final separate = accountGroupViews(legacy, byType);
    expect(separate.map((g) => g.id), ['ungrouped', '@ungrouped']);
    expect(separate.first.accounts, views.first.accounts);
    expect(separate.last.accounts, views.last.accounts);
    await tap(key('restore-defaults'));
    await tap(key('restore-default-daily'));
    expect(current().removedDefaults, hasLength(3));
    expect(key('default-group-daily'), findsOneWidget);
    final restored = accountGroupViews(current(), byType);
    expect(restored.last.id, 'daily');
    expect(restored.last.icon, 'gift');
    expect(restored.last.accounts.single.id, 7);
    expect(restored.first.accounts.map((a) => a.id), [2, 1, 4, 5, 6]);
    expect(t.takeException(), isNull);
  });

  testWidgets('本机分组与云端冲突后锁定编辑，用户确认后再切换到云端', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 675);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const remote = AccountGroupLayout(version: 2, groups: [
      CustomAccountGroup(id: 'groupB', name: '假日'),
    ]);
    SharedPreferences.setMockInitialValues({
      'account_groups.v1.local': jsonEncode({
        ...layout.toJson(),
        'pending': true,
        'conflict': remote.toJson(),
      })
    });
    final container = ProviderContainer(overrides: [
      accountGroupSessionProvider.overrideWithValue(null),
      allAccountsStreamProvider.overrideWith((ref) => Stream.value(items)),
    ]);
    addTearDown(container.dispose);
    await container.read(accountGroupsProvider.future);
    await t.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: beeTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AccountGroupManager(),
        )));
    await t.pumpAndSettle();
    final create = find.byKey(const ValueKey('create-account-group'));
    expect(t.widget<BeeMenuRow>(create).onTap, isNull);
    await t.tap(find.byKey(const ValueKey('account-groups-use-cloud')));
    await t.pumpAndSettle();
    expect(container.read(accountGroupsConflictProvider), isTrue);
    final l = AppLocalizations.of(t.element(find.byType(BeeDialog)));
    await t.tap(find.text(l.commonConfirm));
    await t.pumpAndSettle();
    expect(container.read(accountGroupsConflictProvider), isFalse);
    expect(container.read(accountGroupsProvider).requireValue.version, 2);
    expect(find.text('假日'), findsOneWidget);
    expect(t.widget<BeeMenuRow>(create).onTap, isNotNull);
    expect(t.takeException(), isNull);
  });
}
