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

class MerchantCategoryRate {
  const MerchantCategoryRate({
    this.commissionPercentage,
    this.localTradeVat,
    this.crossborderTradeVat,
  });

  final double? commissionPercentage;
  final double? localTradeVat;
  final double? crossborderTradeVat;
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

class MerchantProductDetail {
  const MerchantProductDetail({
    required this.id,
    required this.productName,
    required this.title,
    required this.deliveryType,
    required this.categoryId,
    required this.brandId,
    required this.videoUrl,
    required this.keywords,
    required this.bullets,
    required this.skus,
    required this.attributes,
    required this.mediaImageUrls,
    required this.detailImageUrls,
  });

  factory MerchantProductDetail.fromJson(Map<String, dynamic> values) {
    final rawSkus = values['skus'];
    final skus = <MerchantSkuDraft>[];
    if (rawSkus is List) {
      for (final rawSku in rawSkus.whereType<Map>()) {
        final sku = rawSku.cast<String, dynamic>();
        final combination = _skuCombination(sku['goodsSkuSaleAttrValue']);
        skus.add(
          MerchantSkuDraft(
            combination: combination,
            price: _number(sku['price']),
            stock: _number(_firstValue(sku, const ['stockNum', 'stock'])),
            code: _text(_firstValue(sku, const ['skuCode', 'goodCode'])),
          ),
        );
      }
    }

    final attributes = <String, String>{};
    final rawAttributes = values['attrs'];
    if (rawAttributes is List) {
      for (final rawAttribute in rawAttributes.whereType<Map>()) {
        final attribute = rawAttribute.cast<String, dynamic>();
        final name = _text(
          _firstValue(attribute, const ['attrName', 'title', 'name']),
        ).trim();
        final value = _text(
          _firstValue(attribute, const ['attrValue', 'value']),
        ).trim();
        if (name.isNotEmpty && value.isNotEmpty) attributes[name] = value;
      }
    }

    return MerchantProductDetail(
      id: _text(values['id']),
      productName: _text(
        _firstValue(values, const ['shortTitle', 'productName', 'goodTitle']),
      ),
      title: _text(_firstValue(values, const ['goodTitle', 'title'])),
      deliveryType: int.tryParse(_text(values['deliveryType'])) ?? 2,
      categoryId: _text(values['categoryId']),
      brandId: _text(values['brandId']),
      videoUrl: _text(values['videoUrl']),
      keywords: _text(values['keyword']),
      bullets: _plainText(_text(values['description'])),
      skus: skus,
      attributes: attributes,
      mediaImageUrls: _imageUrls(values['carouselMapUrls']),
      detailImageUrls: _imageUrls(values['detailsPics']),
    );
  }

  final String id;
  final String productName;
  final String title;
  final int deliveryType;
  final String categoryId;
  final String brandId;
  final String videoUrl;
  final String keywords;
  final String bullets;
  final List<MerchantSkuDraft> skus;
  final Map<String, String> attributes;
  final List<String> mediaImageUrls;
  final List<String> detailImageUrls;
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

String _skuCombination(Object? values) {
  if (values is! List) return '';
  return values
      .whereType<Map>()
      .map((item) => _text(item['attrValue']).trim())
      .where((value) => value.isNotEmpty)
      .join(' / ');
}

List<String> _imageUrls(Object? values) {
  if (values is! List) return const [];
  final urls = <String>[];
  for (final value in values) {
    final url = switch (value) {
      Map() => _text(
        _firstValue(value.cast<String, dynamic>(), const ['imgUrl', 'url']),
      ),
      _ => _text(value),
    }.trim();
    if (url.isNotEmpty && url != 'null' && !urls.contains(url)) urls.add(url);
  }
  return urls;
}

Object? _firstValue(Map<String, dynamic> values, List<String> keys) {
  for (final key in keys) {
    final value = values[key];
    if (value != null && _text(value).isNotEmpty) return value;
  }
  return null;
}

String _plainText(String value) {
  return value
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .trim();
}

double _number(Object? value) => double.tryParse(_text(value)) ?? 0;

String _text(Object? value) => value?.toString() ?? '';
