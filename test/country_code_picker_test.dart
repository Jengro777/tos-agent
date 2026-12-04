import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant/seller_auth_service.dart';
import 'package:country_search/country_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('bundles global country dial codes', () {
    expect(CountryData.countries.length, greaterThan(240));
    expect(
      CountryData.countries.map((country) => country.code),
      containsAll(['GH', 'CN', 'US', 'GB', 'JP', 'DE', 'BR', 'IN']),
    );
  });

  testWidgets('searches and selects country calling codes', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      AiProductPublisherApp(
        sellerAuthService: SellerAuthService(
          environment: SellerEnvironment.test,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('global-login-mode-mobile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('global-login-phone-prefix')));
    await tester.pumpAndSettle();

    expect(find.text('选择国家/地区'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('global-login-country-search')),
      'United States',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('global-login-country-option-US')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('global-login-phone-prefix-value')),
          )
          .data,
      '+1',
    );

    await tester.tap(find.byKey(const Key('global-login-phone-prefix')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('global-login-country-search')),
      '加纳',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('global-login-country-option-GH')),
      findsOneWidget,
    );
  });
}
