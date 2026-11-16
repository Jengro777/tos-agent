import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant_api_service.dart';
import 'package:ai_product_publisher/services/seller_auth_service.dart';
import 'package:ai_product_publisher/widgets/ai_chat_panel.dart';
import 'package:ai_product_publisher/widgets/ai_workspace_panel.dart';
import 'package:ai_product_publisher/widgets/material_panel.dart';
import 'package:ai_product_publisher/widgets/ui_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('renders the publisher workspace and switches tabs', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;

    try {
      await tester.pumpWidget(const AiProductPublisherApp());
      await tester.pumpAndSettle();

      expect(find.text('发布商品'), findsWidgets);
      expect(find.text('模型'), findsNothing);
      expect(find.text('AI 智能商品生成'), findsOneWidget);
      expect(find.text('默认模型'), findsOneWidget);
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
      expect(find.byType(Scrollbar), findsOneWidget);
      expect(
        tester.getRect(find.byType(Scrollbar)).right,
        closeTo(tester.view.physicalSize.width, 0.5),
      );

      await tester.tap(find.byKey(const Key('publisher-default-model-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('GPT-6.1 Terra · OpenAI'));
      await tester.pumpAndSettle();
      final modelSelector = tester.widget<AppSelect<String>>(
        find.byKey(const Key('publisher-default-model-select')),
      );
      expect(modelSelector.value, 'GPT-6.1 Terra');
      expect(find.text('GPT-6.1 Terra · OpenAI'), findsOneWidget);

      await tester.tap(find.byKey(const Key('editor-tab-other')));
      await tester.pumpAndSettle();

      expect(find.text('单位设置'), findsWidgets);
      expect(find.text('跨境运输'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('local AI flow fills the product fields', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AiProductPublisherApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('开始生成'));
    await tester.pump();
    expect(find.text('请先添加产品素材或填写商品信息后再开始生成'), findsOneWidget);
    expect(
      find.byKey(const Key('model-capability-confirm-dialog')),
      findsNothing,
    );

    await _enterProductMaterial(tester);
    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('model-capability-confirm-dialog')),
      findsOneWidget,
    );
    expect(find.text('当前模型不支持图片和视频生成'), findsOneWidget);

    await tester.tap(find.byKey(const Key('model-capability-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('正在分析素材...'), findsNothing);

    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-capability-confirm')));
    await tester.pump();
    expect(find.text('正在分析素材...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();

    expect(find.text('AI 分析已完成'), findsOneWidget);
    expect(find.text('确认发布商品'), findsWidgets);
    expect(
      tester
          .widget<AppButton>(find.byKey(const Key('publisher-save-draft')))
          .onPressed,
      isNotNull,
    );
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
      '第 1 张（AI 白底主图）、第 2 张（AI 侧面展示）',
    );
  });

  testWidgets('opens the model page and adds a compatible model', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AiProductPublisherApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('store-switcher-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workspace-menu-model')));
    await tester.pumpAndSettle();

    expect(find.text('模型设置'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-0')),
        matching: find.text('DeepSeek Flash'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.text('GPT-6.1 Terra'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.text('支持'),
      ),
      findsNWidgets(4),
    );
    expect(find.text('已连接'), findsNWidgets(2));
    expect(find.text('模型能力'), findsNWidgets(2));
    expect(find.text('图片理解'), findsNWidgets(2));
    expect(find.text('视频理解'), findsNWidgets(2));
    expect(find.text('图片生成'), findsNWidgets(2));
    expect(find.text('视频生成'), findsNWidgets(2));
    expect(find.text('DeepSeek 不支持'), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('test-connected-model-model-0')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.text('连接成功 · 响应正常'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('model-selector-model-1')));
    await tester.tap(find.byKey(const Key('model-selector-model-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-choice-model-1-1')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
        matching: find.text('GPT-6.1 Sol'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('model-card-1')),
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
    expect(find.byKey(const Key('model-name-select')), findsOneWidget);
    expect(find.text('保存后可在“已连接模型”区域切换默认模型。'), findsOneWidget);

    await tester.tap(find.byKey(const Key('model-name-select')));
    await tester.pumpAndSettle();
    expect(find.text('DeepSeek Flash'), findsWidgets);
    expect(find.text('DeepSeek V4 Pro'), findsOneWidget);
    await tester.tap(find.text('DeepSeek V4 Pro'));
    await tester.pumpAndSettle();
    expect(find.text('该模型不支持'), findsOneWidget);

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
        matching: find.text('DeepSeek V4 Pro'),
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

  testWidgets('selects specific detail image previews for AI editing', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AiProductPublisherApp());
    await tester.pumpAndSettle();

    await _enterProductMaterial(tester);
    await tester.tap(find.text('开始生成'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-capability-confirm')));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('ai-detail-preview-0')));
    await tester.tap(find.byKey(const Key('ai-detail-preview-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-detail-preview-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('ai-current-target'))).data,
      '详情图 · 已选择 2 张：'
      '第 1 张（AI 尺寸说明图）、第 2 张（AI 使用场景图）',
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
    expect(find.text('继续编辑'), findsWidgets);

    await tester.tap(find.text('继续编辑').first);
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

    await tester.ensureVisible(find.text('Title(销售标题)'));
    await tester.tap(find.text('Title(销售标题)'));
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
    await tester.tap(find.text('GPT-6.1 Sol · OpenAI'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('draft-editor-back')));
    await tester.pumpAndSettle();
    expect(find.text('全部草稿'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sidebar-nav-0')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AppSelect<String>>(
            find.byKey(const Key('publisher-default-model-select')),
          )
          .value,
      'GPT-6.1 Sol',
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

    await tester.pumpWidget(const AiProductPublisherApp());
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

  testWidgets('AI conversation updates product and logistics fields', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AiProductPublisherApp());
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
    await tester.ensureVisible(find.text('Title(销售标题)'));
    await tester.tap(find.text('Title(销售标题)'));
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

    expect(find.textContaining('已仅优化产品名称和标题'), findsOneWidget);
    final titleField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('product-title-input')),
        matching: find.byType(TextField),
      ),
    );
    expect(
      titleField.controller?.text,
      contains('Premium Everyday Performance'),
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

    expect(find.textContaining('已整理发货时效'), findsOneWidget);
    expect(find.text('单位设置'), findsWidgets);
  });
}

Future<void> _enterProductMaterial(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('material-product-info-input')),
    '无线蓝牙耳机产品素材',
  );
  await tester.pump();
}

Future<void> _loginTestStore(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('store-switcher-card')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('workspace-menu-stores')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('store-login-open')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('store-login-submit')));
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
