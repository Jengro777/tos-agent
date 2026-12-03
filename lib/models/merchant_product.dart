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
    this.picture = '',
  });

  final String combination;
  final double price;
  final double stock;
  final String code;
  final String picture;
}

class MerchantCategorySpecification {
  const MerchantCategorySpecification({
    required this.id,
    required this.name,
    required this.imageRequired,
    required this.imageUploadAllowed,
    this.values = const [],
    this.boundNames = const [],
  });

  factory MerchantCategorySpecification.fromJson(Map<String, dynamic> values) {
    final rawValues = values['specValues'];
    final names = <String>[];
    if (rawValues is List) {
      for (final item in rawValues.whereType<Map>()) {
        final name = _firstText([
          item['cnName'],
          item['name'],
          item['attrValue'],
        ]);
        if (name.isNotEmpty && !names.contains(name)) names.add(name);
      }
    }
    final name = _firstText([
      values['cnSpecName'],
      values['specName'],
      values['name'],
      '规格',
    ]);
    return MerchantCategorySpecification(
      id: _text(values['id']),
      name: name,
      imageRequired: _optionalFlag(
        _firstValue(values, const [
          'isPictureUpload',
          'isRequiredPicture',
          'requirePicture',
        ]),
        fallback: true,
      ),
      imageUploadAllowed: _optionalFlag(
        _firstValue(values, const [
          'isSellerUploadPicture',
          'allowPictureUpload',
          'isPicture',
        ]),
        fallback: true,
      ),
      values: List.unmodifiable(names),
      boundNames: List.unmodifiable([if (name.isNotEmpty) name]),
    );
  }

  factory MerchantCategorySpecification.fromJsonList(
    List<Map<String, dynamic>> values,
  ) {
    final first = MerchantCategorySpecification.fromJson(values.first);
    final names = <String>[];
    for (final value in values) {
      final parsed = MerchantCategorySpecification.fromJson(value);
      if (parsed.name.isNotEmpty && !names.contains(parsed.name)) {
        names.add(parsed.name);
      }
    }
    return MerchantCategorySpecification(
      id: first.id,
      name: first.name,
      imageRequired: first.imageRequired,
      imageUploadAllowed: first.imageUploadAllowed,
      values: first.values,
      boundNames: List.unmodifiable(names),
    );
  }

  final String id;
  final String name;
  final bool imageRequired;
  final bool imageUploadAllowed;
  final List<String> values;
  final List<String> boundNames;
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
            picture: _skuPicture(sku),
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
    this.specName = '',
    this.secondarySpecName = '',
    this.specificationCount = 1,
    this.specImageRequired = false,
    this.spuCode = '',
    this.tsinCode = '',
    this.fnskuCode = '',
    this.barcode = '',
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
  final String specName;
  final String secondarySpecName;
  final int specificationCount;
  final bool specImageRequired;
  final String spuCode;
  final String tsinCode;
  final String fnskuCode;
  final String barcode;
}

String _skuCombination(Object? values) {
  if (values is! List) return '';
  return values
      .whereType<Map>()
      .map((item) => _text(item['attrValue']).trim())
      .where((value) => value.isNotEmpty)
      .join(' / ');
}

String _skuPicture(Map<String, dynamic> values) {
  final direct = _text(values['picture']).trim();
  if (direct.isNotEmpty) return direct;
  final attributes = values['goodsSkuSaleAttrValue'];
  if (attributes is! List) return '';
  for (final item in attributes.whereType<Map>()) {
    final picture = _text(item['picture']).trim();
    if (picture.isNotEmpty) return picture;
  }
  return '';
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

String _firstText(List<Object?> values) {
  for (final value in values) {
    final text = _text(value).trim();
    if (text.isNotEmpty && text != 'null') return text;
  }
  return '';
}

bool _optionalFlag(Object? value, {required bool fallback}) {
  if (value == null) return fallback;
  return value == true ||
      value == 1 ||
      _text(value).trim().toLowerCase() == '1' ||
      _text(value).trim().toLowerCase() == 'true';
}
