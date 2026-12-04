part of '../model_page.dart';

enum _ModelSupplier {
  deepSeek(
    label: '深度求索',
    modelSourceLabel: 'DeepSeek',
    documentationUrl: 'https://api-docs.deepseek.com/api/list-models',
    icon: Icons.psychology_alt_outlined,
    iconBackground: Color(0xFFF3F4F6),
    providerKey: 'deepseek',
  ),
  openAi(
    label: 'OpenAI',
    modelSourceLabel: 'OpenAI',
    documentationUrl:
        'https://platform.openai.com/docs/api-reference/models/list',
    icon: Icons.blur_circular_rounded,
    iconBackground: Color(0xFFF0FDF4),
    providerKey: 'openai',
  ),
  qwen(
    label: '千问',
    modelSourceLabel: '阿里云百炼',
    documentationUrl: 'https://help.aliyun.com/zh/model-studio/list-models',
    icon: Icons.auto_awesome_rounded,
    iconBackground: Color(0xFFF5F3FF),
    providerKey: 'qwen',
  ),
  zhipu(
    label: '智谱',
    modelSourceLabel: '智谱 BigModel',
    documentationUrl: 'https://docs.bigmodel.cn/cn/api/introduction',
    icon: Icons.auto_awesome_motion_rounded,
    iconBackground: Color(0xFFEFF6FF),
    providerKey: 'zhipu',
  ),
  gemini(
    label: 'Gemini',
    modelSourceLabel: 'Google Gemini',
    documentationUrl: 'https://ai.google.dev/gemini-api/docs/models',
    icon: Icons.auto_awesome_rounded,
    iconBackground: Color(0xFFEFF6FF),
    providerKey: 'gemini',
  ),
  compatible(
    label: '兼容服务',
    modelSourceLabel: '兼容服务',
    documentationUrl:
        'https://platform.openai.com/docs/api-reference/introduction',
    icon: Icons.hub_outlined,
    iconBackground: Color(0xFFEFF6FF),
  );

  const _ModelSupplier({
    required this.label,
    required this.modelSourceLabel,
    required this.documentationUrl,
    required this.icon,
    required this.iconBackground,
    this.providerKey,
  });

  final String label;
  final String modelSourceLabel;
  final String documentationUrl;
  final IconData icon;
  final Color iconBackground;
  final String? providerKey;
}

List<_ModelSupplier> get _selectableSuppliers => _ModelSupplier.values;

_ModelSupplier _managedSupplierForModel(String modelName) {
  final normalized = modelName.trim().toLowerCase();
  if (normalized.startsWith('deepseek')) return _ModelSupplier.deepSeek;
  if (normalized.startsWith('qwen') || normalized.startsWith('qvq')) {
    return _ModelSupplier.qwen;
  }
  if (normalized.startsWith('glm-') || normalized.startsWith('cogview')) {
    return _ModelSupplier.zhipu;
  }
  if (normalized.startsWith('gemini-')) return _ModelSupplier.gemini;
  return _ModelSupplier.openAi;
}

List<_ModelCapability> _modelCapabilities(
  _ModelSupplier supplier,
  String modelName,
) {
  final capabilities = ModelCapabilities.resolve(
    provider: supplier.label,
    model: modelName,
  );
  String status(bool supported, String label) {
    if (supported) return '支持';
    if (supplier == _ModelSupplier.deepSeek) {
      if (label.contains('生成')) return 'DeepSeek 不支持';
      return '该模型不支持';
    }
    return '待确认';
  }

  return [
    _ModelCapability(
      label: '图片理解',
      statusLabel: status(capabilities.imageUnderstanding, '图片理解'),
      isSupported: capabilities.imageUnderstanding,
    ),
    _ModelCapability(
      label: '视频理解',
      statusLabel: status(capabilities.videoUnderstanding, '视频理解'),
      isSupported: capabilities.videoUnderstanding,
    ),
    _ModelCapability(
      label: '图片生成',
      statusLabel: status(capabilities.imageGeneration, '图片生成'),
      isSupported: capabilities.imageGeneration,
    ),
    _ModelCapability(
      label: '视频生成',
      statusLabel: status(capabilities.videoGeneration, '视频生成'),
      isSupported: capabilities.videoGeneration,
    ),
  ];
}

class _ModelCapability {
  const _ModelCapability({
    required this.label,
    required this.statusLabel,
    required this.isSupported,
  });

  final String label;
  final String statusLabel;
  final bool isSupported;
}

class _ModelConfig {
  const _ModelConfig({
    required this.id,
    required this.supplier,
    required this.modelName,
    required this.availableModels,
    required this.apiKey,
    required this.managed,
    required this.credentialLabel,
    required this.isDefault,
  });

  final String id;
  final _ModelSupplier supplier;
  final String modelName;
  final List<String> availableModels;
  final String apiKey;
  final bool managed;
  final String credentialLabel;
  final bool isDefault;

  _ModelConfig copyWith({String? modelName, bool? isDefault}) {
    return _ModelConfig(
      id: id,
      supplier: supplier,
      modelName: modelName ?? this.modelName,
      availableModels: availableModels,
      apiKey: apiKey,
      managed: managed,
      credentialLabel: credentialLabel,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}

class _ModelTestResult {
  const _ModelTestResult({required this.message, required this.succeeded});

  final String message;
  final bool succeeded;
}

class _ModelDraft {
  const _ModelDraft({
    required this.supplier,
    required this.apiKey,
    required this.modelName,
    required this.credentialLabel,
    required this.availableModels,
  });

  final _ModelSupplier supplier;
  final String apiKey;
  final String modelName;
  final String credentialLabel;
  final List<String> availableModels;
}

String _maskedApiKey(String apiKey) {
  if (apiKey.length <= 6) return '••••••';
  return '${apiKey.substring(0, 3)}••••••••';
}
