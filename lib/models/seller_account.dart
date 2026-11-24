import 'package:flutter/foundation.dart';

enum SellerEnvironment {
  test(
    label: '测试环境',
    loginApiBase: 'https://tospinomallapi-test.tospinomall.com',
    oauthApiBase: 'https://oauthapi-test.tospinomall.com',
    webBase: 'https://sellers-test.tospinomall.com',
    defaultUsername: 'tos123',
    defaultPassword: 'tos123',
    defaultPhonePrefix: '+233',
    defaultCountryCode: 'GH',
  ),
  release(
    label: '正式环境',
    loginApiBase: 'https://gh2capi.tospino.com.gh',
    oauthApiBase: 'https://oauthapi.tospino.com.gh',
    webBase: 'https://sellers.tospinomall.com.gh',
    defaultUsername: '',
    defaultPassword: '',
    defaultPhonePrefix: '+233',
    defaultCountryCode: 'GH',
  );

  const SellerEnvironment({
    required this.label,
    required this.loginApiBase,
    required this.oauthApiBase,
    required this.webBase,
    required this.defaultUsername,
    required this.defaultPassword,
    required this.defaultPhonePrefix,
    required this.defaultCountryCode,
  });

  final String label;
  final String loginApiBase;
  final String oauthApiBase;
  final String webBase;
  final String defaultUsername;
  final String defaultPassword;
  final String defaultPhonePrefix;
  final String defaultCountryCode;

  bool get isTest => this == SellerEnvironment.test;

  static SellerEnvironment get current {
    const configured = String.fromEnvironment('TOSPINO_SELLER_ENV');
    if (configured == 'release' || configured == 'production') {
      return SellerEnvironment.release;
    }
    if (configured == 'test') return SellerEnvironment.test;
    return kReleaseMode ? SellerEnvironment.release : SellerEnvironment.test;
  }
}

class SellerToken {
  const SellerToken({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.scope,
    required this.expiresIn,
    required this.expiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final String scope;
  final int expiresIn;
  final DateTime? expiresAt;

  String get authorization {
    final configuredType = tokenType.trim();
    final type =
        configuredType.isEmpty || configuredType.toLowerCase() == 'bearer'
        ? 'Bearer'
        : configuredType;
    return '$type $accessToken';
  }

  bool isExpired({Duration leeway = const Duration(minutes: 1)}) {
    final expiration = expiresAt;
    return expiration != null && DateTime.now().add(leeway).isAfter(expiration);
  }
}

class SellerSession {
  const SellerSession({
    required this.username,
    required this.site,
    required this.environment,
    required this.token,
    this.lastMessage,
    this.tradeForm,
    this.storeName,
    this.storeCode,
    this.storeId,
    this.storeLogoUrl,
    this.loginAccount,
  });

  final String username;
  final String site;
  final SellerEnvironment environment;
  final SellerToken token;
  final String? lastMessage;
  final int? tradeForm;
  final String? storeName;
  final String? storeCode;
  final String? storeId;
  final String? storeLogoUrl;
  final String? loginAccount;

  String get key => '$username@$site';
  String get displayName => '$username · $site';
  String get displayStoreName => _nonEmpty(storeName) ?? username;
  String get displayLoginAccount => _nonEmpty(loginAccount) ?? username;
  String? get displayStoreCode => _nonEmpty(storeCode);
  String? get displayStoreId => _nonEmpty(storeId);
  String? get displayStoreLogoUrl => _nonEmpty(storeLogoUrl);
  String get tradeTypeLabel => switch (tradeForm) {
    1 => '本土店铺',
    2 => '跨境店铺',
    _ => site,
  };

  SellerSession copyWith({
    SellerToken? token,
    String? lastMessage,
    int? tradeForm,
    String? storeName,
    String? storeCode,
    String? storeId,
    String? storeLogoUrl,
    String? loginAccount,
  }) {
    return SellerSession(
      username: username,
      site: site,
      environment: environment,
      token: token ?? this.token,
      lastMessage: lastMessage ?? this.lastMessage,
      tradeForm: tradeForm ?? this.tradeForm,
      storeName: storeName ?? this.storeName,
      storeCode: storeCode ?? this.storeCode,
      storeId: storeId ?? this.storeId,
      storeLogoUrl: storeLogoUrl ?? this.storeLogoUrl,
      loginAccount: loginAccount ?? this.loginAccount,
    );
  }

  static String? _nonEmpty(String? value) {
    final normalized = value?.trim() ?? '';
    return normalized.isEmpty ? null : normalized;
  }
}
