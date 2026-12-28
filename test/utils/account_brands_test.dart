import 'dart:ui' show instantiateImageCodec;

import 'package:beecount/utils/account_brands.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('开户行优先，简称、繁体和外文可识别，未知值保留通用图标', () {
    expect(resolveAccountBrand(type: 'bank_card', name: '建行工资卡')?.key, 'ccb');
    expect(
        resolveAccountBrand(
                type: 'credit_card', name: '浦发备用卡', bankName: '興業銀行')
            ?.key,
        'cib');
    expect(
        resolveAccountBrand(type: 'bank_card', name: 'PSBC 1234')?.key, 'psbc');
    expect(resolveAccountBrand(type: 'other', name: '京东礼品卡')?.key, 'jd');
    expect(resolveAccountBrand(type: 'credit_card', name: '京东白条')?.key,
        'jdfinance');
    expect(resolveAccountBrand(type: 'wechat', name: '微信（建行）')?.key, 'wechat');
    expect(resolveAccountBrand(type: 'bank_card', name: '账户 ABCD'), isNull);
    expect(resolveAccountBrand(type: 'cash', name: '建行提款现金'), isNull);
  });

  test('现金和其他账户按名称识别常用卡片，具体卡名优先', () {
    const examples = {
      '商场 VIP 卡': 'vip',
      '员工食堂饭卡': 'meal',
      '理发店': 'haircut',
      '理发会员卡': 'haircut',
      '上海公交卡': 'transit',
      '手机充值卡': 'topup',
      '生日禮品卡': 'gift',
      '超市购物卡': 'shopping',
      '家庭加油卡': 'fuel',
      '健身会员卡': 'fitness',
      'Office PARKING PASS': 'parking',
    };
    for (final type in ['cash', 'other']) {
      for (final entry in examples.entries) {
        expect(
            resolveAccountBrand(type: type, name: entry.key)?.key, entry.value,
            reason: '$type ${entry.key}');
      }
    }
    expect(resolveAccountBrand(type: 'other', name: 'private Viper'), isNull);
    expect(resolveAccountBrand(type: 'cash', name: '备用金'), isNull);
  });

  test('通用图标不覆盖银行、服务商、支付类型或固定资产', () {
    expect(
        resolveAccountBrand(type: 'bank_card', name: '饭卡', bankName: '建行')?.key,
        'ccb');
    expect(resolveAccountBrand(type: 'other', name: '建行公交卡')?.key, 'ccb');
    expect(resolveAccountBrand(type: 'other', name: '山姆会员卡')?.key, 'sams');
    expect(resolveAccountBrand(type: 'wechat', name: '饭卡')?.key, 'wechat');
    expect(resolveAccountBrand(type: 'alipay', name: '公交卡')?.key, 'alipay');
    expect(resolveAccountBrand(type: 'cash', name: '京东礼品卡')?.key, 'gift');
    expect(resolveAccountBrand(type: 'bank_card', name: '饭卡')?.key, 'meal');
    expect(resolveAccountBrand(type: 'vehicle', name: '加油卡'), isNull);
    expect(resolveAccountBrand(type: 'real_estate', name: '停车卡'), isNull);
  });

  test('通用图标支持简繁英文及别名且不出现在银行列表', () {
    final keys = generalAccountIcons.map((icon) => icon.key).toSet();
    expect(keys, hasLength(10));
    expect(accountBanks.where((bank) => keys.contains(bank.key)), isEmpty);
    for (final icon in generalAccountIcons) {
      for (final name in [
        icon.chinese,
        icon.traditional,
        icon.english,
        ...icon.aliases
      ]) {
        expect(resolveAccountBrand(type: 'other', name: name), icon,
            reason: name);
      }
    }
  });

  test('所有通用图标都能从离线资源包解码', () async {
    for (final icon in generalAccountIcons) {
      final data = await rootBundle.load(icon.asset);
      final codec = await instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      final frame = await codec.getNextFrame();
      expect(frame.image.width, frame.image.height, reason: icon.key);
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('十八家银行在离线资源包有独立官方 WebP 图标', () async {
    expect(accountBanks.map((bank) => bank.key).toSet(), hasLength(18));
    for (final bank in accountBanks) {
      final data = await rootBundle.load(bank.asset);
      expect(
          String.fromCharCodes(
              data.buffer.asUint8List(data.offsetInBytes + 8, 4)),
          'WEBP',
          reason: bank.key);
    }
  });
}
