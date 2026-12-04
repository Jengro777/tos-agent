import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/model_capabilities.dart';
import '../../models/seller_account.dart';
import '../../l10n/app_localizations.dart';
import '../../services/ai/ai_gateway_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

part 'models/model_page_models.dart';
part 'widgets/add_model_dialog.dart';
part 'widgets/model_card.dart';
part 'widgets/model_page_header.dart';
part 'widgets/model_page_states.dart';

class ModelPage extends StatefulWidget {
  const ModelPage({
    super.key,
    required this.activeStore,
    required this.aiGatewayService,
    required this.defaultModel,
    this.onDefaultModelChanged,
  });

  final SellerSession activeStore;
  final AiGatewayService aiGatewayService;
  final String defaultModel;
  final ValueChanged<String>? onDefaultModelChanged;

  @override
  State<ModelPage> createState() => _ModelPageState();
}

class _ModelPageState extends State<ModelPage> {
  final Set<int> _visibleApiKeys = {};
  final Set<String> _testingModelIds = {};
  final Map<String, _ModelTestResult> _modelTestMessages = {};
  Map<String, AiProviderBalance> _balances = const {};
  AiModelCatalog? _modelCatalog;
  List<_ModelConfig> _models = const [];
  bool _isLoadingBalances = false;
  bool _isLoadingModels = true;
  String? _balanceError;
  String? _modelCatalogError;
  int _balanceLoadRun = 0;
  int _modelCatalogLoadRun = 0;
  int _nextModelId = 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadBalances());
      unawaited(_loadModels());
    });
  }

  @override
  void didUpdateWidget(covariant ModelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeStore.key != oldWidget.activeStore.key ||
        widget.activeStore.token.accessToken !=
            oldWidget.activeStore.token.accessToken) {
      unawaited(_loadBalances());
      unawaited(_loadModels());
    } else if (widget.defaultModel != oldWidget.defaultModel) {
      final catalog = _modelCatalog;
      if (catalog != null) _applyModelCatalog(catalog);
    }
  }

  Future<void> _loadModels() async {
    final run = ++_modelCatalogLoadRun;
    setState(() {
      _isLoadingModels = true;
      _modelCatalogError = null;
    });
    try {
      final catalog = await widget.aiGatewayService.fetchModelCatalog(
        session: widget.activeStore,
      );
      if (!mounted || run != _modelCatalogLoadRun) return;
      _applyModelCatalog(catalog);
    } on Object catch (error) {
      if (!mounted || run != _modelCatalogLoadRun) return;
      setState(() {
        _isLoadingModels = false;
        _modelCatalogError = error.toString();
      });
    }
  }

  Future<void> _syncModelCatalog() async {
    if (_isLoadingModels) return;
    await Future.wait([_loadModels(), _loadBalances()]);
    if (!mounted) return;
    _showMessage(_modelCatalogError == null ? '模型列表与账户状态已同步' : '模型同步失败，请稍后重试');
  }

  void _applyModelCatalog(AiModelCatalog catalog) {
    final providers = [
      ('openai', _ModelSupplier.openAi),
      ('qwen', _ModelSupplier.qwen),
      ('deepseek', _ModelSupplier.deepSeek),
      ('zhipu', _ModelSupplier.zhipu),
      ('gemini', _ModelSupplier.gemini),
    ];
    final userModels = _models
        .where((model) => !model.managed)
        .toList(growable: false);
    final managedModels = <_ModelConfig>[];
    final availableModelNames = <String>{};
    for (final (provider, supplier) in providers) {
      final providerState = catalog.providers[provider];
      final recommended = providerState?.recommendedModels ?? const [];
      final recommendedIds = recommended.map((model) => model.id).toSet();
      final available = [
        ...recommended,
        ...catalog
            .modelsFor(provider)
            .where((model) => !recommendedIds.contains(model.id)),
      ];
      if (available.isEmpty) continue;
      availableModelNames.addAll(available.map((model) => model.id));
      final preferred = widget.defaultModel.trim();
      final modelName = available.any((model) => model.id == preferred)
          ? preferred
          : available.first.id;
      managedModels.add(
        _ModelConfig(
          id: 'managed-$provider',
          supplier: supplier,
          modelName: modelName,
          availableModels: available
              .map((model) => model.id)
              .toList(growable: false),
          apiKey: '',
          managed: true,
          credentialLabel: '系统默认',
          isDefault: false,
        ),
      );
    }
    final preferred = widget.defaultModel.trim();
    final hasUserDefault = userModels.any(
      (model) => model.modelName == preferred,
    );
    if (preferred.isNotEmpty &&
        !availableModelNames.contains(preferred) &&
        !hasUserDefault) {
      final supplier = _managedSupplierForModel(preferred);
      final providerState = supplier.providerKey == null
          ? null
          : catalog.providers[supplier.providerKey];
      if (providerState?.available != true) {
        managedModels.insert(
          0,
          _ModelConfig(
            id: 'managed-fallback',
            supplier: supplier,
            modelName: preferred,
            availableModels: [preferred],
            apiKey: '',
            managed: true,
            credentialLabel: '系统默认',
            isDefault: false,
          ),
        );
      }
    }
    String? matchedDefault;
    for (final model in managedModels) {
      if (model.modelName == widget.defaultModel.trim()) {
        matchedDefault = model.modelName;
        break;
      }
    }
    final selectedDefault =
        matchedDefault ??
        (hasUserDefault
            ? preferred
            : managedModels.isEmpty
            ? widget.defaultModel
            : managedModels.first.modelName);
    final nextModels = [
      for (final model in managedModels)
        model.copyWith(
          modelName: model.modelName == selectedDefault
              ? selectedDefault
              : model.modelName,
          isDefault: model.modelName == selectedDefault,
        ),
      ...userModels,
    ];
    setState(() {
      _modelCatalog = catalog;
      _models = nextModels;
      _isLoadingModels = false;
    });
    if (selectedDefault.isNotEmpty && selectedDefault != widget.defaultModel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && selectedDefault != widget.defaultModel) {
          widget.onDefaultModelChanged?.call(selectedDefault);
        }
      });
    }
  }

  Future<void> _loadBalances() async {
    final run = ++_balanceLoadRun;
    setState(() {
      _isLoadingBalances = true;
      _balanceError = null;
    });
    try {
      final balances = await widget.aiGatewayService.fetchBalances(
        session: widget.activeStore,
      );
      if (!mounted || run != _balanceLoadRun) return;
      setState(() {
        _balances = balances;
        _isLoadingBalances = false;
      });
    } on Object catch (error) {
      if (!mounted || run != _balanceLoadRun) return;
      setState(() {
        _isLoadingBalances = false;
        _balanceError = error.toString();
      });
    }
  }

  AiProviderBalance? _balanceFor(_ModelConfig model) {
    if (!model.managed) return null;
    final provider = switch (model.supplier) {
      _ModelSupplier.openAi => 'openai',
      _ModelSupplier.qwen => 'qwen',
      _ModelSupplier.deepSeek => 'deepseek',
      _ModelSupplier.zhipu => 'zhipu',
      _ModelSupplier.gemini => 'gemini',
      _ModelSupplier.compatible => null,
    };
    return provider == null ? null : _balances[provider];
  }

  String _balanceValue(_ModelConfig model) {
    if (!model.managed) return '个人密钥 · 请在供应商控制台查看';
    final balance = _balanceFor(model);
    if (balance != null) return balance.displayValue;
    if (_isLoadingBalances) return '查询中...';
    return _balanceError == null ? '暂不可用' : '余额查询失败';
  }

  List<Widget> _buildUnavailableProviders() {
    final catalog = _modelCatalog;
    if (catalog == null) return const [];
    final widgets = <Widget>[];
    for (final provider in ['openai', 'qwen', 'deepseek', 'zhipu', 'gemini']) {
      final state = catalog.providers[provider];
      if (state == null || (state.available && state.models.isNotEmpty)) {
        continue;
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _UnavailableProviderCard(
            key: Key('unavailable-model-provider-$provider'),
            provider: provider,
            state: state,
            isRefreshing: _isLoadingModels,
            onRefresh: _loadModels,
          ),
        ),
      );
    }
    return widgets;
  }

  Future<void> _addModel() async {
    final catalog = _modelCatalog;
    final availableModels = {
      _ModelSupplier.openAi:
          catalog
              ?.modelsFor('openai')
              .map((model) => model.id)
              .toList(growable: false) ??
          const <String>[],
      _ModelSupplier.qwen:
          catalog
              ?.modelsFor('qwen')
              .map((model) => model.id)
              .toList(growable: false) ??
          const <String>[],
      _ModelSupplier.deepSeek:
          catalog
              ?.modelsFor('deepseek')
              .map((model) => model.id)
              .toList(growable: false) ??
          const <String>[],
      _ModelSupplier.zhipu:
          catalog
              ?.modelsFor('zhipu')
              .map((model) => model.id)
              .toList(growable: false) ??
          const <String>[],
      _ModelSupplier.gemini:
          catalog
              ?.modelsFor('gemini')
              .map((model) => model.id)
              .toList(growable: false) ??
          const <String>[],
      _ModelSupplier.compatible: const ['自定义模型'],
    };
    final draft = await showDialog<_ModelDraft>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.46),
      builder: (context) => _AddModelDialog(
        availableModels: availableModels,
        loadModels: _loadModelsWithApiKey,
      ),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _models.add(
        _ModelConfig(
          id: 'model-${_nextModelId++}',
          supplier: draft.supplier,
          modelName: draft.modelName,
          availableModels: draft.availableModels.isEmpty
              ? [draft.modelName]
              : draft.availableModels,
          apiKey: draft.apiKey,
          managed: false,
          credentialLabel: draft.credentialLabel,
          isDefault: _models.isEmpty,
        ),
      );
    });
    _showMessage('模型已添加');
  }

  Future<List<String>> _loadModelsWithApiKey(
    _ModelSupplier supplier,
    String apiKey,
  ) async {
    final provider = supplier.providerKey;
    if (provider == null) {
      throw const AiGatewayException('兼容服务不能自动获取模型列表');
    }
    final catalog = await widget.aiGatewayService.fetchModelCatalogWithApiKey(
      session: widget.activeStore,
      provider: provider,
      apiKey: apiKey,
    );
    final state = catalog.providers[provider];
    final recommendedIds =
        state?.recommendedModels.map((model) => model.id).toSet() ??
        const <String>{};
    final models = state == null
        ? const <String>[]
        : [
            ...state.recommendedModels.map((model) => model.id),
            ...state.models
                .where((model) => !recommendedIds.contains(model.id))
                .map((model) => model.id),
          ];
    if (!(state?.available ?? false) || models.isEmpty) {
      throw AiGatewayException(
        state?.message?.trim().isNotEmpty == true
            ? state!.message!
            : '未返回当前 Key 可用的模型',
      );
    }
    return models;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.localizeFallback(message)),
          behavior: SnackBarBehavior.floating,
          width: 280,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
  }

  void _setDefault(int index) {
    final modelName = _models[index].modelName;
    setState(() {
      for (var i = 0; i < _models.length; i++) {
        _models[i] = _models[i].copyWith(isDefault: i == index);
      }
    });
    widget.onDefaultModelChanged?.call(modelName);
    _showMessage('已将 $modelName 设为默认模型');
  }

  void _changeModel(String modelId, String modelName) {
    final index = _models.indexWhere((model) => model.id == modelId);
    if (index < 0 || _models[index].modelName == modelName) return;
    setState(() {
      _models[index] = _models[index].copyWith(modelName: modelName);
      _modelTestMessages.remove(modelId);
    });
    if (_models[index].isDefault) {
      widget.onDefaultModelChanged?.call(modelName);
    }
    _showMessage('已切换为 $modelName');
  }

  void _removeModel(int index) {
    final removed = _models[index];
    if (removed.managed) {
      _showMessage('系统默认模型不可移除');
      return;
    }
    setState(() {
      _models.removeAt(index);
      _visibleApiKeys.clear();
      _testingModelIds.remove(removed.id);
      _modelTestMessages.remove(removed.id);
      if (removed.isDefault && _models.isNotEmpty) {
        _models[0] = _models[0].copyWith(isDefault: true);
      }
    });
    if (removed.isDefault && _models.isNotEmpty) {
      widget.onDefaultModelChanged?.call(_models[0].modelName);
    }
    _showMessage('已移除 ${removed.modelName}');
  }

  Future<void> _testModelConnection(_ModelConfig model) async {
    if (_testingModelIds.contains(model.id)) return;
    setState(() {
      _testingModelIds.add(model.id);
      _modelTestMessages.remove(model.id);
    });
    try {
      if (model.managed) {
        final provider = switch (model.supplier) {
          _ModelSupplier.openAi => 'openai',
          _ModelSupplier.qwen => 'qwen',
          _ModelSupplier.deepSeek => 'deepseek',
          _ModelSupplier.zhipu => 'zhipu',
          _ModelSupplier.gemini => 'gemini',
          _ModelSupplier.compatible => null,
        };
        if (provider == null) {
          throw const AiGatewayException('兼容服务不支持系统默认凭据');
        }
        await widget.aiGatewayService.testConnection(
          session: widget.activeStore,
          provider: provider,
          model: model.modelName,
        );
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 650));
      }
      if (!mounted) return;
      final stillConnected = _models.any((item) => item.id == model.id);
      setState(() {
        _testingModelIds.remove(model.id);
        if (stillConnected) {
          _modelTestMessages[model.id] = _ModelTestResult(
            message: model.managed ? '系统模型可用 · 响应正常' : '连接成功 · 响应正常',
            succeeded: true,
          );
        }
      });
      if (stillConnected) {
        _showMessage(
          model.managed
              ? '${model.modelName} 系统托管服务正常'
              : '${model.modelName} 连接成功',
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      final message = error is AiGatewayException && error.isAuthenticationError
          ? '店铺登录状态异常：${error.message}'
          : error is AiGatewayException && error.upstream != null
          ? '连接失败（${error.upstream}）：${error.message}'
          : '连接失败：$error';
      setState(() {
        _testingModelIds.remove(model.id);
        _modelTestMessages[model.id] = _ModelTestResult(
          message: message,
          succeeded: false,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const _ModelPageHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPageHeading(),
                        const SizedBox(height: 24),
                        _CompatibilityNotice(onOpenDocs: _openDocs),
                        const SizedBox(height: 24),
                        _buildModelSection(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageHeading() {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('workspace.models', '模型'),
          style: const TextStyle(
            color: AppColors.textStrong,
            fontSize: 26,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          context.tr(
            'ui.connect_openai_gemini_other',
            '连接 OpenAI、Gemini 等服务商模型，为商品生成和优化提供能力。',
          ),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
    final action = AppButton(
      key: const Key('add-model-button'),
      label: context.tr('ui.add_model', '添加模型'),
      icon: Icons.add_rounded,
      onPressed: _addModel,
      variant: AppButtonVariant.primary,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, const SizedBox(height: 18), action],
          );
        }
        return Row(
          children: [
            Expanded(child: title),
            action,
          ],
        );
      },
    );
  }

  Widget _buildModelSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('ui.connected_models', '已连接模型'),
                style: const TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              context.l10n.isEnglish
                  ? '${_models.length} models'
                  : '${_models.length} 个模型',
              style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
            ),
            const SizedBox(width: 10),
            AppButton(
              key: const Key('sync-model-catalog'),
              label: _isLoadingModels
                  ? context.tr('ui.syncing', '同步中...')
                  : context.tr('ui.sync_models', '同步模型'),
              icon: Icons.sync_rounded,
              onPressed: _isLoadingModels ? null : _syncModelCatalog,
              variant: AppButtonVariant.outline,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoadingModels && _models.isEmpty)
          _ModelCatalogState(message: '正在从供应商获取可用模型...', loading: true)
        else if (_modelCatalogError != null && _models.isEmpty)
          _ModelCatalogState(message: _modelCatalogError!, onRetry: _loadModels)
        else if (_models.isEmpty)
          _EmptyModelState(onAddModel: _addModel)
        else
          for (var index = 0; index < _models.length; index++) ...[
            if (index > 0) const SizedBox(height: 12),
            _ModelCard(
              key: Key('model-card-$index'),
              config: _models[index],
              showApiKey: _visibleApiKeys.contains(index),
              isTesting: _testingModelIds.contains(_models[index].id),
              balanceValue: _balanceValue(_models[index]),
              isRefreshingBalance: _isLoadingBalances,
              testMessage: _modelTestMessages[_models[index].id],
              testSucceeded:
                  _modelTestMessages[_models[index].id]?.succeeded ?? false,
              onToggleApiKey: () {
                if (_models[index].managed) return;
                setState(() {
                  if (!_visibleApiKeys.add(index)) {
                    _visibleApiKeys.remove(index);
                  }
                });
              },
              onTest: () => _testModelConnection(_models[index]),
              onRefreshBalance: _loadBalances,
              onModelChanged: (modelName) {
                _changeModel(_models[index].id, modelName);
              },
              onSetDefault: () => _setDefault(index),
              onRemove: () => _removeModel(index),
            ),
          ],
        ..._buildUnavailableProviders(),
      ],
    );
  }

  Future<void> _openDocs() async {
    final supplier = await showDialog<_ModelSupplier>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.tr('ui.model_service_docs', '模型服务文档')),
        children: [
          for (final item in _selectableSuppliers)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(item),
              child: Row(
                children: [
                  Icon(item.icon, size: 17, color: AppColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.l10n.isEnglish
                          ? '${context.localizeFallback(item.label)} model list'
                          : '${item.label} 模型列表',
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (supplier == null || !mounted) return;
    final launched = await launchUrl(
      Uri.parse(supplier.documentationUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      _showMessage('无法打开 ${supplier.label} 文档');
    }
  }
}
