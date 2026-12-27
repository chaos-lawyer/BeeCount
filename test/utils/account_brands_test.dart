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
