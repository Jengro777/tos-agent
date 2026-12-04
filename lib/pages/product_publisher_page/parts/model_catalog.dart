part of '../product_publisher_page.dart';

extension _ProductPublisherModelCatalog on _ProductPublisherPageState {
  Future<void> _loadModels() async {
    final store = widget.activeStore;
    if (store == null) return;
    final run = ++_modelCatalogRun;
    _updateState(() {
      _isLoadingModels = true;
      _modelsError = null;
    });
    try {
      final catalog = await _aiGateway.fetchModelCatalog(session: store);
      if (!mounted || run != _modelCatalogRun) return;
      final options = <_PublisherModelOption>[];
      for (final providerKey in const [
        'openai',
        'qwen',
        'deepseek',
        'zhipu',
        'gemini',
      ]) {
        final state = catalog.providers[providerKey];
        if (state == null) continue;
        final modelsById = {for (final model in state.models) model.id: model};
        final orderedModels = [
          for (final id in state.recommendedModelIds) ?modelsById[id],
          for (final model in state.models)
            if (!state.recommendedModelIds.contains(model.id)) model,
        ];
        for (final model in orderedModels) {
          options.add(
            _PublisherModelOption(
              model: model.id,
              provider: switch (model.provider) {
                'openai' => 'OpenAI',
                'qwen' => '千问',
                'deepseek' => '深度求索',
                'zhipu' => '智谱',
                'gemini' => 'Gemini',
                _ => model.ownedBy,
              },
              credential: switch (model.provider) {
                'openai' => 'OPENAI_API_KEY · 系统默认',
                'qwen' => 'DASHSCOPE_API_KEY · 系统默认',
                'deepseek' => 'DEEPSEEK_API_KEY · 系统默认',
                'zhipu' => 'ZHIPU_API_KEY · 系统默认',
                'gemini' => 'GEMINI_API_KEY · 系统默认',
                _ => '系统默认',
              },
              recommendedRank: state.recommendedModelIds.contains(model.id)
                  ? state.recommendedModelIds.indexOf(model.id)
                  : null,
            ),
          );
        }
      }
      final selected = _defaultModel.trim();
      final selectedIsListed =
          selected.isNotEmpty &&
          options.any((option) => option.model == selected);
      final selectedProviderKey = _providerKeyForModel(selected);
      final selectedProviderState = selectedProviderKey == null
          ? null
          : catalog.providers[selectedProviderKey];
      final selectedProviderHasAlternatives =
          selectedProviderState?.available == true &&
          selectedProviderState!.models.isNotEmpty;
      var preserveSelected = selectedIsListed;
      if (selected.isNotEmpty &&
          !selectedIsListed &&
          !selectedProviderHasAlternatives) {
        // A provider can be temporarily absent from model discovery even while
        // its configured default model is still callable. Never silently
        // replace the user's default with the first model from another provider.
        options.insert(0, _fallbackModelOption(selected));
        preserveSelected = true;
      }
      _PublisherModelOption? firstRecommended;
      _PublisherModelOption? firstRecommendedForSelectedProvider;
      for (final option in options) {
        if (option.isRecommended) {
          firstRecommended = option;
          if (_providerKeyForModel(option.model) == selectedProviderKey) {
            firstRecommendedForSelectedProvider ??= option;
          }
        }
      }
      final replacement =
          firstRecommendedForSelectedProvider ?? firstRecommended;
      final nextDefault = preserveSelected
          ? selected
          : replacement?.model ?? (options.isEmpty ? '' : options.first.model);
      _updateState(() {
        _modelOptions = options;
        _defaultModel = nextDefault;
        _isLoadingModels = false;
      });
      if (nextDefault.isNotEmpty && nextDefault != widget.defaultModel) {
        widget.onDefaultModelChanged?.call(nextDefault);
      }
    } on Object catch (error) {
      if (!mounted || run != _modelCatalogRun) return;
      _updateState(() {
        final fallback = widget.defaultModel.trim();
        _modelOptions = fallback.isEmpty
            ? const []
            : [_fallbackModelOption(fallback)];
        _defaultModel = fallback;
        _isLoadingModels = false;
        _modelsError = error.toString();
      });
    }
  }

  String? _providerKeyForModel(String model) {
    final normalized = model.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    if (normalized.startsWith('gpt-') ||
        normalized.startsWith('chatgpt-') ||
        RegExp(r'^o[1-9](?:-|$)').hasMatch(normalized)) {
      return 'openai';
    }
    if (normalized.startsWith('qwen') || normalized.startsWith('qvq')) {
      return 'qwen';
    }
    if (normalized.startsWith('deepseek')) return 'deepseek';
    if (normalized.startsWith('glm-') || normalized.startsWith('cogview')) {
      return 'zhipu';
    }
    if (normalized.startsWith('gemini-')) return 'gemini';
    return null;
  }

  _PublisherModelOption _fallbackModelOption(String model) {
    final normalized = model.toLowerCase();
    final isDeepSeek = normalized.startsWith('deepseek');
    final isQwen =
        normalized.startsWith('qwen') || normalized.startsWith('qvq');
    final isZhipu =
        normalized.startsWith('glm-') || normalized.startsWith('cogview');
    final isGemini = normalized.startsWith('gemini-');
    return _PublisherModelOption(
      model: model,
      provider: isDeepSeek
          ? '深度求索'
          : isQwen
          ? '千问'
          : isZhipu
          ? '智谱'
          : isGemini
          ? 'Gemini'
          : 'OpenAI',
      credential: isDeepSeek
          ? 'DEEPSEEK_API_KEY · 系统默认'
          : isQwen
          ? 'DASHSCOPE_API_KEY · 系统默认'
          : isZhipu
          ? 'ZHIPU_API_KEY · 系统默认'
          : isGemini
          ? 'GEMINI_API_KEY · 系统默认'
          : 'OPENAI_API_KEY · 系统默认',
    );
  }

  _PublisherModelOption get _selectedModelOption {
    return _modelOptions.firstWhere(
      (option) => option.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
  }

  int get _activeInputCharacterLimit {
    final option = _selectedModelOption;
    return ModelCapabilities.resolve(
      provider: option.provider,
      model: option.model,
    ).productPromptCharacterLimit;
  }
}
