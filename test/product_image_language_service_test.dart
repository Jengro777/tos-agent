import 'dart:convert';

import 'package:ai_product_publisher/services/ai/ai_gateway_service.dart';
import 'package:ai_product_publisher/services/ai/product_image_language_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

const _first = 'https://cdn.example.com/front.jpg';
const _second = 'https://cdn.example.com/detail.jpg';

void main() {
  test(
    'inspects image pixels before approving no-text and English images',
    () async {
      late Map<String, dynamic> requestBody;
      final gateway = _gateway((request) async {
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _reply([
          _inspection(0, 'no_text'),
          _inspection(
            1,
            'english_only',
            text: 'Silver Foil Nail Stickers 85 × 100 mm',
          ),
        ]);
      });
      addTearDown(gateway.close);

      final verified = await _verify(gateway, [_first, _second]);

      expect(verified, {_first, _second});
      expect(requestBody['provider'], 'openai');
      expect(requestBody['maxOutputTokens'], 2000);
      final payload = requestBody['payload'] as Map;
      expect(payload['instructions'], contains('actual pixels'));
      expect(
        payload['instructions'],
        contains('Original brand names and labels have NO exception'),
      );
      final input = payload['input'] as List;
      final parts = input.single['content'] as List;
      expect(
        parts
            .where((part) => part['type'] == 'input_image')
            .map((part) => part['image_url']),
        [_first, _second],
      );
      expect(parts[1]['detail'], 'high');
      expect(payload['text']['format']['strict'], isTrue);
      expect(
        payload['text']['format']['name'],
        'product_image_language_inspection',
      );
    },
  );

  test(
    'excludes mixed-language, uncertain and contradictory OCR results',
    () async {
      final urls = List.generate(
        6,
        (index) => 'https://cdn.example.com/$index.jpg',
      );
      final gateway = _gateway(
        (_) async => _reply([
          _inspection(0, 'non_english', text: 'English 中文'),
          _inspection(1, 'uncertain', inspected: false),
          _inspection(2, 'english_only', text: 'English 标签'),
          _inspection(3, 'no_text', text: 'Uninspected label'),
          _inspection(4, 'english_only', text: ''),
          _inspection(5, 'english_only', text: 'Clear English label'),
        ]),
      );
      addTearDown(gateway.close);

      expect(await _verify(gateway, urls), {urls.last});
    },
  );

  test('uninspected image and missing index cannot be approved', () async {
    final gateway = _gateway(
      (_) async => _reply([_inspection(0, 'no_text', inspected: false)]),
    );
    addTearDown(gateway.close);
    expect(await _verify(gateway, [_first, _second]), isEmpty);
  });

  for (final badResults in [
    [
      _inspection(0, 'no_text'),
      _inspection(0, 'english_only', text: 'English'),
    ],
    [_inspection(0, 'no_text'), _inspection(9, 'no_text')],
    [
      _inspection(0, 'no_text'),
      {'index': 1, 'classification': 'english_only'},
    ],
    [_inspection(0, 'unknown')],
  ]) {
    test(
      'ambiguous or malformed classifications fail closed: $badResults',
      () async {
        final gateway = _gateway((_) async => _reply(badResults));
        addTearDown(gateway.close);
        expect(await _verify(gateway, [_first, _second]), isEmpty);
      },
    );
  }

  for (final result in <Map<String, dynamic>>[
    {'status': 'incomplete', 'output': <Object>[]},
    {
      'status': 'failed',
      'error': {'message': 'Unavailable'},
    },
    {
      'status': 'completed',
      'output': [
        {
          'type': 'message',
          'content': [
            {'type': 'refusal', 'refusal': 'Cannot inspect'},
          ],
        },
      ],
    },
    _textResult('not JSON'),
    _textResult('{}'),
  ]) {
    test(
      'failed vision reply cannot approve images: ${jsonEncode(result)}',
      () async {
        final gateway = _gateway(
          (_) async => _jsonResponse({'result': result}),
        );
        addTearDown(gateway.close);
        expect(await _verify(gateway, [_first]), isEmpty);
      },
    );
  }

  test('gateway errors leave images unverified', () async {
    final gateway = _gateway(
      (_) async => _jsonResponse({'error': 'Unavailable'}, status: 503),
    );
    addTearDown(gateway.close);
    expect(await _verify(gateway, [_first]), isEmpty);
  });

  test(
    'text-only models cannot approve images or trigger a vision request',
    () async {
      var calls = 0;
      final gateway = _gateway((_) async {
        calls++;
        return _reply([_inspection(0, 'no_text')]);
      });
      addTearDown(gateway.close);

      final service = ProductImageLanguageService(gateway: gateway);
      final result = await service.verify(
        session: authenticatedTestStore,
        model: 'deepseek-flash',
        supportsVision: false,
        imageUrls: [_first],
      );
      expect(result, isEmpty);
      expect(calls, 0);
    },
  );

  test(
    'deduplicates and inspects arbitrary image lists in batches of 20',
    () async {
      var calls = 0;
      final sizes = <int>[];
      final gateway = _gateway((request) async {
        calls++;
        final payload = (jsonDecode(request.body) as Map)['payload'] as Map;
        final parts = (payload['input'] as List).single['content'] as List;
        final count = parts
            .where((part) => part['type'] == 'input_image')
            .length;
        sizes.add(count);
        return _reply([
          for (var index = 0; index < count; index++)
            _inspection(index, 'no_text'),
        ]);
      });
      addTearDown(gateway.close);
      final urls = List.generate(
        23,
        (index) => 'https://cdn.example.com/$index.jpg',
      );

      expect(await _verify(gateway, [...urls, urls.first]), urls.toSet());
      expect(calls, 2);
      expect(sizes, [20, 3]);
    },
  );

  test(
    'supports actual image bytes while excluding uninspectable references',
    () async {
      const image = 'data:image/png;base64,iVBORw==';
      final gateway = _gateway((request) async {
        final payload = (jsonDecode(request.body) as Map)['payload'] as Map;
        final parts = (payload['input'] as List).single['content'] as List;
        expect(
          parts
              .where((part) => part['type'] == 'input_image')
              .single['image_url'],
          image,
        );
        return _reply([_inspection(0, 'no_text')]);
      });
      addTearDown(gateway.close);

      expect(
        await _verify(gateway, [
          image,
          'blob:local-preview',
          'http://insecure.example/a.jpg',
          'https://user:secret@example.com/a.jpg',
        ]),
        {image},
      );
    },
  );

  test('generated image audit can require no visible text at all', () async {
    final gateway = _gateway(
      (_) async => _reply([
        _inspection(0, 'english_only', text: 'English label'),
        _inspection(1, 'no_text'),
      ]),
    );
    addTearDown(gateway.close);

    final approved = await ProductImageLanguageService(gateway: gateway).verify(
      session: authenticatedTestStore,
      model: 'gpt-5.1',
      supportsVision: true,
      imageUrls: [_first, _second],
      allowEnglishText: false,
    );

    expect(approved, {_second});
  });
}

Future<Set<String>> _verify(AiGatewayService gateway, List<String> images) =>
    ProductImageLanguageService(gateway: gateway).verify(
      session: authenticatedTestStore,
      model: 'gpt-5.1',
      supportsVision: true,
      imageUrls: images,
    );

AiGatewayService _gateway(
  Future<http.Response> Function(http.Request) handler,
) => AiGatewayService(
  endpoint: Uri.parse('https://ai.example.com/api/ai/chat'),
  client: MockClient(handler),
);

Map<String, dynamic> _inspection(
  int index,
  String classification, {
  bool inspected = true,
  String text = '',
}) => {
  'index': index,
  'classification': classification,
  'fully_inspected': inspected,
  'detected_text': text,
};

Map<String, dynamic> _textResult(String text) => {
  'status': 'completed',
  'output': [
    {
      'type': 'message',
      'content': [
        {'type': 'output_text', 'text': text},
      ],
    },
  ],
};

http.Response _reply(List<Map<String, dynamic>> results) => _jsonResponse({
  'result': _textResult(jsonEncode({'results': results})),
});

http.Response _jsonResponse(Map<String, dynamic> value, {int status = 200}) =>
    http.Response(
      jsonEncode(value),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
