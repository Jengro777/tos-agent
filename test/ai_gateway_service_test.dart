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
              'model': 'deepseek-flash',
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
        model: 'deepseek-flash',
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
          jsonEncode({'error': '模型不在允许列表', 'upstream': 'AI Gateway BYOK'}),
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
        model: 'gpt-5.1',
      ),
      throwsA(
        isA<AiGatewayException>()
            .having((error) => error.message, 'message', '模型不在允许列表')
            .having((error) => error.upstream, 'upstream', 'AI Gateway BYOK'),
      ),
    );
  });

  test('loads provider balances through the authenticated service', () async {
    late http.Request captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'balances': {
              'openai': {
                'provider': 'openai',
                'source': 'Cloudflare AI Gateway',
                'available': true,
                'balances': [
                  {'currency': 'USD', 'amount': 12.505},
                ],
              },
              'deepseek': {
                'provider': 'deepseek',
                'source': 'DeepSeek',
                'available': true,
                'sufficient': true,
                'balances': [
                  {'currency': 'CNY', 'amount': 110},
                ],
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final balances = await service.fetchBalances(
      session: authenticatedTestStore,
    );

    expect(captured.method, 'GET');
    expect(captured.url.path, '/api/ai/balance');
    expect(captured.headers['Authorization'], 'Bearer test-access');
    expect(balances['openai']?.displayValue, r'Cloudflare AI Gateway · $12.51');
    expect(balances['deepseek']?.displayValue, 'DeepSeek · ¥110.00');
  });

  test('loads the actual provider model catalog', () async {
    late http.Request captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'providers': {
              'openai': {
                'available': true,
                'source': 'AI Gateway BYOK',
                'recommendedModels': ['gpt-5.1'],
                'models': [
                  {
                    'id': 'gpt-5.1',
                    'displayName': 'GPT-5.1',
                    'ownedBy': 'openai',
                    'inputModalities': ['text', 'image'],
                    'outputModalities': ['text'],
                  },
                ],
              },
              'deepseek': {
                'available': true,
                'source': 'DeepSeek',
                'models': [
                  {
                    'id': 'deepseek-flash',
                    'displayName': 'DeepSeek Flash',
                    'ownedBy': 'deepseek',
                    'inputModalities': ['text', 'image'],
                    'outputModalities': ['text'],
                  },
                ],
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final catalog = await service.fetchModelCatalog(
      session: authenticatedTestStore,
    );

    expect(captured.method, 'GET');
    expect(captured.url.path, '/api/ai/models');
    expect(catalog.models.map((model) => model.id), [
      'gpt-5.1',
      'deepseek-flash',
    ]);
    expect(
      catalog.providers['openai']?.recommendedModels.map((model) => model.id),
      ['gpt-5.1'],
    );
    expect(catalog.providerForModel('deepseek-flash'), 'deepseek');
  });

  test('shares one model catalog request across pages', () async {
    var requestCount = 0;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((_) async {
        requestCount++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response(
          jsonEncode({
            'providers': {
              'openai': {
                'available': true,
                'source': 'AI Gateway BYOK',
                'models': [
                  {
                    'id': 'gpt-6.1-sol',
                    'displayName': 'GPT-6.1 Sol',
                    'ownedBy': 'openai',
                    'inputModalities': ['text'],
                    'outputModalities': ['text'],
                  },
                ],
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final catalogs = await Future.wait([
      service.fetchModelCatalog(session: authenticatedTestStore),
      service.fetchModelCatalog(session: authenticatedTestStore),
    ]);

    expect(requestCount, 1);
    expect(catalogs[0].modelsFor('openai').single.id, 'gpt-6.1-sol');
    expect(identical(catalogs[0], catalogs[1]), isTrue);
  });

  test('loads Qwen models with a caller-supplied Bailian key', () async {
    late http.Request captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'providers': {
              'qwen': {
                'provider': 'qwen',
                'available': true,
                'source': '阿里云百炼 · 千问',
                'models': [
                  {
                    'id': 'qwen3.8-max',
                    'displayName': 'Qwen3.8-Max',
                    'ownedBy': 'qwen',
                    'inputModalities': ['text', 'image', 'video'],
                    'outputModalities': ['text'],
                  },
                ],
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final catalog = await service.fetchQwenModelCatalogWithApiKey(
      session: authenticatedTestStore,
      apiKey: 'sk-bailian-personal',
    );

    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/ai/models');
    expect(captured.headers['Authorization'], 'Bearer test-access');
    expect(jsonDecode(captured.body), {
      'provider': 'qwen',
      'apiKey': 'sk-bailian-personal',
    });
    expect(catalog.modelsFor('qwen').single.id, 'qwen3.8-max');
  });

  test('explains when the deployed model API predates POST support', () async {
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient(
        (_) async => http.Response(
          'Method Not Allowed',
          405,
          headers: {'content-type': 'text/plain'},
        ),
      ),
    );
    addTearDown(service.close);

    await expectLater(
      service.fetchModelCatalogWithApiKey(
        session: authenticatedTestStore,
        provider: 'qwen',
        apiKey: 'sk-bailian-personal',
      ),
      throwsA(
        isA<AiGatewayException>().having(
          (error) => error.message,
          'message',
          contains('部署最新 Cloudflare Functions'),
        ),
      ),
    );
  });

  test(
    'explains a Pages HTML fallback instead of a JSON API response',
    () async {
      final service = AiGatewayService(
        endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
        client: MockClient(
          (_) async => http.Response(
            '<!DOCTYPE html><html><body>Flutter app</body></html>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          ),
        ),
      );
      addTearDown(service.close);

      await expectLater(
        service.fetchModelCatalog(session: authenticatedTestStore),
        throwsA(
          isA<AiGatewayException>().having(
            (error) => error.message,
            'message',
            contains('模型目录接口尚未部署'),
          ),
        ),
      );
    },
  );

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
        model: 'deepseek-flash',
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

  test('uses the Responses shape when testing Qwen', () async {
    late Map<String, dynamic> captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'provider': 'qwen',
            'model': 'qwen3.8-max',
            'result': {
              'status': 'completed',
              'output': [
                {
                  'type': 'message',
                  'content': [
                    {'type': 'output_text', 'text': 'OK'},
                  ],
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

    await service.testConnection(
      session: authenticatedTestStore,
      provider: 'qwen',
      model: 'qwen3.8-max',
    );

    expect(captured['provider'], 'qwen');
    expect(captured['payload'], contains('instructions'));
    expect(captured['payload'], contains('input'));
    expect(captured['payload'], isNot(contains('messages')));
  });

  test('uses native contents when testing Gemini', () async {
    late Map<String, dynamic> captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'provider': 'gemini',
            'model': 'gemini-3.8-flash',
            'result': {
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'OK'},
                    ],
                  },
                  'finishReason': 'STOP',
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

    await service.testConnection(
      session: authenticatedTestStore,
      provider: 'gemini',
      model: 'gemini-3.8-flash',
    );

    expect(captured['provider'], 'gemini');
    final payload = captured['payload'] as Map<String, dynamic>;
    expect(payload, contains('contents'));
    expect(payload, isNot(contains('instructions')));
    expect(payload, isNot(contains('messages')));
  });

  test('queries Qwen response input items through pagination', () async {
    late http.Request captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'provider': 'qwen',
            'result': {
              'data': [
                {
                  'id': 'msg_1',
                  'role': 'user',
                  'content': [
                    {'type': 'input_text', 'text': 'Hello'},
                  ],
                },
              ],
              'last_id': 'msg_1',
              'has_more': false,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final page = await service.listQwenInputItems(
      session: authenticatedTestStore,
      responseId: 'resp_1',
      after: 'msg_0',
      limit: 10,
      order: 'asc',
    );

    expect(captured.method, 'GET');
    expect(captured.url.path, '/api/ai/input-items');
    expect(captured.url.queryParameters, {
      'responseId': 'resp_1',
      'limit': '10',
      'order': 'asc',
      'after': 'msg_0',
    });
    expect(page['last_id'], 'msg_1');
  });

  test('submits and reads a Qwen image task', () async {
    final requests = <http.Request>[];
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        requests.add(request);
        final body = request.method == 'POST'
            ? {'provider': 'qwen', 'taskId': 'task-1', 'status': 'PENDING'}
            : {
                'provider': 'qwen',
                'taskId': 'task-1',
                'status': 'SUCCEEDED',
                'urls': ['https://result.example.com/image.png'],
                'image': {
                  'base64': base64Encode([1, 2, 3]),
                  'mimeType': 'image/png',
                },
              };
        return http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final submitted = await service.submitQwenImageTask(
      session: authenticatedTestStore,
      prompt: 'A product poster',
      model: 'qwen-image-3.0-pro',
    );
    final completed = await service.fetchQwenImageTask(
      session: authenticatedTestStore,
      taskId: submitted.taskId,
    );

    expect(requests.first.url.path, '/api/ai/image-task');
    expect(jsonDecode(requests.first.body)['prompt'], 'A product poster');
    expect(requests.last.url.queryParameters['taskId'], 'task-1');
    expect(completed.isSucceeded, isTrue);
    expect(completed.image?.bytes, [1, 2, 3]);
  });

  test('submits and reads a Zhipu video task', () async {
    final requests = <http.Request>[];
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        requests.add(request);
        final body = request.method == 'POST'
            ? {'provider': 'zhipu', 'taskId': 'video-1', 'status': 'RUNNING'}
            : {
                'provider': 'zhipu',
                'taskId': 'video-1',
                'status': 'SUCCEEDED',
                'urls': ['https://cdn.bigmodel.cn/product.mp4'],
                'coverUrls': ['https://cdn.bigmodel.cn/product.jpg'],
              };
        return http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);

    final submitted = await service.submitVideoGeneration(
      session: authenticatedTestStore,
      prompt: 'A slow product orbit.',
      imageUrl: 'https://cdn.example.com/product.jpg',
      provider: 'zhipu',
    );
    final completed = await service.fetchVideoTask(
      session: authenticatedTestStore,
      taskId: submitted.taskId,
      provider: submitted.provider,
    );

    expect(requests.first.url.path, '/api/ai/video');
    final submittedBody = jsonDecode(requests.first.body) as Map;
    expect(submittedBody['prompt'], 'A slow product orbit.');
    expect(submittedBody['provider'], 'zhipu');
    expect(submittedBody['imageUrls'], ['https://cdn.example.com/product.jpg']);
    expect(requests.last.url.queryParameters['taskId'], 'video-1');
    expect(requests.last.url.queryParameters['provider'], 'zhipu');
    expect(completed.isSucceeded, isTrue);
    expect(completed.urls, ['https://cdn.bigmodel.cn/product.mp4']);
    expect(completed.coverUrls, ['https://cdn.bigmodel.cn/product.jpg']);
  });

  test('reads provider-generated video bytes', () {
    final task = AiVideoTask.fromJson({
      'provider': 'openai',
      'taskId': 'video-openai',
      'status': 'SUCCEEDED',
      'video': {'base64': 'AQID', 'mimeType': 'video/mp4'},
    });

    expect(task.provider, 'openai');
    expect(task.isSucceeded, isTrue);
    expect(task.video?.mimeType, 'video/mp4');
    expect(task.video?.bytes, [1, 2, 3]);
  });

  test('sends a Zhipu video understanding content block', () async {
    late Map<String, dynamic> captured;
    final service = AiGatewayService(
      endpoint: Uri.parse('https://tos-agent.pages.dev/api/ai/chat'),
      client: MockClient((request) async {
        captured = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'provider': 'zhipu',
            'model': 'glm-5.3-flash',
            'result': {
              'choices': [
                {
                  'finish_reason': 'stop',
                  'message': {'content': 'A product rotates on a white table.'},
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

    final reply = await service.analyzeVideo(
      session: authenticatedTestStore,
      provider: 'zhipu',
      model: 'glm-5.3-flash',
      videoUrl: 'https://cdn.example.com/product.mp4',
      prompt: 'Describe the product video.',
    );

    final payload = captured['payload'] as Map;
    final content = ((payload['messages'] as List).single as Map)['content'];
    expect(content, [
      {'type': 'text', 'text': 'Describe the product video.'},
      {
        'type': 'video_url',
        'video_url': {'url': 'https://cdn.example.com/product.mp4'},
      },
    ]);
    final choices = reply.result['choices'] as List;
    expect(
      (choices.single as Map)['message']['content'],
      'A product rotates on a white table.',
    );
  });
}
