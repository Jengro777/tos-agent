import 'dart:convert';

import 'package:ai_product_publisher/models/ai_optimization.dart';
import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/ai/ai_optimization_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

void main() {
  test(
    'sends a structured assistant request and filters out-of-scope fields',
    () async {
      Map<String, dynamic>? requestBody;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          requestBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'provider': 'openai',
              'model': 'gpt-5.1',
              'requestId': 'optimization-test',
              'result': {
                'status': 'completed',
                'output': [
                  {
                    'type': 'message',
                    'content': [
                      {
                        'type': 'output_text',
                        'text': jsonEncode({
                          'status': 'success',
                          'target': '产品名称与标题',
                          'summary': 'Updated the selected copy.',
                          'changes': [
                            {
                              'field': 'title',
                              'before': '',
                              'after': 'SoundMax Wireless Headphones',
                              'reason': 'Adds the product type.',
                            },
                            {
                              'field': 'bullets',
                              'before': '',
                              'after': 'Out of scope',
                              'reason': 'Must be filtered.',
                            },
                          ],
                          'warnings': <String>[],
                        }),
                      },
                    ],
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final result = await AiOptimizationService(gateway: gateway).optimize(
        session: authenticatedTestStore,
        model: 'gpt-5.1',
        provider: 'OpenAI',
        context: AiChatContext.product,
        target: AiEditTarget.productName,
        userPrompt: '优化产品名称和标题',
        systemPrompt: 'Only change the selected product fields.',
        product: const ProductFormSnapshot(
          productName: '',
          title: '',
          deliveryType: 1,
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
        sourceMaterial: 'SoundMax wireless headphones with 40-hour battery.',
        sourceUploads: const [],
        categories: const [
          MerchantCategory(id: '44', path: '数码产品 > 耳机 > 无线耳机'),
        ],
        brands: const [MerchantBrand(id: '7', name: 'SoundMax')],
      );

      expect(requestBody?['provider'], 'openai');
      expect(requestBody?['model'], 'gpt-5.1');
      final payload = requestBody?['payload'] as Map<String, dynamic>;
      final format = (payload['text'] as Map)['format'] as Map;
      expect(format['name'], 'optimization_assistant_response');
      expect(format['type'], 'json_schema');
      final input =
          jsonDecode(payload['input'] as String) as Map<String, dynamic>;
      expect(input['selected_target'], '产品名称与标题');
      expect(input['allowed_changes'], [
        {'field': 'product_name', 'label': '产品名称'},
        {'field': 'title', 'label': '销售标题'},
      ]);

      expect(result.changes.map((change) => change.field), ['title']);
      expect(result.changes.single.after, 'SoundMax Wireless Headphones');
      expect(result.warnings.single, contains('bullets'));
    },
  );
}
