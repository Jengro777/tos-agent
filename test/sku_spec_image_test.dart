import 'dart:convert';
import 'dart:typed_data';

import 'package:ai_product_publisher/models/ai_optimization.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/models/sku_spec_image.dart';
import 'package:ai_product_publisher/services/media/upload_types.dart';
import 'package:ai_product_publisher/theme/app_theme.dart';
import 'package:ai_product_publisher/widgets/product_info_tab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('loads category image rule and generates a SKU image', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1100);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SkuSpecImageRequest? generatedRequest;
    final pngBytes = Uint8List.fromList(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductInfoTab(
              selectedAiTarget: AiEditTarget.skus,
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
              categorySpecificationLoader: (_) async =>
                  const MerchantCategorySpecification(
                    id: 'color',
                    name: '颜色',
                    imageRequired: true,
                    imageUploadAllowed: true,
                    boundNames: ['颜色'],
                  ),
              skuSpecImageGenerator: (request) async {
                generatedRequest = request;
                return PickedUpload(
                  name: 'generated-black.png',
                  size: pngBytes.length,
                  kind: UploadKind.image,
                  bytes: pngBytes,
                  previewUrl: 'https://cdn.example.com/generated-black.png',
                );
              },
              initialProductDetail: const MerchantProductDetail(
                id: 'draft-1',
                productName: 'SoundMax Headphones',
                title: 'SoundMax Wireless Headphones',
                deliveryType: 2,
                categoryId: '44',
                brandId: '7',
                videoUrl: '',
                keywords: 'wireless headphones',
                bullets: 'Clear calls',
                skus: [
                  MerchantSkuDraft(
                    combination: 'Black',
                    price: 29,
                    stock: 20,
                    code: 'SM-BLK',
                  ),
                  MerchantSkuDraft(
                    combination: 'White',
                    price: 31,
                    stock: 30,
                    code: 'SM-WHT',
                  ),
                ],
                attributes: {},
                mediaImageUrls: [],
                detailImageUrls: [],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('当前分类的「颜色」要求每个规格值上传图片。'), findsOneWidget);
    expect(find.byKey(const Key('sku-image-upload-0')), findsOneWidget);
    final boundNameField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('product-spec-name-1')),
        matching: find.byType(TextField),
      ),
    );
    expect(boundNameField.readOnly, isTrue);
    expect(boundNameField.controller?.text, '颜色');

    await tester.ensureVisible(find.byKey(const Key('sku-image-ai-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sku-image-ai-0')));
    await tester.pumpAndSettle();

    expect(generatedRequest?.specValue, 'Black');
    expect(generatedRequest?.specName, '颜色');
    expect(generatedRequest?.skuCode, 'SM-BLK');
    final state = tester.state<ProductInfoTabState>(
      find.byType(ProductInfoTab),
    );
    expect(state.skuSpecImages.first?.previewUrl, generatedRequestImageUrl);
    expect(
      state.toPublishSnapshot().skus.first.picture,
      generatedRequestImageUrl,
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(
      tester.getCenter(find.byKey(const Key('sku-image-upload-0'))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('image-hover-preview')), findsOneWidget);
    await mouse.moveTo(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('image-hover-preview')), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('batch-sku-price')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('batch-sku-price')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '39.5',
    );
    await tester.tap(find.byKey(const Key('batch-sku-price-confirm')));
    await tester.pumpAndSettle();
    expect(state.toPublishSnapshot().skus.map((sku) => sku.price), [
      39.5,
      39.5,
    ]);

    await tester.ensureVisible(find.byKey(const Key('batch-sku-stock')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('batch-sku-stock')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '88',
    );
    await tester.tap(find.byKey(const Key('batch-sku-stock-confirm')));
    await tester.pumpAndSettle();
    expect(state.toPublishSnapshot().skus.map((sku) => sku.stock), [88, 88]);

    await tester.ensureVisible(find.text('双规格'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('双规格'));
    await tester.pumpAndSettle();
    final editableNameField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('product-spec-name-2')),
        matching: find.byType(TextField),
      ),
    );
    expect(editableNameField.readOnly, isFalse);
    expect(editableNameField.controller?.text, isEmpty);
    await tester.enterText(
      find.byKey(const Key('sku-combination-primary-0')),
      'Black',
    );
    await tester.enterText(
      find.byKey(const Key('sku-combination-secondary-0')),
      'S',
    );
    await tester.enterText(
      find.byKey(const Key('sku-combination-primary-1')),
      'White',
    );
    await tester.enterText(
      find.byKey(const Key('sku-combination-secondary-1')),
      'M',
    );
    await tester.pump();
    expect(state.toPublishSnapshot().skus.map((sku) => sku.combination), [
      'Black / S',
      'White / M',
    ]);

    await tester.ensureVisible(find.byKey(const Key('sku-toggle-delete-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sku-toggle-delete-0')));
    await tester.pumpAndSettle();
    expect(state.toPublishSnapshot().skus.map((sku) => sku.combination), [
      'White / M',
    ]);
    expect(find.textContaining('已删除 1 个'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sku-toggle-delete-0')));
    await tester.pumpAndSettle();
    expect(state.toPublishSnapshot().skus.map((sku) => sku.combination), [
      'Black / S',
      'White / M',
    ]);
    expect(find.textContaining('已删除'), findsNothing);
  });
}

const generatedRequestImageUrl = 'https://cdn.example.com/generated-black.png';
