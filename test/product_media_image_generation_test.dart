import 'dart:typed_data';

import 'package:ai_product_publisher/models/ai_optimization.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/models/product_media_image.dart';
import 'package:ai_product_publisher/services/media/upload_types.dart';
import 'package:ai_product_publisher/theme/app_theme.dart';
import 'package:ai_product_publisher/widgets/product_info_tab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('generates and appends a reference-grounded carousel image', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1100);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ProductMediaImageRequest? generatedRequest;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductInfoTab(
              selectedAiTarget: AiEditTarget.productImages,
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
              productMediaImageGenerator: (request) async {
                generatedRequest = request;
                return PickedUpload(
                  name: 'generated-carousel.png',
                  size: 4,
                  kind: UploadKind.image,
                  bytes: Uint8List.fromList([137, 80, 78, 71]),
                  previewUrl: 'https://cdn.example.com/generated-carousel.png',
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
                ],
                attributes: {},
                mediaImageUrls: [
                  'https://cdn.example.com/source-headphones.jpg',
                ],
                detailImageUrls: [],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('product-media-ai-generate')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('product-media-ai-generate')));
    await tester.pumpAndSettle();

    expect(generatedRequest?.kind, ProductMediaImageKind.carousel);
    expect(generatedRequest?.productName, 'SoundMax Headphones');
    expect(
      generatedRequest?.categoryPath,
      'Electronics > Headphones > Wireless Headphones',
    );
    expect(generatedRequest?.referenceImageUrls, [
      'https://cdn.example.com/source-headphones.jpg',
    ]);
    expect(generatedRequest?.prompt, contains('strict visual identity anchor'));
    expect(generatedRequest?.prompt, contains('no visible text'));

    final state = tester.state<ProductInfoTabState>(
      find.byType(ProductInfoTab),
    );
    expect(state.toPublishSnapshot().mediaImageUrls, [
      'https://cdn.example.com/source-headphones.jpg',
      'https://cdn.example.com/generated-carousel.png',
    ]);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await tester.ensureVisible(find.byKey(const Key('ai-media-image-1')));
    await tester.pumpAndSettle();
    final previewTarget = tester.getCenter(
      find.byKey(const Key('ai-media-image-1')),
    );
    await mouse.moveTo(previewTarget);
    await tester.pump();
    await mouse.moveTo(previewTarget + const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('image-hover-preview')), findsOneWidget);
    await mouse.moveTo(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('image-hover-preview')), findsNothing);
  });
}
