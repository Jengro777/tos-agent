import 'dart:convert';

import '../../models/ai_response_schemas.dart';

enum StructuredModelProvider { openAi, qwen, deepSeek, zhipu, gemini }

enum StructuredModelPurpose { publishProduct, optimizationAssistant }

class StructuredModelRequest {
  const StructuredModelRequest({
    required this.provider,
    required this.model,
    required this.payload,
  });

  final StructuredModelProvider provider;
  final String model;
  final Map<String, dynamic> payload;

  bool get usesChatCompletions =>
      provider == StructuredModelProvider.deepSeek ||
      provider == StructuredModelProvider.zhipu;

  bool get usesGemini => provider == StructuredModelProvider.gemini;

  bool get locksJsonResponse {
    if (usesChatCompletions) {
      return (payload['response_format'] as Map?)?['type'] == 'json_object';
    }
    if (usesGemini) {
      final config = payload['generation_config'];
      return config is Map &&
          config['response_mime_type'] == 'application/json';
    }
    final text = payload['text'];
    return text is Map && (text['format'] as Map?)?['type'] == 'json_schema';
  }
}

class StructuredModelRequestBuilder {
  const StructuredModelRequestBuilder._();

  static StructuredModelRequest build({
    required StructuredModelProvider provider,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required StructuredModelPurpose purpose,
  }) {
    final schema = schemaFor(purpose);
    final name = purpose == StructuredModelPurpose.publishProduct
        ? 'publish_product_response'
        : 'optimization_assistant_response';
    final jsonInstruction =
        '$systemPrompt\n\n'
        '必须只返回合法 JSON，不得返回 Markdown、代码块或解释文本。'
        'JSON 必须符合名为 $name 的响应 JSON Schema。';

    if (provider == StructuredModelProvider.deepSeek ||
        provider == StructuredModelProvider.zhipu) {
      final chatInstruction =
          '$jsonInstruction\n'
          '以下 JSON Schema 仅供遵循：\n'
          '${const JsonEncoder.withIndent('  ').convert(schema)}';
      return StructuredModelRequest(
        provider: provider,
        model: model,
        payload: {
          'model': model,
          'messages': [
            {'role': 'system', 'content': chatInstruction},
            {'role': 'user', 'content': userPrompt},
          ],
          'response_format': {'type': 'json_object'},
        },
      );
    }

    if (provider == StructuredModelProvider.gemini) {
      return StructuredModelRequest(
        provider: provider,
        model: model,
        payload: {
          'system_instruction': {
            'parts': [
              {'text': jsonInstruction},
            ],
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': userPrompt},
              ],
            },
          ],
          'generation_config': {
            'response_mime_type': 'application/json',
            'response_json_schema': schema,
          },
        },
      );
    }

    return StructuredModelRequest(
      provider: provider,
      model: model,
      payload: {
        'model': model,
        'instructions': jsonInstruction,
        'input': userPrompt,
        'text': {
          'format': {
            'type': 'json_schema',
            'name': name,
            'strict': purpose == StructuredModelPurpose.optimizationAssistant,
            'schema': schema,
          },
        },
      },
    );
  }

  static Map<String, dynamic> schemaFor(StructuredModelPurpose purpose) {
    return switch (purpose) {
      StructuredModelPurpose.publishProduct => publishProductResponseJsonSchema,
      StructuredModelPurpose.optimizationAssistant =>
        assistantResponseJsonSchema,
    };
  }
}
