import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant/merchant_api_service.dart';
import 'package:ai_product_publisher/services/merchant/seller_auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

void main() {
  testWidgets('logs in, switches, and logs out seller stores', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = SellerAuthService(
      environment: SellerEnvironment.test,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/store/findCurrent')) {
          final authorization = request.headers['Authorization'] ?? '';
          final login = authorization.contains('store-a')
              ? 'store-a'
              : 'store-b';
          return _jsonResponse({
            'code': 0,
            'data': {
              'id': '900-$login',
              'storeName': login,
              'storeCode': 'SC-$login',
              'tradeForm': 2,
              'sellerUser': {'account': 'login-$login'},
            },
          });
        }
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
      if (path.contains('/listGoodsSpecModelByCategoryId')) {
        return _jsonResponse({
          'code': 0,
          'data': [
            {
              'id': 'spec-color',
              'cnSpecName': '颜色',
              'isPictureUpload': 0,
              'isSellerUploadPicture': 1,
              'specValues': [
                {'cnName': 'Black'},
                {'cnName': 'White'},
              ],
            },
            {
              'id': 'spec-size',
              'cnSpecName': '尺寸',
              'isPictureUpload': 0,
              'isSellerUploadPicture': 1,
              'specValues': [
                {'cnName': 'Standard'},
              ],
            },
          ],
        });
      }
      if (path.endsWith('/product/goods/seller/add')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return _jsonResponse({
          'code': 0,
          'msg': body['isDraft'] == 1 ? '草稿保存成功' : '商品发布成功',
        });
      }
      if (path.endsWith('/product/goods/seller/draft/query')) {
        return _jsonResponse({
          'code': 0,
          'data': {
            'records': [
              {
                'id': 'draft-store-b',
                'goodTitle': 'SoundMax Wireless Bluetooth',
                'shortTitle': 'SoundMax Wireless Bluetooth',
                'sku': 'SM-BLK',
                'price': '299',
                'stock': 500,
              },
            ],
            'total': 1,
          },
        });
      }
      return _jsonResponse({'code': 0, 'msg': '商品发布成功'});
    });

    await tester.pumpWidget(
      AiProductPublisherApp(
        sellerAuthService: auth,
        aiGatewayService: testAiGatewayService(),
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
    expect(find.text('跨境店铺 · login-store-a'), findsOneWidget);

    await _loginStore(tester, 'store-b');
    expect(find.text('store-b'), findsOneWidget);

    await _openStoreManager(tester);
    expect(find.text('添加新店铺'), findsOneWidget);
    expect(find.byKey(const Key('store-option-store-a@ghana')), findsOneWidget);
    expect(find.byKey(const Key('store-option-store-b@ghana')), findsOneWidget);
    expect(find.byKey(const Key('store-logout')), findsNothing);
    expect(find.byKey(const Key('store-logout-store-a@ghana')), findsOneWidget);
    expect(find.byKey(const Key('store-logout-store-b@ghana')), findsOneWidget);
    expect(find.text('当前店铺'), findsOneWidget);
    expect(find.text('跨境店铺'), findsNWidgets(2));
    expect(find.text('登录账号：login-store-a'), findsOneWidget);
    expect(find.text('登录账号：login-store-b'), findsOneWidget);
    expect(find.text('店铺编码：SC-store-a · 店铺 ID：900-store-a'), findsOneWidget);
    expect(find.text('店铺编码：SC-store-b · 店铺 ID：900-store-b'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('store-option-store-a@ghana')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('store-dialog-close')), findsOneWidget);
    expect(
      find.byKey(const Key('store-current-store-a@ghana')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('store-current-store-b@ghana')), findsNothing);
    await tester.tap(find.byKey(const Key('store-dialog-close')));
    await tester.pumpAndSettle();
    expect(find.text('store-a'), findsOneWidget);

    await _openStoreManager(tester);
    await tester.tap(find.byKey(const Key('store-logout-store-a@ghana')));
    await tester.pumpAndSettle();

    expect(find.text('store-a'), findsNothing);
    expect(find.text('store-b'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      testProductMaterial,
    );
    await tester.pump();
    await tester.tap(find.text('开始生成'));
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
    expect(find.byKey(const Key('publisher-publish')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('publisher-save-draft')));
    await tester.tap(find.byKey(const Key('publisher-save-draft')));
    await tester.pumpAndSettle();

    expect(
      find.text('草稿保存成功'),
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

  testWidgets('logs in with email and mobile verification codes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final authRequests = <http.Request>[];
    final auth = SellerAuthService(
      environment: SellerEnvironment.test,
      client: MockClient((request) async {
        authRequests.add(request);
        if (request.url.path.endsWith('/getEmailCode')) {
          return _jsonResponse({'code': 0, 'data': '246810'});
        }
        if (request.url.path.endsWith('/getPhoneCode')) {
          return _jsonResponse({'code': 0, 'data': '135790'});
        }
        if (request.url.path.endsWith('/auth/mobile/token/sms')) {
          final mobile = request.url.queryParameters['mobile'] ?? 'unknown';
          return _jsonResponse({
            'code': 0,
            'data': {
              'access_token': 'access-$mobile',
              'refresh_token': 'refresh-$mobile',
              'token_type': 'Bearer',
              'expires_in': 3600,
              'scope': 'seller_server',
            },
          });
        }
        return _jsonResponse({'code': 0, 'data': <Object>[]});
      }),
    );
    final merchantClient = MockClient(
      (_) async => _jsonResponse({'code': 0, 'data': <Object>[]}),
    );

    await tester.pumpWidget(
      AiProductPublisherApp(
        sellerAuthService: auth,
        aiGatewayService: testAiGatewayService(),
        merchantApiFactory: (session) =>
            MerchantApiService(session: session, client: merchantClient),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('账号密码'), findsOneWidget);
    expect(find.text('邮箱验证码'), findsOneWidget);
    expect(find.text('手机验证码'), findsOneWidget);

    await tester.tap(find.byKey(const Key('global-login-mode-email')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-email')), findsOneWidget);
    expect(find.byKey(const Key('global-login-password')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('global-login-email')),
      'seller@example.com',
    );
    await tester.tap(find.byKey(const Key('global-login-send-email-code')));
    await tester.pumpAndSettle();
    expect(_fieldController(tester, 'global-login-email-code').text, '246810');
    expect(
      authRequests.map((request) => request.url.path),
      contains('/admin/ums/checkcode/getEmailCode'),
    );

    await tester.tap(find.byKey(const Key('global-login-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-page')), findsNothing);
    expect(find.text('seller@example.com'), findsOneWidget);

    await _openStoreManager(tester);
    await tester.tap(find.byKey(const Key('store-logout')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-page')), findsOneWidget);

    await tester.tap(find.byKey(const Key('global-login-mode-mobile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-phone-prefix')), findsOneWidget);
    expect(find.byKey(const Key('global-login-phone')), findsOneWidget);
    await tester.tap(find.byKey(const Key('global-login-phone-prefix')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('global-login-country-search')),
      'United States',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('global-login-country-option-US')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('global-login-phone')),
      '551234567',
    );
    await tester.tap(find.byKey(const Key('global-login-send-phone-code')));
    await tester.pumpAndSettle();
    expect(_fieldController(tester, 'global-login-phone-code').text, '135790');
    expect(
      authRequests.map((request) => request.url.queryParameters),
      anyElement(
        equals({
          'phone': '551234567',
          'phonePrefix': '+1',
          'userType': 'seller',
          'type': '2',
        }),
      ),
    );

    await tester.tap(find.byKey(const Key('global-login-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-page')), findsNothing);
    expect(find.text('+1551234567'), findsOneWidget);
  });

  testWidgets('keeps all login methods usable on compact screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      AiProductPublisherApp(
        sellerAuthService: SellerAuthService(
          environment: SellerEnvironment.test,
        ),
        aiGatewayService: testAiGatewayService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('global-login-mode-email')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-email')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('global-login-mode-mobile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-login-phone')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

TextEditingController _fieldController(WidgetTester tester, String key) {
  return tester
      .widget<TextField>(
        find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byType(TextField),
        ),
      )
      .controller!;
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
