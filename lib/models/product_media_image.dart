import '../services/media/upload_types.dart';

enum ProductMediaImageKind {
  carousel,
  detail;

  String get label => switch (this) {
    ProductMediaImageKind.carousel => '轮播图',
    ProductMediaImageKind.detail => '详情图',
  };
}

class ProductMediaImageRequest {
  const ProductMediaImageRequest({
    required this.productName,
    required this.categoryPath,
    required this.kind,
    this.referenceImageUrls = const [],
    this.referenceUpload,
  });

  final String productName;
  final String categoryPath;
  final ProductMediaImageKind kind;
  final List<String> referenceImageUrls;
  final PickedUpload? referenceUpload;

  String get prompt {
    final purpose = kind == ProductMediaImageKind.carousel
        ? 'Create one clean ecommerce carousel image in a 1:1 square format.'
        : 'Create one ecommerce detail image in a 1:1 square format that shows '
              'a close product detail or realistic usage scene.';
    return '$purpose Product: $productName. Platform category: $categoryPath. '
        'Use the reference as a strict visual identity anchor. Preserve the '
        'same product structure, shape, proportions, materials, colors, '
        'finish, accessories and visible components. Change only the camera '
        'angle, lighting or neutral background. Do not redesign or replace '
        'the product. Do not add accessories, claims or functions that are '
        'not present. The final image must contain no visible text, letters, '
        'logos, packaging labels, watermarks or decorative typography.';
  }
}
