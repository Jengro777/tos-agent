import '../../models/merchant_product.dart';

class MerchantPublishMapper {
  const MerchantPublishMapper._();

  static Map<String, dynamic> build({
    required ProductFormSnapshot product,
    required List<MerchantCategory> categories,
    required List<MerchantBrand> brands,
    required List<String> carouselImages,
    required List<String> detailImages,
    required List<Map<String, dynamic>> services,
    required List<Map<String, dynamic>> platformAttributes,
    required bool isDraft,
  }) {
    final displayName = product.productName.trim().isEmpty
        ? '未命名草稿'
        : product.productName.trim();
    final displayTitle = product.title.trim().isEmpty
        ? displayName
        : product.title.trim();
    if (!isDraft) {
      if (product.productName.isEmpty) {
        throw const FormatException('产品名称不能为空');
      }
      if (product.title.isEmpty) {
        throw const FormatException('销售标题不能为空');
      }
      if (product.specName.trim().isEmpty) {
        throw const FormatException('规格名称1不能为空');
      }
      if (product.specificationCount == 2 &&
          product.secondarySpecName.trim().isEmpty) {
        throw const FormatException('规格名称2不能为空');
      }
    }
    final category = _matchCategory(categories, product.categoryPath);
    if (category == null && !isDraft) {
      throw const FormatException('请选择真实的平台商品分类');
    }
    final brand = _matchBrand(brands, product.brandName);
    if (brand == null &&
        product.brandName != '无品牌' &&
        product.brandName != '无' &&
        !isDraft) {
      throw const FormatException('请选择真实的平台品牌');
    }
    if (carouselImages.isEmpty && !isDraft) {
      throw const FormatException('至少需要一张可上传的商品图片');
    }
    if (product.skus.isEmpty && !isDraft) {
      throw const FormatException('至少需要填写一个 SKU');
    }
    if (!isDraft) {
      for (final sku in product.skus) {
        if (sku.price <= 0) {
          throw FormatException(
            'SKU「${sku.combination.isEmpty ? '默认规格' : sku.combination}」价格必须大于 0',
          );
        }
        final parts = _skuSpecParts(sku);
        if (parts.length != product.specificationCount) {
          throw FormatException(
            product.specificationCount == 2
                ? 'SKU「${sku.combination}」必须填写两个对应的规格值，格式为“规格值1 / 规格值2”'
                : 'SKU「${sku.combination}」必须填写一个规格值',
          );
        }
        if (product.specImageRequired && sku.picture.trim().isEmpty) {
          throw FormatException(
            '分类要求规格「${product.specName}」上传图片，'
            'SKU「${sku.combination.isEmpty ? '默认规格' : sku.combination}」尚未上传规格图',
          );
        }
      }
    }

    final skuDrafts = product.skus.isEmpty && isDraft
        ? const [
            MerchantSkuDraft(
              combination: 'Default',
              price: 0,
              stock: 0,
              code: '',
            ),
          ]
        : product.skus;
    final specParts = [for (final sku in skuDrafts) _skuSpecParts(sku)];
    final dimensionCount = product.specificationCount;
    final specNames = [
      product.specName.trim().isEmpty ? '规格' : product.specName.trim(),
      if (dimensionCount > 1)
        product.secondarySpecName.trim().isEmpty
            ? '规格2'
            : product.secondarySpecName.trim(),
    ];
    final specs = <Map<String, dynamic>>[];
    for (var dimension = 0; dimension < dimensionCount; dimension++) {
      final values = <String>[];
      for (var index = 0; index < skuDrafts.length; index++) {
        final parts = specParts[index];
        final value = dimension < parts.length
            ? parts[dimension]
            : (parts.isEmpty ? 'Default' : parts.last);
        if (!values.contains(value)) values.add(value);
      }
      specs.add({
        'id': '',
        'cnSpecName': specNames[dimension],
        'enSpecName': dimension == 0
            ? 'Specification'
            : 'Option ${dimension + 1}',
        'isEdit': 1,
        'isPicture': 1,
        'isPictureUpload': dimension == 0 && product.specImageRequired ? 1 : 0,
        'isSellerUploadPicture': dimension == 0 ? 1 : 0,
        'remarks': '',
        'sort': dimension,
        'specValues': [
          for (final value in values)
            {
              'isCustom': true,
              'isChecked': 1,
              'cnName': value,
              'enName': '',
              'id': '',
              'picture': dimension == 0
                  ? _pictureForValue(skuDrafts, specParts, value)
                  : '',
              'remarks': '',
              'sort': 0,
              'specId': '',
              'isDisabled': false,
            },
        ],
      });
    }
    final skus = [
      for (var index = 0; index < skuDrafts.length; index++)
        _skuPayload(skuDrafts[index], specParts[index], specNames),
    ];

    final attrs = <Map<String, dynamic>>[];
    for (final platformAttr in platformAttributes) {
      final title = _firstText([platformAttr['title'], platformAttr['name']]);
      final required =
          _truthy(platformAttr['isRequired']) ||
          _text(platformAttr['isRequired']) == '1';
      final value = _attributeValue(product.attributes, title);
      if (required && value.isEmpty && !isDraft) {
        throw FormatException('缺少平台必填属性：$title');
      }
      if (value.isEmpty) continue;
      final params = _text(platformAttr['paramValue'])
          .split(',')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
      attrs.add({
        'id': '',
        'modelAttrId': _text(platformAttr['id']),
        'attrName': title,
        'attrValue': value,
        'title': title,
        'mode': int.tryParse(_text(platformAttr['mode'])) ?? 1,
        'isRequired': required,
        'isUnit': params.isNotEmpty,
        'unit': params.isEmpty ? '' : params.first,
        'paramValueArr': params,
      });
    }

    final servicePayload = <Map<String, dynamic>>[];
    final selectedServices = <String>[];
    for (final service in services) {
      final id = _firstText([service['id'], service['ruleId']]);
      if (id.isEmpty) continue;
      final title = _firstText([service['configTitle'], service['title'], id]);
      final required =
          _truthy(service['isRequired']) || _text(service['value']) == '1';
      if (required) selectedServices.add(id);
      servicePayload.add({
        'id': id,
        'ruleId': id,
        'configTitle': title,
        'title': title,
        'isRequired': required ? 1 : 0,
      });
    }

    final goodCode = skuDrafts.first.code.trim().isEmpty
        ? displayName
        : skuDrafts.first.code.trim();
    return {
      'id': '',
      'categoryId': category == null ? '' : _idValue(category.id),
      'goodTitle': displayTitle,
      'shortTitle': _truncate(displayName, 30),
      'goodCode': goodCode,
      'brandId': brand == null ? '' : _idValue(brand.id),
      'videoUrl': product.videoUrl,
      'carouselMapUrls': carouselImages,
      'mainPictureUrl': carouselImages.firstOrNull ?? '',
      'specs': specs,
      'skus': skus,
      'description': _descriptionHtml(product.bullets),
      'detailsPics': detailImages,
      'isCharge': 0,
      'isContainsPowder': 0,
      'isFluid': 0,
      'isHazardousArticle': 0,
      'isPorcelain': 0,
      'maxBuy': 0,
      'maxBuyCount': '',
      'countryId': '',
      'keyword': product.keywords,
      'specialPurpose': '',
      'forPeople': '1',
      'goodsType': '1',
      'deliveryType': product.deliveryType.toString(),
      'isOpenPresell': '0',
      'promisedDeliveryTime': '24',
      'stockDeductType': 1,
      'isCashDelivery': product.deliveryType == 2 ? 1 : 0,
      'transportMode': 3,
      'isFreePostage': 0,
      'servicesSelected': selectedServices,
      'services': servicePayload,
      'shippingFeeId': '',
      'attrs': attrs,
      'isDraft': isDraft ? 1 : 0,
    };
  }

  static Map<String, dynamic> _skuPayload(
    MerchantSkuDraft sku,
    List<String> parts,
    List<String> specNames,
  ) {
    return {
      'cleanVolumeHeight': 0,
      'cleanVolumeLength': 0,
      'cleanVolumeUnit': 'cm',
      'cleanVolumeWidth': 0,
      'cleanWeight': 0,
      'cleanWeightUnit': 'kg',
      'id': '',
      'internationalCode': '',
      'packingVolumeHeight': 0,
      'packingVolumeLength': 0,
      'packingVolumeUnit': 'cm',
      'packingVolumeWidth': 0,
      'packingWeight': 0,
      'packingWeightUnit': 'kg',
      'picture': sku.picture,
      'price': _formatPrice(sku.price),
      'sendVolumeHeight': 0,
      'sendVolumeLength': 0,
      'sendVolumeUnit': 'cm',
      'sendVolumeWidth': 0,
      'sendWeight': 0,
      'sendWeightUnit': 'kg',
      'skuCode': _truncate(sku.code, 30),
      'stockNum': sku.stock.isFinite ? sku.stock.toInt().toString() : '0',
      'type': 1,
      'goodsSkuSaleAttrValue': [
        for (var index = 0; index < parts.length; index++)
          {
            'attrId': '',
            'attrName': index < specNames.length ? specNames[index] : '规格',
            'attrValueId': '',
            'attrValue': parts[index],
            'picture': index == 0 ? sku.picture : '',
            'id': '',
            'skuId': '',
          },
      ],
    };
  }

  static List<String> _skuSpecParts(MerchantSkuDraft sku) {
    if (sku.combination.trim().isEmpty) return const ['Default'];
    return sku.combination
        .split(' / ')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
  }

  static String _pictureForValue(
    List<MerchantSkuDraft> skus,
    List<List<String>> specParts,
    String value,
  ) {
    for (var index = 0; index < skus.length; index++) {
      final parts = specParts[index];
      final first = parts.isEmpty ? 'Default' : parts.first;
      if (first == value && skus[index].picture.trim().isNotEmpty) {
        return skus[index].picture;
      }
    }
    return '';
  }

  static MerchantCategory? _matchCategory(
    List<MerchantCategory> categories,
    String selected,
  ) {
    final normalized = selected.trim().toLowerCase();
    for (final category in categories) {
      if (category.path.trim().toLowerCase() == normalized) return category;
    }
    for (final category in categories) {
      final leaf = category.path.split('>').last.trim().toLowerCase();
      if (leaf.isNotEmpty && normalized.endsWith(leaf)) return category;
    }
    return null;
  }

  static MerchantBrand? _matchBrand(
    List<MerchantBrand> brands,
    String selected,
  ) {
    final normalized = selected.trim().toLowerCase();
    for (final brand in brands) {
      if (brand.name.trim().toLowerCase() == normalized) return brand;
    }
    return null;
  }

  static String _attributeValue(Map<String, String> attributes, String name) {
    final normalized = name.trim().toLowerCase();
    for (final entry in attributes.entries) {
      if (entry.key.trim().toLowerCase() == normalized) return entry.value;
    }
    return '';
  }

  static String _descriptionHtml(String bullets) {
    final lines = bullets
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);
    return lines.map((line) => '<p>${_escape(line)}</p>').join();
  }

  static String _escape(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
  }

  static bool _truthy(Object? value) {
    return value == true || _text(value) == 'true';
  }

  static Object _idValue(String value) {
    return int.tryParse(value) ?? value;
  }

  static String _formatPrice(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
  }

  static String _truncate(String value, int max) {
    final runes = value.runes.toList();
    if (runes.length <= max) return value;
    return String.fromCharCodes(runes.take(max));
  }

  static String _firstText(List<Object?> values) {
    for (final value in values) {
      final text = _text(value).trim();
      if (text.isNotEmpty && text != 'null') return text;
    }
    return '';
  }

  static String _text(Object? value) => value?.toString() ?? '';
}
