import 'dart:convert';
import 'dart:typed_data';

import 'package:ai_product_publisher/models/generated_product.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/models/product_output_policy.dart';
import 'package:ai_product_publisher/services/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/product_generation_service.dart';
import 'package:ai_product_publisher/services/upload_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

const _category = MerchantCategory(id: 'nails', path: '美妆 > 美甲 > 美甲贴纸');
const _brand = MerchantBrand(id: 'zhengxiang', name: '正祥');
const _plain = 'https://cdn.example.com/plain.jpg';
const _english = 'https://cdn.example.com/english.jpg';
const _chinese = 'https://cdn.example.com/chinese.jpg';
const _logo = 'https://cdn.example.com/logo.jpg';
const _uncertain = 'https://cdn.example.com/uncertain.jpg';

void main() {
  test(
    'rewrites non-English copy once and preserves platform IDs separately',
    () async {
      var listingCalls = 0;
      var languageCalls = 0;
      late Map retryInput;
      final gateway = _gateway((request) async {
        final body = _body(request);
        if (_isCopyAudit(body)) {
          languageCalls++;
          return testAiAuditReply(request)!;
        }
        if (_isVision(body)) return testAiAuditReply(request)!;
        if (_isGrounding(body)) return testAiAuditReply(request)!;
        listingCalls++;
        if (listingCalls == 1) {
          final listing = _listing()..['product_name'] = '圣诞雪花美甲贴纸';
          listing['attributes'] = {'color': '银色'};
          return _reply(body, listing);
        }
        retryInput = _listingInput(body);
        return _reply(body, _listing());
      });
      addTearDown(gateway.close);

      final generated = await _generate(gateway);

      expect(listingCalls, 2);
      expect(languageCalls, 1);
      expect(
        retryInput['required_english_corrections']['invalid_paths'],
        contains(r'$.product_name'),
      );
      expect(
        retryInput['required_english_corrections']['invalid_paths'],
        contains(r'$.attributes.color'),
      );
      expect(generated.json['product_name'], 'Christmas Nail Stickers');
      expect(generated.json['category'], 'Beauty > Nail Art > Nail Stickers');
      expect(generated.json['brand'], 'Zhengxiang');
      expect(generated.product.categoryPath, _category.path);
      expect(generated.product.brandName, _brand.name);
      expect(ProductOutputPolicy.violations(generated.json), isEmpty);
    },
  );

  test(
    'persistent non-English output is blocked after the bounded retry',
    () async {
      var listingCalls = 0;
      var copyCalls = 0;
      final gateway = _gateway((request) async {
        final body = _body(request);
        if (_isCopyAudit(body)) {
          copyCalls++;
          return testAiAuditReply(request)!;
        }
        if (_isVision(body)) return testAiAuditReply(request)!;
        if (_isGrounding(body)) return testAiAuditReply(request)!;
        listingCalls++;
        return _reply(body, _listing()..['product_name'] = '美甲贴纸');
      });
      addTearDown(gateway.close);

      await expectLater(
        _generate(gateway),
        throwsA(
          isA<AiGatewayException>().having(
            (error) => error.message,
            'message',
            contains('阻止回填'),
          ),
        ),
      );
      expect(listingCalls, 2);
      expect(copyCalls, 0);
    },
  );

  test(
    'actual language audit rejects Spanish Latin-script copy before retry',
    () async {
      var listingCalls = 0;
      var copyCalls = 0;
      late Map retryInput;
      final gateway = _gateway((request) async {
        final body = _body(request);
        if (_isCopyAudit(body)) {
          copyCalls++;
          if (copyCalls == 1) {
            return _reply(body, {
              'english_only': false,
              'invalid_paths': [r'$.product_name'],
            });
          }
          return testAiAuditReply(request)!;
        }
        if (_isVision(body)) return testAiAuditReply(request)!;
        if (_isGrounding(body)) return testAiAuditReply(request)!;
        listingCalls++;
        if (listingCalls == 1) {
          return _reply(
            body,
            _listing()..['product_name'] = 'Pegatinas de uñas',
          );
        }
        retryInput = _listingInput(body);
        return _reply(body, _listing());
      });
      addTearDown(gateway.close);

      final generated = await _generate(gateway);

      expect(generated.json['product_name'], 'Christmas Nail Stickers');
      expect(listingCalls, 2);
      expect(copyCalls, 2);
      expect(retryInput['required_english_corrections']['invalid_paths'], [
        r'$.product_name',
      ]);
    },
  );

  test('uncertain copy audit cannot approve a listing', () async {
    final gateway = _gateway((request) async {
      final body = _body(request);
      if (_isVision(body)) return testAiAuditReply(request)!;
      return _isCopyAudit(body)
          ? _reply(body, {'english_only': 'unknown', 'invalid_paths': []})
          : _reply(body, _listing());
    });
    addTearDown(gateway.close);

    await expectLater(
      _generate(gateway),
      throwsA(
        isA<AiGatewayException>().having(
          (error) => error.message,
          'message',
          contains('无法确认'),
        ),
      ),
    );
  });

  test(
    'returned JSON and form exclude Chinese labels, logos and unknown images',
    () async {
      const candidates = [_plain, _english, _chinese, _logo, _uncertain];
      var visionCalls = 0;
      late Map listingInput;
      final gateway = _gateway((request) async {
        final body = _body(request);
        if (_isVision(body)) {
          visionCalls++;
          final inputs = _visionImages(body);
          expect(inputs, candidates);
          return _reply(body, {
            'results': [
              _inspection(0, 'no_text'),
              _inspection(1, 'english_only', text: 'Christmas Nail Stickers'),
              _inspection(2, 'non_english', text: '美甲贴纸'),
              _inspection(3, 'non_english', text: '正祥'),
              _inspection(4, 'uncertain', inspected: false),
            ],
          });
        }
        final audit = testAiAuditReply(request);
        if (audit != null) return audit;
        listingInput = _listingInput(body);
        final listing = _listing(images: candidates);
        listing['meta_info'] = {
          'tags': ['nail stickers'],
          'extra_image_url': _chinese,
          'nested': {'picture': _uncertain, 'approved_image': _english},
          'reference_images': [_plain, _logo, _uncertain],
        };
        listing['attributes'] = {
          'unverified_photo': _logo,
          'style': 'Christmas',
        };
        (listing['variants'] as List)[0]['image_url'] = _chinese;
        (listing['variants'] as List)[1]['image_url'] = _english;
        return _reply(body, listing);
      });
      addTearDown(gateway.close);

      final generated = await _generate(
        gateway,
        source: 'Nail art. ${candidates.join(' ')}',
      );

      expect(visionCalls, 1);
      expect(listingInput['verified_image_urls'], [_plain, _english]);
      expect(listingInput['source_image_urls'], [_plain, _english]);
      expect(
        (generated.json['carousel_images'] as List).map(
          (image) => image['url'],
        ),
        [_plain, _english],
      );
      expect(
        (generated.json['detail_images'] as List).map((image) => image['url']),
        [_plain, _english],
      );
      expect((generated.json['variants'] as List)[0]['image_url'], isEmpty);
      expect((generated.json['variants'] as List)[1]['image_url'], _english);
      expect(generated.json['meta_info']['extra_image_url'], isNull);
      expect(generated.json['meta_info']['nested'], {
        'approved_image': _english,
      });
      expect(generated.json['meta_info']['reference_images'], [_plain]);
      expect(generated.json['attributes']['unverified_photo'], isNull);
      expect(generated.product.mediaImageUrls, [_plain, _english]);
      expect(generated.product.detailImageUrls, [_plain, _english]);
      expect(generated.warnings, isNotEmpty);
    },
  );

  test(
    'failed vision inspection returns English copy with no unverified images',
    () async {
      var visionCalls = 0;
      final gateway = _gateway((request) async {
        final body = _body(request);
        if (_isVision(body)) {
          visionCalls++;
          return http.Response(
            jsonEncode({'error': 'Cannot inspect source'}),
            503,
          );
        }
        return testAiAuditReply(request) ??
            _reply(body, _listing(images: [_plain]));
      });
      addTearDown(gateway.close);

      final generated = await _generate(gateway, source: 'Nail art. $_plain');

      expect(visionCalls, 1);
      expect(generated.json['carousel_images'], isEmpty);
      expect(generated.json['detail_images'], isEmpty);
      expect(generated.product.mediaImageUrls, isEmpty);
      expect(generated.product.detailImageUrls, isEmpty);
      expect(generated.warnings, isNotEmpty);
    },
  );

  test('DeepSeek is blocked before it can guess from an image URL', () async {
    var calls = 0;
    final gateway = _gateway((request) async {
      calls++;
      return _reply(_body(request), _listing(images: [_plain]));
    });
    addTearDown(gateway.close);

    await expectLater(
      _generate(gateway, source: 'Nail art. $_plain', model: 'deepseek-v4-pro'),
      throwsA(
        isA<AiGatewayException>().having(
          (error) => error.message,
          'message',
          contains('DeepSeek 仅支持文本 AI 编辑'),
        ),
      ),
    );
    expect(calls, 0);
  });

  test(
    'only inspected local originals enter the automatic publishing allowlist',
    () async {
      final safe = PickedUpload(
        name: 'plain.png',
        size: 9,
        kind: UploadKind.image,
        bytes: Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 1]),
      );
      final unsafe = PickedUpload(
        name: 'label.png',
        size: 9,
        kind: UploadKind.image,
        bytes: Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 2]),
      );
      var visionCalls = 0;
      final gateway = _gateway((request) async {
        final body = _body(request);
        if (_isVision(body)) {
          visionCalls++;
          final images = _visionImages(body);
          expect(images, hasLength(2));
          expect(
            images.every((image) => image.startsWith('data:image/png;base64,')),
            isTrue,
          );
          return _reply(body, {
            'results': [
              _inspection(0, 'no_text'),
              _inspection(1, 'non_english', text: '中文包装'),
            ],
          });
        }
        return testAiAuditReply(request) ?? _reply(body, _listing());
      });
      addTearDown(gateway.close);

      final generated = await _generate(gateway, uploads: [safe, unsafe]);

      expect(visionCalls, 1);
      expect(generated.verifiedSourceUploads, [same(safe)]);
      expect(generated.verifiedSourceUploads, isNot(contains(same(unsafe))));
      expect(generated.warnings, isNotEmpty);
    },
  );
}

Future<GeneratedProduct> _generate(
  AiGatewayService gateway, {
  String? source,
  String model = 'gpt-5.1',
  List<PickedUpload> uploads = const [],
}) => ProductGenerationService(gateway: gateway).generate(
  session: authenticatedTestStore,
  model: model,
  sourceDescription:
      source ??
      'Zhengxiang Christmas nail stickers, TH-1678 and TH-1679, CNY 0.95.'
          '${uploads.isEmpty ? ' $_plain' : ''}',
  userPrompt: 'Return English copy and only visually verified images.',
  uploads: uploads,
  categories: const [_category],
  brands: const [_brand],
);

Map<String, dynamic> _listing({List<String> images = const []}) => {
  'product_type': 'multi',
  'product_name': 'Christmas Nail Stickers',
  'parent_sku': 'TH',
  'category': 'Beauty > Nail Art > Nail Stickers',
  'category_id': _category.id,
  'brand': 'Zhengxiang',
  'brand_id': _brand.id,
  'variant_type': 'color_only',
  'variant_dimensions': <String, dynamic>{},
  'base_specifications': {'material': 'Ink and adhesive'},
  'attributes': {'finish': 'Silver foil'},
  'price_range': {'sale_CNY_min': 0.95, 'sale_CNY_max': 0.95},
  'variants': [
    for (final style in ['TH-1678', 'TH-1679'])
      {
        'child_sku': style,
        'model': style,
        'size': '85 × 100 mm',
        'sale_CNY': 0.95,
        'stock': null,
      },
  ],
  'description': {
    'seo_title': 'Silver Foil Christmas Nail Stickers',
    'short_description': 'Self adhesive nail art stickers.',
    'key_features': [
      'Apply with ease',
      'Silver foil finish',
      'Snowflake patterns',
      'Two real styles',
      'DIY nail art',
    ],
    'full_description': 'Christmas nail decals for seasonal nail art.',
  },
  'carousel_images': [
    for (var index = 0; index < images.length; index++)
      {
        'order': index + 1,
        'url': images[index],
        'alt_text': 'Nail art product',
        'focus_keyword': 'nail stickers',
      },
  ],
  'detail_images': [
    for (var index = 0; index < images.length; index++)
      {
        'order': index + 1,
        'url': images[index],
        'type': 'details',
        'title': 'Product details',
        'description': 'Nail art product details.',
      },
  ],
  'meta_info': {
    'tags': ['Christmas', 'nail stickers'],
  },
};

AiGatewayService _gateway(
  Future<http.Response> Function(http.Request) handler,
) => AiGatewayService(
  endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
  client: MockClient(handler),
);

Map<String, dynamic> _body(http.Request request) =>
    jsonDecode(request.body) as Map<String, dynamic>;

bool _isVision(Map body) =>
    (body['payload']['text'] as Map?)?['format']?['name'] ==
    'product_image_language_inspection';

bool _isGrounding(Map body) {
  final payload = body['payload'] as Map;
  final instructions =
      payload['instructions'] ??
      (payload['messages'] as List?)?.first['content'] ??
      '';
  return (instructions as String).contains('PRODUCT_SOURCE_GROUNDING_AUDIT');
}

bool _isCopyAudit(Map body) {
  final payload = body['payload'] as Map;
  final instructions =
      payload['instructions'] ??
      (payload['messages'] as List?)?.first['content'] ??
      '';
  return (instructions as String).contains('PRODUCT_COPY_LANGUAGE_AUDIT');
}

Map _listingInput(Map body) {
  final payload = body['payload'] as Map;
  final input =
      payload['input'] ?? (payload['messages'] as List).last['content'];
  final text = input is String
      ? input
      : (input as List).single['content'].first['text'] as String;
  return jsonDecode(text) as Map;
}

List<String> _visionImages(Map body) {
  final input = body['payload']['input'] as List;
  final parts = input.single['content'] as List;
  return [
    for (final part in parts)
      if (part['type'] == 'input_image') part['image_url'] as String,
  ];
}

Map<String, dynamic> _inspection(
  int index,
  String classification, {
  bool inspected = true,
  String text = '',
}) => {
  'index': index,
  'classification': classification,
  'fully_inspected': inspected,
  'detected_text': text,
};

http.Response _reply(Map request, Map<String, dynamic> content) =>
    http.Response(
      jsonEncode({
        'provider': request['provider'],
        'model': request['model'],
        'result': request['provider'] == 'openai'
            ? {
                'status': 'completed',
                'output': [
                  {
                    'type': 'message',
                    'content': [
                      {'type': 'output_text', 'text': jsonEncode(content)},
                    ],
                  },
                ],
              }
            : {
                'choices': [
                  {
                    'finish_reason': 'stop',
                    'message': {'content': jsonEncode(content)},
                  },
                ],
              },
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
