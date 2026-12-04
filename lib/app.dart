import 'package:flutter/gestures.dart';
import 'package:country_search/country_search.dart';
import 'package:material_ui/material_ui.dart';

import 'models/seller_account.dart';
import 'pages/app_shell_page/app_shell_page.dart';
import 'services/ai/ai_gateway_service.dart';
import 'services/merchant/merchant_api_service.dart';
import 'services/merchant/seller_auth_service.dart';
import 'services/platform/client_download_service.dart';
import 'theme/app_theme.dart';

class AiProductPublisherApp extends StatelessWidget {
  const AiProductPublisherApp({
    super.key,
    this.sellerAuthService,
    this.aiGatewayService,
    this.clientDownloadService,
    this.merchantApiFactory,
    this.initialStores = const [],
    this.currentVersion,
    this.updatePlatform,
    this.checkForUpdates = true,
    this.refreshPage,
  });

  final SellerAuthService? sellerAuthService;
  final AiGatewayService? aiGatewayService;
  final ClientDownloadService? clientDownloadService;
  final MerchantApiService Function(SellerSession session)? merchantApiFactory;
  final List<SellerSession> initialStores;
  final String? currentVersion;
  final String? updatePlatform;
  final bool checkForUpdates;
  final Future<void> Function()? refreshPage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tospino Agent',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('zh', 'CN'),
      localizationsDelegates: const [
        CountryLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const [Locale('zh', 'CN')],
      scrollBehavior: const _AppScrollBehavior(),
      home: AppShellPage(
        sellerAuthService: sellerAuthService,
        aiGatewayService: aiGatewayService,
        clientDownloadService: clientDownloadService,
        merchantApiFactory: merchantApiFactory,
        initialStores: initialStores,
        currentVersion: currentVersion,
        updatePlatform: updatePlatform,
        checkForUpdates: checkForUpdates,
        refreshPage: refreshPage,
      ),
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // The page uses a single explicit viewport scrollbar on the far right.
    return child;
  }
}
