import 'package:ai_product_publisher/models/ai_response_schemas.dart';
import 'package:ai_product_publisher/services/ai/structured_model_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DeepSeek request explicitly locks json_object output', () {
    final request = StructuredModelRequestBuilder.build(
      provider: StructuredModelProvider.deepSeek,
      model: 'deepseek-flash',
      systemPrompt: 'Return a product listing.',
      userPrompt: 'Create the listing.',
      purpose: StructuredModelPurpose.publishProduct,
    );

    expect(request.locksJsonResponse, isTrue);
    expect(request.payload['response_format'], {'type': 'json_object'});
    final messages = request.payload['messages'] as List;
    expect(messages.first['content'], contains('JSON Schema'));
    expect(messages.first['content'], contains('"anyOf"'));
  });

  test('publish schema keeps its root a plain object', () {
    expect(publishProductResponseJsonSchema['type'], 'object');
    for (final forbidden in const [
      'oneOf',
      'anyOf',
      'allOf',
      'enum',
      'const',
      'not',
    ]) {
      expect(
        publishProductResponseJsonSchema,
        isNot(contains(forbidden)),
        reason: '$forbidden is not allowed at the response schema root',
      );
    }
    final properties =
        publishProductResponseJsonSchema['properties'] as Map<String, dynamic>;
    final listing = properties['listing'] as Map<String, dynamic>;
    expect(listing['anyOf'], isA<List>());
  });

  test('publish schema requires canonical fields for design variants', () {
    final properties =
        publishProductResponseJsonSchema['properties'] as Map<String, dynamic>;
    final listing = properties['listing'] as Map<String, dynamic>;
    final branches = listing['anyOf'] as List;
    final multi = branches.last as Map<String, dynamic>;
    final multiProperties = multi['properties'] as Map<String, dynamic>;
    final variantType = multiProperties['variant_type'] as Map<String, dynamic>;
    final variants = multiProperties['variants'] as Map<String, dynamic>;
    final item = variants['items'] as Map<String, dynamic>;

    expect(variantType['enum'], contains('design_only'));
    expect(item['required'], [
      'child_sku',
      'variant',
      'color',
      'size',
      'sale_CNY',
      'stock',
      'image_url',
    ]);
  });

  test('OpenAI request locks Responses text.format to json_schema', () {
    final request = StructuredModelRequestBuilder.build(
      provider: StructuredModelProvider.openAi,
      model: 'gpt-6.1-terra',
      systemPrompt: 'Only update the selected field.',
      userPrompt: 'Optimize category.',
      purpose: StructuredModelPurpose.optimizationAssistant,
    );

    expect(request.locksJsonResponse, isTrue);
    final format =
        (request.payload['text'] as Map)['format'] as Map<String, dynamic>;
    expect(format['type'], 'json_schema');
    expect(format['strict'], isTrue);
    expect(format['schema'], assistantResponseJsonSchema);
    expect(request.payload['instructions'], isNot(contains('"oneOf"')));
    expect(
      request.payload['instructions'],
      contains('Only update the selected field.'),
    );
  });

  test('Qwen reuses Responses structured output without Chat payloads', () {
    final request = StructuredModelRequestBuilder.build(
      provider: StructuredModelProvider.qwen,
      model: 'qwen3.8-max',
      systemPrompt: 'Only update the selected field.',
      userPrompt: 'Optimize category.',
      purpose: StructuredModelPurpose.optimizationAssistant,
    );

    expect(request.locksJsonResponse, isTrue);
    expect(request.payload.containsKey('messages'), isFalse);
    expect(request.payload['input'], 'Optimize category.');
    final format =
        (request.payload['text'] as Map)['format'] as Map<String, dynamic>;
    expect(format['type'], 'json_schema');
    expect(format['schema'], assistantResponseJsonSchema);
    expect(request.payload['instructions'], isNot(contains('"oneOf"')));
  });

  test('Zhipu uses Chat Completions with a locked JSON object response', () {
    final request = StructuredModelRequestBuilder.build(
      provider: StructuredModelProvider.zhipu,
      model: 'glm-5.3-flash',
      systemPrompt: 'Generate a product listing.',
      userPrompt: 'Create the listing.',
      purpose: StructuredModelPurpose.publishProduct,
    );

    expect(request.usesChatCompletions, isTrue);
    expect(request.locksJsonResponse, isTrue);
    expect(request.payload['response_format'], {'type': 'json_object'});
    expect(request.payload.containsKey('input'), isFalse);
    final messages = request.payload['messages'] as List;
    expect(messages.first['role'], 'system');
    expect(messages.first['content'], contains('publish_product_response'));
  });

  test('Gemini locks native generationConfig to a JSON schema', () {
    final request = StructuredModelRequestBuilder.build(
      provider: StructuredModelProvider.gemini,
      model: 'gemini-3.8-flash',
      systemPrompt: 'Generate a product listing.',
      userPrompt: 'Create the listing.',
      purpose: StructuredModelPurpose.publishProduct,
    );

    expect(request.usesGemini, isTrue);
    expect(request.locksJsonResponse, isTrue);
    expect(request.payload.containsKey('messages'), isFalse);
    expect(request.payload.containsKey('input'), isFalse);
    final contents = request.payload['contents'] as List;
    expect(contents.single['role'], 'user');
    final config = request.payload['generation_config'] as Map<String, dynamic>;
    expect(config['response_mime_type'], 'application/json');
    expect(config['response_json_schema'], publishProductResponseJsonSchema);
    final systemParts =
        (request.payload['system_instruction'] as Map)['parts'] as List;
    expect((systemParts.single as Map)['text'], isNot(contains('"oneOf"')));
  });
}
