import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/seller_auth_service.dart';
import 'package:flutter/material.dart';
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
        return http.Response(
          jsonEncode({
            'code': 0,
            'msg': 'ok',
            'data': {
              'access_token': 'access-$username',
              'refresh_token': 'refresh-$username',
              'token_type': 'Bearer',
              'expires_in': 3600,
              'scope': 'seller_server',
            },
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(AiProductPublisherApp(sellerAuthService: auth));
    await tester.pumpAndSettle();

    expect(find.text('本地工作区'), findsOneWidget);
    expect(find.text('点击登录店铺'), findsOneWidget);

    await _loginStore(tester, 'store-a');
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

    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-capability-confirm')));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publisher-publish')));
    await tester.pumpAndSettle();

    expect(find.text('商品发布请求已提交到 store-b · ghana'), findsOneWidget);
  });
}

Future<void> _loginStore(WidgetTester tester, String username) async {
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
