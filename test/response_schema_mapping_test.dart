import 'package:ai_product_publisher/models/generated_product.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:flutter_test/flutter_test.dart';

const _categories = [
  MerchantCategory(
    id: '44',
    path: 'Electronics > Headphones > Wireless Headphones',
  ),
];
const _brands = [MerchantBrand(id: '7', name: 'SoundMax')];
const _imageUrls = {
  'https://cdn.example.com/main.jpg',
  'https://cdn.example.com/detail.jpg',
};

Map<String, dynamic> _description() => {
  'seo_title': 'SoundMax Wireless Bluetooth Headphones',
  'short_description': 'Wireless headphones for everyday listening.',
  'key_features': [
    'Comfortable fit',
    'Wireless listening',
    'Clear calls',
    'Foldable design',
    'Choice of colors',
  ],
  'full_description': 'SoundMax wireless Bluetooth headphones.',
};

void main() {
  test('single-SKU response schema fields map into the product form', () {
    final generated = GeneratedProduct.fromJson(
      {
        'product_type': 'single',
        'product_name': 'SoundMax Wireless Headphones',
        'sku': 'SM-WH-BLK',
        'brand': 'SoundMax',
        'brand_id': '7',
        'category': 'Wireless Headphones',
        'category_id': '44',
        'specifications': {
          'material': 'ABS + Protein Leather',
          'color': 'Black',
          'stock': 500,
        },
        'attributes': {'style': 'Modern'},
        'price': {'sale_CNY': 299},
        'description': _description(),
        'carousel_images': [
          {
            'order': 1,
            'url': 'https://cdn.example.com/main.jpg',
            'alt_text': 'Main view',
            'focus_keyword': 'wireless headphones',
          },
        ],
        'detail_images': [
          {
            'order': 1,
            'type': 'detail',
            'url': 'https://cdn.example.com/detail.jpg',
            'title': 'Product detail',
            'description': 'Headphone detail view.',
          },
        ],
        'meta_info': {
          'tags': ['wireless headphones', 'SoundMax'],
        },
      },
      categories: _categories,
      brands: _brands,
      sourceImageUrls: _imageUrls,
    );

    final product = generated.product;
    expect(product.productName, 'SoundMax Wireless Headphones');
    expect(product.title, 'SoundMax Wireless Bluetooth Headphones');
    expect(product.categoryPath, _categories.single.path);
    expect(product.brandName, 'SoundMax');
    expect(product.skus.single.code, 'SM-WH-BLK');
    expect(product.skus.single.price, 299);
    expect(product.skus.single.stock, 500);
    expect(product.attributes['material'], 'ABS + Protein Leather');
    expect(product.keywords, 'wireless headphones, SoundMax');
    expect(product.mediaImageUrls, ['https://cdn.example.com/main.jpg']);
    expect(product.detailImageUrls, ['https://cdn.example.com/detail.jpg']);
  });

  test('multi-SKU response schema fields map into the product form', () {
    final generated = GeneratedProduct.fromJson(
      {
        'product_type': 'multi',
        'product_name': 'SoundMax Wireless Bluetooth Headphones',
        'parent_sku': 'SM-WH',
        'brand': 'SoundMax',
        'brand_id': '7',
        'category': 'Wireless Headphones',
        'category_id': '44',
        'variant_type': 'color_only',
        'variant_dimensions': {
          'colors': [
            {'name': 'Black', 'hex': '#000000'},
            {'name': 'White', 'hex': '#FFFFFF'},
          ],
          'sizes': <Object>[],
        },
        'base_specifications': {'material': 'ABS + Protein Leather'},
        'attributes': {'style': 'Modern'},
        'price_range': {'sale_CNY_min': 299, 'sale_CNY_max': 319},
        'variants': [
          {
            'child_sku': 'SM-WH-BLK',
            'color': 'Black',
            'size': 'Standard',
            'sale_CNY': 299,
            'stock': 500,
            'image_url': 'https://cdn.example.com/main.jpg',
          },
          {
            'child_sku': 'SM-WH-WHT',
            'color': 'White',
            'size': 'Standard',
            'sale_CNY': 319,
            'stock': 420,
          },
        ],
        'description': _description(),
        'carousel_images': [
          {
            'order': 1,
            'url': 'https://cdn.example.com/main.jpg',
            'alt_text': 'Main view',
            'focus_keyword': 'wireless headphones',
          },
        ],
        'detail_images': [
          {
            'order': 1,
            'type': 'detail',
            'url': 'https://cdn.example.com/detail.jpg',
            'title': 'Product detail',
            'description': 'Headphone detail view.',
          },
        ],
        'meta_info': {
          'tags': ['wireless headphones', 'SoundMax'],
        },
      },
      categories: _categories,
      brands: _brands,
      sourceImageUrls: _imageUrls,
    );

    final product = generated.product;
    expect(product.skus, hasLength(2));
    expect(product.skus.first.code, 'SM-WH-BLK');
    expect(product.skus.first.combination, 'Black / Standard');
    expect(product.skus.first.price, 299);
    expect(product.skus.first.stock, 500);
    expect(product.skus.first.picture, 'https://cdn.example.com/main.jpg');
    expect(product.skus.last.code, 'SM-WH-WHT');
    expect(product.skus.last.price, 319);
    expect(product.skus.last.stock, 420);
    expect(product.mediaImageUrls, ['https://cdn.example.com/main.jpg']);
    expect(product.detailImageUrls, ['https://cdn.example.com/detail.jpg']);
  });

  test('design variants map aliases into visible SKU values and codes', () {
    final generated = GeneratedProduct.fromJson(
      {
        'product_type': 'multi',
        'product_name': 'Christmas Snowflake Nail Stickers',
        'parent_sku': 'TH-SERIES',
        'brand': 'SoundMax',
        'brand_id': '7',
        'category': 'Wireless Headphones',
        'category_id': '44',
        'variant_type': 'design_only',
        'variant_dimensions': {
          'designs': ['Christmas mix', 'Silver snowflake'],
        },
        'base_specifications': {'size': '85 x 100 mm'},
        'attributes': <String, dynamic>{},
        'price_range': {'sale_CNY_min': 0.95, 'sale_CNY_max': 0.95},
        'variants': [
          {
            'sku_code': 'TH-1678',
            'design_name': 'Christmas mix',
            'size': '85 x 100 mm',
            'price': 0.95,
            'stock': 12,
            'picture': 'https://cdn.example.com/main.jpg',
          },
          {
            'style_code': 'TH-1679',
            'style': 'Silver snowflake',
            'size': '85 x 100 mm',
            'price': 0.95,
            'image': 'https://cdn.example.com/detail.jpg',
          },
        ],
        'description': _description(),
        'carousel_images': <Object>[],
        'detail_images': <Object>[],
        'meta_info': {'tags': <Object>[]},
      },
      categories: _categories,
      brands: _brands,
      sourceImageUrls: _imageUrls,
    );

    expect(generated.product.skus.map((sku) => sku.code), [
      'TH-1678',
      'TH-1679',
    ]);
    expect(generated.product.skus.map((sku) => sku.combination), [
      'Christmas mix / 85 x 100 mm',
      'Silver snowflake / 85 x 100 mm',
    ]);
    expect(generated.product.skus.first.price, 0.95);
    expect(generated.product.skus.first.stock, 12);
    expect(generated.product.skus.first.picture, _imageUrls.first);
    expect(generated.product.skus.last.picture, _imageUrls.last);
  });
}
