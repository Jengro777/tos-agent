import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant_api_service.dart';
import 'package:ai_product_publisher/services/seller_auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('logs in, switches, and logs out seller stores', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = SellerAuthService(
      environment: SellerEnvironment.test,
      client: MockClient((request) async {
        final username =
            Uri.splitQueryString(request.body)['username'] ?? 'unknown';
        return _jsonResponse({
          'code': 0,
          'msg': 'ok',
          'data': {
            'access_token': 'access-$username',
            'refresh_token': 'refresh-$username',
            'token_type': 'Bearer',
            'expires_in': 3600,
            'scope': 'seller_server',
          },
        });
      }),
    );
    final merchantClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/product/category/list/tree')) {
        return _jsonResponse({
          'code': 0,
          'data': [
            {
              'id': 42,
              'cnName': '数码产品',
              'children': [
                {
                  'id': 43,
                  'cnName': '耳机',
                  'children': [
                    {'id': 44, 'cnName': '无线耳机'},
                  ],
                },
              ],
            },
          ],
        });
      }
      if (path.endsWith('/product/brand/seller/list/can/use')) {
        return http.Response(
          jsonEncode({
            'code': 0,
            'data': [
              {'id': 7, 'brandName': 'SoundMax'},
            ],
          }),
          200,
        );
      }
      if (path.contains('/get/serviceConfig/')) {
        return _jsonResponse({
          'code': 0,
          'data': {'configs': <Object>[]},
        });
      }
      if (path.contains('/listGoodsAttributeByCategoryId')) {
        return _jsonResponse({'code': 0, 'data': <Object>[]});
      }
      return _jsonResponse({'code': 0, 'msg': '商品发布成功'});
    });

    await tester.pumpWidget(
      AiProductPublisherApp(
        sellerAuthService: auth,
        merchantApiFactory: (session) =>
            MerchantApiService(session: session, client: merchantClient),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('global-login-page')), findsOneWidget);
    expect(find.byKey(const Key('store-switcher-card')), findsNothing);
    expect(find.text('发布商品'), findsNothing);
    expect(find.text('产品素材'), findsNothing);

    await _loginStore(tester, 'store-a');
    expect(find.byKey(const Key('global-login-page')), findsNothing);
    expect(find.text('store-a'), findsOneWidget);
    expect(find.text('当前店铺 · ghana'), findsOneWidget);

    await _loginStore(tester, 'store-b');
    expect(find.text('store-b'), findsOneWidget);

    await _openStoreManager(tester);
    expect(find.text('添加新店铺'), findsOneWidget);
    expect(find.byKey(const Key('store-option-store-a@ghana')), findsOneWidget);
    expect(find.byKey(const Key('store-option-store-b@ghana')), findsOneWidget);
    expect(find.byKey(const Key('store-logout')), findsNothing);
    expect(find.byKey(const Key('store-logout-store-a@ghana')), findsOneWidget);
    expect(find.byKey(const Key('store-logout-store-b@ghana')), findsOneWidget);

    await tester.tap(find.byKey(const Key('store-option-store-a@ghana')));
    await tester.pumpAndSettle();
    expect(find.text('store-a'), findsOneWidget);

    await _openStoreManager(tester);
    await tester.tap(find.byKey(const Key('store-logout-store-a@ghana')));
    await tester.pumpAndSettle();

    expect(find.text('store-a'), findsNothing);
    expect(find.text('store-b'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      'SoundMax 无线蓝牙耳机产品素材',
    );
    await tester.pump();
    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-capability-confirm')));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('product-media-url-input')),
    );
    await tester.enterText(
      find.byKey(const Key('product-media-url-input')),
      'https://cdn.example.com/product.jpg',
    );
    await tester.ensureVisible(find.byKey(const Key('product-media-add-url')));
    await tester.tap(find.byKey(const Key('product-media-add-url')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publisher-publish')));
    await tester.pumpAndSettle();

    expect(
      find.text('商品发布成功'),
      findsOneWidget,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data)
          .whereType<String>()
          .where((text) => text.contains('失败') || text.contains('错误'))
          .join(' '),
    );

    await _openStoreManager(tester);
    await tester.tap(find.byKey(const Key('store-logout')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-page')), findsOneWidget);
    expect(find.byKey(const Key('store-switcher-card')), findsNothing);
  });
}

http.Response _jsonResponse(Map<String, dynamic> payload) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(payload)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<void> _loginStore(WidgetTester tester, String username) async {
  if (find.byKey(const Key('global-login-page')).evaluate().isNotEmpty) {
    await tester.enterText(
      find.byKey(const Key('global-login-username')),
      username,
    );
    await tester.tap(find.byKey(const Key('global-login-submit')));
    await tester.pumpAndSettle();
    return;
  }

  await _openStoreManager(tester);
  await tester.tap(find.byKey(const Key('store-login-open')));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('store-login-username')),
      matching: find.byType(TextField),
    ),
    username,
  );
  await tester.tap(find.byKey(const Key('store-login-submit')));
  await tester.pumpAndSettle();
}

Future<void> _openStoreManager(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('store-switcher-card')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('workspace-menu-stores')));
  await tester.pumpAndSettle();
}
