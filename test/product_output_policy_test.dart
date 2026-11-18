import 'package:ai_product_publisher/models/generated_product.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/models/product_output_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'English copy permits product codes, Latin accents and unit symbols',
    () {
      expect(
        ProductOutputPolicy.violations({
          'product_name': 'Christmas Nail Stickers TH-1678',
          'attributes': {
            'size': '85 × 100 mm',
            'temperature': '20 °C',
            'finish': 'Crème white — café style',
            'detail': '5 µm; 3 g; ¥0.95; 100% adhesive',
          },
          'description': {
            'key_features': ['Apply easily', 'Choose your style'],
          },
        }),
        isEmpty,
      );
    },
  );

  for (final copy in ['雪花贴纸', 'ネイルシール', '네일 스티커', 'ملصقات', 'наклейки']) {
    test('rejects non-Latin copy "$copy"', () {
      expect(ProductOutputPolicy.violations({'product_name': copy}), [
        r'$.product_name',
      ]);
    });
  }

  test('checks nested specifications, variants, tags and image captions', () {
    expect(
      ProductOutputPolicy.violations({
        'specifications': {
          'dimension': {'label': '裸片'},
        },
        'variants': [
          {'size': '标准款'},
        ],
        'meta_info': {
          'tags': ['nail stickers', '圣诞'],
        },
        'carousel_images': [
          {'url': 'https://cdn.example.com/main.jpg', 'alt_text': '产品正面'},
        ],
        'detail_images': [
          {'title': 'サイズ', 'description': 'Product size'},
        ],
      }),
      [
        r'$.specifications.dimension.label',
        r'$.variants[0].size',
        r'$.meta_info.tags[1]',
        r'$.carousel_images[0].alt_text',
        r'$.detail_images[0].title',
      ],
    );
  });

  test('also checks attribute dictionary keys', () {
    expect(
      ProductOutputPolicy.violations({
        'attributes': {'材质': 'Adhesive'},
      }),
      [r'$.attributes.材质 (key)'],
    );
  });

  test('brand and category remain English even for Chinese catalogs', () {
    expect(
      ProductOutputPolicy.violations({'brand': '正祥', 'category': '美妆 > 美甲贴'}),
      [r'$.brand', r'$.category'],
    );
  });

  test('only schema identity positions may retain supplier identifiers', () {
    expect(
      ProductOutputPolicy.violations({
        'sku': '款号-01',
        'parent_sku': '商品-01',
        'category_id': '平台类目-01',
        'brand_id': '品牌-01',
        'variants': [
          {'child_sku': '款号-02'},
        ],
        'attributes': {'sku': '这是文案'},
      }),
      [r'$.attributes.sku'],
    );
  });

  test('real image references may have Unicode filenames', () {
    expect(
      ProductOutputPolicy.violations({
        'carousel_images': [
          {'url': 'https://cdn.example.com/商品.jpg'},
        ],
        'detail_images': [
          {'url': 'http://cdn.example.com/详情.jpg'},
        ],
        'variants': [
          {'image_url': 'https://cdn.example.com/款式.png'},
        ],
      }),
      isEmpty,
    );
  });

  test('URL exemption cannot hide copy or skip unrelated nested fields', () {
    expect(
      ProductOutputPolicy.violations({
        'carousel_images': [
          {'url': '这是图片'},
          {'url': 'https://cdn.example.com/图.jpg 中文说明'},
        ],
        'attributes': {'url': 'https://cdn.example.com/中文说明'},
        'meta_info': {'link': '中文说明'},
      }),
      [
        r'$.carousel_images[0].url',
        r'$.carousel_images[1].url',
        r'$.attributes.url',
        r'$.meta_info.link',
      ],
    );
  });

  test('validation reports field paths instead of returning invalid copy', () {
    expect(
      () => ProductOutputPolicy.validateEnglishCopy({
        'description': {'seo_title': '圣诞贴纸'},
      }),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains(r'$.description.seo_title'),
        ),
      ),
    );
  });

  test('English output resolves original platform names by catalog IDs', () {
    final listing = _listing()
      ..['category_id'] = 'nail-category'
      ..['brand_id'] = 'nail-brand';
    final generated = GeneratedProduct.fromJson(
      listing,
      categories: _categories,
      brands: _brands,
    );
    ProductOutputPolicy.validateEnglishCopy(generated.json);
    expect(generated.product.categoryPath, '美妆 > 美甲 > 美甲贴纸');
    expect(generated.product.brandName, '正祥');
    expect(generated.json['category'], 'Beauty > Nail Art > Nail Stickers');
    expect(generated.json['brand'], 'Zhengxiang');
  });

  test(
    'unknown supplied catalog IDs cannot fall back to a coincidental name',
    () {
      final listing = _listing()
        ..['category_id'] = 'unknown'
        ..['brand_id'] = 'unknown'
        ..['category'] = '美妆 > 美甲 > 美甲贴纸'
        ..['brand'] = '正祥';
      final generated = GeneratedProduct.fromJson(
        listing,
        categories: _categories,
        brands: _brands,
      );
      expect(generated.product.categoryPath, isEmpty);
      expect(generated.product.brandName, isEmpty);
    },
  );

  test('numeric catalog IDs match platform string IDs', () {
    final listing = _listing()
      ..['category_id'] = 44
      ..['brand_id'] = 7;
    final generated = GeneratedProduct.fromJson(
      listing,
      categories: const [MerchantCategory(id: '44', path: '美妆 > 美甲贴纸')],
      brands: const [MerchantBrand(id: '7', name: '正祥')],
    );
    expect(generated.product.categoryPath, '美妆 > 美甲贴纸');
    expect(generated.product.brandName, '正祥');
  });
}

const _categories = [
  MerchantCategory(id: 'nail-category', path: '美妆 > 美甲 > 美甲贴纸'),
];
const _brands = [MerchantBrand(id: 'nail-brand', name: '正祥')];

Map<String, dynamic> _listing() => {
  'product_type': 'single',
  'product_name': 'Christmas Snowflake Nail Stickers',
  'sku': 'TH-1678',
  'category': 'Beauty > Nail Art > Nail Stickers',
  'brand': 'Zhengxiang',
  'specifications': {'size': '85 × 100 mm'},
  'attributes': {'finish': 'Silver foil'},
  'price': {'sale_CNY': 0.95},
  'description': {
    'seo_title': 'Silver Foil Christmas Snowflake Nail Stickers',
    'key_features': [
      'Apply easily',
      'Silver foil finish',
      'Snowflake patterns',
      'DIY nail art',
      'Choose your style',
    ],
  },
  'meta_info': {
    'tags': ['nail stickers'],
  },
  'carousel_images': <Object>[],
  'detail_images': <Object>[],
};
