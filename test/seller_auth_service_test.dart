import 'dart:convert';

import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant/seller_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('seller password encryption matches the seller web contract', () {
    expect(
      SellerAuthService.encryptPassword('tos123'),
      'e4/YKfGOnMI71MGPTdMKmQ==',
    );
  });

  test(
    'seller login parses a wrapped token and sends the expected request',
    () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/store/findCurrent')) {
          expect(request.method, 'GET');
          expect(request.headers['Authorization'], 'Bearer access');
          return http.Response(
            jsonEncode({
              'code': 0,
              'data': {
                'id': '9001',
                'storeName': 'Tospino Test Store',
                'storeCode': 'SC-0001',
                'storeLogoUrl': 'https://cdn.example.com/store-logo.png',
                'tradeForm': 2,
                'sellerUser': {'account': 'login-account'},
              },
            }),
            200,
          );
        }
        expect(
          request.url.toString(),
          'https://tospinomallapi-test.tospinomall.com'
          '/admin/ums/seller/login',
        );
        expect(request.method, 'POST');
        expect(request.headers['Authorization'], 'Basic c2VsbGVyOnNlbGxlcg==');
        expect(request.headers['ClientType'], 'web');
        expect(request.headers['Site'], 'ghana');
        expect(Uri.splitQueryString(request.body), {
          'username': 'tos123',
          'password': 'e4/YKfGOnMI71MGPTdMKmQ==',
          'grant_type': 'password',
          'site': 'ghana',
        });
        return http.Response(
          jsonEncode({
            'code': 0,
            'msg': 'ok',
            'data': {
              'access_token': 'access',
              'refresh_token': 'refresh',
              'token_type': 'bearer',
              'expires_in': 3600,
              'scope': 'seller_server',
            },
          }),
          200,
        );
      });
      final auth = SellerAuthService(
        client: client,
        environment: SellerEnvironment.test,
      );

      final session = await auth.login('tos123', 'tos123');

      expect(session.key, 'tos123@ghana');
      expect(session.token.accessToken, 'access');
      expect(session.token.refreshToken, 'refresh');
      expect(session.token.authorization, 'Bearer access');
      expect(session.token.scope, 'seller_server');
      expect(session.token.expiresAt, isNotNull);
      expect(session.tradeForm, 2);
      expect(session.tradeTypeLabel, '跨境店铺');
      expect(session.displayStoreName, 'Tospino Test Store');
      expect(session.displayLoginAccount, 'login-account');
      expect(session.displayStoreCode, 'SC-0001');
      expect(session.displayStoreId, '9001');
      expect(
        session.displayStoreLogoUrl,
        'https://cdn.example.com/store-logo.png',
      );
    },
  );

  test('seller refresh keeps the old refresh token when omitted', () async {
    final client = MockClient((request) async {
      expect(
        request.url.toString(),
        'https://oauthapi-test.tospinomall.com'
        '/auth/oauth/token?grant_type=refresh_token',
      );
      expect(Uri.splitQueryString(request.body), {
        'refresh_token': 'old-refresh',
        'scope': 'seller_server',
      });
      return http.Response(
        jsonEncode({
          'access_token': 'next-access',
          'token_type': 'Bearer',
          'expires_in': '120',
          'scope': 'seller_server',
        }),
        200,
      );
    });
    final auth = SellerAuthService(
      client: client,
      environment: SellerEnvironment.test,
    );
    const token = SellerToken(
      accessToken: 'old-access',
      refreshToken: 'old-refresh',
      tokenType: 'Bearer',
      scope: 'seller_server',
      expiresIn: 0,
      expiresAt: null,
    );

    final refreshed = await auth.refresh(token);

    expect(refreshed.accessToken, 'next-access');
    expect(refreshed.refreshToken, 'old-refresh');
    expect(refreshed.expiresIn, 120);
  });

  test('seller email code login uses the mobile token endpoint', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/store/findCurrent')) {
        return http.Response(
          jsonEncode({
            'code': 0,
            'data': {
              'id': '9002',
              'storeName': 'Local Test Store',
              'storeCode': 'SC-0002',
              'tradeForm': 1,
              'sellerUser': {'account': 'email-login'},
            },
          }),
          200,
        );
      }
      expect(request.method, 'POST');
      expect(request.url.path, '/auth/mobile/token/sms');
      expect(request.url.queryParameters, {
        'grant_type': 'mobile',
        'mobile': 'seller-name@example.com',
        'code': '123456',
        'site': 'ghana',
      });
      expect(request.body, request.url.query);
      return http.Response(
        jsonEncode({
          'access_token': 'code-access',
          'refresh_token': 'code-refresh',
          'token_type': 'Bearer',
          'expires_in': 3600,
          'scope': 'seller_server',
        }),
        200,
      );
    });
    final auth = SellerAuthService(
      client: client,
      environment: SellerEnvironment.test,
    );

    final session = await auth.loginWithCode(
      type: SellerCodeLoginType.email,
      identifier: 'seller-name@example.com',
      code: '123456',
    );

    expect(session.key, 'seller-name@example.com@ghana');
    expect(session.token.accessToken, 'code-access');
    expect(session.token.refreshToken, 'code-refresh');
    expect(session.tradeForm, 1);
    expect(session.tradeTypeLabel, '本土店铺');
  });

  test(
    'seller phone code request sends the seller verification contract',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/admin/ums/checkcode/getPhoneCode');
        expect(request.url.queryParameters, {
          'phone': '551234567',
          'phonePrefix': '+233',
          'userType': 'seller',
          'type': '2',
        });
        expect(request.headers['Authorization'], 'Basic dGVzdDp0ZXN0');
        return http.Response(
          jsonEncode({'code': 0, 'msg': 'ok', 'data': '654321'}),
          200,
        );
      });
      final auth = SellerAuthService(
        client: client,
        environment: SellerEnvironment.test,
      );

      final code = await auth.sendPhoneCode(
        phonePrefix: '+233',
        phone: '551234567',
      );

      expect(code, '654321');
    },
  );

  test(
    'seller email code request uses the email verification endpoint',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/admin/ums/checkcode/getEmailCode');
        expect(request.url.queryParameters, {
          'email': 'seller@example.com',
          'userType': 'seller',
          'type': '3',
        });
        expect(request.headers['Authorization'], 'Basic dGVzdDp0ZXN0');
        return http.Response(
          jsonEncode({'code': 0, 'msg': 'ok', 'data': '246810'}),
          200,
        );
      });
      final auth = SellerAuthService(
        client: client,
        environment: SellerEnvironment.test,
      );

      final code = await auth.sendEmailCode('seller@example.com');

      expect(code, '246810');
    },
  );

  test('seller login surfaces API business errors', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({'code': 401, 'msg': 'bad credentials', 'data': null}),
        200,
      ),
    );
    final auth = SellerAuthService(
      client: client,
      environment: SellerEnvironment.test,
    );

    expect(
      () => auth.login('tos123', 'wrong'),
      throwsA(
        isA<SellerAuthException>().having(
          (error) => error.message,
          'message',
          contains('bad credentials'),
        ),
      ),
    );
  });
}
