import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/app_version.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/pages/model_page/model_page.dart';
import 'package:ai_product_publisher/pages/product_publisher_page/product_publisher_page.dart';
import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/merchant/merchant_api_service.dart';
import 'package:ai_product_publisher/services/merchant/seller_auth_service.dart';
import 'package:ai_product_publisher/theme/app_theme.dart';
import 'package:ai_product_publisher/widgets/ai_chat_panel.dart';
import 'package:ai_product_publisher/widgets/ai_workspace_panel.dart';
import 'package:ai_product_publisher/widgets/material_panel.dart';
import 'package:ai_product_publisher/widgets/ui_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

void main() {
  test('interactive button themes use click cursors', () {
    final theme = AppTheme.light;
    final buttonStyles = [
      theme.textButtonTheme.style,
      theme.elevatedButtonTheme.style,
      theme.outlinedButtonTheme.style,
      theme.filledButtonTheme.style,
      theme.iconButtonTheme.style,
    ];

    for (final style in buttonStyles) {
      expect(style?.mouseCursor?.resolve(const {}), SystemMouseCursors.click);
      expect(
        style?.mouseCursor?.resolve(const {WidgetState.disabled}),
        SystemMouseCursors.basic,
      );
    }
  });

  testWidgets('renders the publisher workspace and switches tabs', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;

    try {
      await tester.pumpWidget(testPublisherApp());
      await tester.pumpAndSettle();

      expect(find.text('发布商品'), findsWidgets);
      expect(find.text('模型'), findsNothing);
      expect(find.text('AI 智能商品生成'), findsOneWidget);
      expect(find.text('默认模型'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('publisher-default-model-select')),
          matching: find.text('gpt-5.1'),
        ),
        findsOneWidget,
      );
      final modelSelectorRect = tester.getRect(
        find.byKey(const Key('publisher-default-model-select')),
      );
      expect(modelSelectorRect.left, lessThan(800));
      expect(
        modelSelectorRect.left,
        greaterThan(tester.getRect(find.text('AI 智能商品生成')).left),
      );
      expect(find.text('产品素材'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(MaterialPanel),
          matching: find.text('开始生成'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AiWorkspacePanel),
          matching: find.text('Prompt'),
        ),
        findsNothing,
      );
      expect(find.text('AI智能 生成产品信息'), findsOneWidget);
      expect(find.text('请上传素材后点击"开始生成"'), findsOneWidget);
      expect(find.textContaining('必填'), findsWidgets);
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('publisher-save-draft')))
            .onPressed,
        isNull,
      );
      expect(
        find.descendant(
          of: find.byType(AiWorkspacePanel),
          matching: find.byKey(const Key('publisher-save-draft')),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byKey(const Key('publisher-save-draft'))).left,
        greaterThan(
          tester.getRect(find.byKey(const Key('generated-info-clear'))).right,
        ),
      );
      expect(find.byType(Scrollbar), findsOneWidget);
      expect(
        tester.getRect(find.byType(Scrollbar)).right,
        closeTo(tester.view.physicalSize.width, 0.5),
      );

      await tester.tap(find.byKey(const Key('publisher-default-model-select')));
      await tester.pumpAndSettle();
      final triggerRect = tester.getRect(
        find.byKey(const Key('publisher-default-model-select')),
      );
      final popoverRect = tester.getRect(
        find.byKey(const Key('publisher-model-popover')),
      );
      expect(popoverRect.top, closeTo(triggerRect.bottom + 8, 0.5));
      expect(popoverRect.right, closeTo(triggerRect.right, 0.5));
      expect(find.text('OPENAI_API_KEY · 系统默认'), findsWidgets);
      expect(find.text('gpt-5.1 · OpenAI'), findsOneWidget);
      expect(find.text('gpt-5-mini · OpenAI'), findsOneWidget);
      expect(find.text('gpt-4o-2024-11-20 · OpenAI'), findsNothing);
      await tester.tap(find.byKey(const Key('publisher-model-show-all')));
      await tester.pumpAndSettle();
      expect(find.text('gpt-4o-2024-11-20 · OpenAI'), findsOneWidget);
      await tester.tap(find.text('gpt-5-mini · OpenAI'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.descendant(
          of: find.byKey(const Key('publisher-default-model-select')),
          matching: find.text('gpt-5-mini'),
        ),
        findsWidgets,
      );
      final modelMessage = find.byKey(const Key('publisher-message'));
      expect(modelMessage, findsOneWidget);
      expect(find.textContaining('默认模型已切换为 gpt-5-mini'), findsOneWidget);
      expect(tester.getRect(modelMessage).top, lessThan(200));
      await tester.tap(find.byKey(const Key('publisher-message-close')));
      await tester.pumpAndSettle();
      expect(modelMessage, findsNothing);

      await tester.tap(find.byKey(const Key('editor-tab-other')));
      await tester.pumpAndSettle();

      expect(find.text('单位设置'), findsWidgets);
      expect(find.text('跨境运输'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('enables draft saving as soon as product content exists', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();
    await _enterProductMaterial(tester);
    await tester.pump();

    expect(
      tester
          .widget<AppButton>(find.byKey(const Key('publisher-save-draft')))
          .onPressed,
      isNotNull,
    );
    expect(find.byKey(const Key('publisher-publish')), findsNothing);
    expect(find.text('确认发布商品'), findsNothing);
  });

  testWidgets('places the multi-product list in the desktop left rail', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    final rail = find.byKey(const Key('publisher-product-rail'));
    final materialPanel = find.byType(MaterialPanel);
    expect(rail, findsOneWidget);
    expect(
      tester.getRect(rail).right,
      lessThan(tester.getRect(materialPanel).left),
    );
    expect(
      find.descendant(of: rail, matching: find.text('商品 A')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('publisher-product-add')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: rail, matching: find.text('商品 B')),
      findsOneWidget,
    );
    expect(find.descendant(of: rail, matching: find.text('2')), findsOneWidget);

    await tester.tap(find.byKey(const Key('publisher-product-remove-0')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('remove-product-dialog')), findsOneWidget);
    expect(find.text('确认移除 商品 A？'), findsOneWidget);
    expect(
      find.descendant(of: rail, matching: find.text('商品 A')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('remove-product-cancel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('remove-product-dialog')), findsNothing);
    expect(
      find.descendant(of: rail, matching: find.text('商品 A')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('publisher-product-remove-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('remove-product-confirm')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: rail, matching: find.text('商品 A')),
      findsNothing,
    );
    expect(
      find.descendant(of: rail, matching: find.text('商品 B')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const Key('publisher-product-remove-0')),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('publisher-product-add')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: rail, matching: find.text('商品 C')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('publisher-product-remove-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('remove-product-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-product-confirm')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: rail, matching: find.text('商品 C')),
      findsNothing,
    );
    expect(
      tester
          .state<MaterialPanelState>(find.byType(MaterialPanel))
          .activeProductLabel,
      '商品 B',
    );
  });

  testWidgets('shows AI generation status on each product in the left rail', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    final rail = find.byKey(const Key('publisher-product-rail'));
    expect(
      find.descendant(of: rail, matching: find.text('待生成')),
      findsOneWidget,
    );

    final materialPanel = tester.state<MaterialPanelState>(
      find.byType(MaterialPanel),
    );
    materialPanel.updateProductGenerationStatus(
      '商品 A',
      MaterialProductGenerationStatus.generating,
    );
    await tester.pump();

    expect(
      find.descendant(of: rail, matching: find.text('AI 生成中')),
      findsOneWidget,
    );

    materialPanel.updateProductGenerationStatus(
      '商品 A',
      MaterialProductGenerationStatus.idle,
    );
    await tester.pump();

    await _enterProductMaterial(tester);
    await tester.tap(find.text('开始生成'));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: rail, matching: find.text('已生成')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('publisher-product-add')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: rail, matching: find.text('已生成')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: rail, matching: find.text('待生成')),
      findsOneWidget,
    );
  });

  testWidgets('refreshes the default model picker without closing it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var modelRequests = 0;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/ai/models')) {
          modelRequests++;
          final model = modelRequests == 1
              ? 'gpt-before-sync'
              : 'gpt-after-sync';
          return http.Response(
            jsonEncode({
              'providers': {
                'openai': {
                  'provider': 'openai',
                  'available': true,
                  'source': 'OpenAI',
                  'recommendedModels': [model],
                  'models': [
                    {
                      'id': model,
                      'displayName': model,
                      'ownedBy': 'openai',
                      'inputModalities': ['text', 'image'],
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
        return http.Response(
          jsonEncode({'balances': <String, Object>{}}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(gateway.close);
    await tester.pumpWidget(testPublisherApp(aiGatewayService: gateway));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('publisher-default-model-select')));
    await tester.pumpAndSettle();
    expect(find.text('gpt-before-sync · OpenAI'), findsOneWidget);
    expect(find.byKey(const Key('publisher-model-refresh')), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('publisher-model-refresh'))).left,
      lessThan(
        tester.getRect(find.byKey(const Key('publisher-model-show-all'))).left,
      ),
    );
    expect(
      tester.getRect(find.byKey(const Key('publisher-model-refresh'))).left,
      lessThan(
        tester
            .getRect(find.byKey(const Key('publisher-model-picker-close')))
            .left,
      ),
    );

    await tester.tap(find.byKey(const Key('publisher-model-refresh')));
    await tester.pumpAndSettle();

    expect(modelRequests, 2);
    expect(find.byKey(const Key('publisher-model-popover')), findsOneWidget);
    expect(find.text('gpt-after-sync · OpenAI'), findsOneWidget);
    expect(find.text('gpt-before-sync · OpenAI'), findsNothing);
  });

  testWidgets('retries model loading from the failed state', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var modelRequests = 0;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/ai/models')) {
          modelRequests++;
          if (modelRequests == 1) {
            return http.Response(
              jsonEncode({'error': 'temporary model catalog failure'}),
              503,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return testModelCatalogResponse();
        }
        return http.Response('{}', 404);
      }),
    );
    addTearDown(gateway.close);

    await tester.pumpWidget(testPublisherApp(aiGatewayService: gateway));
    await tester.pumpAndSettle();

    expect(find.text('模型加载失败，点击重试'), findsOneWidget);
    expect(find.byKey(const Key('publisher-model-retry')), findsOneWidget);

    await tester.tap(find.byKey(const Key('publisher-model-retry')));
    await tester.pumpAndSettle();

    expect(modelRequests, 2);
    expect(
      find.byKey(const Key('publisher-default-model-select')),
      findsOneWidget,
    );
    expect(find.text('模型加载失败，点击重试'), findsNothing);
  });

  testWidgets(
    'keeps the current OpenAI default when model discovery omits its provider',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final changedModels = <String>[];
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/api/ai/models')) {
            return http.Response(
              jsonEncode({
                'providers': {
                  'deepseek': {
                    'provider': 'deepseek',
                    'available': true,
                    'source': 'DeepSeek',
                    'models': [
                      {
                        'id': 'deepseek-flash',
                        'displayName': 'DeepSeek Flash',
                        'ownedBy': 'deepseek',
                        'inputModalities': ['text'],
                        'outputModalities': ['text'],
                      },
                    ],
                  },
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(gateway.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ProductPublisherPage(
            activeStore: authenticatedTestStore,
            aiGatewayService: gateway,
            defaultModel: 'gpt-6.1-sol',
            onDefaultModelChanged: changedModels.add,
            merchantApiFactory: (session) => MerchantApiService(
              session: session,
              client: MockClient(
                (request) async =>
                    _jsonHttpResponse({'code': 0, 'data': <Object>[]}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('publisher-default-model-select')),
          matching: find.text('gpt-6.1-sol'),
        ),
        findsOneWidget,
      );
      expect(changedModels, isEmpty);

      await tester.tap(find.byKey(const Key('publisher-default-model-select')));
      await tester.pumpAndSettle();
      expect(find.text('gpt-6.1-sol · OpenAI'), findsOneWidget);
      expect(find.textContaining('输入：'), findsNothing);
      expect(
        find.byKey(const Key('publisher-model-provider-tab-0')),
        findsOneWidget,
      );
      expect(find.text('deepseek-flash · 深度求索'), findsNothing);
      await tester.tap(find.byKey(const Key('publisher-model-provider-tab-1')));
      await tester.pumpAndSettle();
      expect(find.text('deepseek-flash · 深度求索'), findsOneWidget);
    },
  );

  testWidgets('moves an omitted legacy model to its provider recommendation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final changedModels = <String>[];
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        if (request.url.path.endsWith('/api/ai/models')) {
          return http.Response(
            jsonEncode({
              'providers': {
                'openai': {
                  'provider': 'openai',
                  'available': true,
                  'source': 'OpenAI',
                  'recommendedModels': ['gpt-5.5'],
                  'models': [
                    {
                      'id': 'gpt-5.5',
                      'displayName': 'GPT-5.5',
                      'ownedBy': 'openai',
                      'inputModalities': ['text', 'image'],
                      'outputModalities': ['text'],
                    },
                  ],
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      }),
    );
    addTearDown(gateway.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProductPublisherPage(
          activeStore: authenticatedTestStore,
          aiGatewayService: gateway,
          defaultModel: 'gpt-4o-2024-08-06',
          onDefaultModelChanged: changedModels.add,
          merchantApiFactory: (session) => MerchantApiService(
            session: session,
            client: MockClient(
              (request) async =>
                  _jsonHttpResponse({'code': 0, 'data': <Object>[]}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('publisher-default-model-select')),
        matching: find.text('gpt-5.5'),
      ),
      findsOneWidget,
    );
    expect(changedModels, ['gpt-5.5']);

    await tester.tap(find.byKey(const Key('publisher-default-model-select')));
    await tester.pumpAndSettle();
    expect(find.text('gpt-4o-2024-08-06 · OpenAI'), findsNothing);
    expect(find.text('gpt-5.5 · OpenAI'), findsOneWidget);
  });

  testWidgets('shows required copy on product fields but not login', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AiProductPublisherApp());
    await tester.pumpAndSettle();

    expect(find.text('Tospino Agent'), findsOneWidget);
    expect(find.text('tospino智能工作台'), findsOneWidget);
    expect(find.text('Tospino AI'), findsNothing);
    expect(find.byKey(const Key('login-app-version-label')), findsOneWidget);
    expect(find.text('v${AppVersion.value}'), findsOneWidget);
    expect(find.byKey(const Key('global-login-qr-entry')), findsOneWidget);
    final loginCardRect = tester.getRect(
      find.byKey(const Key('global-login-card')),
    );
    final qrEntryRect = tester.getRect(
      find.byKey(const Key('global-login-qr-entry')),
    );
    final versionRect = tester.getRect(
      find.byKey(const Key('login-app-version-label')),
    );
    final downloadRect = tester.getRect(
      find.byKey(const Key('login-client-download')),
    );
    final environmentRect = tester.getRect(
      find.byKey(const Key('global-login-environment')),
    );
    final submitRect = tester.getRect(
      find.byKey(const Key('global-login-submit')),
    );
    expect(qrEntryRect.top, closeTo(loginCardRect.top, 0.5));
    expect(qrEntryRect.right, closeTo(loginCardRect.right, 0.5));
    expect(versionRect.left, lessThan(loginCardRect.left));
    expect(versionRect.top, lessThan(loginCardRect.bottom));
    expect(downloadRect.right, lessThan(loginCardRect.left));
    expect(environmentRect.top, greaterThan(submitRect.bottom));
    expect(_requiredFieldLabel('店铺账号'), findsNothing);
    expect(_requiredFieldLabel('密码'), findsNothing);
    expect(find.textContaining('必填'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    for (final label in [
      '选择分类',
      '产品名称(简短题)',
      'Title(销售标题)',
      '品牌',
      '规格名称1',
      '规格组合',
      '价格 (￥)',
      '图片',
    ]) {
      expect(
        _requiredFieldLabel(label),
        findsOneWidget,
        reason: '$label 应显示必填文案',
      );
    }

    await tester.ensureVisible(find.byKey(const Key('delivery-type-fbm')));
    await tester.tap(find.byKey(const Key('delivery-type-fbm')));
    await tester.pumpAndSettle();
    expect(_requiredFieldLabel('库存'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();

    for (final label in [
      '基准单位',
      '是否预售',
      '承诺发货时间',
      '库存计件',
      '订单商品最大数量',
      '运输类型',
      '运输方式',
      '运费模板',
    ]) {
      expect(
        _requiredFieldLabel(label),
        findsWidgets,
        reason: '$label 应显示必填文案',
      );
    }
  });

  testWidgets('gateway AI response fills the product fields', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('开始生成'));
    await tester.pump();
    expect(find.text('请至少上传一张图片或提供一个图片链接后再开始生成'), findsOneWidget);
    final warningMessage = find.byKey(const Key('publisher-message'));
    expect(warningMessage, findsOneWidget);
    expect(find.text('需要处理'), findsOneWidget);
    expect(tester.getRect(warningMessage).top, lessThan(200));
    expect(
      find.byKey(const Key('model-capability-confirm-dialog')),
      findsNothing,
    );

    await _enterProductMaterial(tester);
    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('model-capability-confirm-dialog')),
      findsNothing,
    );

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();

    expect(find.text('AI 分析已完成'), findsOneWidget);
    expect(find.text('确认发布商品'), findsNothing);
    expect(find.byKey(const Key('publisher-publish')), findsNothing);
    expect(
      tester
          .widget<AppButton>(find.byKey(const Key('publisher-save-draft')))
          .onPressed,
      isNotNull,
    );
    final salesUnit = tester.widget<AppSelect<String>>(
      find.byKey(const Key('product-sales-unit-select')),
    );
    expect(salesUnit.value, 'PCS');
    expect(salesUnit.items, hasLength(1));
    expect(salesUnit.items.single.value, 'PCS');
    expect(find.textContaining('SoundMax'), findsWidgets);

    await tester.ensureVisible(find.byKey(const Key('ai-media-image-1')));
    await tester.tap(find.byKey(const Key('ai-media-image-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-media-image-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('ai-current-target'))).data,
      '商品图片 · 已选择 2 张：'
      '第 1 张（soundmax-main.jpg）、第 2 张（soundmax-side.jpg）',
    );
  });

  testWidgets('saves a new product draft and reloads it in the draft box', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final savedBodies = <Map<String, dynamic>>[];
    final storedDrafts = <Map<String, dynamic>>[];
    final merchantClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/product/goods/seller/add')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        savedBodies.add(body);
        final draft = _merchantRecord(
          id: 'draft-new',
          title: body['goodTitle'] as String,
        );
        storedDrafts.add(draft);
        return _jsonHttpResponse({'code': 0, 'msg': '草稿保存成功'});
      }
      if (path.endsWith('/product/goods/seller/draft/query')) {
        return _merchantRecords(storedDrafts);
      }
      if (path.contains('/listGoodsAttributeByCategoryId')) {
        return _jsonHttpResponse({
          'code': 0,
          'data': [
            {
              'id': 'attr-material',
              'title': 'Material',
              'mode': 1,
              'isRequired': 1,
              'paramValue': 'ABS,Leather',
            },
          ],
        });
      }
      if (path.contains('/get/serviceConfig/')) {
        return _jsonHttpResponse({
          'code': 0,
          'data': {
            'configs': [
              {
                'id': 'service-return',
                'configTitle': '7天无理由退货',
                'isRequired': true,
              },
            ],
          },
        });
      }
      return _merchantCatalogResponse(request);
    });

    await tester.pumpWidget(
      testPublisherApp(
        merchantApiFactory: (session) =>
            MerchantApiService(session: session, client: merchantClient),
      ),
    );
    await tester.pumpAndSettle();

    await _enterProductMaterial(tester);
    await tester.tap(find.text('开始生成'));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('product-media-url-input')),
    );
    await tester.enterText(
      find.byKey(const Key('product-media-url-input')),
      'https://cdn.example.com/soundmax-main.jpg',
    );
    tester
        .widget<AppButton>(find.byKey(const Key('product-media-add-url')))
        .onPressed!();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('publisher-save-draft')));
    await tester.tap(find.byKey(const Key('publisher-save-draft')));
    await tester.pumpAndSettle();

    expect(savedBodies, hasLength(1));
    final savedBody = savedBodies.single;
    expect(savedBody['isDraft'], 1);
    expect(savedBody['categoryId'], 44);
    expect(savedBody['brandId'], 7);
    expect(savedBody['goodTitle'], contains('SoundMax Wireless Bluetooth'));
    expect(savedBody['shortTitle'], 'SoundMax Wireless Bluetooth He');
    expect((savedBody['skus'] as List), hasLength(2));
    expect(((savedBody['skus'] as List).first as Map)['price'], '299');
    expect(
      ((savedBody['attrs'] as List).single as Map)['attrValue'],
      'ABS + Protein Leather',
    );
    expect(savedBody['servicesSelected'] as List, contains('service-return'));
    expect(
      savedBody['mainPictureUrl'],
      'https://cdn.example.com/soundmax-main.jpg',
    );
    expect(find.text('草稿保存成功'), findsOneWidget);

    expect(find.text('全部草稿'), findsOneWidget);
    expect(find.text(savedBody['goodTitle'] as String), findsOneWidget);
  });

  testWidgets('loads a draft and submits it for review', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1800, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final reviewBodies = <Map<String, dynamic>>[];
    final auth = SellerAuthService(
      environment: SellerEnvironment.test,
      client: MockClient((_) async {
        return _jsonHttpResponse({
          'code': 0,
          'data': {
            'access_token': 'access',
            'refresh_token': 'refresh',
            'token_type': 'Bearer',
            'expires_in': 3600,
            'scope': 'seller_server',
          },
        });
      }),
    );
    final merchantClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/product/goods/seller/draft/query')) {
        return _merchantRecords([
          _merchantRecord(id: 'draft-1', title: 'SoundMax 无线降噪耳机'),
        ]);
      }
      if (path.endsWith('/product/goods/seller/get/examine/draft-1')) {
        return _jsonHttpResponse({'code': 0, 'data': _merchantDraftDetail()});
      }
      if (path.endsWith('/product/goods/seller/updateById')) {
        reviewBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _jsonHttpResponse({'code': 0, 'msg': '商品已提交审核'});
      }
      return _merchantCatalogResponse(request);
    });
    await tester.pumpWidget(
      AiProductPublisherApp(
        sellerAuthService: auth,
        aiGatewayService: testAiGatewayService(),
        merchantApiFactory: (session) =>
            MerchantApiService(session: session, client: merchantClient),
      ),
    );
    await tester.pumpAndSettle();

    await _loginTestStore(tester);
    await tester.tap(find.byKey(const Key('sidebar-nav-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑并发布').first);
    await tester.pumpAndSettle();

    expect(find.text('编辑草稿'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const Key('product-name-input')),
              matching: find.byType(TextField),
            ),
          )
          .controller
          ?.text,
      'SoundMax 无线降噪耳机',
    );
    expect(
      tester
          .widget<AppButton>(find.byKey(const Key('publisher-publish')))
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.byKey(const Key('publisher-publish')));
    await tester.pumpAndSettle();

    expect(reviewBodies, hasLength(1));
    expect(reviewBodies.single['id'], 'draft-1');
    expect(reviewBodies.single['isDraft'], 0);
    expect(reviewBodies.single['categoryId'], 44);
    expect(reviewBodies.single['brandId'], 7);
    expect(reviewBodies.single['goodTitle'], 'SoundMax Wireless Bluetooth');
    expect(reviewBodies.single['mainPictureUrl'], contains('main.jpg'));
    expect(find.text('商品已提交审核'), findsOneWidget);
  });

  testWidgets('opens the model page and adds a compatible model', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('store-switcher-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workspace-menu-model')));
    await tester.pumpAndSettle();

    expect(find.text('模型设置'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-0')),
        matching: find.text('gpt-5.1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.text('deepseek-flash'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-0')),
        matching: find.text('支持'),
      ),
      findsNWidgets(4),
    );
    expect(find.text('系统托管'), findsNWidgets(2));
    expect(find.text('深度求索 系统密钥 · 加密不可见'), findsOneWidget);
    expect(find.text('OpenAI 系统密钥 · 加密不可见'), findsOneWidget);
    expect(find.text('账户余额'), findsNWidgets(2));
    expect(find.text('OpenAI 未提供账户余额查询接口'), findsOneWidget);
    expect(find.text('DeepSeek · ¥110.00'), findsOneWidget);
    expect(
      find.byKey(const Key('refresh-model-balance-managed-openai')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('refresh-model-balance-managed-deepseek')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-0')),
        matching: find.byKey(const Key('model-card-actions')),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.byKey(const Key('model-card-actions')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-0')),
        matching: find.text('默认'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.text('默认'),
      ),
      findsNothing,
    );
    expect(find.text('模型能力'), findsNWidgets(2));
    expect(find.text('图片理解'), findsNWidgets(2));
    expect(find.text('视频理解'), findsNWidgets(2));
    expect(find.text('图片生成'), findsNWidgets(2));
    expect(find.text('视频生成'), findsNWidgets(2));
    expect(find.text('DeepSeek 不支持'), findsNWidgets(2));
    expect(find.text('测试系统模型'), findsNWidgets(2));

    await tester.tap(
      find.byKey(const Key('test-connected-model-managed-openai')),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.text('系统模型可用 · 响应正常'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('model-selector-managed-openai')),
    );
    await tester.tap(find.byKey(const Key('model-selector-managed-openai')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-choice-managed-openai-1')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-0')),
        matching: find.text('gpt-5-mini'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-0')),
        matching: find.text('支持'),
      ),
      findsNWidgets(4),
    );

    await tester.ensureVisible(find.byKey(const Key('add-model-button')));
    await tester.tap(find.byKey(const Key('add-model-button')));
    await tester.pumpAndSettle();

    expect(find.text('添加模型'), findsWidgets);
    expect(find.text('供应商（仅支持 OpenAI 兼容协议 API）'), findsOneWidget);
    expect(find.byKey(const Key('model-api-key-input')), findsOneWidget);
    expect(
      find.byKey(const Key('model-credential-label-input')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('model-name-select')), findsOneWidget);
    expect(find.text('保存后可在“已连接模型”区域切换默认模型。'), findsOneWidget);

    await tester.tap(find.byKey(const Key('model-supplier-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('深度求索').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-name-select')));
    await tester.pumpAndSettle();
    expect(find.text('deepseek-flash'), findsWidgets);
    expect(find.text('deepseek-v4-pro'), findsWidgets);
    await tester.tap(find.text('deepseek-v4-pro'));
    await tester.pumpAndSettle();
    expect(find.text('DeepSeek 不支持'), findsNWidgets(4));

    await tester.enterText(
      find.byKey(const Key('model-api-key-input')),
      'sk-test-model-key',
    );
    await tester.tap(find.byKey(const Key('save-model-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('model-card-2')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-2')),
        matching: find.text('deepseek-v4-pro'),
      ),
      findsOneWidget,
    );
    expect(find.text('3 个模型'), findsOneWidget);
    expect(find.text('DeepSeek 不支持'), findsNWidgets(4));

    expect(find.byKey(const Key('default-model-select')), findsNothing);

    await tester.ensureVisible(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.byKey(const Key('model-card-actions')),
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.byKey(const Key('model-card-actions')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('移除模型'), findsNothing);
    await tester.tap(find.text('设为默认模型'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.text('默认'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('loads Qwen model names with the entered Bailian key', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/ai/models')) {
          return testModelCatalogResponse();
        }
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/ai/balance')) {
          return http.Response(
            jsonEncode({'balances': <String, Object>{}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/api/ai/models')) {
          return http.Response(
            jsonEncode({
              'providers': {
                'qwen': {
                  'provider': 'qwen',
                  'available': true,
                  'source': '阿里云百炼 · 千问',
                  'models': [
                    {
                      'id': 'qwen3.8-max',
                      'displayName': 'Qwen3.8-Max',
                      'ownedBy': 'qwen',
                      'inputModalities': ['text', 'image', 'video'],
                      'outputModalities': ['text'],
                    },
                  ],
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      }),
    );
    addTearDown(gateway.close);

    await tester.pumpWidget(testPublisherApp(aiGatewayService: gateway));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('store-switcher-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workspace-menu-model')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('add-model-button')));
    await tester.tap(find.byKey(const Key('add-model-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('model-supplier-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('千问').last);
    await tester.pumpAndSettle();
    expect(find.text('输入 API Key 后点击“测试连接”获取模型列表。'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('model-api-key-input')),
      'sk-personal-bailian',
    );
    await tester.tap(find.byKey(const Key('test-model-connection')));
    await tester.pumpAndSettle();

    expect(find.text('连接成功，已获取 1 个可用模型'), findsOneWidget);
    await tester.tap(find.byKey(const Key('model-name-select')));
    await tester.pumpAndSettle();
    expect(find.text('qwen3.8-max'), findsWidgets);
  });

  testWidgets('loads OpenAI model names with the entered personal key', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/ai/models')) {
          return testModelCatalogResponse();
        }
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/ai/balance')) {
          return http.Response(
            jsonEncode({'balances': <String, Object>{}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/api/ai/models')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['provider'], 'openai');
          return http.Response(
            jsonEncode({
              'providers': {
                'openai': {
                  'provider': 'openai',
                  'available': true,
                  'source': 'OpenAI',
                  'models': [
                    {
                      'id': 'gpt-5.1',
                      'displayName': 'GPT-5.1',
                      'ownedBy': 'openai',
                      'inputModalities': ['text'],
                      'outputModalities': ['text'],
                    },
                  ],
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      }),
    );
    addTearDown(gateway.close);

    await tester.pumpWidget(testPublisherApp(aiGatewayService: gateway));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('store-switcher-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workspace-menu-model')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('add-model-button')));
    await tester.tap(find.byKey(const Key('add-model-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-supplier-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenAI').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('model-api-key-input')),
      'sk-personal-openai',
    );
    await tester.tap(find.byKey(const Key('test-model-connection')));
    await tester.pumpAndSettle();

    expect(find.text('连接成功，已获取 1 个可用模型'), findsOneWidget);
    await tester.tap(find.byKey(const Key('model-name-select')));
    await tester.pumpAndSettle();
    expect(find.text('gpt-5.1'), findsWidgets);
  });

  testWidgets('selects specific detail image previews for AI editing', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    await _selectOpenAiModel(tester);
    await _enterProductMaterial(tester);
    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('ai-detail-preview-0')));
    await tester.tap(find.byKey(const Key('ai-detail-preview-0')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('ai-detail-preview-1')));
    await tester.tap(find.byKey(const Key('ai-detail-preview-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('ai-current-target'))).data,
      '详情图 · 已选择 2 张：'
      '第 1 张（soundmax-size.jpg）、第 2 张（soundmax-scene.jpg）',
    );
  });

  testWidgets('opens draft box and pending review pages', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1800, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = SellerAuthService(
      environment: SellerEnvironment.test,
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'code': 0,
            'data': {
              'access_token': 'access',
              'refresh_token': 'refresh',
              'token_type': 'Bearer',
              'expires_in': 3600,
              'scope': 'seller_server',
            },
          }),
          200,
        );
      }),
    );
    final merchantClient = MockClient((request) async {
      if (request.url.path.endsWith('/product/goods/seller/draft/query')) {
        return _merchantRecords([
          _merchantRecord(id: 'draft-1', title: 'SoundMax 无线降噪耳机'),
        ]);
      }
      if (request.url.path.endsWith('/product/goods/seller/check/query')) {
        return _merchantRecords([
          _merchantRecord(
            id: 'review-1',
            title: 'Smart Fitness Watch S8',
            examineStatus: '1',
          ),
        ]);
      }
      return _merchantCatalogResponse(request);
    });
    await tester.pumpWidget(
      AiProductPublisherApp(
        sellerAuthService: auth,
        aiGatewayService: testAiGatewayService(),
        merchantApiFactory: (session) =>
            MerchantApiService(session: session, client: merchantClient),
      ),
    );
    await tester.pumpAndSettle();

    await _loginTestStore(tester);
    expect(find.text('tos123'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sidebar-nav-1')));
    await tester.pumpAndSettle();

    expect(find.text('草稿箱'), findsWidgets);
    expect(find.text('全部草稿'), findsOneWidget);
    final queueErrorText = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('queue-error-banner')),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data)
        .whereType<String>()
        .join(' ');
    expect(
      find.byKey(const Key('queue-error-banner')),
      findsNothing,
      reason: queueErrorText,
    );
    expect(find.text('SoundMax 无线降噪耳机'), findsOneWidget);
    expect(find.text('编辑并发布'), findsWidgets);

    await tester.tap(find.text('编辑并发布').first);
    await tester.pumpAndSettle();

    expect(find.text('编辑草稿'), findsOneWidget);
    expect(find.byKey(const Key('draft-editor-back')), findsOneWidget);
    expect(find.text('默认模型'), findsOneWidget);
    expect(
      find.byKey(const Key('publisher-default-model-select')),
      findsOneWidget,
    );
    expect(find.text('产品素材'), findsNothing);
    expect(find.text('AI智能 生成产品信息'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AiWorkspacePanel),
        matching: find.text('开始生成'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(AiWorkspacePanel),
        matching: find.text('Prompt'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(AiWorkspacePanel),
        matching: find.text('重置'),
      ),
      findsNothing,
    );
    final draftWorkspaceWidth = tester
        .getSize(find.byType(AiWorkspacePanel))
        .width;
    expect(draftWorkspaceWidth, greaterThan(700));
    expect(draftWorkspaceWidth, lessThan(900));
    final draftWorkspaceRect = tester.getRect(find.byType(AiWorkspacePanel));
    final chatPanelRect = tester.getRect(find.byType(AiChatPanel));
    expect(chatPanelRect.left - draftWorkspaceRect.right, closeTo(16, 0.5));

    tester
        .widget<AppCard>(find.byKey(const Key('ai-target-name-title')))
        .onTap!();
    await tester.pumpAndSettle();

    final nameCard = tester.widget<AppCard>(
      find.byKey(const Key('ai-target-name-title')),
    );
    expect(nameCard.selected, isTrue);
    final currentTarget = tester.widget<Text>(
      find.byKey(const Key('ai-current-target')),
    );
    expect(currentTarget.data, '产品名称与标题');

    await tester.enterText(find.byKey(const Key('ai-chat-input')), '重新优化这个标题');
    await tester.tap(find.byKey(const Key('ai-chat-send')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('目标：产品名称与标题'), findsOneWidget);

    final draftNameField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('product-name-input')),
        matching: find.byType(TextField),
      ),
    );
    expect(draftNameField.controller?.text, 'SoundMax 无线降噪耳机');

    await tester.ensureVisible(
      find.byKey(const Key('ai-select-product-video')),
    );
    await tester.tap(find.byKey(const Key('ai-select-product-video')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('ai-current-target'))).data,
      '商品视频',
    );

    await tester.ensureVisible(
      find.byKey(const Key('ai-select-product-images')),
    );
    await tester.tap(find.byKey(const Key('ai-select-product-images')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('ai-current-target'))).data,
      '商品图片',
    );

    await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('other-ai-target-toolbar')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('ai-target-after-sale')));
    await tester.tap(find.text('售后服务承诺'));
    await tester.pumpAndSettle();

    final afterSaleCard = tester.widget<TinyCard>(
      find.byKey(const Key('ai-target-after-sale')),
    );
    expect(afterSaleCard.selected, isTrue);
    final otherTarget = tester.widget<Text>(
      find.byKey(const Key('ai-current-target')),
    );
    expect(otherTarget.data, '售后承诺');

    await tester.tap(find.byKey(const Key('publisher-default-model-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('gpt-5-mini · OpenAI'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('draft-editor-back')));
    await tester.pumpAndSettle();
    expect(find.text('全部草稿'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sidebar-nav-0')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('publisher-default-model-select')),
        matching: find.text('gpt-5-mini'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('sidebar-nav-2')));
    await tester.pumpAndSettle();

    expect(find.text('等待审核'), findsWidgets);
    expect(find.text('审核队列'), findsOneWidget);
    expect(find.text('Smart Fitness Watch S8'), findsOneWidget);
    expect(find.text('查看进度'), findsWidgets);
  });

  testWidgets('keeps the editor usable on a narrow viewport', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    expect(find.text('AI 智能商品生成'), findsOneWidget);
    expect(find.text('产品素材'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();

    expect(find.text('单位设置'), findsWidgets);

    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();

    expect(find.text('AI 优化助手'), findsOneWidget);
    expect(find.byKey(const Key('ai-chat-input')), findsOneWidget);
  });

  testWidgets('AI optimization applies only the selected product fields', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();

    expect(find.text('AI 优化助手'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('ai-chat-input')),
      '帮我优化标题和五点描述',
    );
    await tester.tap(find.byKey(const Key('ai-chat-send')));
    await tester.pump();
    expect(find.text('请先添加产品素材，并选择一个具体的 AI 编辑范围'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai-chat-close')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      'SoundMax 无线降噪耳机，40 小时续航',
    );
    tester
        .widget<AppCard>(find.byKey(const Key('ai-target-name-title')))
        .onTap!();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('ai-chat-input')),
      '帮我优化标题和五点描述',
    );
    await tester.tap(find.byKey(const Key('ai-chat-send')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.text('Prepared scoped product copy changes.'), findsOneWidget);
    final titleField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('product-title-input')),
        matching: find.byType(TextField),
      ),
    );
    expect(
      titleField.controller?.text,
      'SoundMax Wireless Headphones with 40-Hour Battery',
    );

    await tester.tap(find.byKey(const Key('ai-chat-close')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('other-ai-target-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('other-ai-target-option-services')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ai-chat-input')), '优化跨境物流方案');
    await tester.tap(find.byKey(const Key('ai-chat-send')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.textContaining('当前编辑范围暂不支持自动回填'), findsOneWidget);
    expect(find.text('单位设置'), findsWidgets);
  });

  testWidgets(
    'shows an unavailable system provider and reloads its model catalog',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var openAiAvailable = false;
      var balanceRequests = 0;
      var modelRequests = 0;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/api/ai/balance')) {
            balanceRequests++;
            return http.Response(
              jsonEncode({'balances': <String, Object>{}}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path.endsWith('/api/ai/models')) {
            modelRequests++;
            return http.Response(
              jsonEncode({
                'providers': {
                  'openai': {
                    'provider': 'openai',
                    'available': openAiAvailable,
                    'source': 'OpenAI',
                    'message': openAiAvailable
                        ? null
                        : 'Country, region, or territory not supported',
                    'models': openAiAvailable
                        ? [
                            {
                              'id': 'gpt-5.1',
                              'displayName': 'GPT-5.1',
                              'ownedBy': 'openai',
                              'inputModalities': ['text'],
                              'outputModalities': ['text'],
                            },
                          ]
                        : <Object>[],
                  },
                  'deepseek': {
                    'provider': 'deepseek',
                    'available': true,
                    'source': 'DeepSeek',
                    'models': [
                      {
                        'id': 'deepseek-flash',
                        'displayName': 'DeepSeek Flash',
                        'ownedBy': 'deepseek',
                        'inputModalities': ['text'],
                        'outputModalities': ['text'],
                      },
                    ],
                  },
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(gateway.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ModelPage(
            activeStore: authenticatedTestStore,
            aiGatewayService: gateway,
            defaultModel: 'gpt-6.1-sol',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('gpt-6.1-sol'), findsOneWidget);
      expect(
        find.byKey(const Key('refresh-model-balance-managed-fallback')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('unavailable-model-provider-openai')),
        findsOneWidget,
      );
      expect(find.text('OpenAI 模型目录不可用'), findsOneWidget);
      expect(
        find.text('Country, region, or territory not supported'),
        findsOneWidget,
      );
      expect(find.text('系统托管'), findsNWidgets(3));
      expect(find.text('同步模型'), findsOneWidget);
      expect(balanceRequests, 1);
      expect(modelRequests, 1);

      openAiAvailable = true;
      await tester.ensureVisible(find.byKey(const Key('sync-model-catalog')));
      await tester.tap(find.byKey(const Key('sync-model-catalog')));
      await tester.pumpAndSettle();

      expect(balanceRequests, 2);
      expect(modelRequests, 2);
      expect(
        find.byKey(const Key('unavailable-model-provider-openai')),
        findsNothing,
      );
      expect(find.text('gpt-5.1'), findsOneWidget);
    },
  );
}

Future<void> _enterProductMaterial(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('material-product-info-input')),
    testProductMaterial,
  );
  await tester.pump();
}

Finder _requiredFieldLabel(String text) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is FieldLabel && widget.required && widget.text.startsWith(text),
  );
}

Future<void> _loginTestStore(WidgetTester tester) async {
  expect(find.byKey(const Key('global-login-page')), findsOneWidget);
  expect(find.byKey(const Key('store-switcher-card')), findsNothing);
  await tester.tap(find.byKey(const Key('global-login-submit')));
  await tester.pumpAndSettle();
}

http.Response _merchantRecords(List<Map<String, dynamic>> records) {
  return _jsonHttpResponse({
    'code': 0,
    'data': {'records': records, 'total': records.length},
  });
}

Map<String, dynamic> _merchantRecord({
  required String id,
  required String title,
  String examineStatus = '',
}) {
  return {
    'id': id,
    'goodTitle': title,
    'tsin': 'TSIN-$id',
    'categoryName': '数码产品 > 耳机 > 无线耳机',
    'price': '399',
    'stock': 100,
    'updateTime': '2026-11-16 10:00:00',
    'examineStatus': examineStatus,
  };
}

Map<String, dynamic> _merchantDraftDetail() {
  return {
    'id': 'draft-1',
    'categoryId': 44,
    'brandId': 7,
    'goodTitle': 'SoundMax Wireless Bluetooth',
    'shortTitle': 'SoundMax 无线降噪耳机',
    'deliveryType': 2,
    'keyword': 'wireless headphones',
    'description': '<p>Active noise cancelling</p><p>40-hour battery</p>',
    'carouselMapUrls': [
      {'imgUrl': 'https://cdn.example.com/main.jpg'},
    ],
    'detailsPics': [
      {'imgUrl': 'https://cdn.example.com/detail.jpg'},
    ],
    'attrs': [
      {'attrName': 'Material', 'attrValue': 'ABS'},
    ],
    'skus': [
      {
        'price': '299',
        'stockNum': '500',
        'skuCode': 'SM-BLK',
        'goodsSkuSaleAttrValue': [
          {'attrValue': 'Black'},
        ],
      },
    ],
  };
}

http.Response _merchantCatalogResponse(http.BaseRequest request) {
  final path = request.url.path;
  Object data;
  if (path.endsWith('/product/category/list/tree')) {
    data = [
      {
        'id': 42,
        'cnName': '数码产品',
        'children': [
          {
            'id': 43,
            'cnName': '耳机',
            'children': [
              {'id': 44, 'cnName': '无线耳机'},
            ],
          },
        ],
      },
    ];
  } else if (path.endsWith('/product/brand/seller/list/can/use')) {
    data = [
      {'id': 7, 'brandName': 'SoundMax'},
    ];
  } else if (path.contains('/get/serviceConfig/')) {
    data = {'configs': <Object>[]};
  } else if (path.contains('/listGoodsAttributeByCategoryId')) {
    data = <Object>[];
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
    return _jsonHttpResponse({'code': 0, 'msg': '商品发布成功'});
  }
  return _jsonHttpResponse({'code': 0, 'data': data});
}

http.Response _jsonHttpResponse(Map<String, dynamic> payload) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(payload)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<void> _selectOpenAiModel(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const Key('publisher-default-model-select')),
  );
  await tester.tap(find.byKey(const Key('publisher-default-model-select')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('gpt-5.1 · OpenAI'));
  await tester.pumpAndSettle();
}
