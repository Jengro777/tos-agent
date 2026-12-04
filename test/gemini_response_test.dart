import 'package:ai_product_publisher/services/ai/gemini_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads final Gemini text while excluding thought parts', () {
    final result = <String, dynamic>{
      'candidates': [
        {
          'finishReason': 'STOP',
          'content': {
            'parts': [
              {'text': 'internal reasoning', 'thought': true},
              {'text': '{"product_name":"Lamp"}'},
            ],
          },
        },
      ],
    };

    expect(geminiResponseText(result), '{"product_name":"Lamp"}');
    expect(geminiFinishReason(result), 'STOP');
    expect(geminiPromptBlockReason(result), isNull);
  });

  test('exposes prompt blocks and incomplete finish reasons', () {
    final result = <String, dynamic>{
      'promptFeedback': {'blockReason': 'SAFETY'},
      'candidates': [
        {
          'finishReason': 'MAX_TOKENS',
          'content': {
            'parts': [
              {'text': 'partial'},
            ],
          },
        },
      ],
    };

    expect(geminiResponseText(result), 'partial');
    expect(geminiFinishReason(result), 'MAX_TOKENS');
    expect(geminiPromptBlockReason(result), 'SAFETY');
  });
}
