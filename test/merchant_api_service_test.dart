import 'dart:convert';

import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/models/seller_account.dart';
import 'package:ai_product_publisher/services/merchant_api_service.dart';
import 'package:ai_product_publisher/services/merchant_publish_mapper.dart';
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

    expect(paths, [
      '/product/goods/seller/add',
      '/product/goods/seller/draftsUpdateGoodsInfoById',
    ]);
    expect(methods, ['POST', 'PUT']);
    expect(bodies[0]['goodTitle'], 'New Product');
    expect(bodies[1]['id'], 'draft-1');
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
          ),
        ],
        attributes: {'Material': 'ABS'},
        mediaImageUrls: [],
        detailImageUrls: [],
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
    expect((payload['attrs'] as List).single['attrValue'], 'ABS');
    expect(payload['isDraft'], 0);
    expect(payload['deliveryType'], '2');
    expect(payload['isCashDelivery'], 1);
  });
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
