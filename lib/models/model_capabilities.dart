const deepSeekProductPromptCharacterLimit = 180000;
const defaultProductPromptCharacterLimit = 900000;

class ModelCapabilities {
  const ModelCapabilities({
    required this.provider,
    required this.model,
    required this.maxInputImages,
    required this.imageUnderstanding,
    required this.videoUnderstanding,
    required this.imageGeneration,
    required this.videoGeneration,
  });

  final String provider;
  final String model;
  final int maxInputImages;
  final bool imageUnderstanding;
  final bool videoUnderstanding;
  final bool imageGeneration;
  final bool videoGeneration;

  bool get supportsGeneration => imageGeneration && videoGeneration;

  int get productPromptCharacterLimit => provider == '深度求索'
      ? deepSeekProductPromptCharacterLimit
      : defaultProductPromptCharacterLimit;

  List<String> get unsupportedGenerationCapabilities {
    return [if (!imageGeneration) '图片生成', if (!videoGeneration) '视频生成'];
  }

  static ModelCapabilities resolve({
    required String provider,
    required String model,
  }) {
    if (provider == 'OpenAI') {
      return ModelCapabilities(
        provider: provider,
        model: model,
        maxInputImages: 1500,
        imageUnderstanding: true,
        videoUnderstanding: true,
        imageGeneration: true,
        videoGeneration: true,
      );
    }

    if (provider == '深度求索') {
      return ModelCapabilities(
        provider: provider,
        model: model,
        maxInputImages: 20,
        imageUnderstanding: true,
        videoUnderstanding: true,
        imageGeneration: false,
        videoGeneration: false,
      );
    }

    if (provider == '千问') {
      return ModelCapabilities(
        provider: provider,
        model: model,
        // Qwen accepts a much larger URL list, but uploaded files are sent as
        // Base64 and therefore use its stricter request limit.
        maxInputImages: 250,
        imageUnderstanding: true,
        videoUnderstanding: true,
        imageGeneration: true,
        videoGeneration: true,
      );
    }

    if (provider == '智谱') {
      return ModelCapabilities(
        provider: provider,
        model: model,
        maxInputImages: 20,
        imageUnderstanding: true,
        videoUnderstanding: true,
        imageGeneration: true,
        videoGeneration: true,
      );
    }

    if (provider == 'Gemini') {
      return ModelCapabilities(
        provider: provider,
        model: model,
        maxInputImages: 3600,
        imageUnderstanding: true,
        videoUnderstanding: true,
        imageGeneration: true,
        videoGeneration: true,
      );
    }

    return ModelCapabilities(
      provider: provider,
      model: model,
      maxInputImages: 0,
      imageUnderstanding: false,
      videoUnderstanding: false,
      imageGeneration: false,
      videoGeneration: false,
    );
  }
}
