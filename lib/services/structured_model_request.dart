import 'dart:convert';

import '../models/ai_response_schemas.dart';

enum StructuredModelProvider { openAi, qwen, deepSeek, zhipu }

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

  bool get locksJsonResponse {
    if (usesChatCompletions) {
      return (payload['response_format'] as Map?)?['type'] == 'json_object';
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
        'JSON 必须符合名为 $name 的以下 JSON Schema：\n'
        '${const JsonEncoder.withIndent('  ').convert(schema)}';

    if (provider == StructuredModelProvider.deepSeek ||
        provider == StructuredModelProvider.zhipu) {
      return StructuredModelRequest(
        provider: provider,
        model: model,
        payload: {
          'model': model,
          'messages': [
            {'role': 'system', 'content': jsonInstruction},
            {'role': 'user', 'content': userPrompt},
          ],
          'response_format': {'type': 'json_object'},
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
