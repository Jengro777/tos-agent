import 'dart:async';
import 'dart:convert';

import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/pages/product_publisher_page/product_publisher_page.dart';
import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/merchant/merchant_api_service.dart';
import 'package:ai_product_publisher/services/media/product_material_validation.dart';
import 'package:ai_product_publisher/theme/app_theme.dart';
import 'package:ai_product_publisher/widgets/ai_workspace_panel.dart';
import 'package:ai_product_publisher/widgets/product_info_tab.dart';
import 'package:ai_product_publisher/widgets/prompt_editor_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

const _styles = ['TH-1678', 'TH-1679', 'TH-1624', 'TH-1625', 'TH-1626'];
const _nailCategory = 'Beauty > Nail Art > Nail Stickers';
const _imageUrl = 'https://cdn.example.com/nail-stickers.jpg';
const _source = '''<h1>正祥圣诞节雪花白色烫银美甲贴纸</h1>
<div class="price-info">¥0.95</div>
<div>规格类型：TH-1678,TH-1679,TH-1624,TH-1625,TH-1626</div>
<div>规格：85*100mm裸片；材质：油墨、胶水</div>
<div>TH-1678 库存29871个</div>
<img src="$_imageUrl">''';

void main() {
  testWidgets('new publisher form starts without a demo product', (
    tester,
  ) async {
    _setView(tester);
    final gateway = _gateway((_) async => _modelReply(_nailListing()));
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway));
    await tester.pumpAndSettle();

    final product = _snapshot(tester);
    expect(product.productName, isEmpty);
    expect(product.title, isEmpty);
    expect(product.brandName, '无');
    expect(product.skus, isEmpty);
    expect(product.mediaImageUrls, isEmpty);
    expect(product.detailImageUrls, isEmpty);
    expect(find.textContaining('SoundMax'), findsNothing);
    expect(find.textContaining('Bluetooth Earbuds'), findsNothing);
    expect(find.textContaining('输入：'), findsNothing);
    expect(find.byKey(const Key('material-character-count')), findsOneWidget);
  });

  testWidgets('does not show model input modality copy', (tester) async {
    _setView(tester);
    final gateway = _gateway((_) async => _modelReply(_nailListing()));
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('publisher-model-input-summary')),
      findsNothing,
    );
    expect(find.textContaining('输入：'), findsNothing);
  });

  testWidgets('blocks over-limit material characters before requesting AI', (
    tester,
  ) async {
    _setView(tester);
    var generationCalls = 0;
    final gateway = _gateway((request) async {
      generationCalls++;
      return _deepSeekModelReply(_nailListing());
    });
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway, model: 'deepseek-v4-pro'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      'a' * 180001,
    );
    await tester.pump();
    expect(find.textContaining('/ 180,000 字符'), findsOneWidget);

    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();

    expect(generationCalls, 0);
    expect(find.byKey(const Key('deepseek-text-only-dialog')), findsNothing);
    expect(
      find.textContaining('超过 deepseek-v4-pro 的输入上限 180,000 字符'),
      findsOneWidget,
    );
  });

  testWidgets('confirms DeepSeek text-only product generation', (tester) async {
    _setView(tester);
    Map<String, dynamic>? generationRequest;
    final gateway = _gateway((request) async {
      generationRequest = jsonDecode(request.body) as Map<String, dynamic>;
      return _deepSeekModelReply(_nailListing());
    });
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway, model: 'deepseek-v4-pro'));
    await tester.pumpAndSettle();

    expect(find.text('deepseek-v4-pro'), findsOneWidget);
    expect(find.textContaining('输入：'), findsNothing);

    await _startGeneration(tester);
    await tester.pumpAndSettle();

    expect(generationRequest, isNull);
    expect(find.byKey(const Key('deepseek-text-only-dialog')), findsOneWidget);
    expect(find.text('使用 DeepSeek 仅生成文案？'), findsOneWidget);
    expect(find.textContaining('不会生成图片'), findsOneWidget);
    expect(find.byKey(const Key('publisher-message')), findsNothing);
    await tester.tap(find.byKey(const Key('deepseek-text-only-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('deepseek-text-only-dialog')), findsNothing);
    expect(generationRequest, isNull);

    await _startGeneration(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deepseek-text-only-confirm')));
    await tester.pumpAndSettle();

    expect(generationRequest, isNotNull);
    final payload = generationRequest!['payload'] as Map;
    expect(payload['messages'], isA<List>());
    expect(payload.containsKey('input'), isFalse);
    expect(
      (payload['messages'] as List).first['content'],
      contains('DeepSeek 纯文本模式'),
    );
    expect(_snapshot(tester).productName, contains('Nail Stickers'));
    expect(_snapshot(tester).mediaImageUrls, isEmpty);
    expect(_snapshot(tester).detailImageUrls, isEmpty);
    expect(find.text('AI 分析已完成'), findsOneWidget);
  });

  for (final source in [
    '',
    '商品说明：圣诞雪花美甲贴纸，0.95元，五款规格。',
    'https://shop.example.com/products/123',
  ]) {
    testWidgets('blocks generation without an image or image link: $source', (
      tester,
    ) async {
      _setView(tester);
      var calls = 0;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path.endsWith('/api/ai/models')) {
            return testModelCatalogResponse();
          }
          calls++;
          return _modelReply(_nailListing());
        }),
      );
      addTearDown(gateway.close);
      await tester.pumpWidget(_host(gateway, model: 'glm-5.3-flash'));
      await tester.pumpAndSettle();
      await tester.enterText(
        _field('product-name-input'),
        'Saved nail product',
      );
      await tester.enterText(
        find.byKey(const Key('material-product-info-input')),
        source,
      );
      await tester.pump();
      await tester.tap(find.text('开始生成'));
      await tester.pumpAndSettle();

      expect(find.text(productImageRequiredMessage), findsOneWidget);
      expect(
        find.byKey(const Key('model-capability-confirm-dialog')),
        findsNothing,
      );
      expect(calls, 0);
      expect(_snapshot(tester).productName, 'Saved nail product');
      expect(find.text('AI 分析已完成'), findsNothing);
    });
  }

  testWidgets('one bare image link permits generation', (tester) async {
    _setView(tester);
    var calls = 0;
    final gateway = _gateway((request) async {
      calls++;
      return _modelReply(_nailListing());
    });
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      _imageUrl,
    );
    await tester.pump();
    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.text(productImageRequiredMessage), findsNothing);
    expect(find.text('AI 分析已完成'), findsOneWidget);
    expect(_snapshot(tester).mediaImageUrls, [_imageUrl]);
  });

  testWidgets('sends saved prompts and HTML and fills five real nail styles', (
    tester,
  ) async {
    _setView(tester);
    final requests = <Map<String, dynamic>>[];
    final gateway = _gateway((request) async {
      requests.add(jsonDecode(request.body) as Map<String, dynamic>);
      return _modelReply(_nailListing());
    });
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('material-prompt-button')));
    await tester.pumpAndSettle();
    const userPrompt = 'Keep every supplied TH style and its original price.';
    await tester.enterText(
      find.descendant(
        of: find.byType(PromptEditorDialog),
        matching: find.byType(TextField),
      ),
      userPrompt,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await _startGeneration(tester);
    await tester.pumpAndSettle();

    expect(requests, hasLength(1));
    final request = requests.single;
    expect(request['provider'], 'openai');
    expect(request['model'], 'gpt-5.1');
    final payload = request['payload'] as Map;
    expect(
      payload['instructions'],
      contains('Custom saved product system prompt'),
    );
    final requestInput = payload['input'] as List;
    final content = requestInput.single['content'] as List;
    final input = jsonDecode(content.first['text'] as String) as Map;
    expect(input['user_instructions'], userPrompt);
    expect(input['source_material'], _source);
    expect(input['available_categories'], contains(_nailCategory));
    expect(input['available_brands'], contains('正祥'));
    expect(
      content
          .where((part) => part['type'] == 'input_image')
          .single['image_url'],
      _imageUrl,
    );

    final product = _snapshot(tester);
    expect(product.productName, 'Christmas Snowflake Nail Stickers');
    expect(product.title, 'Silver Foil Christmas Snowflake Nail Art Stickers');
    expect(product.categoryPath, _nailCategory);
    expect(product.brandName, '正祥');
    expect(product.skus.map((sku) => sku.code), _styles);
    expect(product.skus.map((sku) => sku.price), everyElement(0.95));
    expect(product.skus.first.stock, 29871);
    expect(product.skus.first.combination, contains('TH-1678'));
    expect(product.attributes['material'], 'Ink and adhesive');
    expect(product.bullets, contains('Silver foil finish'));
    expect(product.mediaImageUrls, [_imageUrl]);
    expect(find.text('AI 分析已完成'), findsOneWidget);
    expect(find.textContaining('SoundMax'), findsNothing);
    final workspace = tester.widget<AiWorkspacePanel>(
      find.byType(AiWorkspacePanel),
    );
    final summary = jsonDecode(workspace.analysisResultJson!) as Map;
    expect(summary['product_name'], product.productName);
    expect(summary['variants'], hasLength(5));
    expect(summary['brand'], 'Zhengxiang');
    expect(summary['brand_id'], 'nail-brand');
    expect(summary['category_id'], 'nails');
    expect(jsonEncode(summary), isNot(matches(RegExp(r'[\u4e00-\u9fff]'))));
  });

  testWidgets('leaves unmatched categories and brands unselected', (
    tester,
  ) async {
    _setView(tester);
    final listing = _nailListing()
      ..['category'] = 'Unavailable nail category'
      ..['category_id'] = ''
      ..['brand'] = 'Unavailable brand'
      ..['brand_id'] = '';
    final gateway = _gateway((_) async => _modelReply(listing));
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway));
    await tester.pumpAndSettle();
    await _startGeneration(tester);
    await tester.pumpAndSettle();

    final product = _snapshot(tester);
    expect(product.productName, contains('Nail Stickers'));
    expect(product.categoryPath, isEmpty);
    expect(product.brandName, '无');
    expect(product.skus, hasLength(5));
  });

  testWidgets('design variant aliases fill visible SKU specification rows', (
    tester,
  ) async {
    _setView(tester);
    final listing = _nailListing();
    listing['variant_type'] = 'design_only';
    listing['variants'] = [
      for (var index = 0; index < _styles.length; index++)
        {
          'sku_code': _styles[index],
          'design_name': 'Snowflake design ${index + 1}',
          'size': '85*100mm',
          'price': 0.95,
          'stock': index == 0 ? 29871 : null,
        },
    ];
    final gateway = _gateway((_) async => _modelReply(listing));
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway));
    await tester.pumpAndSettle();

    await _startGeneration(tester);
    await tester.pumpAndSettle();

    final product = _snapshot(tester);
    expect(product.skus.map((sku) => sku.code), _styles);
    expect(
      product.skus.map((sku) => sku.combination),
      everyElement(contains('Snowflake design')),
    );
    expect(product.skus.map((sku) => sku.price), everyElement(0.95));
    expect(find.text('Snowflake design 1'), findsOneWidget);
  });

  testWidgets('refreshes platform categories before every generation', (
    tester,
  ) async {
    _setView(tester);
    var categoryRequests = 0;
    final gateway = _gateway((_) async => _modelReply(_nailListing()));
    addTearDown(gateway.close);
    await tester.pumpWidget(
      _host(gateway, onCategoryRequest: () => categoryRequests++),
    );
    await tester.pumpAndSettle();
    expect(categoryRequests, 1);

    await _startGeneration(tester);
    await tester.pumpAndSettle();
    expect(categoryRequests, 2);

    await tester.tap(find.text('重新分析'));
    await tester.pumpAndSettle();
    expect(categoryRequests, 3);
  });

  testWidgets(
    'gateway failure preserves existing fields and cannot report success',
    (tester) async {
      _setView(tester);
      var calls = 0;
      final gateway = _gateway((_) async {
        calls++;
        return _jsonResponse({'error': 'Upstream unavailable'}, status: 503);
      });
      addTearDown(gateway.close);
      await tester.pumpWidget(_host(gateway));
      await tester.pumpAndSettle();
      await tester.enterText(
        _field('product-name-input'),
        'Saved nail product',
      );
      await tester.enterText(
        _field('product-title-input'),
        'My saved nail title',
      );
      await _startGeneration(tester);
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(_snapshot(tester).productName, 'Saved nail product');
      expect(_snapshot(tester).title, 'My saved nail title');
      expect(_snapshot(tester).skus, isEmpty);
      expect(
        find.byKey(const Key('product-generation-error-dialog')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('publisher-message')), findsNothing);
      expect(find.text('商品生成失败'), findsOneWidget);
      expect(find.textContaining('Upstream unavailable'), findsOneWidget);
      expect(find.text('AI 分析已完成'), findsNothing);
      expect(
        tester
            .widget<AiWorkspacePanel>(find.byType(AiWorkspacePanel))
            .isAnalysisComplete,
        isFalse,
      );
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('product-generation-error-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('product-generation-error-close')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('product-generation-error-dialog')),
        findsNothing,
      );
    },
  );

  testWidgets('discarded store response cannot populate the next store form', (
    tester,
  ) async {
    _setView(tester);
    final pending = Completer<http.Response>();
    var calls = 0;
    final gateway = _gateway((_) {
      calls++;
      return pending.future;
    });
    addTearDown(gateway.close);
    await tester.pumpWidget(_host(gateway));
    await tester.pumpAndSettle();
    await _startGeneration(tester);
    await tester.pump();
    expect(calls, 1);
    expect(
      tester
          .widget<AiWorkspacePanel>(find.byType(AiWorkspacePanel))
          .isAnalyzing,
      isTrue,
    );

    final secondStore = SellerSession(
      username: 'second-store',
      site: 'ghana',
      environment: SellerEnvironment.test,
      token: authenticatedTestStore.token,
    );
    await tester.pumpWidget(_host(gateway, store: secondStore));
    await tester.pumpAndSettle();
    expect(find.text('AI 生成中'), findsNothing);
    pending.complete(_modelReply(_nailListing()));
    await tester.pumpAndSettle();

    expect(_snapshot(tester).productName, isEmpty);
    expect(_snapshot(tester).skus, isEmpty);
    expect(find.text('AI 分析已完成'), findsNothing);
    expect(
      tester
          .widget<AiWorkspacePanel>(find.byType(AiWorkspacePanel))
          .analysisResultJson,
      isNull,
    );
  });

  testWidgets(
    'changed materials reject the pending result and preserve user fields',
    (tester) async {
      _setView(tester);
      final pending = Completer<http.Response>();
      var calls = 0;
      final gateway = _gateway((_) {
        calls++;
        return pending.future;
      });
      addTearDown(gateway.close);
      await tester.pumpWidget(_host(gateway));
      await tester.pumpAndSettle();
      await tester.enterText(
        _field('product-name-input'),
        'Saved nail product',
      );
      await _startGeneration(tester);
      await tester.pump();
      expect(calls, 1);

      await tester.tap(find.byKey(const Key('material-reset')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('material-product-info-input')),
        '新的商品素材：圣诞美甲贴纸补充说明',
      );
      await tester.pump();
      pending.complete(_modelReply(_nailListing()));
      await tester.pumpAndSettle();

      expect(_snapshot(tester).productName, 'Saved nail product');
      expect(_snapshot(tester).skus, isEmpty);
      expect(find.textContaining('生成期间产品素材已变更'), findsOneWidget);
      expect(find.text('AI 分析已完成'), findsNothing);
      final workspace = tester.widget<AiWorkspacePanel>(
        find.byType(AiWorkspacePanel),
      );
      expect(workspace.isAnalyzing, isFalse);
      expect(workspace.analysisResultJson, isNull);
    },
  );
}

void _setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host(
  AiGatewayService gateway, {
  SellerSession store = authenticatedTestStore,
  String model = 'gpt-5.1',
  VoidCallback? onCategoryRequest,
}) => MaterialApp(
  theme: AppTheme.light,
  home: ProductPublisherPage(
    defaultModel: model,
    activeStore: store,
    aiGatewayService: gateway,
    publishProductSystemPrompt: 'Custom saved product system prompt',
    merchantApiFactory: (session) => MerchantApiService(
      session: session,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/product/category/list/tree')) {
          onCategoryRequest?.call();
          return _jsonResponse({
            'code': 0,
            'data': [
              {'id': 'unrelated', 'cnName': 'Electronics > Headphones'},
              {'id': 'nails', 'cnName': _nailCategory},
            ],
          });
        }
        if (request.url.path.endsWith('/product/brand/seller/list/can/use')) {
          return _jsonResponse({
            'code': 0,
            'data': [
              {'id': 'unrelated-brand', 'brandName': 'SoundMax'},
              {'id': 'nail-brand', 'brandName': '正祥'},
            ],
          });
        }
        return _jsonResponse({'code': 0, 'data': <Object>[]});
      }),
    ),
  ),
);

AiGatewayService _gateway(
  Future<http.Response> Function(http.Request) handler,
) => AiGatewayService(
  endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
  client: MockClient((request) async {
    if (request.method == 'GET' &&
        request.url.path.endsWith('/api/ai/models')) {
      return testModelCatalogResponse();
    }
    final auditReply = testAiAuditReply(request);
    if (auditReply != null) return auditReply;
    return handler(request);
  }),
);

Future<void> _startGeneration(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('material-product-info-input')),
    _source,
  );
  await tester.pump();
  await tester.tap(find.text('开始生成'));
}

Finder _field(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

ProductFormSnapshot _snapshot(WidgetTester tester) => tester
    .state<ProductInfoTabState>(find.byType(ProductInfoTab))
    .toPublishSnapshot();

http.Response _modelReply(Map<String, dynamic> listing) => _jsonResponse({
  'provider': 'openai',
  'model': 'gpt-5.1',
  'result': {
    'status': 'completed',
    'output': [
      {
        'type': 'message',
        'content': [
          {
            'type': 'output_text',
            'text': jsonEncode({'listing': listing}),
          },
        ],
      },
    ],
  },
});

http.Response _deepSeekModelReply(Map<String, dynamic> listing) =>
    _jsonResponse({
      'provider': 'deepseek',
      'model': 'deepseek-v4-pro',
      'result': {
        'choices': [
          {
            'finish_reason': 'stop',
            'message': {
              'content': jsonEncode({'listing': listing}),
            },
          },
        ],
      },
    });

http.Response _jsonResponse(Map<String, dynamic> body, {int status = 200}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _nailListing() => {
  'product_type': 'multi',
  'product_name': 'Christmas Snowflake Nail Stickers',
  'parent_sku': '',
  'brand': 'Zhengxiang',
  'brand_id': 'nail-brand',
  'category': _nailCategory,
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
      'Five original styles',
      'DIY nail art',
    ],
    'full_description': 'Christmas nail decals in five styles.',
  },
  'carousel_images': [
    {
      'order': 1,
      'url': _imageUrl,
      'alt_text': 'Christmas nail stickers',
      'focus_keyword': 'nail stickers',
    },
  ],
  'detail_images': <Object>[],
  'meta_info': {
    'tags': ['nail stickers', 'Christmas', 'snowflake'],
  },
};
