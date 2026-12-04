import 'dart:async';

import 'package:ai_product_publisher/models/ai_optimization.dart';
import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/theme/app_theme.dart';
import 'package:ai_product_publisher/widgets/product_info_tab.dart';
import 'package:ai_product_publisher/widgets/ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

void main() {
  testWidgets('every AI edit target exposes the selected marker', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    const productTargetKeys = [
      'ai-select-product-category',
      'ai-select-product-name',
      'ai-select-product-essentials',
      'ai-select-product-codes',
      'ai-select-product-skus',
      'ai-select-product-attributes',
      'ai-select-product-keywords',
      'ai-select-product-bullets',
      'ai-select-product-media',
      'ai-select-product-video',
      'ai-select-product-images',
      'ai-select-product-detail-images',
    ];
    for (final targetKey in productTargetKeys) {
      await _expectSelectableTarget(tester, targetKey);
    }

    await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();

    const otherTargetKeys = [
      'ai-select-other-units',
      'ai-select-other-weight-dimensions',
      'ai-select-other-services',
      'ai-select-other-domestic-transport',
      'ai-select-other-cross-border-transport',
      'ai-select-other-after-sale',
      'ai-select-other-sources-pricing',
    ];
    for (final targetKey in otherTargetKeys) {
      await _expectSelectableTarget(tester, targetKey);
    }

    for (final targetKey in [
      'ai-select-other-compliance',
      'ai-select-other-linked-codes',
    ]) {
      await _expectLockedTarget(tester, targetKey);
    }
  });

  testWidgets('video generation requires selecting the product video target', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    final generateVideo = find.byKey(const Key('product-video-generate'));
    expect(generateVideo, findsNothing);

    final videoTarget = find.byKey(const Key('ai-select-product-video'));
    await tester.ensureVisible(videoTarget);
    await tester.tap(videoTarget);
    await tester.pumpAndSettle();

    expect(generateVideo, findsOneWidget);

    final categoryTarget = find.byKey(const Key('ai-select-product-category'));
    await tester.ensureVisible(categoryTarget);
    await tester.tap(categoryTarget);
    await tester.pumpAndSettle();

    expect(generateVideo, findsNothing);
  });

  testWidgets('clicking an active AI target clears the selection', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    final categoryTarget = find.byKey(const Key('ai-select-product-category'));
    await tester.ensureVisible(categoryTarget);
    await tester.tap(categoryTarget);
    await tester.pumpAndSettle();
    expect(tester.widget<AiEditTargetButton>(categoryTarget).selected, isTrue);

    await tester.tap(categoryTarget);
    await tester.pumpAndSettle();
    expect(tester.widget<AiEditTargetButton>(categoryTarget).selected, isFalse);
    expect(
      find.descendant(of: categoryTarget, matching: find.text('AI 编辑')),
      findsOneWidget,
    );
  });

  testWidgets(
    'AI target cannot be cleared while the assistant is controlling it',
    (tester) async {
      var cleared = false;
      final messages = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProductInfoTab(
                selectedAiTarget: AiEditTarget.productCategory,
                selectedAiAssetLabels: const {},
                hasSelectedAiTarget: true,
                aiControlLocked: true,
                onAiTargetSelected: (_, _) {},
                onAiTargetCleared: () => cleared = true,
                analysisRun: 1,
                isAnalysisComplete: true,
                resetRun: 0,
                optimizationRevision: 0,
                optimizationKind: null,
                onMessage: messages.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final categoryTarget = find.byKey(
        const Key('ai-select-product-category'),
      );
      await tester.ensureVisible(categoryTarget);
      await tester.tap(categoryTarget);
      await tester.pumpAndSettle();

      expect(cleared, isFalse);
      expect(
        tester.widget<AiEditTargetButton>(categoryTarget).selected,
        isTrue,
      );
      expect(messages.join('\n'), contains('AI 正在处理当前编辑范围'));
    },
  );

  testWidgets(
    'right-side AI request locks the active target until completion',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final pending = Completer<http.Response>();
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path.endsWith('/api/ai/models')) {
            return testModelCatalogResponse();
          }
          final auditReply = testAiAuditReply(request);
          if (auditReply != null) return auditReply;
          return pending.future;
        }),
      );
      addTearDown(gateway.close);
      await tester.pumpWidget(testPublisherApp(aiGatewayService: gateway));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('material-product-info-input')),
        testProductMaterial,
      );
      await tester.pump();

      final categoryTarget = find.byKey(
        const Key('ai-select-product-category'),
      );
      await tester.ensureVisible(categoryTarget);
      await tester.tap(categoryTarget);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-chat-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('ai-chat-input')), '优化商品分类');
      await tester.tap(find.byKey(const Key('ai-chat-send')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('ai-chat-close')));
      await tester.pumpAndSettle();

      await tester.tap(categoryTarget);
      await tester.pump();
      expect(
        tester.widget<AiEditTargetButton>(categoryTarget).selected,
        isTrue,
      );
      expect(find.textContaining('AI 正在处理当前编辑范围'), findsOneWidget);

      pending.complete(http.Response('service unavailable', 503));
      await tester.pumpAndSettle();
      await tester.tap(categoryTarget);
      await tester.pumpAndSettle();
      expect(
        tester.widget<AiEditTargetButton>(categoryTarget).selected,
        isFalse,
      );
    },
  );
}

Future<void> _expectSelectableTarget(
  WidgetTester tester,
  String targetKey,
) async {
  final finder = find.byKey(Key(targetKey));
  await tester.ensureVisible(finder);
  expect(finder, findsOneWidget);

  await tester.tap(finder);
  await tester.pumpAndSettle();

  expect(tester.widget<AiEditTargetButton>(finder).selected, isTrue);
  expect(
    find.descendant(of: finder, matching: find.text('AI 编辑中')),
    findsOneWidget,
  );
}

Future<void> _expectLockedTarget(WidgetTester tester, String targetKey) async {
  final finder = find.byKey(Key(targetKey));
  await tester.ensureVisible(finder);
  expect(finder, findsOneWidget);

  await tester.tap(finder, warnIfMissed: false);
  await tester.pumpAndSettle();

  expect(tester.widget<AiEditTargetButton>(finder).selected, isFalse);
  expect(
    find.descendant(of: finder, matching: find.text('AI 编辑')),
    findsOneWidget,
  );
}
