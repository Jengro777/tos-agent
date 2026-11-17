import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/client_download_service.dart';
import 'package:ai_product_publisher/services/merchant_api_service.dart';
import 'package:ai_product_publisher/services/seller_auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const authenticatedTestStore = SellerSession(
  username: 'test-store',
  site: 'ghana',
  environment: SellerEnvironment.test,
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
  ClientDownloadService? clientDownloadService,
  MerchantApiService Function(SellerSession session)? merchantApiFactory,
}) {
  return AiProductPublisherApp(
    sellerAuthService: sellerAuthService,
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
