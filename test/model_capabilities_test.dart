import 'package:ai_product_publisher/models/model_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'DeepSeek models require confirmation for image and video generation',
    () {
      final capabilities = ModelCapabilities.resolve(
        provider: '深度求索',
        model: 'DeepSeek Flash',
      );

      expect(capabilities.imageUnderstanding, isTrue);
      expect(capabilities.videoUnderstanding, isTrue);
      expect(capabilities.imageGeneration, isFalse);
      expect(capabilities.videoGeneration, isFalse);
      expect(capabilities.supportsGeneration, isFalse);
      expect(capabilities.unsupportedGenerationCapabilities, ['图片生成', '视频生成']);
    },
  );

  test('OpenAI models support image and video generation', () {
    final capabilities = ModelCapabilities.resolve(
      provider: 'OpenAI',
      model: 'GPT-6.1 Terra',
    );

    expect(capabilities.supportsGeneration, isTrue);
    expect(capabilities.unsupportedGenerationCapabilities, isEmpty);
  });
}
