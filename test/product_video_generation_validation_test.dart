import 'package:ai_product_publisher/models/ai_optimization.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/theme/app_theme.dart';
import 'package:ai_product_publisher/widgets/product_info_tab.dart';
import 'package:ai_product_publisher/widgets/ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('video generation waits for all required product fields', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1100);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var generatorCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductInfoTab(
              selectedAiTarget: AiEditTarget.productVideo,
              selectedAiAssetLabels: const {},
              onAiTargetSelected: (_, _) {},
              analysisRun: 1,
              isAnalysisComplete: true,
              resetRun: 0,
              optimizationRevision: 0,
              optimizationKind: null,
              onMessage: (_) {},
              categories: const [
                MerchantCategory(
                  id: '44',
                  path: 'Electronics > Headphones > Wireless Headphones',
                ),
              ],
              brands: const [MerchantBrand(id: '7', name: 'SoundMax')],
              productVideoGenerator: (_, _) async {
                generatorCalled = true;
                return 'https://cdn.example.com/generated-video.mp4';
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final requiredLabels = tester
        .widgetList<FieldLabel>(find.byType(FieldLabel))
        .where((label) => label.required)
        .toList();
    final requiredMarkers = [
      for (final label in requiredLabels)
        if (label.key case final ValueKey<String> key
            when key.value.startsWith('required-product-'))
          key.value,
    ];
    expect(requiredMarkers, hasLength(requiredLabels.length));
    expect(requiredMarkers.toSet(), hasLength(requiredMarkers.length));

    final state = tester.state<ProductInfoTabState>(
      find.byType(ProductInfoTab),
    );
    state.applyGeneratedProduct(
      const ProductFormSnapshot(
        productName: 'SoundMax Headphones',
        title: '',
        deliveryType: 2,
        categoryPath: 'Electronics > Headphones > Wireless Headphones',
        brandName: 'SoundMax',
        videoUrl: '',
        keywords: '',
        bullets: '',
        skus: [
          MerchantSkuDraft(
            combination: 'Black',
            price: 299,
            stock: 0,
            code: 'SM-BLK',
          ),
        ],
        attributes: {},
        mediaImageUrls: ['https://cdn.example.com/soundmax-main.jpg'],
        detailImageUrls: [],
        specName: 'Color',
      ),
    );
    await tester.pumpAndSettle();

    final generateButton = find.byKey(const Key('product-video-generate'));
    expect(
      tester.widget<AppButton>(generateButton).onPressed,
      isNull,
      reason: '销售标题未填写时不能生成视频',
    );
    expect(
      find.byKey(const Key('product-video-required-fields')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('product-video-required-fields')),
        matching: find.textContaining('销售标题'),
      ),
      findsOneWidget,
    );

    final salesUnit = tester.widget<AppSelect<String>>(
      find.byKey(const Key('product-sales-unit-select')),
    );
    expect(salesUnit.value, 'PCS');
    expect(salesUnit.items, hasLength(1));
    expect(salesUnit.items.single.value, 'PCS');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('product-title-input')),
        matching: find.byType(TextField),
      ),
      'SoundMax Wireless Bluetooth Headphones',
    );
    await tester.pumpAndSettle();

    expect(tester.widget<AppButton>(generateButton).onPressed, isNotNull);
    await tester.ensureVisible(generateButton);
    await tester.tap(generateButton);
    await tester.pumpAndSettle();

    expect(find.text('AI 生成商品视频'), findsOneWidget);
    expect(generatorCalled, isFalse);

    await tester.tap(find.byKey(const Key('product-video-prompt-confirm')));
    await tester.pumpAndSettle();

    expect(generatorCalled, isTrue);
  });
}
