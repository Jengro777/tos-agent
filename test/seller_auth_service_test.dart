import 'dart:convert';

import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/seller_auth_service.dart';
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
      expect(session.token.authorization, 'bearer access');
      expect(session.token.scope, 'seller_server');
      expect(session.token.expiresAt, isNotNull);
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
