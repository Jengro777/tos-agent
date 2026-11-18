import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/client_download_service.dart';
import 'package:ai_product_publisher/services/merchant_api_service.dart';
import 'package:ai_product_publisher/services/seller_auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const authenticatedTestStore = SellerSession(
  username: 'test-store',
  site: 'ghana',
  environment: SellerEnvironment.test,
  tradeForm: 2,
  storeName: 'Tospino Test Store',
  storeCode: 'SC-0001',
  storeId: '10001',
  loginAccount: 'test-store',
  token: SellerToken(
    accessToken: 'test-access',
    refreshToken: 'test-refresh',
    tokenType: 'Bearer',
    scope: 'seller_server',
    expiresIn: 0,
    expiresAt: null,
  ),
);

AiProductPublisherApp testPublisherApp({
  SellerAuthService? sellerAuthService,
  AiGatewayService? aiGatewayService,
  ClientDownloadService? clientDownloadService,
  MerchantApiService Function(SellerSession session)? merchantApiFactory,
}) {
  return AiProductPublisherApp(
    sellerAuthService: sellerAuthService,
    aiGatewayService: aiGatewayService ?? _testAiGatewayService(),
    clientDownloadService: clientDownloadService,
    merchantApiFactory:
        merchantApiFactory ??
        (session) => MerchantApiService(
          session: session,
          client: MockClient((_) async {
            return http.Response(
              jsonEncode({'code': 0, 'data': <Object>[]}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        ),
    initialStores: const [authenticatedTestStore],
  );
}

AiGatewayService _testAiGatewayService() {
  return AiGatewayService(
    endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'provider': 'deepseek',
          'model': 'DeepSeek Flash',
          'requestId': 'test-request',
          'result': {
            'choices': [
              {
                'message': {'content': 'OK'},
              },
            ],
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
  );
}
