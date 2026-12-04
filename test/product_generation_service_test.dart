import 'dart:convert';
import 'dart:typed_data';

import 'package:ai_product_publisher/models/generated_product.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/ai/product_generation_service.dart';
import 'package:ai_product_publisher/services/media/upload_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

const _imageUrl = 'https://cbu01.alicdn.com/img/ibank/nail-stickers.jpg';
const _categories = [
  MerchantCategory(id: 'headphones', path: 'Electronics > Headphones'),
  MerchantCategory(id: 'nails', path: 'Beauty > Nail Art > Nail Stickers'),
];
const _brands = [
  MerchantBrand(id: 'soundmax', name: 'SoundMax'),
  MerchantBrand(id: 'zhengxiang', name: '正祥'),
];
const _styles = ['TH-1678', 'TH-1679', 'TH-1624', 'TH-1625', 'TH-1626'];
const _source =
    '''
<h1>正祥跨境圣诞节雪花白色烫银美甲贴纸</h1>
<div class="price-info">¥0.95</div>
<span>规格类型：TH-1678,TH-1679,TH-1624,TH-1625,TH-1626</span>
<span>85*100mm裸片</span><span>TH-1678 库存29871个</span>
<img src="$_imageUrl">
''';

Map<String, dynamic> _nailListing() => {
  'product_type': 'multi',
  'product_name': 'Christmas Silver Foil Snowflake Nail Stickers',
  'parent_sku': '',
  'brand': 'Zhengxiang',
  'brand_id': 'zhengxiang',
  'category': 'Beauty > Nail Art > Nail Stickers',
  'category_id': 'nails',
  'variant_type': 'color_only',
  'variant_dimensions': <String, dynamic>{},
  'base_specifications': {'material': 'Ink and adhesive', 'size': '85*100mm'},
  'attributes': {'technique': 'Silver foil'},
  'price_range': {'sale_CNY_min': 0.95, 'sale_CNY_max': 0.95},
  'variants': [
    for (final style in _styles)
      {
        'child_sku': style,
        'model': style,
        'size': '85*100mm',
        'sale_CNY': 0.95,
        'stock': style == 'TH-1678' ? 29871 : null,
      },
  ],
  'description': {
    'seo_title': 'Silver Foil Christmas Snowflake Nail Art Stickers',
    'short_description': 'Self adhesive Christmas nail art stickers.',
    'key_features': [
      'Apply with ease',
      'Silver foil finish',
      'Snowflake patterns',
      'Five real styles',
      'DIY nail art',
    ],
    'full_description': 'Christmas nail decals in five styles.',
  },
  'carousel_images': [
    {
      'order': 1,
      'url': _imageUrl,
      'alt_text': 'Nail art',
      'focus_keyword': 'nail',
    },
    {'order': 2, 'url': 'https://invented.example.com/fake.jpg'},
    {'order': 3, 'url': 'blob:local-preview'},
  ],
  'detail_images': <Object>[],
  'meta_info': {
    'tags': ['nail stickers', 'Christmas', 'snowflake'],
  },
};

void main() {
  test(
    'sends real HTML, custom prompts and platform catalog, then maps five SKUs',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {'content': jsonEncode(_nailListing())},
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'glm-5.3-flash',
            systemPrompt: 'My saved product system prompt',
            userPrompt: 'Keep the five supplied styles',
            sourceDescription: _source,
            uploads: const [],
            categories: _categories,
            brands: _brands,
          );

      expect(captured['provider'], 'zhipu');
      expect(captured['model'], 'glm-5.3-flash');
      final payload = captured['payload'] as Map;
      final messages = payload['messages'] as List;
      expect(
        messages.first['content'],
        contains('My saved product system prompt'),
      );
      final content = messages.last['content'] as List;
      expect(content.first['type'], 'text');
      final input = jsonDecode(content.first['text'] as String) as Map;
      expect(input['user_instructions'], 'Keep the five supplied styles');
      expect(input['source_material'], _source);
      expect(input['category_matching']['purpose'], 'classification_only');
      expect(input['category_matching']['is_product_material'], isFalse);
      expect(
        input['category_matching']['instruction'],
        contains('Do not treat category names or paths as product material'),
      );
      expect(input['available_categories'], contains(_categories.last.path));
      expect(input['available_brands'], contains('正祥'));
      expect(input['source_image_urls'], [_imageUrl]);
      expect(input['verified_image_urls'], [_imageUrl]);
      expect(
        content
            .where((part) => part['type'] == 'image_url')
            .single['image_url']['url'],
        _imageUrl,
      );
      expect(payload['response_format'], {'type': 'json_object'});
      expect(
        messages.first['content'],
        contains('它不是商品素材、图片、产品描述、价格、规格、卖点或用户指令'),
      );
      expect(generated.product.productName, contains('Nail Stickers'));
      expect(generated.product.categoryPath, _categories.last.path);
      expect(generated.product.brandName, '正祥');
      expect(generated.product.skus.map((item) => item.code), _styles);
      expect(
        generated.product.skus.map((item) => item.price),
        everyElement(0.95),
      );
      expect(generated.product.skus.first.stock, 29871);
      expect(generated.product.skus.last.stock.isNaN, isTrue);
      expect(generated.product.mediaImageUrls, [_imageUrl]);
      expect(generated.json['carousel_images'], hasLength(1));
      expect(generated.json['detail_images'], hasLength(1));
      expect(
        (generated.json['detail_images'] as List).single['url'],
        _imageUrl,
      );
      expect(generated.product.detailImageUrls, [_imageUrl]);
      expect(generated.product.attributes['material'], 'Ink and adhesive');
      expect(generated.product.keywords, contains('Christmas'));
      expect(generated.product.bullets, contains('Silver foil finish'));
      expect(generated.json['variants'], hasLength(5));
      expect(generated.json['brand'], 'Zhengxiang');
      expect(generated.json['brand_id'], 'zhengxiang');
      expect(
        jsonEncode(generated.json),
        isNot(matches(RegExp(r'[\u4e00-\u9fff]'))),
      );
    },
  );

  test(
    'OpenAI parses the object-wrapped listing and receives image bytes',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'status': 'completed',
            'output': [
              {
                'type': 'message',
                'content': [
                  {
                    'type': 'output_text',
                    'text': jsonEncode({'listing': _nailListing()}),
                  },
                ],
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);
      final imageBytes = Uint8List.fromList([137, 80, 78, 71]);

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'gpt-5.1',
            userPrompt: 'Use the reference image',
            sourceDescription: _source,
            uploads: [
              PickedUpload(
                name: 'nail.png',
                size: imageBytes.length,
                kind: UploadKind.image,
                bytes: imageBytes,
                previewUrl: 'blob:browser-local',
              ),
            ],
            categories: _categories,
            brands: _brands,
          );

      expect(captured['provider'], 'openai');
      final payload = captured['payload'] as Map;
      final input = payload['input'] as List;
      final parts = input.single['content'] as List;
      final imageUrls = parts
          .where((part) => part['type'] == 'input_image')
          .map((part) => part['image_url']);
      expect(parts.first['type'], 'input_text');
      expect(imageUrls, contains('data:image/png;base64,iVBORw=='));
      expect(imageUrls, contains(_imageUrl));
      expect(generated.product.skus, hasLength(5));
      expect(generated.json['product_type'], 'multi');
      expect(generated.json.containsKey('listing'), isFalse);
    },
  );

  test(
    'uses the OpenAI image capacity instead of a global 20-image cap',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'status': 'completed',
            'output': [
              {
                'type': 'message',
                'content': [
                  {'type': 'output_text', 'text': jsonEncode(_nailListing())},
                ],
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);
      final uploads = [
        for (var index = 0; index < 25; index++)
          PickedUpload(
            name: 'nail-$index.png',
            size: 5,
            kind: UploadKind.image,
            bytes: Uint8List.fromList([137, 80, 78, 71, index]),
          ),
      ];

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'gpt-5.1',
            userPrompt: 'Use all available views',
            sourceDescription: _source,
            uploads: uploads,
            categories: _categories,
            brands: _brands,
          );

      final content =
          ((captured['payload'] as Map)['input'] as List).single['content']
              as List;
      expect(
        content.where((part) => part['type'] == 'input_image'),
        hasLength(26),
      );
      expect(generated.warnings, isEmpty);
    },
  );

  test(
    'selects representative images for a model with a smaller image cap',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {'content': jsonEncode(_nailListing())},
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);
      final uploads = [
        for (var index = 0; index < 25; index++)
          PickedUpload(
            name: 'nail-$index.png',
            size: 5,
            kind: UploadKind.image,
            bytes: Uint8List.fromList([137, 80, 78, 71, index]),
          ),
      ];

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'glm-5.3-flash',
            userPrompt: 'Use the clearest product views',
            sourceDescription: _source,
            uploads: uploads,
            categories: _categories,
            brands: _brands,
          );

      final messages = (captured['payload'] as Map)['messages'] as List;
      final content = (messages.last as Map)['content'] as List;
      expect(
        content.where((part) => part['type'] == 'image_url'),
        hasLength(20),
      );
      expect(generated.warnings.join('\n'), contains('共 26 张图片'));
      expect(generated.product.productName, contains('Nail Stickers'));
    },
  );

  test(
    'keeps source video out of text parsing and returns it for later use',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'status': 'completed',
            'output': [
              {
                'type': 'message',
                'content': [
                  {'type': 'output_text', 'text': jsonEncode(_nailListing())},
                ],
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);
      const video = PickedUpload(
        name: 'product-demo.mp4',
        size: 3,
        kind: UploadKind.video,
        previewUrl: 'https://cdn.example.com/product-demo.mp4',
      );

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'gpt-5.1',
            userPrompt: 'Generate from the product material',
            sourceDescription: _source,
            uploads: const [video],
            categories: _categories,
            brands: _brands,
          );

      final payload = captured['payload'] as Map;
      final input = jsonDecode(
        ((payload['input'] as List).single['content'] as List).first['text']
            as String,
      ) as Map;
      expect(input['source_material'], isNot(contains(video.name)));
      expect(generated.sourceVideoUploads, [same(video)]);
      expect(generated.warnings.join('\n'), contains('已保留 1 个视频素材'));
    },
  );

  test('automatically retains video links found in source material', () async {
    late Map<String, dynamic> captured;
    const videoUrl = 'https://cdn.example.com/source-demo.mp4?token=1';
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        final auditReply = testAiAuditReply(request);
        if (auditReply != null) return auditReply;
        captured = jsonDecode(request.body) as Map<String, dynamic>;
        return _reply({
          'status': 'completed',
          'output': [
            {
              'type': 'message',
              'content': [
                {'type': 'output_text', 'text': jsonEncode(_nailListing())},
              ],
            },
          ],
        });
      }),
    );
    addTearDown(gateway.close);

    final generated = await ProductGenerationService(gateway: gateway).generate(
      session: authenticatedTestStore,
      model: 'gpt-5.1',
      userPrompt: 'Generate from the product material',
      sourceDescription: '$_source\n<video src="$videoUrl"></video>',
      uploads: const [],
      categories: _categories,
      brands: _brands,
    );

    final payload = captured['payload'] as Map;
    final input = jsonDecode(
      ((payload['input'] as List).single['content'] as List).first['text']
          as String,
    ) as Map;
    expect(input['source_video_urls'], [videoUrl]);
    expect(generated.sourceVideoUploads.map((video) => video.previewUrl), [
      videoUrl,
    ]);
    expect(generated.warnings.join('\n'), contains('1 个自动识别的链接'));
    expect(generated.warnings.join('\n'), contains('不会作为图片发送'));
  });

  test('compacts oversized page HTML before generating', () async {
    late Map<String, dynamic> captured;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        final auditReply = testAiAuditReply(request);
        if (auditReply != null) return auditReply;
        captured = jsonDecode(request.body) as Map<String, dynamic>;
        return _reply({
          'status': 'completed',
          'output': [
            {
              'type': 'message',
              'content': [
                {'type': 'output_text', 'text': jsonEncode(_nailListing())},
              ],
            },
          ],
        });
      }),
    );
    addTearDown(gateway.close);
    final oversized =
        '<html><head><style>${'body{color:red}' * 20000}</style></head>'
        '<body>$_source<div class="${'menu-item' * 20000}">Product details</div>'
        '</body></html>';

    final generated = await ProductGenerationService(gateway: gateway).generate(
      session: authenticatedTestStore,
      model: 'gpt-5.2-astra',
      userPrompt: 'Generate a listing',
      sourceDescription: oversized,
      uploads: const [],
      categories: _categories,
      brands: _brands,
    );

    final payload = captured['payload'] as Map;
    final input = jsonDecode(
      ((payload['input'] as List).single['content'] as List).first['text']
          as String,
    ) as Map;
    final sourceMaterial = input['source_material'] as String;
    expect(sourceMaterial.length, lessThan(100000));
    expect(sourceMaterial, contains('正祥跨境圣诞节雪花白色烫银美甲贴纸'));
    expect(sourceMaterial, isNot(contains('body{color:red}')));
    expect(generated.warnings.join('\n'), contains('已清理 HTML、脚本和重复页面结构'));
    expect(generated.product.productName, contains('Nail Stickers'));
  });

  test(
    'Qwen receives image bytes through Responses and parses output text',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'status': 'completed',
            'output': [
              {
                'type': 'message',
                'content': [
                  {'type': 'output_text', 'text': jsonEncode(_nailListing())},
                ],
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);
      final imageBytes = Uint8List.fromList([137, 80, 78, 71]);

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'qwen3.8-max',
            userPrompt: 'Use the reference image',
            sourceDescription: _source,
            uploads: [
              PickedUpload(
                name: 'nail.png',
                size: imageBytes.length,
                kind: UploadKind.image,
                bytes: imageBytes,
                previewUrl: 'blob:browser-local',
              ),
            ],
            categories: _categories,
            brands: _brands,
          );

      expect(captured['provider'], 'qwen');
      final payload = captured['payload'] as Map;
      final input = payload['input'] as List;
      final parts = input.single['content'] as List;
      final imageUrls = parts
          .where((part) => part['type'] == 'input_image')
          .map((part) => part['image_url']);
      expect(parts.first['type'], 'input_text');
      expect(imageUrls, contains('data:image/png;base64,iVBORw=='));
      expect(imageUrls, contains(_imageUrl));
      expect(payload.containsKey('messages'), isFalse);
      expect(generated.product.skus, hasLength(5));
    },
  );

  test(
    'Zhipu receives image bytes through Chat Completions and parses output',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {'content': jsonEncode(_nailListing())},
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);
      final imageBytes = Uint8List.fromList([137, 80, 78, 71]);

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'glm-5.3-flash',
            userPrompt: 'Use the reference image',
            sourceDescription: _source,
            uploads: [
              PickedUpload(
                name: 'nail.png',
                size: imageBytes.length,
                kind: UploadKind.image,
                bytes: imageBytes,
                previewUrl: 'blob:browser-local',
              ),
            ],
            categories: _categories,
            brands: _brands,
          );

      expect(captured['provider'], 'zhipu');
      final payload = captured['payload'] as Map;
      expect(payload.containsKey('input'), isFalse);
      expect(payload['response_format'], {'type': 'json_object'});
      final messages = payload['messages'] as List;
      final parts = (messages.last as Map)['content'] as List;
      final imageUrls = parts
          .where((part) => part['type'] == 'image_url')
          .map((part) => (part['image_url'] as Map)['url']);
      expect(parts.first['type'], 'text');
      expect(imageUrls, contains('data:image/png;base64,iVBORw=='));
      expect(imageUrls, contains(_imageUrl));
      expect(generated.product.skus, hasLength(5));
    },
  );

  test(
    'retries a wrong product and category after source-grounding audit',
    () async {
      var listingCalls = 0;
      var groundingCalls = 0;
      late Map retryInput;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final instructions = _instructions(body);
          if (instructions.contains('PRODUCT_SOURCE_GROUNDING_AUDIT')) {
            groundingCalls++;
            final passed = groundingCalls > 1;
            return _reply({
              'choices': [
                {
                  'finish_reason': 'stop',
                  'message': {
                    'content': jsonEncode({
                      'matches_source': passed,
                      'category_matches_source': passed,
                      'confidence': passed ? 'high' : 'low',
                      'issues': passed
                          ? <String>[]
                          : ['Generated product is not nail stickers'],
                      'invalid_paths': passed
                          ? <String>[]
                          : [r'$.product_name', r'$.category'],
                    }),
                  },
                },
              ],
            });
          }
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          listingCalls++;
          final input = _chatInput(body);
          if (listingCalls > 1) {
            retryInput = input;
            return _reply({
              'choices': [
                {
                  'finish_reason': 'stop',
                  'message': {'content': jsonEncode(_nailListing())},
                },
              ],
            });
          }
          final wrong = _nailListing()
            ..['product_name'] = 'Wireless Bluetooth Earbuds'
            ..['category'] = 'Electronics > Headphones'
            ..['category_id'] = 'headphones';
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {'content': jsonEncode(wrong)},
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'glm-5.3-flash',
            userPrompt: '',
            sourceDescription: _source,
            uploads: const [],
            categories: _categories,
            brands: _brands,
          );

      expect(listingCalls, 2);
      expect(groundingCalls, 2);
      expect(
        retryInput['required_source_correction']['issues'],
        contains('Generated product is not nail stickers'),
      );
      expect(generated.product.productName, contains('Nail Stickers'));
      expect(generated.product.categoryPath, _categories.last.path);
    },
  );

  test('accepts a matching audit with non-blocking advisory notes', () async {
    var listingCalls = 0;
    var groundingCalls = 0;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final instructions = _instructions(body);
        if (instructions.contains('PRODUCT_SOURCE_GROUNDING_AUDIT')) {
          groundingCalls++;
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {
                  'content': jsonEncode({
                    'matches_source': true,
                    'category_matches_source': true,
                    'confidence': 'medium',
                    'issues': [
                      'A secondary attribute uses approximate wording',
                    ],
                    'invalid_paths': <String>[],
                  }),
                },
              },
            ],
          });
        }
        final auditReply = testAiAuditReply(request);
        if (auditReply != null) return auditReply;
        listingCalls++;
        return _reply({
          'choices': [
            {
              'finish_reason': 'stop',
              'message': {'content': jsonEncode(_nailListing())},
            },
          ],
        });
      }),
    );
    addTearDown(gateway.close);

    final generated = await ProductGenerationService(gateway: gateway).generate(
      session: authenticatedTestStore,
      model: 'glm-5.3-flash',
      userPrompt: '',
      sourceDescription: _source,
      uploads: const [],
      categories: _categories,
      brands: _brands,
    );

    expect(listingCalls, 1);
    expect(groundingCalls, 1);
    expect(generated.product.productName, contains('Nail Stickers'));
  });

  test(
    'persistent category and attribute mismatches only suppress those fields',
    () async {
      var listingCalls = 0;
      var groundingCalls = 0;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final instructions = _instructions(body);
          if (instructions.contains('PRODUCT_SOURCE_GROUNDING_AUDIT')) {
            groundingCalls++;
            return _reply({
              'choices': [
                {
                  'finish_reason': 'stop',
                  'message': {
                    'content': jsonEncode({
                      'matches_source': false,
                      'category_matches_source': false,
                      'confidence': 'medium',
                      'issues': [
                        'The selected category and foil technique are unsupported',
                      ],
                      'invalid_paths': [
                        r'$.category',
                        r'$.category_id',
                        r'$.attributes.technique',
                      ],
                    }),
                  },
                },
              ],
            });
          }
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          listingCalls++;
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {'content': jsonEncode(_nailListing())},
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'glm-5.3-flash',
            userPrompt: '',
            sourceDescription: _source,
            uploads: const [],
            categories: _categories,
            brands: _brands,
          );

      expect(listingCalls, 2);
      expect(groundingCalls, 2);
      expect(
        generated.product.productName,
        'Christmas Silver Foil Snowflake Nail Stickers',
      );
      expect(generated.product.categoryPath, isEmpty);
      expect(generated.product.attributes, isNot(contains('technique')));
      expect(generated.product.attributes['material'], 'Ink and adhesive');
      expect(generated.product.skus, hasLength(5));
      expect(generated.warnings.join('\n'), contains('其他可确认字段已正常回填'));
    },
  );

  test('a rejected product name does not block other form fields', () async {
    var listingCalls = 0;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final instructions = _instructions(body);
        if (instructions.contains('PRODUCT_SOURCE_GROUNDING_AUDIT')) {
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {
                  'content': jsonEncode({
                    'matches_source': false,
                    'category_matches_source': true,
                    'confidence': 'medium',
                    'issues': ['The generated product name is unsupported'],
                    'invalid_paths': [r'$.product_name'],
                  }),
                },
              },
            ],
          });
        }
        final auditReply = testAiAuditReply(request);
        if (auditReply != null) return auditReply;
        listingCalls++;
        return _reply({
          'choices': [
            {
              'finish_reason': 'stop',
              'message': {'content': jsonEncode(_nailListing())},
            },
          ],
        });
      }),
    );
    addTearDown(gateway.close);

    final generated = await ProductGenerationService(gateway: gateway).generate(
      session: authenticatedTestStore,
      model: 'glm-5.3-flash',
      userPrompt: '',
      sourceDescription: _source,
      uploads: const [],
      categories: _categories,
      brands: _brands,
    );

    expect(listingCalls, 2);
    expect(generated.product.productName, isEmpty);
    expect(generated.product.title, contains('Nail Art Stickers'));
    expect(generated.product.categoryPath, _categories.last.path);
    expect(generated.product.skus, hasLength(5));
    expect(generated.warnings.join('\n'), contains(r'$.product_name'));
  });

  test('includes UTF-8 CSV rows rather than just the file name', () async {
    late String source;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        final auditReply = testAiAuditReply(request);
        if (auditReply != null) return auditReply;
        final body = jsonDecode(request.body) as Map;
        final messages = body['payload']['messages'] as List;
        final content = messages.last['content'] as List;
        source =
            (jsonDecode(content.first['text'] as String)
                    as Map)['source_material']
                as String;
        return _reply({
          'choices': [
            {
              'message': {'content': jsonEncode(_nailListing())},
            },
          ],
        });
      }),
    );
    addTearDown(gateway.close);
    await ProductGenerationService(gateway: gateway).generate(
      session: authenticatedTestStore,
      model: 'glm-5.3-flash',
      userPrompt: '',
      sourceDescription: '',
      uploads: [
        PickedUpload(
          name: 'styles.csv',
          size: 32,
          kind: UploadKind.table,
          bytes: Uint8List.fromList(
            utf8.encode('sku,price,image_url\nTH-1678,0.95,$_imageUrl'),
          ),
        ),
      ],
      categories: _categories,
      brands: _brands,
    );
    expect(source, contains('TH-1678,0.95'));
  });

  test(
    'unmatched category and brand stay empty instead of selecting first',
    () {
      final values = _nailListing()
        ..['category'] = 'Unknown platform category'
        ..['category_id'] = ''
        ..['brand'] = 'Unknown platform brand'
        ..['brand_id'] = '';
      final generated = GeneratedProduct.fromJson(
        values,
        categories: _categories,
        brands: _brands,
      );
      expect(generated.product.categoryPath, isEmpty);
      expect(generated.product.brandName, isEmpty);
      expect(generated.product.mediaImageUrls, isEmpty);
    },
  );

  test('single SKU maps supplied price and keeps unknown inventory blank', () {
    final values = _nailListing()
      ..['product_type'] = 'single'
      ..['sku'] = 'TH-1678'
      ..['specifications'] = {
        'material': 'Ink and adhesive',
        'dimension': {'length_cm': 8.5, 'width_cm': 10},
      }
      ..['price'] = {'sale_CNY': 0.95};
    final generated = GeneratedProduct.fromJson(
      values,
      categories: _categories,
      brands: _brands,
    );
    expect(generated.product.skus, hasLength(1));
    expect(generated.product.skus.single.combination, 'TH-1678');
    expect(generated.product.skus.single.code, 'TH-1678');
    expect(generated.product.skus.single.price, 0.95);
    expect(generated.product.skus.single.stock.isNaN, isTrue);
    expect(generated.product.attributes['dimension.length_cm'], '8.5');
  });

  test('malformed feature or title types are rejected before form mapping', () {
    for (final field in ['key_features', 'seo_title']) {
      final values = _nailListing();
      (values['description'] as Map)[field] = 42;
      expect(
        () => GeneratedProduct.fromJson(
          values,
          categories: _categories,
          brands: _brands,
        ),
        throwsA(isA<FormatException>()),
      );
    }
  });

  test('style codes distinguish variants with identical physical sizes', () {
    final values = _nailListing();
    for (final variant in values['variants'] as List) {
      (variant as Map).remove('model');
    }
    final generated = GeneratedProduct.fromJson(
      values,
      categories: _categories,
      brands: _brands,
    );
    expect(
      generated.product.skus.map((sku) => sku.combination).toSet(),
      hasLength(5),
    );
    expect(generated.product.skus.first.combination, contains('TH-1678'));
    expect(generated.product.skus.last.combination, contains('TH-1626'));
  });

  test('rejects DeepSeek before any AI request', () async {
    var calls = 0;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((_) async {
        calls++;
        return _reply({});
      }),
    );
    addTearDown(gateway.close);

    await expectLater(
      ProductGenerationService(gateway: gateway).generate(
        session: authenticatedTestStore,
        model: 'deepseek-flash',
        userPrompt: '',
        sourceDescription: _source,
        uploads: const [],
        categories: _categories,
        brands: _brands,
      ),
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
    'DeepSeek copy-only mode understands images but returns no image output',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {
                  'content': jsonEncode({'listing': _nailListing()}),
                },
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);

      final generated = await ProductGenerationService(gateway: gateway)
          .generate(
            session: authenticatedTestStore,
            model: 'deepseek-flash',
            userPrompt: 'Rewrite the copy only.',
            sourceDescription: _source,
            uploads: const [],
            categories: _categories,
            brands: _brands,
            textOnly: true,
          );

      expect(captured['provider'], 'deepseek');
      final payload = captured['payload'] as Map;
      expect(payload['messages'], isA<List>());
      expect(payload.containsKey('input'), isFalse);
      final userContent = (payload['messages'] as List).last['content'] as List;
      expect(
        userContent.where((part) => part['type'] == 'image_url'),
        isNotEmpty,
      );
      expect(generated.product.productName, contains('Nail Stickers'));
      expect(generated.product.mediaImageUrls, isEmpty);
      expect(generated.product.detailImageUrls, isEmpty);
      expect(generated.json['carousel_images'], isEmpty);
      expect(generated.json['detail_images'], isEmpty);
      expect(generated.warnings.join('\n'), contains('DeepSeek 文字模式'));
    },
  );

  test(
    'DeepSeek text-only mode stays below the gateway prompt limit',
    () async {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply({
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {
                  'content': jsonEncode({'listing': _nailListing()}),
                },
              },
            ],
          });
        }),
      );
      addTearDown(gateway.close);

      final longHtml = [
        for (var index = 0; index < 9000; index++)
          '<div class="gallery-node-$index">Nail sticker style $index</div>',
        _source.replaceAll(_imageUrl, ''),
      ].join();
      final categories = [
        for (var index = 0; index < 1200; index++)
          MerchantCategory(
            id: 'category-$index',
            path:
                'Beauty > Nail Art > Nail Stickers > '
                'Detailed Category Segment $index',
          ),
      ];
      final brands = [
        for (var index = 0; index < 800; index++)
          MerchantBrand(id: 'brand-$index', name: 'Supplier Brand $index'),
      ];

      await ProductGenerationService(gateway: gateway).generate(
        session: authenticatedTestStore,
        model: 'deepseek-flash',
        userPrompt: 'Generate the listing from text only.',
        sourceDescription: longHtml,
        uploads: const [],
        categories: categories,
        brands: brands,
        textOnly: true,
      );

      final payload = captured['payload'] as Map;
      final messages = payload['messages'] as List;
      final totalCharacters = messages.fold<int>(0, (total, rawMessage) {
        final content = (rawMessage as Map)['content'];
        if (content is String) return total + content.length;
        return total +
            (content as List)
                .whereType<Map>()
                .map((part) => (part['text'] as String?)?.length ?? 0)
                .fold<int>(0, (sum, length) => sum + length);
      });
      expect(totalCharacters, lessThanOrEqualTo(200000));
      final userContent = (messages.last as Map)['content'] as String;
      final input = jsonDecode(userContent) as Map<String, dynamic>;
      expect((input['source_material'] as String).length, lessThan(50000));
      expect(
        (input['category_catalog'] as List).length,
        lessThan(categories.length),
      );
      expect((input['brand_catalog'] as List).length, lessThan(brands.length));
    },
  );

  for (final testCase in [
    (
      'invalid JSON',
      {
        'choices': [
          {
            'message': {'content': 'OK'},
          },
        ],
      },
    ),
    (
      'missing product',
      {
        'choices': [
          {
            'message': {'content': '{}'},
          },
        ],
      },
    ),
    (
      'truncated completion',
      {
        'choices': [
          {
            'finish_reason': 'length',
            'message': {'content': '{}'},
          },
        ],
      },
    ),
    (
      'refusal',
      {
        'choices': [
          {
            'message': {'refusal': 'Cannot process', 'content': null},
          },
        ],
      },
    ),
    ('empty completion', {'choices': <Object>[]}),
  ]) {
    test('${testCase.$1} surfaces an error without a demo fallback', () async {
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((_) async => _reply(testCase.$2)),
      );
      addTearDown(gateway.close);
      await expectLater(
        ProductGenerationService(gateway: gateway).generate(
          session: authenticatedTestStore,
          model: 'glm-5.3-flash',
          userPrompt: '',
          sourceDescription: _source,
          uploads: const [],
          categories: _categories,
          brands: _brands,
        ),
        throwsA(isA<AiGatewayException>()),
      );
    });
  }

  for (final source in [
    'Christmas nail stickers, CNY 0.95.',
    'Product page: https://example.com/products/nail-stickers',
    '<img src="undefined"><p>Christmas nail stickers</p>',
  ]) {
    test('rejects material without an image before AI: $source', () async {
      var calls = 0;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((_) async {
          calls++;
          return _reply({});
        }),
      );
      addTearDown(gateway.close);
      await expectLater(
        ProductGenerationService(gateway: gateway).generate(
          session: authenticatedTestStore,
          model: 'glm-5.3-flash',
          userPrompt: '',
          sourceDescription: source,
          uploads: const [],
          categories: _categories,
          brands: _brands,
        ),
        throwsA(
          isA<AiGatewayException>().having(
            (error) => error.message,
            'message',
            '请至少上传一张图片或提供一个图片链接后再开始生成',
          ),
        ),
      );
      expect(calls, 0);
    });
  }

  test(
    'unsupported XLSX returns an actionable error before calling AI',
    () async {
      var calls = 0;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((_) async {
          calls++;
          return _reply({});
        }),
      );
      addTearDown(gateway.close);
      await expectLater(
        ProductGenerationService(gateway: gateway).generate(
          session: authenticatedTestStore,
          model: 'glm-5.3-flash',
          userPrompt: '',
          sourceDescription: '',
          uploads: const [
            PickedUpload(
              name: 'styles.xlsx',
              size: 100,
              kind: UploadKind.table,
            ),
          ],
          categories: _categories,
          brands: _brands,
        ),
        throwsA(
          isA<AiGatewayException>().having(
            (e) => e.message,
            'message',
            contains('CSV'),
          ),
        ),
      );
      expect(calls, 0);
    },
  );
}

String _instructions(Map<String, dynamic> body) {
  final payload = body['payload'] as Map;
  final messages = payload['messages'];
  return payload['instructions'] is String
      ? payload['instructions'] as String
      : messages is List
      ? messages
            .whereType<Map>()
            .where((message) => message['role'] == 'system')
            .map((message) => message['content'])
            .join('\n')
      : '';
}

Map<String, dynamic> _chatInput(Map<String, dynamic> body) {
  final messages = (body['payload'] as Map)['messages'] as List;
  final content = (messages.last as Map)['content'];
  final text = content is String
      ? content
      : (content as List).whereType<Map>().firstWhere(
              (part) => part['type'] == 'text',
            )['text']
            as String;
  return jsonDecode(text) as Map<String, dynamic>;
}

http.Response _reply(Map<String, dynamic> result) => http.Response(
  jsonEncode({'result': result}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
