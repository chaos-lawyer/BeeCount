import 'dart:ui' show Locale;

class AccountBrand {
  const AccountBrand(
      this.key, this.chinese, this.traditional, this.english, this.aliases);

  final String key, chinese, traditional, english;
  final List<String> aliases;

  String get asset => 'assets/icons/account_brands/$key.webp';

  String label(Locale locale) {
    if (locale.languageCode != 'zh') return english;
    return locale.countryCode == 'TW' ||
            locale.countryCode == 'HK' ||
            locale.scriptCode == 'Hant'
        ? traditional
        : chinese;
  }
}

/// Bank names are persisted by the existing account form and synced as before.
const accountBanks = [
  AccountBrand("icbc", "中国工商银行", "中國工商銀行", "ICBC", [
    "工商银行",
    "工商銀行",
    "工商卡",
    "工行",
    "工银",
    "工銀",
    "Industrial and Commercial Bank of China"
  ]),
  AccountBrand("abc", "中国农业银行", "中國農業銀行", "Agricultural Bank of China",
      ["农业银行", "農業銀行", "农业卡", "農業卡", "农行", "農行", "abc"]),
  AccountBrand(
      "boc", "中国银行", "中國銀行", "Bank of China", ["中行", "中银信用卡", "中銀信用卡", "boc"]),
  AccountBrand("ccb", "中国建设银行", "中國建設銀行", "China Construction Bank",
      ["建设银行", "建設銀行", "建设卡", "建設卡", "建行", "ccb"]),
  AccountBrand(
      "bocom", "交通银行", "交通銀行", "Bank of Communications", ["交行", "bocom"]),
  AccountBrand("psbc", "中国邮政储蓄银行", "中國郵政儲蓄銀行", "Postal Savings Bank of China",
      ["邮储", "郵儲", "邮政储蓄", "郵政儲蓄", "邮政银行", "郵政銀行", "psbc"]),
  AccountBrand(
      "cmb", "招商银行", "招商銀行", "China Merchants Bank", ["招行", "招商卡", "cmb"]),
  AccountBrand("ceb", "中国光大银行", "中國光大銀行", "China Everbright Bank",
      ["光大银行", "光大銀行", "光大信用卡", "光大卡", "ceb"]),
  AccountBrand("cncb", "中信银行", "中信銀行", "China CITIC Bank",
      ["中信信用卡", "中信卡", "cncb", "citic bank"]),
  AccountBrand("spdb", "浦发银行", "浦發銀行", "Shanghai Pudong Development Bank",
      ["浦东发展银行", "浦東發展銀行", "浦发", "浦發", "spdb"]),
  AccountBrand("cib", "兴业银行", "興業銀行", "Industrial Bank",
      ["兴业信用卡", "興業信用卡", "兴业卡", "興業卡", "cib"]),
  AccountBrand("cmbc", "中国民生银行", "中國民生銀行", "China Minsheng Bank",
      ["民生银行", "民生銀行", "民生信用卡", "民生卡", "cmbc"]),
  AccountBrand("pab", "平安银行", "平安銀行", "Ping An Bank",
      ["平安口袋银行", "平安口袋銀行", "平安信用卡", "平安卡", "pab"]),
  AccountBrand("cgb", "广发银行", "廣發銀行", "China Guangfa Bank",
      ["广发信用卡", "廣發信用卡", "广发卡", "廣發卡", "cgb"]),
  AccountBrand("hxb", "华夏银行", "華夏銀行", "Hua Xia Bank",
      ["华夏信用卡", "華夏信用卡", "华夏卡", "華夏卡", "hxb"]),
  AccountBrand(
      "bob", "北京银行", "北京銀行", "Bank of Beijing", ["北京银行信用卡", "北京銀行信用卡", "bob"]),
  AccountBrand(
      "bos", "上海银行", "上海銀行", "Bank of Shanghai", ["上银信用卡", "上銀信用卡", "bos"]),
  AccountBrand(
      "mybank", "网商银行", "網商銀行", "MYbank", ["网商贷", "網商貸", "网商卡", "網商卡"]),
];

const _serviceBrands = [
  AccountBrand("alipay", "支付宝", "支付寶", "Alipay", ["花呗", "花唄", "余额宝", "餘額寶"]),
  AccountBrand("wechat", "微信", "微信", "WeChat", ["微信支付", "weixin"]),
  AccountBrand("meituan", "美团", "美團", "Meituan", ["美团月付", "美團月付"]),
  AccountBrand("jd", "京东", "京東", "JD.com", ["京东礼品卡", "京東禮品卡", "京东E卡", "京東E卡"]),
  AccountBrand("jdfinance", "京东金融", "京東金融", "JD Finance",
      ["京东理财", "京東理財", "京东白条", "京東白條", "白条", "白條"]),
  AccountBrand("licaitong", "腾讯理财通", "騰訊理財通", "Licaitong",
      ["理财通", "理財通", "腾讯活期", "騰訊活期"]),
  AccountBrand("starbucks", "星巴克", "星巴克", "Starbucks", ["星礼卡", "星禮卡", "星享卡"]),
  AccountBrand("luckin", "瑞幸咖啡", "瑞幸咖啡", "Luckin Coffee", ["瑞幸", "luckin"]),
  AccountBrand("sams", "山姆会员商店", "山姆會員商店", "Sam’s Club", ["山姆", "sam club"]),
  AccountBrand("freshippo", "盒马", "盒馬", "Freshippo", ["盒马鲜生", "盒馬鮮生"]),
];

final _ascii = RegExp(r'^[a-z0-9 .-]+$');

bool _hasAlias(String value, String alias) {
  final text = alias.toLowerCase();
  if (!value.contains(text)) return false;
  if (!_ascii.hasMatch(text)) return true;
  return RegExp('(^|[^a-z0-9])${RegExp.escape(text)}' r'([^a-z0-9]|$)')
      .hasMatch(value);
}

Iterable<String> _aliases(AccountBrand brand) => [
      ...brand.aliases,
      brand.chinese,
      brand.traditional,
      brand.english,
    ];

AccountBrand? _match(String? input, List<AccountBrand> catalog) {
  final value = input?.trim().toLowerCase();
  if (value == null || value.isEmpty) return null;
  // Specific provider or card names take precedence over shorter brand aliases.
  AccountBrand? best;
  var bestLength = 0;
  for (final brand in catalog) {
    for (final alias in _aliases(brand)) {
      if (alias.length > bestLength && _hasAlias(value, alias)) {
        best = brand;
        bestLength = alias.length;
      }
    }
  }
  return best;
}

AccountBrand? resolveAccountBrand(
    {required String type, String? name, String? bankName}) {
  if (type == 'cash' || type == 'vehicle' || type == 'real_estate') return null;
  final identifiedBank = switch (type) {
    'bank_card' ||
    'credit_card' ||
    'deposit' ||
    'investment' ||
    'loan' ||
    'other' =>
      _match(bankName, accountBanks) ?? _match(name, accountBanks),
    _ => null,
  };
  if (identifiedBank != null) return identifiedBank;
  return _match(name, _serviceBrands) ??
      (type == 'alipay'
          ? _serviceBrands[0]
          : type == 'wechat'
              ? _serviceBrands[1]
              : null);
}
