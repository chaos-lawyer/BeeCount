import 'dart:io';

import 'package:beecount/l10n/app_localizations_en.dart';
import 'package:beecount/l10n/app_localizations_zh.dart';
import 'package:beecount/pages/category/editor/bindings/category_icon_catalog.dart';
import 'package:beecount/pages/category/editor/bindings/category_line_icon_names.dart';
import 'package:beecount/pages/shared/resources/bindings/recording_category_icon.dart';
import 'package:beecount/services/data/category_service.dart';
import 'package:beecount/services/data/seed_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('日常支出和装修分类在编辑器中可选，Material 与线框均能区别展示', () {
    const names = [
      '三餐',
      '零食',
      '食材',
      '学习',
      '文具',
      '日用品',
      '衣服',
      '美妆',
      '家具',
      '电器数码',
      '交通',
      '快递费',
      '住房',
      '水电煤',
      '话费网费',
      '医疗',
      '保险',
      '娱乐',
      '付费会员',
      '请客送礼',
      '转账',
      '意外',
      '烂账',
      '工作',
      '宠物',
      '股票基金',
      '发红包',
      '厨房',
      '其它',
      '0',
      '中介费',
      '人工费',
      '全屋定制',
      '卫浴',
      '地板瓷砖',
      '家电',
      '工具',
      '平账',
      '房款',
      '捐赠慈善',
      '插座',
      '灯具',
      '税费',
      '窗帘',
      '线路改造',
      '装饰物品',
      '辅助材料',
      '门窗',
    ];
    final suggestions = names.map(CategoryService.suggestedIcon).toSet();
    for (final locale in [
      AppLocalizationsZh(),
      AppLocalizationsZhTw(),
      AppLocalizationsEn()
    ]) {
      final keys = categoryEditorIconGroups(locale, 'expense')
          .expand((group) => group.iconKeys);
      expect(keys, containsAll(suggestions));
    }
    final lines = <String>{};
    final material = <IconData>{};
    for (final name in names) {
      final key = CategoryService.suggestedIcon(name);
      expect(key, isNot('category'), reason: name);
      final line = categoryLineIconNames[key]!;
      final glyph = CategoryService.getCategoryIcon(key);
      expect(line, isNot('Shapes'), reason: name);
      expect(glyph, isNot(Icons.category), reason: name);
      lines.add(line);
      material.add(glyph);
      for (final icon in [null, '', 'category', 'unknown']) {
        expect(categoryLineIcon(icon, name), line, reason: name);
        expect(CategoryService.getCategoryIcon(icon, categoryName: name), glyph,
            reason: name);
      }
    }
    // Web 旧版选择器只提供 local_dining，和 restaurant_menu 同为交叉餐具。
    expect(categoryLineIcon('local_dining', '食材'),
        isNot(categoryLineIcon('restaurant', '三餐')));
    expect(lines, hasLength(names.length));
    expect(material, hasLength(names.length));
  });

  test('支出与收入分别可选 300 种以上图案，按实际 SVG 内容去重', () async {
    final assets = <String, String>{};
    for (final locale in [
      AppLocalizationsZh(),
      AppLocalizationsZhTw(),
      AppLocalizationsEn(),
    ]) {
      for (final kind in ['expense', 'income']) {
        final groups = categoryEditorIconGroups(locale, kind);
        final keys = groups.expand((group) => group.iconKeys).toList();
        expect(keys.toSet().length, keys.length);
        expect(groups.every((group) => group.iconKeys.isNotEmpty), isTrue);
        expect(groups.every((group) => group.iconKeys.length <= 36), isTrue,
            reason: '分类选择按组展示，避免超长图标网格');
        expect(
            keys,
            containsAll([
              'luggage',
              'backpack',
              'cabin',
              'sailing',
              'kayaking',
              'crib',
              'sports_volleyball',
              'local_library',
              'tv',
              'electric_car',
              'vpn_key',
              'bloodtype',
              'egg',
              'recycling',
              'umbrella',
            ]));
        final graphics = <String>{};
        for (final key in keys) {
          if (key == 'category' || key == 'circle') continue;
          final name = categoryLineIconNames[key]!;
          final svg = assets[name] ??= await rootBundle
              .loadString('packages/beecount_ui/assets/icons/$name.svg');
          graphics.add(svg.substring(svg.indexOf('>') + 1).trim());
          expect(CategoryService.getCategoryIcon(key), isNot(Icons.category),
              reason: key);
        }
        expect(graphics.length, greaterThanOrEqualTo(300),
            reason: '${locale.localeName} $kind');
      }
    }
  });

  test('仅精确匹配缺失图标，保留手选和未匹配分类', () {
    expect(categoryPresetKey(null, '  電器數碼  '), 'devices');
    expect(categoryPresetKey('category', '全屋訂製'), 'carpenter');
    expect(categoryPresetKey('category', '坏账'), 'money_off');
    expect(categoryPresetKey('category', '壞帳'), 'money_off');
    expect(categoryPresetKey('category', '其他'), 'more_horiz');
    expect(categoryPresetKey('category', '门窗维修'), 'category');
    expect(categoryLineIcon('', null), 'Shapes');
    expect(categoryLineIcon('circle', '插座'), 'Circle');
    expect(categoryLineIcon(' star ', '窗帘'), 'Star');
    expect(CategoryService.getCategoryIcon('circle', categoryName: '插座'),
        Icons.circle);
    expect(CategoryService.getCategoryIcon(' star ', categoryName: '窗帘'),
        Icons.star);
  });

  test('预置一级、二级分类均有可用的线框与 Material 图标', () {
    final keys = {
      ...SeedService.flatExpenseCategoryKeys,
      ...SeedService.flatIncomeCategoryKeys,
      ...SeedService.hierarchicalExpenseCategories.values
          .expand((items) => items),
      ...SeedService.hierarchicalIncomeCategories.values
          .expand((items) => items),
    };
    for (final key in keys) {
      final icon = SeedService.getDefaultIcon(key);
      expect(categoryLineIconNames[icon], isNotNull, reason: key);
      expect(CategoryService.getCategoryIcon(icon), isNot(Icons.category),
          reason: key);
    }
  });

  test('原版全部内置分类标识均有线框映射与实际可读取的资源', () async {
    final source = File('lib/services/data/category_service.dart')
        .readAsStringSync()
        .split('static IconData getCategoryIcon(')
        .last;
    final savedIdentifiers =
        RegExp("case '([^']+)':").allMatches(source).map((m) => m.group(1)!);
    expect(savedIdentifiers.length, greaterThan(250));
    for (final name in savedIdentifiers) {
      expect(categoryLineIconNames[name], isNotNull,
          reason: '历史分类 $name 不能回退成不同风格的实心图标');
    }
    for (final name in categoryLineIconNames.values.toSet()) {
      final svg = await rootBundle
          .loadString('packages/beecount_ui/assets/icons/$name.svg');
      expect(svg, contains('fill="none"'), reason: name);
      expect(svg, contains('stroke-width="1.8"'), reason: name);
    }
  });
}
