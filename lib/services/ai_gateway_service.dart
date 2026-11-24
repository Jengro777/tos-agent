import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/seller_account.dart';

class AiGatewayException implements Exception {
  const AiGatewayException(this.message, {this.isAuthenticationError = false});

  final String message;
  final bool isAuthenticationError;

  @override
  String toString() => message;
}

class AiGatewayReply {
  const AiGatewayReply({
    required this.provider,
    required this.model,
    required this.result,
    this.requestId,
  });

  final String provider;
  final String model;
  final Map<String, dynamic> result;
  final String? requestId;
}

class AiGeneratedImage {
  const AiGeneratedImage({
    required this.bytes,
    required this.mimeType,
    this.revisedPrompt,
  });

  final Uint8List bytes;
  final String mimeType;
  final String? revisedPrompt;
}

class AiGatewayService {
  AiGatewayService({http.Client? client, Uri? endpoint})
    : _client = client ?? http.Client(),
      _endpoint = endpoint ?? _defaultEndpoint();

  final http.Client _client;
  final Uri? _endpoint;
  bool _closed = false;

  Future<AiGatewayReply> chat({
    required SellerSession session,
    required String provider,
    required String model,
    required Map<String, dynamic> payload,
    int maxOutputTokens = 1200,
  }) async {
    final endpoint = _endpoint;
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，请从网页端使用或重新下载客户端。');
    }

    final http.Response response;
    try {
      response = await _client
          .post(
            endpoint,
            headers: {
              'Accept': 'application/json',
              'Authorization': session.token.authorization,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'provider': provider,
              'model': model,
              'payload': payload,
              'maxOutputTokens': maxOutputTokens,
            }),
          )
          .timeout(const Duration(seconds: 65));
    } on Object catch (error) {
      throw AiGatewayException('AI 服务连接失败：$error');
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      throw AiGatewayException('AI 服务返回了无法识别的数据（HTTP ${response.statusCode}）');
    }

    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? 'AI 服务请求失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
      );
    }

    final result = body['result'];
    if (result is! Map<String, dynamic>) {
      throw const AiGatewayException('AI 服务响应格式不正确');
    }
    return AiGatewayReply(
      provider: body['provider'] as String? ?? provider,
      model: body['model'] as String? ?? model,
      requestId: body['requestId'] as String?,
      result: result,
    );
  }

  Future<AiGatewayReply> testConnection({
    required SellerSession session,
    required String provider,
    required String model,
  }) {
    if (provider == 'openai') {
      return chat(
        session: session,
        provider: provider,
        model: model,
        maxOutputTokens: 64,
        payload: {
          'instructions':
              'Return a short connection test. Do not include secrets.',
          'input': 'Reply with the single word OK.',
        },
      );
    }
    return chat(
      session: session,
      provider: provider,
      model: model,
      maxOutputTokens: 64,
      payload: {
        'messages': [
          {'role': 'user', 'content': 'Reply with the single word OK.'},
        ],
      },
    );
  }

  Future<AiGeneratedImage> generateImage({
    required SellerSession session,
    required String prompt,
    String? referenceImageUrl,
  }) async {
    final endpoint = _imageEndpoint();
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，请从网页端使用或重新下载客户端。');
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            endpoint,
            headers: {
              'Accept': 'application/json',
              'Authorization': session.token.authorization,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'prompt': prompt,
              if (referenceImageUrl?.trim().isNotEmpty == true)
                'referenceImageUrl': referenceImageUrl!.trim(),
            }),
          )
          .timeout(const Duration(seconds: 120));
    } on Object catch (error) {
      throw AiGatewayException('AI 图片服务连接失败：$error');
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      throw AiGatewayException(
        'AI 图片服务返回了无法识别的数据（HTTP ${response.statusCode}）',
      );
    }
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? 'AI 图片生成失败（HTTP ${response.statusCode}）',
      );
    }
    final image = body['image'];
    if (image is! Map) {
      throw const AiGatewayException('AI 图片服务未返回图片');
    }
    final mimeType = image['mimeType'] is String
        ? image['mimeType'] as String
        : 'image/png';
    final encoded = image['base64'] is String ? image['base64'] as String : '';
    Uint8List bytes;
    try {
      bytes = base64Decode(encoded);
    } on FormatException {
      throw const AiGatewayException('AI 图片服务返回了无效的图片数据');
    }
    if (bytes.isEmpty) {
      throw const AiGatewayException('AI 图片服务返回了空图片');
    }
    return AiGeneratedImage(
      bytes: bytes,
      mimeType: mimeType,
      revisedPrompt: image['revisedPrompt'] is String
          ? image['revisedPrompt'] as String
          : null,
    );
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _client.close();
  }

  static Uri? _defaultEndpoint() {
    const configured = String.fromEnvironment('AI_CHAT_ENDPOINT');
    if (configured.trim().isNotEmpty) {
      return Uri.tryParse(configured.trim());
    }

    const downloadEndpoint = String.fromEnvironment('CLIENT_DOWNLOAD_ENDPOINT');
    if (downloadEndpoint.trim().isNotEmpty) {
      final uri = Uri.tryParse(downloadEndpoint.trim());
      if (uri != null && uri.hasScheme) {
        return uri.replace(path: '/api/ai/chat', query: null);
      }
    }

    if (kIsWeb) {
      return Uri.base.resolve('/api/ai/chat');
    }
    return Uri.parse('https://tos-agent.pages.dev/api/ai/chat');
  }

  Uri? _imageEndpoint() {
    final endpoint = _endpoint;
    if (endpoint == null) return null;
    final path = endpoint.path.replaceFirst(RegExp(r'/chat/?$'), '/image');
    if (path != endpoint.path) return endpoint.replace(path: path);
    return endpoint.replace(path: '/api/ai/image');
  }
}
