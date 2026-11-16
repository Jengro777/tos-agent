import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant_api_service.dart';
import 'package:ai_product_publisher/services/seller_auth_service.dart';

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
  MerchantApiService Function(SellerSession session)? merchantApiFactory,
}) {
  return AiProductPublisherApp(
    sellerAuthService: sellerAuthService,
    merchantApiFactory: merchantApiFactory,
    initialStores: const [authenticatedTestStore],
  );
}
