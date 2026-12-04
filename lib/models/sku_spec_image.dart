import '../services/media/upload_types.dart';

class SkuSpecImageRequest {
  const SkuSpecImageRequest({
    required this.productName,
    required this.categoryPath,
    required this.specName,
    required this.specValue,
    required this.skuCode,
    this.referenceImageUrls = const [],
    this.referenceUpload,
  });

  final String productName;
  final String categoryPath;
  final String specName;
  final String specValue;
  final String skuCode;
  final List<String> referenceImageUrls;
  final PickedUpload? referenceUpload;

  String get prompt {
    final product = productName.trim().isEmpty
        ? 'the product in the reference image'
        : productName.trim();
    final category = categoryPath.trim().isEmpty
        ? ''
        : ' Platform category: $categoryPath.';
    final sku = skuCode.trim().isEmpty ? '' : ' SKU: $skuCode.';
    return 'Create a clean 1:1 ecommerce variant thumbnail for $product.$category '
        'Preserve the exact product identity, shape, construction, material, '
        'packaging and proportions from the reference image. Change only the '
        'visible ${specName.trim().isEmpty ? 'specification' : specName.trim()} '
        'attribute to "${specValue.trim()}".$sku Use a pure white seamless '
        'background, centered product, soft studio lighting and no props. '
        'Do not add text, logos, labels, badges, borders or watermarks.';
  }
}
