import 'dart:convert';

import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:http/http.dart' as http;

import '../../models/seller_account.dart';

const _aesKey = 'tospinomallkeyiv';
const _aesIv = 'tospinomallkeyiv';
const _clientAuthorization = 'Basic c2VsbGVyOnNlbGxlcg==';
const _sellerScope = 'seller_server';
const _verificationAuthorization = 'Basic dGVzdDp0ZXN0';

enum SellerCodeLoginType { email, mobile }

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
    return _sessionFromPayload(payload, username: normalizedUsername);
  }

  Future<SellerSession> loginWithCode({
    required SellerCodeLoginType type,
    required String identifier,
    required String code,
  }) async {
    final trimmedIdentifier = identifier.trim();
    final normalizedIdentifier = type == SellerCodeLoginType.email
        ? trimmedIdentifier.replaceAll(RegExp(r'\s+'), '')
        : trimmedIdentifier.replaceAll(RegExp(r'[\s-]+'), '');
    final normalizedCode = code.trim();
    if (normalizedIdentifier.isEmpty || normalizedCode.isEmpty) {
      throw const SellerAuthException('请输入登录账号和验证码');
    }
    if (type == SellerCodeLoginType.email &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedIdentifier)) {
      throw const SellerAuthException('请输入正确的邮箱地址');
    }
    if (type == SellerCodeLoginType.mobile &&
        !RegExp(r'^\+?[0-9]{6,20}$').hasMatch(normalizedIdentifier)) {
      throw const SellerAuthException('请输入正确的手机号');
    }
    if (!RegExp(r'^[0-9]{6}$').hasMatch(normalizedCode)) {
      throw const SellerAuthException('请输入 6 位数字验证码');
    }

    final form = {
      'grant_type': 'mobile',
      'mobile': normalizedIdentifier,
      'code': normalizedCode,
      'site': site,
    };
    final query = Uri(queryParameters: form).query;
    final response = await _post(
      Uri.parse(
        '${_trimBase(environment.oauthApiBase)}/auth/mobile/token/sms?$query',
      ),
      query,
    );
    final payload = _decodeResponse(response);
    return _sessionFromPayload(payload, username: normalizedIdentifier);
  }

  Future<String?> sendEmailCode(String email) {
    final normalizedEmail = email.trim().replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const SellerAuthException('请输入正确的邮箱地址');
    }
    return _sendCode(
      Uri.parse(
        '${_trimBase(environment.loginApiBase)}'
        '/admin/ums/checkcode/getEmailCode',
      ).replace(
        queryParameters: {
          'email': normalizedEmail,
          'userType': 'seller',
          'type': '3',
        },
      ),
    );
  }

  Future<String?> sendPhoneCode({
    required String phonePrefix,
    required String phone,
  }) {
    final normalizedPrefix = phonePrefix.trim();
    final normalizedPhone = phone.trim().replaceAll(RegExp(r'[\s-]+'), '');
    if (!RegExp(r'^\+[0-9]{1,4}$').hasMatch(normalizedPrefix)) {
      throw const SellerAuthException('请输入正确的手机区号，例如 +233');
    }
    if (!RegExp(r'^[0-9]{6,15}$').hasMatch(normalizedPhone)) {
      throw const SellerAuthException('请输入正确的手机号');
    }
    return _sendCode(
      Uri.parse(
        '${_trimBase(environment.loginApiBase)}'
        '/admin/ums/checkcode/getPhoneCode',
      ).replace(
        queryParameters: {
          'phone': normalizedPhone,
          'phonePrefix': normalizedPrefix,
          'userType': 'seller',
          'type': '2',
        },
      ),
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

  Future<SellerSession> _sessionFromPayload(
    Map<String, dynamic> payload, {
    required String username,
  }) async {
    final token = _parseToken(payload);
    final profile = await _loadStoreProfile(token);
    return SellerSession(
      username: username,
      site: site,
      environment: environment,
      token: token,
      lastMessage: _responseMessage(payload),
      tradeForm: profile?.tradeForm,
      storeName: profile?.storeName,
      storeCode: profile?.storeCode,
      storeId: profile?.storeId,
      storeLogoUrl: profile?.storeLogoUrl,
      loginAccount: profile?.loginAccount,
    );
  }

  Future<_SellerStoreProfile?> _loadStoreProfile(SellerToken token) async {
    try {
      final response = await _get(
        Uri.parse(
          '${_trimBase(environment.loginApiBase)}'
          '/admin/ums/seller/store/findCurrent',
        ),
        authorization: token.authorization,
      );
      final payload = _decodeResponse(response, action: '获取店铺信息');
      final data = payload['data'];
      if (data is Map) {
        final sellerUser = data['sellerUser'];
        final loginAccount = sellerUser is Map
            ? _asText(sellerUser['account']) ?? _asText(sellerUser['username'])
            : null;
        return _SellerStoreProfile(
          storeName: _asText(data['storeName']),
          storeCode: _asText(data['storeCode']),
          storeId: _asText(data['id']) ?? _asText(data['storeId']),
          storeLogoUrl:
              _asText(data['storeLogoUrl']) ?? _asText(data['logoUrl']),
          loginAccount: loginAccount,
          tradeForm: _asInt(data['tradeForm']),
        );
      }
    } on Object {
      // Store profile is supplementary; login remains usable if it is absent.
    }
    return null;
  }

  Future<String?> _sendCode(Uri uri) async {
    final response = await _get(uri, authorization: _verificationAuthorization);
    final payload = _decodeResponse(response, action: '获取验证码');
    final data = payload['data'];
    if (data is String) {
      final code = data.trim();
      return code.isEmpty ? null : code;
    }
    if (data is num) return data.toString();
    if (data is Map) {
      for (final key in ['code', 'verificationCode', 'value']) {
        final code = data[key]?.toString().trim() ?? '';
        if (code.isNotEmpty) return code;
      }
    }
    return null;
  }

  Future<http.Response> _get(Uri uri, {required String authorization}) async {
    try {
      return await _client
          .get(uri, headers: _headers(authorization))
          .timeout(const Duration(seconds: 20));
    } on Exception catch (error) {
      throw SellerAuthException('店铺服务连接失败：$error');
    }
  }

  Future<http.Response> _post(Uri uri, String body) async {
    try {
      return await _client
          .post(uri, headers: _headers(_clientAuthorization), body: body)
          .timeout(const Duration(seconds: 20));
    } on Exception catch (error) {
      throw SellerAuthException('店铺服务连接失败：$error');
    }
  }

  Map<String, String> _headers(String authorization) {
    return {
      'Authorization': authorization,
      'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8',
      'Origin': environment.webBase,
      'Referer': '${_trimBase(environment.webBase)}/',
      'User-Agent': 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36',
      'ClientType': 'web',
      'Language': language,
      'Site': site,
    };
  }

  Map<String, dynamic> _decodeResponse(
    http.Response response, {
    String action = '登录',
  }) {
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
      throw SellerAuthException(
        '$action失败（$code）：${_responseMessage(payload)}',
      );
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

  static String? _asText(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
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

class _SellerStoreProfile {
  const _SellerStoreProfile({
    required this.storeName,
    required this.storeCode,
    required this.storeId,
    required this.storeLogoUrl,
    required this.loginAccount,
    required this.tradeForm,
  });

  final String? storeName;
  final String? storeCode;
  final String? storeId;
  final String? storeLogoUrl;
  final String? loginAccount;
  final int? tradeForm;
}
