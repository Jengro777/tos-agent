import 'dart:convert';

import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/ai/product_grounding_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

void main() {
  test('accepts audit JSON wrapped in a Markdown code block', () async {
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'result': {
              'choices': [
                {
                  'finish_reason': 'stop',
                  'message': {
                    'content':
                        '```json\n'
                        '${jsonEncode({'matches_source': true, 'category_matches_source': true, 'confidence': 'medium', 'issues': <String>[], 'invalid_paths': <String>[]})}\n'
                        '```',
                  },
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(gateway.close);

    final audit = await ProductGroundingService(gateway: gateway).audit(
      session: authenticatedTestStore,
      model: 'glm-5.3-flash',
      provider: 'zhipu',
      sourceMaterial: 'A silver snowflake nail sticker.',
      images: const [],
      listing: const {'product_name': 'Silver Snowflake Nail Sticker'},
    );

    expect(audit.isSafeToUse, isTrue);
  });

  test('gives DeepSeek enough output budget for the audit', () async {
    for (final model in ['deepseek-flash', 'deepseek-v4-pro']) {
      late Map<String, dynamic> captured;
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((request) async {
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'result': {
                'choices': [
                  {
                    'finish_reason': 'stop',
                    'message': {
                      'content': jsonEncode({
                        'matches_source': true,
                        'category_matches_source': true,
                        'confidence': 'high',
                        'issues': <String>[],
                        'invalid_paths': <String>[],
                      }),
                    },
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(gateway.close);

      await ProductGroundingService(gateway: gateway).audit(
        session: authenticatedTestStore,
        model: model,
        provider: 'deepseek',
        sourceMaterial: 'A silver snowflake nail sticker.',
        images: const [],
        listing: const {'product_name': 'Silver Snowflake Nail Sticker'},
      );

      expect(captured['model'], model);
      expect(captured['maxOutputTokens'], 6000);
    }
  });

  test('gives Qwen enough output budget for the audit', () async {
    late Map<String, dynamic> captured;
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((request) async {
        captured = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'result': {
              'status': 'completed',
              'output': [
                {
                  'type': 'message',
                  'status': 'completed',
                  'content': [
                    {
                      'type': 'output_text',
                      'text': jsonEncode({
                        'matches_source': true,
                        'category_matches_source': true,
                        'confidence': 'high',
                        'issues': <String>[],
                        'invalid_paths': <String>[],
                      }),
                    },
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
    addTearDown(gateway.close);

    await ProductGroundingService(gateway: gateway).audit(
      session: authenticatedTestStore,
      model: 'qwen4-max',
      provider: 'qwen',
      sourceMaterial: 'A silver snowflake nail sticker.',
      images: const [],
      listing: const {'product_name': 'Silver Snowflake Nail Sticker'},
    );

    expect(captured['maxOutputTokens'], 6000);
  });

  test('reports when DeepSeek exhausts its reasoning budget', () async {
    for (final model in ['deepseek-flash', 'deepseek-v4-pro']) {
      final gateway = AiGatewayService(
        endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'result': {
                'choices': [
                  {
                    'finish_reason': 'length',
                    'message': {'content': ''},
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(gateway.close);

      await expectLater(
        ProductGroundingService(gateway: gateway).audit(
          session: authenticatedTestStore,
          model: model,
          provider: 'deepseek',
          sourceMaterial: 'A silver snowflake nail sticker.',
          images: const [],
          listing: const {'product_name': 'Silver Snowflake Nail Sticker'},
        ),
        throwsA(
          isA<AiGatewayException>().having(
            (error) => error.message,
            'message',
            contains('输出达到上限'),
          ),
        ),
      );
    }
  });

  test('reports when Qwen exhausts its reasoning budget', () async {
    final gateway = AiGatewayService(
      endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'result': {
              'status': 'incomplete',
              'incomplete_details': {'reason': 'max_output_tokens'},
              'output': [
                {'type': 'reasoning'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(gateway.close);

    await expectLater(
      ProductGroundingService(gateway: gateway).audit(
        session: authenticatedTestStore,
        model: 'qwen4-max',
        provider: 'qwen',
        sourceMaterial: 'A silver snowflake nail sticker.',
        images: const [],
        listing: const {'product_name': 'Silver Snowflake Nail Sticker'},
      ),
      throwsA(
        isA<AiGatewayException>().having(
          (error) => error.message,
          'message',
          contains('输出达到上限'),
        ),
      ),
    );
  });

  test('non-blocking notes do not reject a matching listing', () {
    const audit = ProductGroundingAudit(
      matchesSource: true,
      categoryMatchesSource: true,
      confidence: 'medium',
      issues: ['A secondary attribute uses approximate wording'],
      invalidPaths: [],
    );

    expect(audit.isSafeToUse, isTrue);
  });

  test('confirmed product or category mismatches still prevent use', () {
    const productMismatch = ProductGroundingAudit(
      matchesSource: false,
      categoryMatchesSource: true,
      confidence: 'low',
      issues: ['Generated product is not the source product'],
      invalidPaths: [r'$.product_name'],
    );
    const categoryMismatch = ProductGroundingAudit(
      matchesSource: true,
      categoryMatchesSource: false,
      confidence: 'medium',
      issues: ['Selected category describes a different product type'],
      invalidPaths: [r'$.category', r'$.category_id'],
    );

    expect(productMismatch.isSafeToUse, isFalse);
    expect(categoryMismatch.isSafeToUse, isFalse);
  });
}
