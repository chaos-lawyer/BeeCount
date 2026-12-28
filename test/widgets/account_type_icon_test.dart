import 'package:beecount/data/db.dart' show Account;
import 'package:beecount/utils/account_type_utils.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('账户改名时切换本地图标，普通名称和单色模式保留类型图标', (tester) async {
    const account = Account(
      id: 1,
      ledgerId: 1,
      name: '公司饭卡',
      type: 'cash',
      currency: 'CNY',
      initialBalance: 0,
      sortOrder: 0,
      hidden: false,
      excludeFromTotal: false,
    );

    Future<void> showIcon(AccountTypeIcon icon) => tester.pumpWidget(
          Directionality(
              textDirection: TextDirection.ltr, child: Center(child: icon)),
        );

    await showIcon(AccountTypeIcon.forAccount(account));
    expect(
        find.image(const AssetImage('assets/icons/account_brands/meal.webp')),
        findsOneWidget);

    await showIcon(AccountTypeIcon.forAccount(account.copyWith(name: '公交卡')));
    expect(
        find.image(
            const AssetImage('assets/icons/account_brands/transit.webp')),
        findsOneWidget);

    await showIcon(AccountTypeIcon.forAccount(account.copyWith(name: '零钱')));
    expect(find.byType(SvgPicture), findsOneWidget);

    await showIcon(const AccountTypeIcon(
        type: 'other', accountName: '理发卡', monochrome: true));
    expect(find.byType(SvgPicture), findsOneWidget);
  });
}
