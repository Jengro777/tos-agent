import 'dart:convert';
import 'dart:typed_data';

import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant/merchant_api_service.dart';
import 'package:ai_product_publisher/services/merchant/merchant_publish_mapper.dart';
import 'package:ai_product_publisher/services/media/upload_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('loads real draft and pending-review query endpoints', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'code': 0,
          'data': {
            'records': [
              {
                'id': '101',
                'goodTitle': 'SoundMax Headphones',
                'tsin': 'TSIN-101',
                'categoryName': 'Electronics > Audio',
                'minPrice': '29',
                'maxPrice': '39',
                'stock': 12,
                'updateTime': '2026-11-16 10:00:00',
                'examineStatus': 1,
              },
            ],
            'total': 1,
          },
        }),
        200,
      );
    });
    final service = MerchantApiService(session: _session(), client: client);

    final drafts = await service.loadDrafts();
    final reviews = await service.loadPendingReview();

    expect(requests[0].url.path, '/product/goods/seller/draft/query');
    expect(requests[1].url.path, '/product/goods/seller/check/query');
    expect(requests[0].url.queryParameters['pageNum'], '1');
    expect(requests[0].url.queryParameters['pageSize'], '20');
    expect(drafts.single.title, 'SoundMax Headphones');
    expect(drafts.single.price, '¥29 - 39');
    expect(reviews.single.reviewStage, '平台审核');
  });

  test('loads a draft detail with editable product fields', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/product/goods/seller/get/examine/draft-1');
      return http.Response(
        jsonEncode({
          'code': 0,
          'data': {
            'id': 'draft-1',
            'categoryId': 44,
            'brandId': 7,
            'goodTitle': 'SoundMax Wireless Headphones',
            'shortTitle': 'SoundMax Headphones',
            'deliveryType': 1,
            'keyword': 'wireless headphones',
            'description': '<p>Noise cancelling</p><p>40-hour battery</p>',
            'carouselMapUrls': [
              {'imgUrl': 'https://cdn.example.com/main.jpg'},
            ],
            'detailsPics': [
              {'url': 'https://cdn.example.com/detail.jpg'},
            ],
            'attrs': [
              {'attrName': 'Material', 'attrValue': 'ABS'},
            ],
            'skus': [
              {
                'price': '299',
                'stockNum': '500',
                'skuCode': 'SM-BLK',
                'picture': 'https://cdn.example.com/black-spec.jpg',
                'goodsSkuSaleAttrValue': [
                  {
                    'attrValue': 'Black',
                    'picture': 'https://cdn.example.com/black-spec.jpg',
                  },
                ],
              },
            ],
          },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final service = MerchantApiService(session: _session(), client: client);

    final detail = await service.loadDraftDetail('draft-1');

    expect(detail.productName, 'SoundMax Headphones');
    expect(detail.title, 'SoundMax Wireless Headphones');
    expect(detail.categoryId, '44');
    expect(detail.brandId, '7');
    expect(detail.bullets, 'Noise cancelling\n40-hour battery');
    expect(detail.skus.single.combination, 'Black');
    expect(detail.skus.single.price, 299);
    expect(
      detail.skus.single.picture,
      'https://cdn.example.com/black-spec.jpg',
    );
    expect(detail.attributes['Material'], 'ABS');
    expect(detail.mediaImageUrls.single, 'https://cdn.example.com/main.jpg');
  });

  test('submits and updates products on merchant backend endpoints', () async {
    final methods = <String>[];
    final paths = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      methods.add(request.method);
      paths.add(request.url.path);
      bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(jsonEncode({'code': 0, 'msg': 'ok'}), 200);
    });
    final service = MerchantApiService(session: _session(), client: client);

    await service.submitProduct({'goodTitle': 'New Product', 'isDraft': 0});
    await service.updateDraft('draft-1', {
      'goodTitle': 'Draft Product',
      'isDraft': 1,
    });
    await service.submitDraftForReview('draft-1', {
      'goodTitle': 'Draft Product',
      'isDraft': 0,
    });

    expect(paths, [
      '/product/goods/seller/add',
      '/product/goods/seller/draftsUpdateGoodsInfoById',
      '/product/goods/seller/updateById',
    ]);
    expect(methods, ['POST', 'PUT', 'PUT']);
    expect(bodies[0]['goodTitle'], 'New Product');
    expect(bodies[1]['id'], 'draft-1');
    expect(bodies[2]['id'], 'draft-1');
    expect(bodies[2]['isDraft'], 0);
  });

  test('loads commission percentage and trade VAT for a category', () async {
    final paths = <String>[];
    final client = MockClient((request) async {
      paths.add(request.url.path);
      final data = request.url.path.contains('/commission/percentage/')
          ? 10
          : {'localTradeVat': 5, 'crossborderTradeVat': '1%'};
      return http.Response(jsonEncode({'code': 0, 'data': data}), 200);
    });
    final service = MerchantApiService(session: _session(), client: client);

    final rate = await service.loadCategoryRate('44');

    expect(paths, [
      '/product/category/get/commission/percentage/44',
      '/product/category/findByCategoryId/44',
    ]);
    expect(rate.commissionPercentage, 10);
    expect(rate.localTradeVat, 5);
    expect(rate.crossborderTradeVat, 1);
  });

  test('loads the category specification image rule', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'code': 0,
            'data': [
              {
                'id': 'spec-color',
                'cnSpecName': '颜色',
                'isPictureUpload': 1,
                'isSellerUploadPicture': 1,
                'specValues': [
                  {'cnName': 'Black'},
                  {'cnName': 'White'},
                ],
              },
              {
                'id': 'spec-size',
                'cnSpecName': '尺寸',
                'isPictureUpload': 0,
                'isSellerUploadPicture': 1,
                'specValues': [
                  {'cnName': 'S'},
                  {'cnName': 'M'},
                ],
              },
            ],
          }),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final service = MerchantApiService(session: _session(), client: client);

    final specification = await service.loadCategorySpecification('44');

    expect(
      captured.url.path,
      '/product/mmsGoodsSpecModel/seller/listGoodsSpecModelByCategoryId',
    );
    expect(captured.url.queryParameters['categoryId'], '44');
    expect(specification?.name, '颜色');
    expect(specification?.imageRequired, isTrue);
    expect(specification?.imageUploadAllowed, isTrue);
    expect(specification?.values, ['Black', 'White']);
    expect(specification?.boundNames, ['颜色', '尺寸']);
  });

  test('builds the merchant add payload from the editable product form', () {
    final payload = MerchantPublishMapper.build(
      product: const ProductFormSnapshot(
        productName: 'Wireless Headphones',
        title: 'Wireless Bluetooth Headphones with Noise Cancelling',
        deliveryType: 2,
        categoryPath: 'Electronics > Audio > Headphones',
        brandName: 'SoundMax',
        videoUrl: '',
        keywords: 'wireless headphones',
        bullets: '• Long battery life\n• Clear calls',
        skus: [
          MerchantSkuDraft(
            combination: 'Black',
            price: 29,
            stock: 20,
            code: 'SM-BLK',
            picture: 'https://cdn.example.com/black-spec.jpg',
          ),
        ],
        attributes: {'Material': 'ABS'},
        mediaImageUrls: [],
        detailImageUrls: [],
        specName: '颜色',
        specImageRequired: true,
      ),
      categories: const [
        MerchantCategory(id: '44', path: 'Electronics > Audio > Headphones'),
      ],
      brands: const [MerchantBrand(id: '7', name: 'SoundMax')],
      carouselImages: const ['https://cdn.example.com/main.jpg'],
      detailImages: const [],
      services: const [],
      platformAttributes: [
        {
          'id': 'attr-1',
          'title': 'Material',
          'mode': 1,
          'isRequired': 1,
          'paramValue': 'ABS,Leather',
        },
      ],
      isDraft: false,
    );

    expect(payload['categoryId'], 44);
    expect(payload['brandId'], 7);
    expect(payload['goodTitle'], contains('Noise Cancelling'));
    expect(payload['mainPictureUrl'], 'https://cdn.example.com/main.jpg');
    expect((payload['skus'] as List).single['price'], '29');
    expect(
      (payload['skus'] as List).single['picture'],
      'https://cdn.example.com/black-spec.jpg',
    );
    expect(
      (((payload['skus'] as List).single as Map)['goodsSkuSaleAttrValue']
              as List)
          .single['picture'],
      'https://cdn.example.com/black-spec.jpg',
    );
    expect(
      ((payload['specs'] as List).single['specValues'] as List)
          .single['picture'],
      'https://cdn.example.com/black-spec.jpg',
    );
    expect((payload['attrs'] as List).single['attrValue'], 'ABS');
    expect(payload['isDraft'], 0);
    expect(payload['deliveryType'], '2');
    expect(payload['isCashDelivery'], 1);
  });

  test('allows an incomplete draft to be saved for later completion', () {
    final payload = MerchantPublishMapper.build(
      product: const ProductFormSnapshot(
        productName: '',
        title: '',
        deliveryType: 2,
        categoryPath: '',
        brandName: '',
        videoUrl: '',
        keywords: '',
        bullets: '',
        skus: [],
        attributes: {},
        mediaImageUrls: [],
        detailImageUrls: [],
      ),
      categories: const [],
      brands: const [],
      carouselImages: const [],
      detailImages: const [],
      services: const [],
      platformAttributes: const [],
      isDraft: true,
    );

    expect(payload['isDraft'], 1);
    expect(payload['goodTitle'], '未命名草稿');
    expect(payload['shortTitle'], '未命名草稿');
    expect(payload['categoryId'], '');
    expect(payload['brandId'], '');
    expect(payload['mainPictureUrl'], '');
    expect(payload['skus'], hasLength(1));
    expect((payload['skus'] as List).single['price'], '0');
    expect((payload['skus'] as List).single['stockNum'], '0');
  });

  test('maps the no-brand default without selecting a platform brand', () {
    final payload = MerchantPublishMapper.build(
      product: const ProductFormSnapshot(
        productName: 'Unbranded Product',
        title: 'Unbranded Product for Daily Use',
        deliveryType: 2,
        categoryPath: 'Home > Storage',
        brandName: '无',
        videoUrl: '',
        keywords: '',
        bullets: '',
        skus: [
          MerchantSkuDraft(
            combination: 'Default',
            price: 10,
            stock: 1,
            code: 'UNBRANDED-1',
          ),
        ],
        attributes: {},
        mediaImageUrls: [],
        detailImageUrls: [],
        specName: '规格',
      ),
      categories: const [MerchantCategory(id: '88', path: 'Home > Storage')],
      brands: const [MerchantBrand(id: '7', name: 'SoundMax')],
      carouselImages: const ['https://cdn.example.com/main.jpg'],
      detailImages: const [],
      services: const [],
      platformAttributes: const [],
      isDraft: false,
    );

    expect(payload['brandId'], '');
  });

  test('maps two dimensions and their first-dimension images', () {
    final payload = MerchantPublishMapper.build(
      product: const ProductFormSnapshot(
        productName: 'Cotton T-Shirt',
        title: 'Cotton T-Shirt for Everyday Wear',
        deliveryType: 2,
        categoryPath: 'Apparel > T-Shirts',
        brandName: 'SoundMax',
        videoUrl: '',
        keywords: 'cotton t-shirt',
        bullets: 'Soft cotton',
        skus: [
          MerchantSkuDraft(
            combination: 'Black / S',
            price: 19,
            stock: 4,
            code: 'TS-BLK-S',
            picture: 'https://cdn.example.com/black.png',
          ),
          MerchantSkuDraft(
            combination: 'Black / M',
            price: 19,
            stock: 5,
            code: 'TS-BLK-M',
            picture: 'https://cdn.example.com/black.png',
          ),
          MerchantSkuDraft(
            combination: 'White / S',
            price: 19,
            stock: 6,
            code: 'TS-WHT-S',
            picture: 'https://cdn.example.com/white.png',
          ),
        ],
        attributes: {},
        mediaImageUrls: [],
        detailImageUrls: [],
        specName: 'Color',
        secondarySpecName: 'Size',
        specificationCount: 2,
        specImageRequired: true,
      ),
      categories: const [
        MerchantCategory(id: '22', path: 'Apparel > T-Shirts'),
      ],
      brands: const [MerchantBrand(id: '7', name: 'SoundMax')],
      carouselImages: const ['https://cdn.example.com/main.jpg'],
      detailImages: const [],
      services: const [],
      platformAttributes: const [],
      isDraft: false,
    );

    final specs = payload['specs'] as List;
    expect(specs, hasLength(2));
    expect(specs[0]['cnSpecName'], 'Color');
    expect(specs[0]['isPictureUpload'], 1);
    expect((specs[0]['specValues'] as List).map((value) => value['picture']), [
      'https://cdn.example.com/black.png',
      'https://cdn.example.com/white.png',
    ]);
    expect(specs[1]['cnSpecName'], 'Size');
    final firstSku = (payload['skus'] as List).first as Map;
    expect(
      (firstSku['goodsSkuSaleAttrValue'] as List).map(
        (value) => value['attrValue'],
      ),
      ['Black', 'S'],
    );
  });

  test('rejects incomplete product data before submission', () {
    expect(
      () => _buildValidatedProduct(productName: ''),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          '产品名称不能为空',
        ),
      ),
    );
    expect(
      () => _buildValidatedProduct(carouselImages: const []),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          '至少需要一张可上传的商品图片',
        ),
      ),
    );
    expect(
      () => _buildValidatedProduct(price: 0),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('价格必须大于 0'),
        ),
      ),
    );
    expect(
      () => _buildValidatedProduct(requireSpecImage: true),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('尚未上传规格图'),
        ),
      ),
    );
    expect(
      () => _buildValidatedProduct(specificationCount: 2),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('必须填写两个对应的规格值'),
        ),
      ),
    );
  });

  test('uploads provider-generated video with a video MIME type', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'code': 0,
          'data': 'https://cdn.example.com/generated-video.mp4',
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final service = MerchantApiService(session: _session(), client: client);
    final bytes = Uint8List.fromList([0, 1, 2, 3]);

    final url = await service.uploadProductVideo(
      PickedUpload(
        name: 'generated-video.mp4',
        size: bytes.length,
        kind: UploadKind.video,
        bytes: bytes,
      ),
    );

    expect(url, 'https://cdn.example.com/generated-video.mp4');
    expect(
      captured.url.path,
      '/admin/ums/seller/create/object/product-pic-bucket/product_pic',
    );
    expect(captured.headers['content-type'], contains('multipart/form-data'));
    final multipart = latin1.decode(captured.bodyBytes);
    expect(multipart, contains('filename="generated-video.mp4"'));
    expect(multipart.toLowerCase(), contains('content-type: video/mp4'));
  });
}

Map<String, dynamic> _buildValidatedProduct({
  String productName = 'Wireless Headphones',
  List<String> carouselImages = const ['https://cdn.example.com/main.jpg'],
  double price = 29,
  bool requireSpecImage = false,
  int specificationCount = 1,
}) {
  return MerchantPublishMapper.build(
    product: ProductFormSnapshot(
      productName: productName,
      title: 'Wireless Bluetooth Headphones',
      deliveryType: 2,
      categoryPath: 'Electronics > Audio > Headphones',
      brandName: 'SoundMax',
      videoUrl: '',
      keywords: 'wireless headphones',
      bullets: 'Long battery life',
      skus: [
        MerchantSkuDraft(
          combination: 'Black',
          price: price,
          stock: 20,
          code: 'SM-BLK',
        ),
      ],
      attributes: const {'Material': 'ABS'},
      mediaImageUrls: const [],
      detailImageUrls: const [],
      specName: '颜色',
      secondarySpecName: '尺寸',
      specificationCount: specificationCount,
      specImageRequired: requireSpecImage,
    ),
    categories: const [
      MerchantCategory(id: '44', path: 'Electronics > Audio > Headphones'),
    ],
    brands: const [MerchantBrand(id: '7', name: 'SoundMax')],
    carouselImages: carouselImages,
    detailImages: const [],
    services: const [],
    platformAttributes: const [],
    isDraft: false,
  );
}

SellerSession _session() {
  return SellerSession(
    username: 'tos123',
    site: 'ghana',
    environment: SellerEnvironment.test,
    token: SellerToken(
      accessToken: 'access',
      refreshToken: 'refresh',
      tokenType: 'Bearer',
      scope: 'seller_server',
      expiresIn: 3600,
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    ),
  );
}
