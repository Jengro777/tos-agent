import 'package:flutter/foundation.dart';

enum SellerEnvironment {
  test(
    label: '测试环境',
    loginApiBase: 'https://tospinomallapi-test.tospinomall.com',
    oauthApiBase: 'https://oauthapi-test.tospinomall.com',
    webBase: 'https://sellers-test.tospinomall.com',
    defaultUsername: 'tos123',
    defaultPassword: 'tos123',
  ),
  release(
    label: '正式环境',
    loginApiBase: 'https://gh2capi.tospino.com.gh',
    oauthApiBase: 'https://oauthapi.tospino.com.gh',
    webBase: 'https://sellers.tospinomall.com.gh',
    defaultUsername: '',
    defaultPassword: '',
  );

  const SellerEnvironment({
    required this.label,
    required this.loginApiBase,
    required this.oauthApiBase,
    required this.webBase,
    required this.defaultUsername,
    required this.defaultPassword,
  });

  final String label;
  final String loginApiBase;
  final String oauthApiBase;
  final String webBase;
  final String defaultUsername;
  final String defaultPassword;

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
    final type = tokenType.trim().isEmpty ? 'Bearer' : tokenType;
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
  });

  final String username;
  final String site;
  final SellerEnvironment environment;
  final SellerToken token;
  final String? lastMessage;

  String get key => '$username@$site';
  String get displayName => '$username · $site';

  SellerSession copyWith({SellerToken? token, String? lastMessage}) {
    return SellerSession(
      username: username,
      site: site,
      environment: environment,
      token: token ?? this.token,
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }
}
