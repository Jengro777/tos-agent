import 'package:ai_product_publisher/models/model_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'DeepSeek models require confirmation for image and video generation',
    () {
      final capabilities = ModelCapabilities.resolve(
        provider: '深度求索',
        model: 'deepseek-flash',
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
      model: 'gpt-5.1',
    );

    expect(capabilities.supportsGeneration, isTrue);
    expect(capabilities.unsupportedGenerationCapabilities, isEmpty);
  });

  test(
    'Qwen models support image and video understanding and image output',
    () {
      final capabilities = ModelCapabilities.resolve(
        provider: '千问',
        model: 'qwen3.8-max',
      );

      expect(capabilities.imageUnderstanding, isTrue);
      expect(capabilities.imageGeneration, isTrue);
      expect(capabilities.videoUnderstanding, isTrue);
      expect(capabilities.videoGeneration, isFalse);
      expect(capabilities.unsupportedGenerationCapabilities, ['视频生成']);
    },
  );

  test('Qwen provider capabilities are visible before a model is selected', () {
    final capabilities = ModelCapabilities.resolve(provider: '千问', model: '');

    expect(capabilities.imageUnderstanding, isTrue);
    expect(capabilities.videoUnderstanding, isTrue);
    expect(capabilities.imageGeneration, isTrue);
    expect(capabilities.videoGeneration, isFalse);
  });

  test(
    'Zhipu provider exposes image and video understanding and generation',
    () {
      final capabilities = ModelCapabilities.resolve(
        provider: '智谱',
        model: 'glm-5.3-flash',
      );

      expect(capabilities.imageUnderstanding, isTrue);
      expect(capabilities.videoUnderstanding, isTrue);
      expect(capabilities.imageGeneration, isTrue);
      expect(capabilities.videoGeneration, isTrue);
      expect(capabilities.supportsGeneration, isTrue);
    },
  );
}
