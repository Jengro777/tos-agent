import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/seller_account.dart';

class AiGatewayException implements Exception {
  const AiGatewayException(
    this.message, {
    this.isAuthenticationError = false,
    this.upstream,
  });

  final String message;
  final bool isAuthenticationError;
  final String? upstream;

  @override
  String toString() => message;
}

class AiGatewayReply {
  const AiGatewayReply({
    required this.provider,
    required this.model,
    required this.result,
    this.requestId,
    this.filteredImageCount = 0,
  });

  final String provider;
  final String model;
  final Map<String, dynamic> result;
  final String? requestId;
  final int filteredImageCount;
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

  factory AiGeneratedImage.fromJson(Map<String, dynamic> json) {
    final mimeType = json['mimeType'] is String
        ? json['mimeType'] as String
        : 'image/png';
    final encoded = json['base64'] is String ? json['base64'] as String : '';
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
      revisedPrompt: json['revisedPrompt'] is String
          ? json['revisedPrompt'] as String
          : null,
    );
  }
}

class AiImageTask {
  const AiImageTask({
    required this.provider,
    required this.taskId,
    required this.status,
    this.requestId,
    this.message,
    this.urls = const [],
    this.image,
  });

  final String provider;
  final String taskId;
  final String status;
  final String? requestId;
  final String? message;
  final List<String> urls;
  final AiGeneratedImage? image;

  bool get isPending => status == 'PENDING' || status == 'RUNNING';
  bool get isSucceeded => status == 'SUCCEEDED';
  bool get isFailed => const {'FAILED', 'CANCELED', 'UNKNOWN'}.contains(status);

  factory AiImageTask.fromJson(Map<String, dynamic> json) {
    final rawImage = json['image'];
    final rawUrls = json['urls'];
    return AiImageTask(
      provider: json['provider']?.toString() ?? 'qwen',
      taskId: json['taskId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'UNKNOWN',
      requestId: json['requestId']?.toString(),
      message: json['message']?.toString(),
      urls: rawUrls is List
          ? rawUrls.whereType<String>().toList(growable: false)
          : const [],
      image: rawImage is Map
          ? AiGeneratedImage.fromJson(Map<String, dynamic>.from(rawImage))
          : null,
    );
  }
}

class AiGeneratedVideo {
  const AiGeneratedVideo({required this.bytes, required this.mimeType});

  final Uint8List bytes;
  final String mimeType;

  factory AiGeneratedVideo.fromJson(Map<String, dynamic> json) {
    final encoded = json['base64'] is String ? json['base64'] as String : '';
    Uint8List bytes;
    try {
      bytes = base64Decode(encoded);
    } on FormatException {
      throw const AiGatewayException('AI 视频服务返回了无效的视频数据');
    }
    if (bytes.isEmpty) {
      throw const AiGatewayException('AI 视频服务返回了空视频');
    }
    return AiGeneratedVideo(
      bytes: bytes,
      mimeType: json['mimeType'] is String
          ? json['mimeType'] as String
          : 'video/mp4',
    );
  }
}

class AiVideoTask {
  const AiVideoTask({
    required this.provider,
    required this.taskId,
    required this.status,
    this.requestId,
    this.message,
    this.urls = const [],
    this.coverUrls = const [],
    this.video,
  });

  final String provider;
  final String taskId;
  final String status;
  final String? requestId;
  final String? message;
  final List<String> urls;
  final List<String> coverUrls;
  final AiGeneratedVideo? video;

  bool get isPending => status == 'PENDING' || status == 'RUNNING';
  bool get isSucceeded => status == 'SUCCEEDED';
  bool get isFailed => const {'FAILED', 'CANCELED', 'UNKNOWN'}.contains(status);

  factory AiVideoTask.fromJson(Map<String, dynamic> json) {
    List<String> urls(Object? value) => value is List
        ? value.whereType<String>().toList(growable: false)
        : const [];
    final rawVideo = json['video'];
    return AiVideoTask(
      provider: json['provider']?.toString() ?? 'zhipu',
      taskId: json['taskId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'UNKNOWN',
      requestId: json['requestId']?.toString(),
      message: json['message']?.toString(),
      urls: urls(json['urls']),
      coverUrls: urls(json['coverUrls']),
      video: rawVideo is Map
          ? AiGeneratedVideo.fromJson(Map<String, dynamic>.from(rawVideo))
          : null,
    );
  }
}

class AiProviderBalanceAmount {
  const AiProviderBalanceAmount({
    required this.currency,
    required this.amount,
    this.grantedAmount,
    this.toppedUpAmount,
  });

  final String currency;
  final double amount;
  final double? grantedAmount;
  final double? toppedUpAmount;

  factory AiProviderBalanceAmount.fromJson(Map<String, dynamic> json) {
    double? number(Object? value) {
      if (value is num) return value.toDouble();
      return double.tryParse(value?.toString() ?? '');
    }

    return AiProviderBalanceAmount(
      currency: json['currency']?.toString().trim() ?? '',
      amount: number(json['amount']) ?? 0,
      grantedAmount: number(json['grantedAmount']),
      toppedUpAmount: number(json['toppedUpAmount']),
    );
  }

  String get displayValue {
    final symbol = switch (currency.toUpperCase()) {
      'USD' => r'$',
      'CNY' => '¥',
      _ => '$currency ',
    };
    return '$symbol${amount.toStringAsFixed(2)}';
  }
}

class AiProviderBalance {
  const AiProviderBalance({
    required this.provider,
    required this.source,
    required this.available,
    required this.balances,
    this.message,
    this.sufficient,
    this.checkedAt,
  });

  final String provider;
  final String source;
  final bool available;
  final List<AiProviderBalanceAmount> balances;
  final String? message;
  final bool? sufficient;
  final DateTime? checkedAt;

  factory AiProviderBalance.fromJson(Map<String, dynamic> json) {
    final rawBalances = json['balances'];
    return AiProviderBalance(
      provider: json['provider']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
      available: json['available'] == true,
      balances: rawBalances is List
          ? rawBalances
                .whereType<Map>()
                .map(
                  (item) => AiProviderBalanceAmount.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const [],
      message: json['message']?.toString(),
      sufficient: json['sufficient'] is bool
          ? json['sufficient'] as bool
          : null,
      checkedAt: DateTime.tryParse(json['checkedAt']?.toString() ?? ''),
    );
  }

  String get displayValue {
    if (!available || balances.isEmpty) {
      final reason = message?.trim() ?? '';
      return reason.isEmpty ? '$source 暂不可用' : reason;
    }
    final amounts = balances.map((item) => item.displayValue).join(' / ');
    return '$source · $amounts';
  }
}

class AiModelInfo {
  const AiModelInfo({
    required this.provider,
    required this.id,
    required this.displayName,
    required this.ownedBy,
    required this.inputModalities,
    required this.outputModalities,
    this.createdAt,
    this.contextWindow,
    this.maxOutputTokens,
  });

  final String provider;
  final String id;
  final String displayName;
  final String ownedBy;
  final List<String> inputModalities;
  final List<String> outputModalities;
  final int? createdAt;
  final int? contextWindow;
  final int? maxOutputTokens;

  factory AiModelInfo.fromJson(String provider, Map<String, dynamic> json) {
    int? integer(Object? value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '');
    }

    List<String> strings(Object? value) {
      if (value is! List) return const ['text'];
      final values = value
          .whereType<String>()
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
      return values.isEmpty ? const ['text'] : values;
    }

    final id = json['id']?.toString().trim() ?? '';
    return AiModelInfo(
      provider: provider,
      id: id,
      displayName: json['displayName']?.toString().trim().isNotEmpty == true
          ? json['displayName'].toString().trim()
          : id,
      ownedBy: json['ownedBy']?.toString() ?? provider,
      inputModalities: strings(json['inputModalities']),
      outputModalities: strings(json['outputModalities']),
      createdAt: integer(json['createdAt']),
      contextWindow: integer(json['contextWindow']),
      maxOutputTokens: integer(json['maxOutputTokens']),
    );
  }
}

class AiModelCatalog {
  const AiModelCatalog({required this.providers});

  final Map<String, AiModelCatalogProvider> providers;

  factory AiModelCatalog.fromJson(Map<String, dynamic> json) {
    final rawProviders = json['providers'];
    return AiModelCatalog(
      providers: rawProviders is Map
          ? {
              for (final entry in rawProviders.entries)
                if (entry.value is Map)
                  entry.key.toString(): AiModelCatalogProvider.fromJson(
                    entry.key.toString(),
                    Map<String, dynamic>.from(entry.value as Map),
                  ),
            }
          : const {},
    );
  }

  List<AiModelInfo> get models => [
    ...?providers['openai']?.models,
    ...?providers['qwen']?.models,
    ...?providers['deepseek']?.models,
    ...?providers['zhipu']?.models,
    ...?providers['gemini']?.models,
  ];

  List<AiModelInfo> modelsFor(String provider) =>
      providers[provider]?.models ?? const [];

  String? providerForModel(String modelId) {
    for (final entry in providers.entries) {
      if (entry.value.models.any((model) => model.id == modelId)) {
        return entry.key;
      }
    }
    return null;
  }
}

class AiModelCatalogProvider {
  const AiModelCatalogProvider({
    required this.provider,
    required this.available,
    required this.source,
    required this.models,
    this.recommendedModelIds = const [],
    this.message,
  });

  final String provider;
  final bool available;
  final String source;
  final List<AiModelInfo> models;
  final List<String> recommendedModelIds;
  final String? message;

  List<AiModelInfo> get recommendedModels {
    final modelsById = {for (final model in models) model.id: model};
    return [for (final id in recommendedModelIds) ?modelsById[id]];
  }

  factory AiModelCatalogProvider.fromJson(
    String provider,
    Map<String, dynamic> json,
  ) {
    final rawModels = json['models'];
    final rawRecommendedModels = json['recommendedModels'];
    return AiModelCatalogProvider(
      provider: provider,
      available: json['available'] == true,
      source: json['source']?.toString() ?? '',
      message: json['message']?.toString(),
      models: rawModels is List
          ? rawModels
                .whereType<Map>()
                .map(
                  (item) => AiModelInfo.fromJson(
                    provider,
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const [],
      recommendedModelIds: rawRecommendedModels is List
          ? rawRecommendedModels
                .whereType<String>()
                .map((item) => item.trim())
                .where((item) => item.isNotEmpty)
                .toList(growable: false)
          : const [],
    );
  }
}

class AiGatewayService {
  AiGatewayService({http.Client? client, Uri? endpoint})
    : _client = client ?? http.Client(),
      _endpoint = endpoint ?? _defaultEndpoint();

  final http.Client _client;
  final Uri? _endpoint;
  final Map<String, Future<AiModelCatalog>> _modelCatalogRequests = {};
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
          // The server may try Cloudflare AI Gateway first and direct fallback
          // second, so allow both upstream attempts to finish.
          .timeout(const Duration(seconds: 235));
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
        upstream: body['upstream'] as String?,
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
      filteredImageCount: (body['filteredImageCount'] as num?)?.toInt() ?? 0,
      result: result,
    );
  }

  Future<AiGatewayReply> testConnection({
    required SellerSession session,
    required String provider,
    required String model,
  }) {
    if (provider == 'openai' || provider == 'qwen') {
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
    if (provider == 'gemini') {
      return chat(
        session: session,
        provider: provider,
        model: model,
        maxOutputTokens: 64,
        payload: {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': 'Reply with the single word OK.'},
              ],
            },
          ],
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
    String? provider,
    String? model,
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
              if (provider?.trim().isNotEmpty == true)
                'provider': provider!.trim(),
              if (model?.trim().isNotEmpty == true) 'model': model!.trim(),
            }),
          )
          .timeout(const Duration(seconds: 610));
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
    return AiGeneratedImage.fromJson(Map<String, dynamic>.from(image));
  }

  Future<AiGatewayReply> analyzeVideo({
    required SellerSession session,
    required String provider,
    required String model,
    required String videoUrl,
    String prompt = 'Describe the attached video in detail.',
    int maxOutputTokens = 2000,
  }) {
    if (provider == 'gemini') {
      return chat(
        session: session,
        provider: provider,
        model: model,
        maxOutputTokens: maxOutputTokens,
        payload: {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': prompt},
                {
                  'file_data': {'mime_type': 'video/mp4', 'file_uri': videoUrl},
                },
              ],
            },
          ],
        },
      );
    }
    return chat(
      session: session,
      provider: provider,
      model: model,
      maxOutputTokens: maxOutputTokens,
      payload: {
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': prompt},
              {
                'type': 'video_url',
                'video_url': {'url': videoUrl},
              },
            ],
          },
        ],
      },
    );
  }

  Future<AiVideoTask> submitVideoGeneration({
    required SellerSession session,
    required String prompt,
    String? provider,
    String? model,
    String? imageUrl,
    List<String> imageUrls = const [],
    String quality = 'quality',
    bool withAudio = true,
    String size = '1920x1080',
    int fps = 30,
    int? duration,
  }) async {
    final endpoint = _operationEndpoint('video');
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法生成视频。');
    }
    final normalizedPrompt = prompt.trim();
    if (normalizedPrompt.isEmpty) {
      throw const AiGatewayException('请输入视频生成提示词');
    }
    final references = [
      if (imageUrl?.trim().isNotEmpty == true) imageUrl!.trim(),
      ...imageUrls.where((value) => value.trim().isNotEmpty),
    ];
    if (references.length > 2) {
      throw const AiGatewayException('视频生成最多支持 2 张参考图');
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
              'prompt': normalizedPrompt,
              if (provider?.trim().isNotEmpty == true)
                'provider': provider!.trim(),
              if (model?.trim().isNotEmpty == true) 'model': model!.trim(),
              if (references.isNotEmpty) 'imageUrls': references,
              'quality': quality,
              'withAudio': withAudio,
              'size': size,
              'fps': fps,
              'duration': ?duration,
            }),
          )
          // Video submission can also run once through Gateway and once direct.
          .timeout(const Duration(seconds: 100));
    } on Object catch (error) {
      throw AiGatewayException('AI 视频任务提交失败：$error');
    }
    final body = _decodeObject(response, 'AI 视频任务提交');
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? 'AI 视频任务提交失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
        upstream: body['upstream'] as String?,
      );
    }
    return AiVideoTask.fromJson(body);
  }

  Future<AiVideoTask> fetchVideoTask({
    required SellerSession session,
    required String taskId,
    String? provider,
  }) async {
    final endpoint = _operationEndpoint('video');
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法查询视频任务。');
    }
    if (taskId.trim().isEmpty) {
      throw const AiGatewayException('视频任务 ID 不能为空');
    }
    final http.Response response;
    try {
      response = await _client
          .get(
            endpoint.replace(
              queryParameters: {
                'taskId': taskId.trim(),
                if (provider?.trim().isNotEmpty == true)
                  'provider': provider!.trim(),
              },
            ),
            headers: {
              'Accept': 'application/json',
              'Authorization': session.token.authorization,
            },
          )
          .timeout(const Duration(seconds: 130));
    } on Object catch (error) {
      throw AiGatewayException('AI 视频任务查询失败：$error');
    }
    final body = _decodeObject(response, 'AI 视频任务查询');
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? 'AI 视频任务查询失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
        upstream: body['upstream'] as String?,
      );
    }
    return AiVideoTask.fromJson(body);
  }

  Future<Map<String, dynamic>> listQwenInputItems({
    required SellerSession session,
    required String responseId,
    String? after,
    int limit = 20,
    String order = 'desc',
  }) async {
    final endpoint = _operationEndpoint('input-items');
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法查询输入项。');
    }
    if (!const {'asc', 'desc'}.contains(order)) {
      throw const AiGatewayException('输入项排序必须为 asc 或 desc');
    }
    final query = <String, String>{
      'responseId': responseId.trim(),
      'limit': limit.clamp(1, 100).toString(),
      'order': order,
      if (after?.trim().isNotEmpty == true) 'after': after!.trim(),
    };
    final http.Response response;
    try {
      response = await _client
          .get(
            endpoint.replace(queryParameters: query),
            headers: {
              'Accept': 'application/json',
              'Authorization': session.token.authorization,
            },
          )
          .timeout(const Duration(seconds: 35));
    } on Object catch (error) {
      throw AiGatewayException('百炼输入项查询失败：$error');
    }
    final body = _decodeObject(response, '百炼输入项查询');
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? '百炼输入项查询失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
        upstream: body['upstream'] as String?,
      );
    }
    final result = body['result'];
    if (result is! Map) {
      throw const AiGatewayException('百炼输入项响应格式不正确');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<AiImageTask> submitQwenImageTask({
    required SellerSession session,
    required String prompt,
    String? model,
    String size = '1024*1024',
    int n = 1,
  }) async {
    final endpoint = _operationEndpoint('image-task');
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法提交图片任务。');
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
              if (model?.trim().isNotEmpty == true) 'model': model!.trim(),
              'size': size,
              'n': n,
            }),
          )
          .timeout(const Duration(seconds: 35));
    } on Object catch (error) {
      throw AiGatewayException('百炼图片任务提交失败：$error');
    }
    final body = _decodeObject(response, '百炼图片任务提交');
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? '百炼图片任务提交失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
        upstream: body['upstream'] as String?,
      );
    }
    return AiImageTask.fromJson(body);
  }

  Future<AiImageTask> fetchQwenImageTask({
    required SellerSession session,
    required String taskId,
  }) async {
    final endpoint = _operationEndpoint('image-task');
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法查询图片任务。');
    }
    if (taskId.trim().isEmpty) {
      throw const AiGatewayException('图片任务 ID 不能为空');
    }
    final http.Response response;
    try {
      response = await _client
          .get(
            endpoint.replace(queryParameters: {'taskId': taskId.trim()}),
            headers: {
              'Accept': 'application/json',
              'Authorization': session.token.authorization,
            },
          )
          .timeout(const Duration(seconds: 60));
    } on Object catch (error) {
      throw AiGatewayException('百炼图片任务查询失败：$error');
    }
    final body = _decodeObject(response, '百炼图片任务查询');
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? '百炼图片任务查询失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
        upstream: body['upstream'] as String?,
      );
    }
    return AiImageTask.fromJson(body);
  }

  Map<String, dynamic> _decodeObject(http.Response response, String operation) {
    try {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      throw AiGatewayException(
        '$operation服务返回了无法识别的数据（HTTP ${response.statusCode}）',
      );
    }
  }

  Future<Map<String, AiProviderBalance>> fetchBalances({
    required SellerSession session,
  }) async {
    final endpoint = _balanceEndpoint();
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法查询模型余额。');
    }

    final http.Response response;
    try {
      response = await _client
          .get(
            endpoint,
            headers: {
              'Accept': 'application/json',
              'Authorization': session.token.authorization,
            },
          )
          .timeout(const Duration(seconds: 20));
    } on Object catch (error) {
      throw AiGatewayException('模型余额查询失败：$error');
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      throw AiGatewayException('余额服务返回了无法识别的数据（HTTP ${response.statusCode}）');
    }
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? '模型余额查询失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
      );
    }

    final balances = body['balances'];
    if (balances is! Map) {
      throw const AiGatewayException('余额服务响应格式不正确');
    }
    return {
      for (final entry in balances.entries)
        if (entry.value is Map)
          entry.key.toString(): AiProviderBalance.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          ),
    };
  }

  Future<AiModelCatalog> fetchModelCatalog({required SellerSession session}) {
    final endpoint = _modelsEndpoint();
    final requestKey = [
      endpoint?.toString() ?? '',
      session.key,
      session.token.accessToken,
    ].join('|');
    final inFlight = _modelCatalogRequests[requestKey];
    if (inFlight != null) return inFlight;

    late final Future<AiModelCatalog> request;
    request = () async {
      try {
        return await _fetchModelCatalog(session: session, endpoint: endpoint);
      } finally {
        if (identical(_modelCatalogRequests[requestKey], request)) {
          _modelCatalogRequests.remove(requestKey);
        }
      }
    }();
    _modelCatalogRequests[requestKey] = request;
    return request;
  }

  Future<AiModelCatalog> _fetchModelCatalog({
    required SellerSession session,
    required Uri? endpoint,
  }) async {
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法获取模型列表。');
    }

    final http.Response response;
    try {
      response = await _client
          .get(
            endpoint,
            headers: {
              'Accept': 'application/json',
              'Authorization': session.token.authorization,
            },
          )
          // Model discovery may retry a failed Gateway request directly.
          .timeout(const Duration(seconds: 45));
    } on Object catch (error) {
      throw AiGatewayException('模型列表查询失败：$error');
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      if (_isHtmlResponse(response)) {
        throw AiGatewayException('模型目录接口尚未部署或请求被网页路由接管：${endpoint.path}');
      }
      throw AiGatewayException('模型服务返回了无法识别的数据（HTTP ${response.statusCode}）');
    }
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? '模型列表查询失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
      );
    }
    return AiModelCatalog.fromJson(body);
  }

  Future<AiModelCatalog> fetchModelCatalogWithApiKey({
    required SellerSession session,
    required String provider,
    required String apiKey,
  }) async {
    if (!const {
      'openai',
      'qwen',
      'deepseek',
      'zhipu',
      'gemini',
    }.contains(provider)) {
      throw const AiGatewayException('不支持使用个人凭据获取该服务商模型');
    }
    final endpoint = _modelsEndpoint();
    if (endpoint == null) {
      throw const AiGatewayException('当前安装包尚未配置 AI 服务地址，无法获取模型列表。');
    }
    final normalizedApiKey = apiKey.trim();
    if (normalizedApiKey.isEmpty) {
      throw const AiGatewayException('请输入 API Key');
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
              'apiKey': normalizedApiKey,
            }),
          )
          .timeout(const Duration(seconds: 35));
    } on Object catch (error) {
      throw AiGatewayException('模型列表查询失败：$error');
    }
    if (response.statusCode == 405) {
      throw const AiGatewayException('模型列表接口仍是不支持测试连接的旧版本，请部署最新 AI 服务端后重试');
    }
    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      throw AiGatewayException('模型服务返回了无法识别的数据（HTTP ${response.statusCode}）');
    }
    if (response.statusCode != 200) {
      throw AiGatewayException(
        body['error'] as String? ?? '模型列表查询失败（HTTP ${response.statusCode}）',
        isAuthenticationError: response.statusCode == 401,
      );
    }
    return AiModelCatalog.fromJson(body);
  }

  Future<AiModelCatalog> fetchQwenModelCatalogWithApiKey({
    required SellerSession session,
    required String apiKey,
  }) {
    return fetchModelCatalogWithApiKey(
      session: session,
      provider: 'qwen',
      apiKey: apiKey,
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
    return _operationEndpoint('image');
  }

  Uri? _balanceEndpoint() {
    return _operationEndpoint('balance');
  }

  Uri? _modelsEndpoint() {
    return _operationEndpoint('models');
  }

  Uri? _operationEndpoint(String operation) {
    final endpoint = _endpoint;
    if (endpoint == null) return null;
    final path = endpoint.path.replaceFirst(RegExp(r'/chat/?$'), '/$operation');
    if (path != endpoint.path) return endpoint.replace(path: path, query: null);
    return endpoint.replace(path: '/api/ai/$operation', query: null);
  }

  bool _isHtmlResponse(http.Response response) {
    final contentType = response.headers['content-type']?.toLowerCase() ?? '';
    final body = response.body.trimLeft().toLowerCase();
    return contentType.contains('text/html') ||
        body.startsWith('<!doctype html') ||
        body.startsWith('<html');
  }
}
