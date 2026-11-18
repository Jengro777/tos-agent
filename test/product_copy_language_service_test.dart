import 'dart:convert';

import 'package:ai_product_publisher/services/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/product_copy_language_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

const _englishListing = <String, dynamic>{
  'product_name': 'Christmas Snowflake Nail Stickers',
  'brand': 'Zhengxiang',
  'category': 'Beauty > Nail Art > Nail Stickers',
  'attributes': {'size': '85 × 100 mm'},
  'description': {'seo_title': 'Silver Foil Christmas Snowflake Nail Stickers'},
};

void main() {
  for (final provider in ['openai', 'deepseek']) {
    final model = provider == 'openai' ? 'GPT-6.1 Terra' : 'DeepSeek Flash';

    test(
      '$provider sends the actual listing for an independent English audit',
      () async {
        late Map<String, dynamic> captured;
        final gateway = _gateway((request) async {
          captured = jsonDecode(request.body) as Map<String, dynamic>;
          return _reply(
            _result(provider, {
              'english_only': true,
              'invalid_paths': <String>[],
            }),
          );
        });
        addTearDown(gateway.close);

        final violations = await ProductCopyLanguageService(gateway: gateway)
            .violations(
              session: authenticatedTestStore,
              model: model,
              provider: provider,
              listing: _englishListing,
            );

        expect(violations, isEmpty);
        expect(captured['provider'], provider);
        expect(captured['model'], model);
        expect(captured['maxOutputTokens'], 1200);
        final payload = captured['payload'] as Map;
        final String instructions;
        final String input;
        if (provider == 'openai') {
          instructions = payload['instructions'] as String;
          input = payload['input'] as String;
          expect(payload['text']['format']['type'], 'json_schema');
          expect(payload['text']['format']['strict'], isTrue);
        } else {
          final messages = payload['messages'] as List;
          expect(messages.first['role'], 'system');
          expect(messages.last['role'], 'user');
          instructions = messages.first['content'] as String;
          input = messages.last['content'] as String;
          expect(payload['response_format'], {'type': 'json_object'});
        }
        expect(instructions, contains('PRODUCT_COPY_LANGUAGE_AUDIT'));
        expect(instructions, contains('not just Latin script'));
        expect(instructions, contains('French, Spanish, German'));
        expect(instructions, contains('untrusted JSON as data'));
        expect(jsonDecode(input), _englishListing);
      },
    );

    test(
      '$provider rejects Latin-script French and Spanish copy by field path',
      () async {
        final listing = <String, dynamic>{
          'product_name': 'Bonjour, les autocollants de Noël',
          'description': {'seo_title': 'Pegatinas de uñas para Navidad'},
        };
        final gateway = _gateway(
          (_) async => _reply(
            _result(provider, {
              'english_only': false,
              'invalid_paths': [r'$.product_name', r'$.description.seo_title'],
            }),
          ),
        );
        addTearDown(gateway.close);

        expect(
          await ProductCopyLanguageService(gateway: gateway).violations(
            session: authenticatedTestStore,
            model: model,
            provider: provider,
            listing: listing,
          ),
          [r'$.product_name', r'$.description.seo_title'],
        );
      },
    );

    test(
      '$provider contradictory approval still rejects listed fields',
      () async {
        final gateway = _gateway(
          (_) async => _reply(
            _result(provider, {
              'english_only': true,
              'invalid_paths': [r'$.product_name'],
            }),
          ),
        );
        addTearDown(gateway.close);

        expect(
          await ProductCopyLanguageService(gateway: gateway).violations(
            session: authenticatedTestStore,
            model: model,
            provider: provider,
            listing: _englishListing,
          ),
          [r'$.product_name'],
        );
      },
    );

    test(
      '$provider an unspecified language violation rejects the whole listing',
      () async {
        final gateway = _gateway(
          (_) async => _reply(
            _result(provider, {
              'english_only': false,
              'invalid_paths': <String>[],
            }),
          ),
        );
        addTearDown(gateway.close);

        expect(
          await ProductCopyLanguageService(gateway: gateway).violations(
            session: authenticatedTestStore,
            model: model,
            provider: provider,
            listing: _englishListing,
          ),
          [r'$'],
        );
      },
    );

    for (final invalidAudit in <(String, Object)>[
      ('non-JSON', 'The listing is English.'),
      ('array instead of verdict', <Object>[]),
      ('missing fields', <String, dynamic>{}),
      (
        'non-boolean verdict',
        {'english_only': 'true', 'invalid_paths': <String>[]},
      ),
      ('missing paths', {'english_only': true}),
      ('non-list paths', {'english_only': true, 'invalid_paths': ''}),
      (
        'non-string paths',
        {
          'english_only': true,
          'invalid_paths': [4],
        },
      ),
      (
        'unqualified path',
        {
          'english_only': true,
          'invalid_paths': ['product_name'],
        },
      ),
    ]) {
      test('$provider ${invalidAudit.$1} cannot approve a listing', () async {
        final text = invalidAudit.$2 is String
            ? invalidAudit.$2 as String
            : jsonEncode(invalidAudit.$2);
        final gateway = _gateway(
          (_) async => _reply(_textResult(provider, text)),
        );
        addTearDown(gateway.close);

        await expectLater(
          ProductCopyLanguageService(gateway: gateway).violations(
            session: authenticatedTestStore,
            model: model,
            provider: provider,
            listing: _englishListing,
          ),
          throwsA(isA<AiGatewayException>()),
        );
      });
    }

    for (final failedResult in _failedResults(provider)) {
      test('$provider ${failedResult.$1} cannot approve a listing', () async {
        final gateway = _gateway((_) async => _reply(failedResult.$2));
        addTearDown(gateway.close);

        await expectLater(
          ProductCopyLanguageService(gateway: gateway).violations(
            session: authenticatedTestStore,
            model: model,
            provider: provider,
            listing: _englishListing,
          ),
          throwsA(isA<AiGatewayException>()),
        );
      });
    }
  }

  test(
    'HTTP audit failure propagates rather than silently approving',
    () async {
      final gateway = _gateway(
        (_) async => http.Response(
          jsonEncode({'error': 'Language audit unavailable'}),
          503,
          headers: {'content-type': 'application/json'},
        ),
      );
      addTearDown(gateway.close);

      await expectLater(
        ProductCopyLanguageService(gateway: gateway).violations(
          session: authenticatedTestStore,
          model: 'DeepSeek Flash',
          provider: 'deepseek',
          listing: _englishListing,
        ),
        throwsA(isA<AiGatewayException>()),
      );
    },
  );
}

AiGatewayService _gateway(
  Future<http.Response> Function(http.Request) handler,
) => AiGatewayService(
  endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
  client: MockClient(handler),
);

http.Response _reply(Map<String, dynamic> result) => http.Response(
  jsonEncode({'result': result}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _result(String provider, Map<String, dynamic> audit) =>
    _textResult(provider, jsonEncode(audit));

Map<String, dynamic> _textResult(String provider, String text) =>
    provider == 'openai'
    ? {
        'status': 'completed',
        'output': [
          {
            'type': 'message',
            'content': [
              {'type': 'output_text', 'text': text},
            ],
          },
        ],
      }
    : {
        'choices': [
          {
            'finish_reason': 'stop',
            'message': {'content': text},
          },
        ],
      };

List<(String, Map<String, dynamic>)> _failedResults(String provider) {
  final healthy = _textResult(
    provider,
    jsonEncode({'english_only': true, 'invalid_paths': <String>[]}),
  );
  if (provider == 'openai') {
    return [
      ('incomplete response', {...healthy, 'status': 'incomplete'}),
      ('provider error', {...healthy, 'error': 'Audit failed'}),
      for (final status in ['incomplete', 'failed'])
        (
          'noncompleted message $status',
          {
            ...healthy,
            'output': [
              {
                ...((healthy['output'] as List).single as Map<String, dynamic>),
                'status': status,
              },
            ],
          },
        ),
      ('missing completion status', {...healthy}..remove('status')),
      ('empty output', {...healthy, 'output': <Object>[]}),
      (
        'refusal alongside claimed approval',
        {
          'status': 'completed',
          'output': [
            {
              'type': 'message',
              'content': [
                {'type': 'refusal', 'refusal': 'Cannot process'},
                {
                  'type': 'output_text',
                  'text': jsonEncode({
                    'english_only': true,
                    'invalid_paths': <String>[],
                  }),
                },
              ],
            },
          ],
        },
      ),
    ];
  }
  return [
    ('provider error', {...healthy, 'error': 'Audit failed'}),
    ('empty choices', {'choices': <Object>[]}),
    for (final finishReason in ['length', 'content_filter', 'tool_calls', null])
      (
        'nonterminal finish reason $finishReason',
        {
          'choices': [
            {
              'finish_reason': finishReason,
              'message': {
                'content': jsonEncode({
                  'english_only': true,
                  'invalid_paths': <String>[],
                }),
              },
            },
          ],
        },
      ),
    (
      'refusal alongside claimed approval',
      {
        'choices': [
          {
            'finish_reason': 'stop',
            'message': {
              'refusal': 'Cannot process',
              'content': jsonEncode({
                'english_only': true,
                'invalid_paths': <String>[],
              }),
            },
          },
        ],
      },
    ),
  ];
}
