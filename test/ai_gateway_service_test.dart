import 'dart:convert';

import 'package:ai_product_publisher/services/ai_gateway_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

void main() {
  test(
    'sends the seller token without exposing provider credentials',
    () async {
      late http.Request captured;
      final service = AiGatewayService(
        endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'provider': 'deepseek',
              'model': 'DeepSeek Flash',
              'requestId': 'request-123',
              'result': {
                'choices': [
                  {
                    'message': {'content': 'OK'},
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(service.close);

      final reply = await service.testConnection(
        session: authenticatedTestStore,
        provider: 'deepseek',
        model: 'DeepSeek Flash',
      );

      expect(captured.url.path, '/api/ai/chat');
      expect(captured.headers['Authorization'], 'Bearer test-access');
      expect(captured.body, isNot(contains('sk-')));
      expect(reply.requestId, 'request-123');
      expect(reply.result['choices'], isA<List<dynamic>>());
    },
  );

  test('surfaces Worker errors to the model page', () async {
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': '模型不在允许列表'}),
          400,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    addTearDown(service.close);

    await expectLater(
      service.testConnection(
        session: authenticatedTestStore,
        provider: 'openai',
        model: 'GPT-6.1 Terra',
      ),
      throwsA(
        isA<AiGatewayException>().having(
          (error) => error.message,
          'message',
          '模型不在允许列表',
        ),
      ),
    );
  });

  test('marks an unauthorized gateway response as a session error', () async {
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': '店铺登录状态无效，请重新登录后再试'}),
          401,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    addTearDown(service.close);

    await expectLater(
      service.testConnection(
        session: authenticatedTestStore,
        provider: 'deepseek',
        model: 'DeepSeek Flash',
      ),
      throwsA(
        isA<AiGatewayException>()
            .having((error) => error.message, 'message', '店铺登录状态无效，请重新登录后再试')
            .having(
              (error) => error.isAuthenticationError,
              'isAuthenticationError',
              isTrue,
            ),
      ),
    );
  });

  test('generates and decodes a SKU specification image', () async {
    late http.Request captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'image': {
              'base64': base64Encode([0x89, 0x50, 0x4e, 0x47]),
              'mimeType': 'image/png',
              'revisedPrompt': 'Clean black variant thumbnail',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final image = await service.generateImage(
      session: authenticatedTestStore,
      prompt: 'Generate a black headphone variant thumbnail.',
      referenceImageUrl: 'https://cdn.example.com/product.jpg',
    );

    expect(captured.url.path, '/api/ai/image');
    expect(captured.headers['Authorization'], 'Bearer test-access');
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body['prompt'], contains('black headphone'));
    expect(body['referenceImageUrl'], 'https://cdn.example.com/product.jpg');
    expect(image.bytes, [0x89, 0x50, 0x4e, 0x47]);
    expect(image.mimeType, 'image/png');
    expect(image.revisedPrompt, 'Clean black variant thumbnail');
  });
}
