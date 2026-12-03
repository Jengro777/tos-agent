import 'dart:convert';

import 'package:ai_product_publisher/services/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/product_grounding_service.dart';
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
                        '${jsonEncode({'matches_source': true, 'category_matches_source': true, 'confidence': 'medium', 'issues': <String>[]})}\n'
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

  test('blocking audit issues still prevent use', () {
    const audit = ProductGroundingAudit(
      matchesSource: true,
      categoryMatchesSource: true,
      confidence: 'medium',
      issues: ['Generated listing claims a different material'],
    );

    expect(audit.isSafeToUse, isFalse);
  });
}
