import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/l10n/app_localizations.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/platform/client_download_service.dart';
import 'package:ai_product_publisher/services/merchant/merchant_api_service.dart';
import 'package:ai_product_publisher/services/merchant/seller_auth_service.dart';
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
  AppLanguage language = AppLanguage.chinese,
  List<SellerSession> initialStores = const [authenticatedTestStore],
  bool checkForUpdates = true,
}) {
  return AiProductPublisherApp(
    sellerAuthService: sellerAuthService,
    aiGatewayService: aiGatewayService ?? testAiGatewayService(),
    clientDownloadService: clientDownloadService,
    merchantApiFactory:
        merchantApiFactory ??
        (session) => MerchantApiService(
          session: session,
          client: MockClient((request) async {
            final path = request.url.path;
            final Object data;
            if (path.endsWith('/product/category/list/tree')) {
              data = [
                {'id': 44, 'cnName': '数码产品 > 耳机 > 无线耳机'},
              ];
            } else if (path.endsWith('/product/brand/seller/list/can/use')) {
              data = [
                {'id': 7, 'brandName': 'SoundMax'},
              ];
            } else if (path.contains('/listGoodsSpecModelByCategoryId')) {
              data = [
                {
                  'id': 'spec-color',
                  'cnSpecName': '颜色',
                  'isPictureUpload': 0,
                  'isSellerUploadPicture': 1,
                  'specValues': [
                    {'cnName': 'Black'},
                    {'cnName': 'White'},
                  ],
                },
                {
                  'id': 'spec-size',
                  'cnSpecName': '尺寸',
                  'isPictureUpload': 0,
                  'isSellerUploadPicture': 1,
                  'specValues': [
                    {'cnName': 'Standard'},
                  ],
                },
              ];
            } else {
              data = <Object>[];
            }
            return http.Response(
              jsonEncode({'code': 0, 'data': data}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        ),
    initialStores: initialStores,
    initialLanguage: language,
    checkForUpdates: checkForUpdates,
  );
}

AiGatewayService testAiGatewayService() {
  return AiGatewayService(
    endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
    client: MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path.endsWith('/api/ai/models')) {
        return testModelCatalogResponse();
      }
      if (request.method == 'GET' &&
          request.url.path.endsWith('/api/ai/balance')) {
        return http.Response(
          jsonEncode({
            'balances': {
              'openai': {
                'provider': 'openai',
                'source': 'OpenAI',
                'available': false,
                'message': 'OpenAI 未提供账户余额查询接口',
                'balances': <Object>[],
                'checkedAt': '2026-11-24T10:00:00.000Z',
              },
              'deepseek': {
                'provider': 'deepseek',
                'source': 'DeepSeek',
                'available': true,
                'sufficient': true,
                'balances': [
                  {
                    'currency': 'CNY',
                    'amount': 110,
                    'grantedAmount': 10,
                    'toppedUpAmount': 100,
                  },
                ],
                'checkedAt': '2026-11-24T10:00:00.000Z',
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      final auditReply = testAiAuditReply(request);
      if (auditReply != null) return auditReply;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final isConnectionTest = body['maxOutputTokens'] == 64;
      final assistantContent = testAssistantContent(body);
      final content = isConnectionTest
          ? 'OK'
          : assistantContent ?? jsonEncode(testGeneratedListing);
      return http.Response(
        jsonEncode({
          'provider': body['provider'],
          'model': body['model'],
          'requestId': 'test-request',
          'result': const {'openai', 'qwen'}.contains(body['provider'])
              ? {
                  'status': 'completed',
                  'output': [
                    {
                      'type': 'message',
                      'content': [
                        {'type': 'output_text', 'text': content},
                      ],
                    },
                  ],
                }
              : {
                  'choices': [
                    {
                      'finish_reason': 'stop',
                      'message': {'content': content},
                    },
                  ],
                },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

String? testAssistantContent(Map<String, dynamic> body) {
  final payload = body['payload'];
  if (payload is! Map) return null;
  final instructions = payload['instructions']?.toString() ?? '';
  final rawRequest = switch (payload) {
    {'input': final String input} => input,
    {'messages': final List messages}
        when messages.isNotEmpty && messages.last is Map =>
      (messages.last as Map)['content']?.toString() ?? '',
    {'contents': final List contents}
        when contents.isNotEmpty && contents.last is Map =>
      ((contents.last as Map)['parts'] as List?)
              ?.whereType<Map>()
              .map((part) => part['text']?.toString() ?? '')
              .join() ??
          '',
    _ => '',
  };
  if (!instructions.contains('optimization_assistant_response') &&
      !rawRequest.contains('"selected_target"')) {
    return null;
  }

  Map<String, dynamic> requestData = const {};
  try {
    final decoded = jsonDecode(rawRequest);
    if (decoded is Map<String, dynamic>) requestData = decoded;
  } on FormatException {
    // The endpoint still needs a valid assistant response shape.
  }
  final allowed = requestData['allowed_changes'] is List
      ? {
          for (final item in requestData['allowed_changes'] as List)
            if (item is Map) item['field']?.toString() ?? '',
        }
      : <String>{};
  final changes = <Map<String, String>>[];
  if (allowed.contains('category')) {
    final categories = requestData['available_categories'];
    final categoryPath = categories is List && categories.isNotEmpty
        ? (categories.first as Map)['path']?.toString() ?? ''
        : '';
    if (categoryPath.isNotEmpty) {
      changes.add({
        'field': 'category',
        'before': '',
        'after': categoryPath,
        'reason': 'Matched the source product to the platform category.',
      });
    }
    changes.add({
      'field': 'title',
      'before': '',
      'after': 'This out-of-scope title must not be applied',
      'reason': 'Scope isolation test.',
    });
  } else if (allowed.contains('product_name') || allowed.contains('title')) {
    final userRequest = requestData['user_request']?.toString() ?? '';
    if (allowed.contains('product_name') &&
        (userRequest.contains('产品名称') ||
            userRequest.contains('名称和标题') ||
            userRequest.contains('名称与标题'))) {
      changes.add({
        'field': 'product_name',
        'before': '',
        'after': 'SoundMax Wireless Noise-Cancelling Headphones',
        'reason': 'Clarifies product type from the source material.',
      });
    }
    if (allowed.contains('title')) {
      changes.add({
        'field': 'title',
        'before': '',
        'after': 'SoundMax Wireless Headphones with 40-Hour Battery',
        'reason': 'Makes the product benefit explicit.',
      });
    }
  }
  return jsonEncode({
    'status': 'success',
    'target': requestData['selected_target']?.toString() ?? '',
    'summary': changes.isEmpty
        ? 'No product fields require changes.'
        : 'Prepared scoped product copy changes.',
    'changes': changes,
    'warnings': const <String>[],
  });
}

http.Response testModelCatalogResponse() {
  return http.Response(
    jsonEncode({
      'providers': {
        'openai': {
          'provider': 'openai',
          'available': true,
          'source': 'OpenAI',
          'recommendedModels': ['gpt-5.1', 'gpt-5-mini'],
          'models': [
            {
              'id': 'gpt-5.1',
              'displayName': 'GPT-5.1',
              'ownedBy': 'openai',
              'inputModalities': ['text', 'image'],
              'outputModalities': ['text'],
            },
            {
              'id': 'gpt-5-mini',
              'displayName': 'GPT-5 mini',
              'ownedBy': 'openai',
              'inputModalities': ['text', 'image'],
              'outputModalities': ['text'],
            },
            {
              'id': 'gpt-4o-2024-11-20',
              'displayName': 'GPT-4o',
              'ownedBy': 'openai',
              'inputModalities': ['text', 'image'],
              'outputModalities': ['text'],
            },
          ],
        },
        'deepseek': {
          'provider': 'deepseek',
          'available': true,
          'source': 'DeepSeek',
          'recommendedModels': ['deepseek-flash', 'deepseek-v4-pro'],
          'models': [
            {
              'id': 'deepseek-flash',
              'displayName': 'DeepSeek Flash',
              'ownedBy': 'deepseek',
              'inputModalities': ['text', 'image'],
              'outputModalities': ['text'],
            },
            {
              'id': 'deepseek-v4-pro',
              'displayName': 'DeepSeek V4 Pro',
              'ownedBy': 'deepseek',
              'inputModalities': ['text'],
              'outputModalities': ['text'],
            },
          ],
        },
      },
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

const testProductMaterial =
    'SoundMax 无线蓝牙耳机，黑色和白色，标准款。'
    '材质 ABS + Protein Leather；黑色 299 元库存 500，白色 319 元库存 420。'
    '主图 https://cdn.example.com/soundmax-main.jpg '
    '侧面 https://cdn.example.com/soundmax-side.jpg '
    '详情 https://cdn.example.com/soundmax-size.jpg '
    '场景 https://cdn.example.com/soundmax-scene.jpg';

const testGeneratedListing = <String, dynamic>{
  'product_type': 'multi',
  'product_name': 'SoundMax Wireless Bluetooth Headphones',
  'parent_sku': 'SM-WH',
  'brand': 'SoundMax',
  'brand_id': '7',
  'category': 'Electronics > Headphones > Wireless Headphones',
  'category_id': '44',
  'variant_type': 'color_only',
  'variant_dimensions': {
    'colors': [
      {'name': 'Black', 'hex': '#000000'},
      {'name': 'White', 'hex': '#FFFFFF'},
    ],
    'sizes': <Object>[],
  },
  'base_specifications': {'material': 'ABS + Protein Leather'},
  'attributes': {'Material': 'ABS + Protein Leather'},
  'price_range': {'sale_CNY_min': 299, 'sale_CNY_max': 319},
  'variants': [
    {
      'child_sku': 'SM-WH-BLK',
      'color': 'Black',
      'size': 'Standard',
      'sale_CNY': 299,
      'stock': 500,
    },
    {
      'child_sku': 'SM-WH-WHT',
      'color': 'White',
      'size': 'Standard',
      'sale_CNY': 319,
      'stock': 420,
    },
  ],
  'description': {
    'seo_title': 'SoundMax Wireless Bluetooth Headphones',
    'short_description': 'Wireless headphones for everyday listening.',
    'key_features': [
      'Comfortable fit',
      'Wireless listening',
      'Clear calls',
      'Foldable design',
      'Choice of colors',
    ],
    'full_description': 'SoundMax wireless Bluetooth headphones.',
  },
  'carousel_images': [
    {
      'order': 1,
      'url': 'https://cdn.example.com/soundmax-main.jpg',
      'alt_text': 'Main view',
      'focus_keyword': 'wireless headphones',
    },
    {
      'order': 2,
      'url': 'https://cdn.example.com/soundmax-side.jpg',
      'alt_text': 'Side view',
      'focus_keyword': 'wireless headphones',
    },
  ],
  'detail_images': [
    {
      'order': 1,
      'type': 'dimensions',
      'url': 'https://cdn.example.com/soundmax-size.jpg',
      'title': 'Dimensions',
      'description': 'Product dimensions.',
    },
    {
      'order': 2,
      'type': 'scene',
      'url': 'https://cdn.example.com/soundmax-scene.jpg',
      'title': 'In use',
      'description': 'Everyday listening.',
    },
  ],
  'meta_info': {
    'tags': ['wireless headphones', 'SoundMax'],
  },
};

/// Audit replies are distinct from generated product fixtures so tests cannot
/// accidentally treat the product model's own captions as verification.
http.Response? testAiAuditReply(http.Request request) {
  final body = jsonDecode(request.body) as Map<String, dynamic>;
  final payload = body['payload'] as Map;
  final messages = payload['messages'];
  final instructions = payload['instructions'] is String
      ? payload['instructions'] as String
      : messages is List
      ? messages
            .whereType<Map>()
            .where((item) => item['role'] == 'system')
            .map((item) => item['content'])
            .join('\n')
      : '';
  final formatName = (payload['text'] as Map?)?['format'] is Map
      ? ((payload['text'] as Map)['format'] as Map)['name']
      : null;
  final Map<String, dynamic> result;
  if (instructions.contains('PRODUCT_SOURCE_GROUNDING_AUDIT')) {
    result = {
      'matches_source': true,
      'category_matches_source': true,
      'confidence': 'high',
      'issues': <String>[],
      'invalid_paths': <String>[],
    };
  } else if (instructions.contains('PRODUCT_COPY_LANGUAGE_AUDIT')) {
    result = {'english_only': true, 'invalid_paths': <String>[]};
  } else if (formatName == 'product_image_language_inspection' ||
      instructions.contains('PRODUCT_IMAGE_LANGUAGE_AUDIT') ||
      instructions.contains('Inspect the actual pixels of every supplied')) {
    final input = payload['input'];
    final messageContent = messages is List
        ? ((messages.last as Map)['content'] as List)
        : const [];
    final content = input is List
        ? ((input.single as Map)['content'] as List)
        : messageContent;
    final count = content.whereType<Map>().where((item) {
      return item['type'] == 'input_image' || item['type'] == 'image_url';
    }).length;
    result = {
      'results': [
        for (var index = 0; index < count; index++)
          {
            'index': index,
            'classification': 'no_text',
            'fully_inspected': true,
            'detected_text': '',
          },
      ],
    };
  } else {
    return null;
  }
  final content = jsonEncode(result);
  return http.Response(
    jsonEncode({
      'provider': body['provider'],
      'model': body['model'],
      'result': const {'openai', 'qwen'}.contains(body['provider'])
          ? {
              'status': 'completed',
              'output': [
                {
                  'type': 'message',
                  'content': [
                    {'type': 'output_text', 'text': content},
                  ],
                },
              ],
            }
          : {
              'choices': [
                {
                  'finish_reason': 'stop',
                  'message': {'content': content},
                },
              ],
            },
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}
