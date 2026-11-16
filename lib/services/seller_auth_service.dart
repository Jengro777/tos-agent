import 'dart:convert';

import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:http/http.dart' as http;

import '../models/seller_account.dart';

const _aesKey = 'tospinomallkeyiv';
const _aesIv = 'tospinomallkeyiv';
const _clientAuthorization = 'Basic c2VsbGVyOnNlbGxlcg==';
const _sellerScope = 'seller_server';

class SellerAuthException implements Exception {
  const SellerAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SellerAuthService {
  SellerAuthService({
    http.Client? client,
    SellerEnvironment? environment,
    this.site = 'ghana',
    this.language = 'en',
  }) : _client = client ?? http.Client(),
       environment = environment ?? SellerEnvironment.current;

  final http.Client _client;
  final SellerEnvironment environment;
  final String site;
  final String language;

  Future<SellerSession> login(String username, String password) async {
    final normalizedUsername = username.trim();
    if (normalizedUsername.isEmpty || password.isEmpty) {
      throw const SellerAuthException('请输入店铺账号和密码');
    }

    final response = await _post(
      Uri.parse(
        '${_trimBase(environment.loginApiBase)}/admin/ums/seller/login',
      ),
      'username=${Uri.encodeQueryComponent(normalizedUsername)}'
      '&password=${Uri.encodeQueryComponent(encryptPassword(password))}'
      '&grant_type=password&site=${Uri.encodeQueryComponent(site)}',
    );
    final payload = _decodeResponse(response);
    final token = _parseToken(payload);
    return SellerSession(
      username: normalizedUsername,
      site: site,
      environment: environment,
      token: token,
      lastMessage: _responseMessage(payload),
    );
  }

  Future<SellerToken> refresh(SellerToken currentToken) async {
    if (currentToken.refreshToken.trim().isEmpty) {
      throw const SellerAuthException('Refresh Token 为空，请重新登录');
    }
    final response = await _post(
      Uri.parse(
        '${_trimBase(environment.oauthApiBase)}'
        '/auth/oauth/token?grant_type=refresh_token',
      ),
      'refresh_token=${Uri.encodeQueryComponent(currentToken.refreshToken)}'
      '&scope=${Uri.encodeQueryComponent(currentToken.scope.trim().isEmpty ? _sellerScope : currentToken.scope)}',
    );
    final payload = _decodeResponse(response);
    final refreshed = _parseToken(payload);
    return SellerToken(
      accessToken: refreshed.accessToken,
      refreshToken: refreshed.refreshToken.isEmpty
          ? currentToken.refreshToken
          : refreshed.refreshToken,
      tokenType: refreshed.tokenType,
      scope: refreshed.scope,
      expiresIn: refreshed.expiresIn,
      expiresAt: refreshed.expiresAt,
    );
  }

  Future<SellerToken> ensureValid(SellerToken token) async {
    return token.isExpired() ? refresh(token) : token;
  }

  Future<http.Response> _post(Uri uri, String body) async {
    try {
      return await _client
          .post(
            uri,
            headers: {
              'Authorization': _clientAuthorization,
              'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8',
              'Origin': environment.webBase,
              'Referer': '${_trimBase(environment.webBase)}/',
              'User-Agent':
                  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36',
              'ClientType': 'web',
              'Language': language,
              'Site': site,
            },
            body: body,
          )
          .timeout(const Duration(seconds: 20));
    } on Exception catch (error) {
      throw SellerAuthException('店铺服务连接失败：$error');
    }
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> payload;
    try {
      payload = jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      throw SellerAuthException('店铺服务返回了无法识别的数据（HTTP ${response.statusCode}）');
    }
    if (response.statusCode != 200) {
      throw SellerAuthException(
        '店铺服务请求失败（HTTP ${response.statusCode}）：'
        '${_responseMessage(payload)}',
      );
    }
    final code = _asInt(payload['code']);
    if (code != null && code != 0) {
      throw SellerAuthException('登录失败（$code）：${_responseMessage(payload)}');
    }
    return payload;
  }

  SellerToken _parseToken(Map<String, dynamic> payload) {
    final values = payload['data'] is Map<String, dynamic>
        ? payload['data'] as Map<String, dynamic>
        : payload;
    final accessToken = values['access_token']?.toString() ?? '';
    if (accessToken.isEmpty) {
      throw SellerAuthException('店铺服务未返回 Access Token');
    }
    final expiresIn = _asInt(values['expires_in']) ?? 0;
    return SellerToken(
      accessToken: accessToken,
      refreshToken: values['refresh_token']?.toString() ?? '',
      tokenType: values['token_type']?.toString() ?? 'Bearer',
      scope: values['scope']?.toString() ?? _sellerScope,
      expiresIn: expiresIn,
      expiresAt: expiresIn > 0
          ? DateTime.now().add(Duration(seconds: expiresIn))
          : null,
    );
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  static String _responseMessage(Map<String, dynamic> payload) {
    for (final key in ['msg', 'message', 'error_description', 'error']) {
      final value = payload[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static String _trimBase(String value) {
    return value.replaceFirst(RegExp(r'/+$'), '');
  }

  static String encryptPassword(String password) {
    if (password.isEmpty) {
      throw const SellerAuthException('密码不能为空');
    }
    final bytes = utf8.encode(password).toList();
    final paddingLength = (16 - bytes.length % 16) % 16;
    bytes.addAll(List<int>.filled(paddingLength, 0));
    final encrypter = encrypt.Encrypter(
      encrypt.AES(
        encrypt.Key.fromUtf8(_aesKey),
        mode: encrypt.AESMode.cbc,
        padding: null,
      ),
    );
    final encrypted = encrypter.encryptBytes(
      bytes,
      iv: encrypt.IV.fromUtf8(_aesIv),
    );
    return base64Encode(encrypted.bytes);
  }
}
