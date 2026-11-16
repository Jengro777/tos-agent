class MerchantProductSummary {
  const MerchantProductSummary({
    required this.id,
    required this.title,
    required this.sku,
    required this.category,
    required this.price,
    required this.stock,
    required this.time,
    required this.imageUrl,
    this.reviewStage,
  });

  final String id;
  final String title;
  final String sku;
  final String category;
  final String price;
  final double stock;
  final String time;
  final String imageUrl;
  final String? reviewStage;
}

class MerchantCategory {
  const MerchantCategory({required this.id, required this.path});

  final String id;
  final String path;
}

class MerchantBrand {
  const MerchantBrand({required this.id, required this.name});

  final String id;
  final String name;
}

class MerchantSkuDraft {
  const MerchantSkuDraft({
    required this.combination,
    required this.price,
    required this.stock,
    required this.code,
  });

  final String combination;
  final double price;
  final double stock;
  final String code;
}

class ProductFormSnapshot {
  const ProductFormSnapshot({
    required this.productName,
    required this.title,
    required this.deliveryType,
    required this.categoryPath,
    required this.brandName,
    required this.videoUrl,
    required this.keywords,
    required this.bullets,
    required this.skus,
    required this.attributes,
    required this.mediaImageUrls,
    required this.detailImageUrls,
  });

  final String productName;
  final String title;
  final int deliveryType;
  final String categoryPath;
  final String brandName;
  final String videoUrl;
  final String keywords;
  final String bullets;
  final List<MerchantSkuDraft> skus;
  final Map<String, String> attributes;
  final List<String> mediaImageUrls;
  final List<String> detailImageUrls;
}
