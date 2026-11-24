class ModelCapabilities {
  const ModelCapabilities({
    required this.provider,
    required this.model,
    required this.imageUnderstanding,
    required this.videoUnderstanding,
    required this.imageGeneration,
    required this.videoGeneration,
  });

  final String provider;
  final String model;
  final bool imageUnderstanding;
  final bool videoUnderstanding;
  final bool imageGeneration;
  final bool videoGeneration;

  bool get supportsGeneration => imageGeneration && videoGeneration;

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
        imageUnderstanding: true,
        videoUnderstanding: true,
        imageGeneration: true,
        videoGeneration: true,
      );
    }

    if (provider == '深度求索') {
      final normalized = model.toLowerCase();
      final isFlash =
          normalized.contains('deepseek') && normalized.contains('flash');
      return ModelCapabilities(
        provider: provider,
        model: model,
        imageUnderstanding: isFlash,
        videoUnderstanding: isFlash,
        imageGeneration: false,
        videoGeneration: false,
      );
    }

    if (provider == '千问') {
      return ModelCapabilities(
        provider: provider,
        model: model,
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
        imageUnderstanding: true,
        videoUnderstanding: true,
        imageGeneration: true,
        videoGeneration: true,
      );
    }

    return ModelCapabilities(
      provider: provider,
      model: model,
      imageUnderstanding: false,
      videoUnderstanding: false,
      imageGeneration: false,
      videoGeneration: false,
    );
  }
}
