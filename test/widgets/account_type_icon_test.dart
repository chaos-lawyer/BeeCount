import 'package:beecount/data/db.dart' show Account;
import 'package:beecount/utils/account_brands.dart';
import 'package:beecount/utils/account_type_utils.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('自动识别和手动指定的通用卡片使用相同圆角', (tester) async {
    for (final brand in generalAccountIcons) {
      for (final icon in [
        AccountTypeIcon(type: 'cash', accountName: brand.chinese, size: 28),
        AccountTypeIcon(type: 'other', brandIcon: brand.key, size: 32),
      ]) {
        await tester.pumpWidget(Center(child: icon));
        final clip = tester.widget<ClipRRect>(find.byType(ClipRRect));
        expect(clip.borderRadius, BorderRadius.circular(icon.size * .26));
        expect(find.image(AssetImage(brand.asset)), findsOneWidget);
      }
    }
  });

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
