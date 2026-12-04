import 'dart:convert';

import '../services/media/upload_types.dart';
import 'merchant_product.dart';

/// A model response checked before it reaches the product form.
class GeneratedProduct {
  const GeneratedProduct({
    required this.product,
    required this.json,
    this.verifiedSourceUploads = const [],
    this.sourceVideoUploads = const [],
    this.warnings = const [],
  });

  factory GeneratedProduct.fromJson(
    Map<String, dynamic> values, {
    required List<MerchantCategory> categories,
    required List<MerchantBrand> brands,
    Set<String> sourceImageUrls = const {},
    bool allowPartial = false,
  }) {
    final type = _text(values['product_type']);
    final name = _text(values['product_name']);
    if (!const ['single', 'multi'].contains(type) ||
        (!allowPartial && name.isEmpty)) {
      throw const FormatException('AI 未返回有效的商品类型和产品名称');
    }
    final description = _map(values['description']);
    if (!allowPartial && description.isEmpty) {
      throw const FormatException('AI 未返回有效的商品描述');
    }
    final rawFeatures = description['key_features'];
    final features = rawFeatures is List
        ? rawFeatures
              .whereType<String>()
              .map((item) => item.trim())
              .where((item) => item.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    if (!allowPartial &&
        (rawFeatures is! List ||
            rawFeatures.length != 5 ||
            features.length != 5)) {
      throw const FormatException('AI 返回的商品卖点格式不正确');
    }
    if (!allowPartial && description['seo_title'] is! String) {
      throw const FormatException('AI 返回的商品标题格式不正确');
    }

    final skus = <MerchantSkuDraft>[];
    final specifications = _map(
      values[type == 'single' ? 'specifications' : 'base_specifications'],
    );
    if (type == 'single') {
      final price = _map(values['price']);
      skus.add(
        MerchantSkuDraft(
          combination: _combination(specifications).isNotEmpty
              ? _combination(specifications)
              : _text(values['sku']).isNotEmpty
              ? _text(values['sku'])
              : name,
          price: _number(price['sale_CNY']),
          stock: _number(specifications['stock'] ?? values['stock']),
          code: _text(values['sku']),
          picture: _verifiedImageUrl(
            values['image_url'] ?? specifications['image_url'],
            sourceImageUrls,
          ),
        ),
      );
    } else {
      final variants = values['variants'];
      if (variants is! List || variants.isEmpty) {
        if (!allowPartial) {
          throw const FormatException('AI 未返回多规格商品的 SKU');
        }
      } else {
        for (final raw in variants) {
          if (raw is! Map) {
            if (!allowPartial) {
              throw const FormatException('AI 返回的 SKU 格式不正确');
            }
            continue;
          }
          final variant = raw.cast<String, dynamic>();
          skus.add(
            MerchantSkuDraft(
              combination: _combination(variant),
              price: _number(
                _firstValue(variant, const [
                  'sale_CNY',
                  'sale_price',
                  'salePrice',
                  'price',
                ]),
              ),
              stock: _number(_firstValue(variant, const ['stock', 'quantity'])),
              code: _firstReference(variant, const [
                'child_sku',
                'sku',
                'sku_code',
                'skuCode',
                'style_code',
                'styleCode',
                'code',
              ]),
              picture: _verifiedImageUrl(
                _firstValue(variant, const [
                  'image_url',
                  'imageUrl',
                  'picture',
                  'image',
                ]),
                sourceImageUrls,
              ),
            ),
          );
        }
      }
      final counts = <String, int>{};
      for (final sku in skus) {
        counts.update(sku.combination, (count) => count + 1, ifAbsent: () => 1);
      }
      for (var index = 0; index < skus.length; index++) {
        final sku = skus[index];
        if (counts[sku.combination]! > 1 && sku.code.isNotEmpty) {
          skus[index] = MerchantSkuDraft(
            combination: [
              sku.code,
              if (sku.combination.isNotEmpty) sku.combination,
            ].join(' / '),
            price: sku.price,
            stock: sku.stock,
            code: sku.code,
            picture: sku.picture,
          );
        }
      }
    }

    final attributes = <String, String>{};
    _flattenAttributes(_map(values['attributes']), '', attributes);
    _flattenAttributes(
      Map<String, dynamic>.from(specifications)
        ..remove('stock')
        ..remove('sku'),
      '',
      attributes,
    );
    final requestedCategoryId = _referenceId(values['category_id']);
    final requestedCategory = _text(values['category']);
    final category = categories.where(
      (item) => requestedCategoryId.isNotEmpty
          ? item.id == requestedCategoryId
          : _normalize(item.path) == _normalize(requestedCategory),
    );
    final requestedBrandId = _referenceId(values['brand_id']);
    final requestedBrand = _text(values['brand']);
    final brand = brands.where(
      (item) => requestedBrandId.isNotEmpty
          ? item.id == requestedBrandId
          : _normalize(item.name) == _normalize(requestedBrand),
    );
    final meta = _map(values['meta_info']);
    final rawKeywords = meta['keywords'] ?? meta['tags'];
    final keywords = rawKeywords is List
        ? rawKeywords.map(_text).where((value) => value.isNotEmpty).join(', ')
        : _text(rawKeywords);

    return GeneratedProduct(
      product: ProductFormSnapshot(
        productName: name,
        title: _text(description['seo_title']).isEmpty
            ? name
            : _text(description['seo_title']),
        deliveryType: 2,
        categoryPath: category.isEmpty ? '' : category.first.path,
        brandName: brand.isEmpty ? '' : brand.first.name,
        videoUrl: '',
        keywords: keywords,
        bullets: features.map((value) => '• $value').join('\n'),
        skus: List.unmodifiable(skus),
        attributes: Map.unmodifiable(attributes),
        mediaImageUrls: _imageUrls(values['carousel_images'], sourceImageUrls),
        detailImageUrls: _imageUrls(values['detail_images'], sourceImageUrls),
      ),
      json: Map.unmodifiable(values),
    );
  }

  final ProductFormSnapshot product;
  final Map<String, dynamic> json;
  final List<PickedUpload> verifiedSourceUploads;
  final List<PickedUpload> sourceVideoUploads;
  final List<String> warnings;
}

Map<String, dynamic> _map(Object? value) =>
    value is Map ? value.cast<String, dynamic>() : const {};

String _text(Object? value) => value is String ? value.trim() : '';

String _referenceId(Object? value) =>
    value is String || value is num ? value.toString().trim() : '';

String _normalize(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s*>\s*'), '>');

Object? _firstValue(Map<String, dynamic> values, List<String> keys) {
  for (final key in keys) {
    final value = values[key];
    if (value is String ? value.trim().isNotEmpty : value != null) {
      return value;
    }
  }
  return null;
}

String _firstReference(Map<String, dynamic> values, List<String> keys) {
  for (final key in keys) {
    final value = _referenceId(values[key]);
    if (value.isNotEmpty) return value;
  }
  return '';
}

/// Missing numbers remain blank in the form rather than becoming invented zeroes.
double _number(Object? value) {
  final number = value is num
      ? value.toDouble()
      : double.tryParse(value is String ? value : '');
  return number != null && number.isFinite && number >= 0 ? number : double.nan;
}

String _combination(Map<String, dynamic> values) {
  final explicit = _text(_firstValue(values, const ['variant', 'combination']));
  if (explicit.isNotEmpty) return explicit;
  final parts = [
    _text(
      _firstValue(values, const [
        'model',
        'design_name',
        'design',
        'style',
        'pattern',
        'name',
        'label',
        'spec_value',
        'value',
      ]),
    ),
    _text(values['color']),
    _text(values['size']),
  ].where((part) => part.isNotEmpty).toList();
  return parts.isEmpty
      ? _firstReference(values, const [
          'child_sku',
          'sku',
          'sku_code',
          'skuCode',
          'style_code',
          'styleCode',
          'code',
        ])
      : parts.join(' / ');
}

void _flattenAttributes(
  Map<String, dynamic> values,
  String prefix,
  Map<String, String> output,
) {
  for (final entry in values.entries) {
    final key = prefix.isEmpty ? entry.key : '$prefix.${entry.key}';
    final value = entry.value;
    if (value == null) continue;
    if (value is Map) {
      _flattenAttributes(value.cast<String, dynamic>(), key, output);
    } else if (value is List) {
      final text = value
          .where((item) => item != null)
          .map(
            (item) => item is Map || item is List ? jsonEncode(item) : '$item',
          )
          .join(', ');
      if (text.isNotEmpty) output[key] = text;
    } else if ('$value'.trim().isNotEmpty) {
      output[key] = '$value'.trim();
    }
  }
}

List<String> _imageUrls(Object? value, Set<String> allowedUrls) {
  if (value is! List) return const [];
  final urls = <String>{};
  for (final image in value) {
    if (image is! Map) continue;
    final url = _text(image['url']);
    final uri = Uri.tryParse(url);
    if (uri != null &&
        const ['https', 'http'].contains(uri.scheme) &&
        uri.host.isNotEmpty &&
        allowedUrls.contains(url)) {
      urls.add(url);
    }
  }
  return List.unmodifiable(urls);
}

String _verifiedImageUrl(Object? value, Set<String> allowedUrls) {
  final url = _text(value);
  return allowedUrls.contains(url) ? url : '';
}
