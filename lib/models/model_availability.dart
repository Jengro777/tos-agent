bool isDeepSeekProvider(String provider) {
  final normalized = provider.trim().toLowerCase();
  return normalized == 'deepseek' ||
      normalized == '深度求索' ||
      normalized.contains('deepseek');
}

bool isDeepSeekModel(String model) {
  return model.trim().toLowerCase().startsWith('deepseek');
}

bool isDeepSeekSelection({required String provider, required String model}) {
  return isDeepSeekProvider(provider) || isDeepSeekModel(model);
}
