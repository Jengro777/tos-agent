import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/model_capabilities.dart';
import '../models/seller_account.dart';
import '../services/ai_gateway_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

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
          content: Text(message),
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
    final title = const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '模型',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 26,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        SizedBox(height: 7),
        Text(
          '连接 OpenAI、Gemini 等服务商模型，为商品生成和优化提供能力。',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
    final action = AppButton(
      key: const Key('add-model-button'),
      label: '添加模型',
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
            const Expanded(
              child: Text(
                '已连接模型',
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              key: const Key('refresh-model-catalog'),
              tooltip: '刷新模型列表',
              onPressed: _isLoadingModels ? null : _loadModels,
              visualDensity: VisualDensity.compact,
              icon: _isLoadingModels
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: AppColors.textFaint,
                      ),
                    )
                  : const Icon(
                      Icons.sync_rounded,
                      size: 16,
                      color: AppColors.textFaint,
                    ),
            ),
            const SizedBox(width: 4),
            Text(
              '${_models.length} 个模型',
              style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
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
        title: const Text('模型服务文档'),
        children: [
          for (final item in _selectableSuppliers)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(item),
              child: Row(
                children: [
                  Icon(item.icon, size: 17, color: AppColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${item.label} 模型列表')),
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

class _ModelPageHeader extends StatelessWidget {
  const _ModelPageHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.gray200)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: const Row(
        children: [
          Icon(Icons.tune_rounded, size: 18, color: AppColors.textSecondary),
          SizedBox(width: 9),
          Text(
            '模型设置',
            style: TextStyle(
              color: AppColors.textStrong,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          Spacer(),
          _HeaderEnvironment(),
        ],
      ),
    );
  }
}

class _HeaderEnvironment extends StatelessWidget {
  const _HeaderEnvironment();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: AppColors.green,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        const Text(
          'Cloudflare AI Gateway',
          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}

class _CompatibilityNotice extends StatelessWidget {
  const _CompatibilityNotice({required this.onOpenDocs});

  final VoidCallback onOpenDocs;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: AppColors.blue50,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.info_outline_rounded,
              size: 17,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Text(
              'OpenAI、千问、DeepSeek、智谱和 Gemini 使用系统托管的加密凭据；密钥不会下发到浏览器，也不支持查看或删除。',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onOpenDocs,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textStrong,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('查看文档'),
                SizedBox(width: 3),
                Icon(Icons.north_east_rounded, size: 13),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    super.key,
    required this.config,
    required this.showApiKey,
    required this.isTesting,
    required this.balanceValue,
    required this.isRefreshingBalance,
    required this.testMessage,
    required this.testSucceeded,
    required this.onToggleApiKey,
    required this.onTest,
    required this.onRefreshBalance,
    required this.onModelChanged,
    required this.onSetDefault,
    required this.onRemove,
  });

  final _ModelConfig config;
  final bool showApiKey;
  final bool isTesting;
  final String balanceValue;
  final bool isRefreshingBalance;
  final _ModelTestResult? testMessage;
  final bool testSucceeded;
  final VoidCallback onToggleApiKey;
  final VoidCallback onTest;
  final VoidCallback onRefreshBalance;
  final ValueChanged<String> onModelChanged;
  final VoidCallback onSetDefault;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: config.isDefault ? const Color(0xFFD8D4FE) : AppColors.gray200,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: config.supplier.iconBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  config.supplier.icon,
                  color: AppColors.textStrong,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: PopupMenuButton<String>(
                            key: Key('model-selector-${config.id}'),
                            tooltip: '切换模型',
                            initialValue: config.modelName,
                            onSelected: onModelChanged,
                            color: Colors.white,
                            surfaceTintColor: Colors.white,
                            itemBuilder: (context) => [
                              for (
                                var index = 0;
                                index < config.availableModels.length;
                                index++
                              )
                                PopupMenuItem(
                                  key: Key('model-choice-${config.id}-$index'),
                                  value: config.availableModels[index],
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          config.availableModels[index],
                                        ),
                                      ),
                                      if (config.modelName ==
                                          config.availableModels[index])
                                        const Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                          color: AppColors.purple600,
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    config.modelName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textStrong,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 17,
                                  color: AppColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (config.isDefault) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.purple50,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              '默认',
                              style: TextStyle(
                                color: AppColors.purple700,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${config.supplier.label} · ${config.credentialLabel}',
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              _ConnectedBadge(managed: config.managed),
              const SizedBox(width: 6),
              if (!config.isDefault || !config.managed)
                PopupMenuButton<String>(
                  key: const Key('model-card-actions'),
                  tooltip: '模型操作',
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                  onSelected: (value) {
                    if (value == 'default') onSetDefault();
                    if (value == 'remove') onRemove();
                  },
                  itemBuilder: (context) => [
                    if (!config.isDefault)
                      const PopupMenuItem(
                        value: 'default',
                        child: Text('设为默认模型'),
                      ),
                    if (!config.managed)
                      const PopupMenuItem(
                        value: 'remove',
                        child: Text(
                          '移除模型',
                          style: TextStyle(color: AppColors.red),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 18),
          const AppDivider(color: AppColors.gray100),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final details = _ModelMetadata(
                label: 'API Key',
                value: config.managed
                    ? '${config.supplier.label} 系统密钥 · 加密不可见'
                    : showApiKey
                    ? '${config.credentialLabel} · ${config.apiKey}'
                    : '${config.credentialLabel} · ${_maskedApiKey(config.apiKey)}',
                trailing: config.managed
                    ? const Icon(
                        Icons.lock_rounded,
                        size: 15,
                        color: AppColors.green600,
                      )
                    : IconButton(
                        key: const Key('toggle-model-api-key'),
                        onPressed: onToggleApiKey,
                        tooltip: showApiKey ? '隐藏 API Key' : '显示 API Key',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          showApiKey
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 17,
                          color: AppColors.textMuted,
                        ),
                      ),
              );
              final protocol = _ModelMetadata(
                label: '接口协议',
                value: config.supplier == _ModelSupplier.gemini
                    ? 'Gemini API'
                    : 'OpenAI Compatible',
              );
              final balance = _ModelMetadata(
                label: '账户余额',
                value: balanceValue,
                trailing: config.managed
                    ? IconButton(
                        key: Key('refresh-model-balance-${config.id}'),
                        onPressed: isRefreshingBalance
                            ? null
                            : onRefreshBalance,
                        tooltip: '刷新余额',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        icon: isRefreshingBalance
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.6,
                                  color: AppColors.textFaint,
                                ),
                              )
                            : const Icon(
                                Icons.refresh_rounded,
                                size: 15,
                                color: AppColors.textFaint,
                              ),
                      )
                    : null,
              );
              if (constraints.maxWidth < 620) {
                return Column(
                  children: [
                    details,
                    const SizedBox(height: 14),
                    protocol,
                    const SizedBox(height: 14),
                    balance,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: details),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: protocol),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: balance),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          const AppDivider(color: AppColors.gray100),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  '模型能力',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '能力以实际模型为准',
                style: TextStyle(
                  color: AppColors.textFaint.withValues(alpha: 0.9),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ModelCapabilityWrap(
            capabilities: _modelCapabilities(config.supplier, config.modelName),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (testMessage != null) ...[
                Icon(
                  testSucceeded
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  size: 14,
                  color: testSucceeded ? AppColors.green600 : AppColors.red,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    testMessage!.message,
                    style: TextStyle(
                      color: testSucceeded ? AppColors.green600 : AppColors.red,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              const SizedBox(width: 12),
              AppButton(
                key: Key('test-connected-model-${config.id}'),
                label: isTesting
                    ? config.managed
                          ? '检查中...'
                          : '测试中...'
                    : config.managed
                    ? '测试系统模型'
                    : '测试连接',
                icon: isTesting
                    ? null
                    : config.managed
                    ? Icons.cloud_done_outlined
                    : Icons.wifi_tethering_rounded,
                onPressed: isTesting ? null : onTest,
                variant: AppButtonVariant.secondary,
                small: true,
                trailing: isTesting
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: AppColors.textFaint,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModelCapabilityWrap extends StatelessWidget {
  const _ModelCapabilityWrap({required this.capabilities});

  final List<_ModelCapability> capabilities;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final capability in capabilities)
          _ModelCapabilityChip(capability: capability),
      ],
    );
  }
}

class _ModelCapabilityChip extends StatelessWidget {
  const _ModelCapabilityChip({required this.capability});

  final _ModelCapability capability;

  @override
  Widget build(BuildContext context) {
    final supported = capability.isSupported;
    final foreground = supported ? AppColors.green600 : AppColors.textFaint;
    final background = supported ? AppColors.green50 : AppColors.gray50;
    final border = supported ? const Color(0xFFBBF7D0) : AppColors.gray200;
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 7, 10, 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            supported ? Icons.check_circle_rounded : Icons.block_rounded,
            size: 14,
            color: foreground,
          ),
          const SizedBox(width: 6),
          Text(
            capability.label,
            style: TextStyle(
              color: supported ? AppColors.textSecondary : AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            capability.statusLabel,
            style: TextStyle(
              color: foreground,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelMetadata extends StatelessWidget {
  const _ModelMetadata({
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textFaint,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            trailing ?? const SizedBox.shrink(),
          ],
        ),
      ],
    );
  }
}

class _ConnectedBadge extends StatelessWidget {
  const _ConnectedBadge({required this.managed});

  final bool managed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.green50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            managed ? Icons.lock_rounded : Icons.check_circle_rounded,
            size: 12,
            color: AppColors.green600,
          ),
          const SizedBox(width: 4),
          Text(
            managed ? '系统托管' : '已连接',
            style: const TextStyle(
              color: AppColors.green600,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelCatalogState extends StatelessWidget {
  const _ModelCatalogState({
    required this.message,
    this.loading = false,
    this.onRetry,
  });

  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Column(
        children: [
          if (loading)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.textFaint,
              size: 24,
            ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            AppButton(
              label: '重新获取',
              onPressed: onRetry,
              variant: AppButtonVariant.secondary,
              small: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _UnavailableProviderCard extends StatelessWidget {
  const _UnavailableProviderCard({
    super.key,
    required this.provider,
    required this.state,
    required this.isRefreshing,
    required this.onRefresh,
  });

  final String provider;
  final AiModelCatalogProvider state;
  final bool isRefreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final providerLabel = switch (provider) {
      'openai' => 'OpenAI',
      'qwen' => '千问',
      'deepseek' => 'DeepSeek',
      'zhipu' => '智谱',
      'gemini' => 'Gemini',
      _ => provider,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.gray100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              switch (provider) {
                'openai' => Icons.blur_circular_rounded,
                'qwen' => Icons.auto_awesome_rounded,
                'gemini' => Icons.auto_awesome_rounded,
                _ => Icons.psychology_alt_outlined,
              },
              size: 18,
              color: AppColors.textFaint,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$providerLabel 模型目录不可用',
                        style: const TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const _ConnectedBadge(managed: true),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  state.message?.trim().isNotEmpty == true
                      ? state.message!.trim()
                      : '供应商没有返回可用于文本生成的模型',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
                if (state.source.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '查询路径：${state.source}',
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          AppButton(
            key: Key('refresh-unavailable-model-provider-$provider'),
            label: isRefreshing ? '获取中...' : '重新获取',
            icon: isRefreshing ? null : Icons.refresh_rounded,
            onPressed: isRefreshing ? null : onRefresh,
            variant: AppButtonVariant.secondary,
            small: true,
            trailing: isRefreshing
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: AppColors.textFaint,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _EmptyModelState extends StatelessWidget {
  const _EmptyModelState({required this.onAddModel});

  final VoidCallback onAddModel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 42),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              color: AppColors.gray100,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.memory_outlined,
              color: AppColors.textFaint,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '还没有连接模型',
            style: TextStyle(
              color: AppColors.textStrong,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            '添加一个兼容 OpenAI 协议的模型即可开始使用。',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 18),
          AppButton(
            label: '添加模型',
            icon: Icons.add_rounded,
            onPressed: onAddModel,
            variant: AppButtonVariant.primary,
          ),
        ],
      ),
    );
  }
}

class _AddModelDialog extends StatefulWidget {
  const _AddModelDialog({
    required this.availableModels,
    required this.loadModels,
  });

  final Map<_ModelSupplier, List<String>> availableModels;
  final Future<List<String>> Function(_ModelSupplier supplier, String apiKey)
  loadModels;

  @override
  State<_AddModelDialog> createState() => _AddModelDialogState();
}

class _AddModelDialogState extends State<_AddModelDialog> {
  final TextEditingController _apiKeyController = TextEditingController();
  final TextEditingController _credentialLabelController =
      TextEditingController(text: '个人密钥');
  late _ModelSupplier _supplier;
  late String _modelName;
  bool _obscureApiKey = true;
  bool _hasTriedSave = false;
  bool _isTesting = false;
  String? _testMessage;
  bool _testSucceeded = false;
  int _testRun = 0;
  late final Map<_ModelSupplier, List<String>> _availableModels;

  List<String> _modelsFor(_ModelSupplier supplier) =>
      _availableModels[supplier] ?? const [];

  String _firstModelFor(_ModelSupplier supplier) {
    final models = _modelsFor(supplier);
    return models.isEmpty ? '' : models.first;
  }

  @override
  void initState() {
    super.initState();
    _availableModels = {
      for (final entry in widget.availableModels.entries)
        entry.key: List<String>.from(entry.value),
    };
    _supplier = _ModelSupplier.openAi;
    for (final supplier in _selectableSuppliers) {
      if (_modelsFor(supplier).isNotEmpty) {
        _supplier = supplier;
        break;
      }
    }
    _modelName = _firstModelFor(_supplier);
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _credentialLabelController.dispose();
    super.dispose();
  }

  void _changeSupplier(_ModelSupplier? supplier) {
    if (supplier == null) return;
    setState(() {
      _testRun++;
      _isTesting = false;
      _supplier = supplier;
      _modelName = _firstModelFor(supplier);
      _testMessage = null;
      _testSucceeded = false;
    });
  }

  Future<void> _testConnection() async {
    if (_apiKeyController.text.trim().isEmpty) {
      setState(() {
        _hasTriedSave = true;
        _testSucceeded = false;
        _testMessage = '请先输入 API Key';
      });
      return;
    }
    final run = ++_testRun;
    final supplier = _supplier;
    final apiKey = _apiKeyController.text.trim();
    setState(() {
      _isTesting = true;
      _testMessage = null;
      _testSucceeded = false;
    });
    try {
      if (supplier != _ModelSupplier.compatible) {
        final models = await widget.loadModels(supplier, apiKey);
        if (!mounted || run != _testRun || supplier != _supplier) return;
        setState(() {
          _availableModels[supplier] = models;
          _modelName = models.first;
          _isTesting = false;
          _testSucceeded = true;
          _testMessage = '连接成功，已获取 ${models.length} 个可用模型';
        });
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 650));
        if (!mounted || run != _testRun || supplier != _supplier) return;
        setState(() {
          _isTesting = false;
          _testSucceeded = true;
          _testMessage = '连接成功，模型可用';
        });
      }
    } on Object catch (error) {
      if (!mounted || run != _testRun || supplier != _supplier) return;
      setState(() {
        _isTesting = false;
        _testSucceeded = false;
        _testMessage = '$error';
      });
    }
  }

  void _save() {
    if (_isTesting) return;
    final apiKey = _apiKeyController.text.trim();
    final credentialLabel = _credentialLabelController.text.trim();
    if (apiKey.isEmpty ||
        credentialLabel.isEmpty ||
        _modelName.trim().isEmpty) {
      setState(() {
        _hasTriedSave = true;
        _testMessage = null;
      });
      return;
    }
    Navigator.of(context).pop(
      _ModelDraft(
        supplier: _supplier,
        apiKey: apiKey,
        modelName: _modelName,
        credentialLabel: credentialLabel,
        availableModels: _modelsFor(_supplier),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalInset = screenWidth < 720 ? 16.0 : 32.0;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: horizontalInset,
        vertical: 24,
      ),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 660,
          maxHeight: MediaQuery.sizeOf(context).height - 48,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 20, 18, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '添加模型',
                      style: TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('close-add-model-dialog'),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: '关闭',
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.textFaint,
                    ),
                  ),
                ],
              ),
            ),
            const AppDivider(color: AppColors.gray100),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(26, 20, 26, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '供应商（仅支持 OpenAI 兼容协议 API）',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _openDocumentation,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.textSecondary,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 4,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('查看文档', style: TextStyle(fontSize: 11)),
                              SizedBox(width: 3),
                              Icon(Icons.north_east_rounded, size: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AppSelect<_ModelSupplier>(
                      key: const Key('model-supplier-select'),
                      value: _supplier,
                      enabled: !_isTesting,
                      items: [
                        for (final supplier in _selectableSuppliers)
                          DropdownMenuItem(
                            value: supplier,
                            child: Row(
                              children: [
                                Icon(
                                  supplier.icon,
                                  size: 17,
                                  color: AppColors.textStrong,
                                ),
                                const SizedBox(width: 9),
                                Text(supplier.label),
                              ],
                            ),
                          ),
                      ],
                      onChanged: _changeSupplier,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      '凭据名称',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('model-credential-label-input'),
                      controller: _credentialLabelController,
                      enabled: !_isTesting,
                      cursorColor: AppColors.textStrong,
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        hintText: '例如：工作账号、备用密钥',
                        errorText:
                            _hasTriedSave &&
                                _credentialLabelController.text.trim().isEmpty
                            ? '请输入凭据名称'
                            : null,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'API Key',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('model-api-key-input'),
                            controller: _apiKeyController,
                            enabled: !_isTesting,
                            obscureText: _obscureApiKey,
                            onChanged: (_) {
                              _testRun++;
                              setState(() {
                                _hasTriedSave = false;
                                _testMessage = null;
                                _testSucceeded = false;
                              });
                            },
                            cursorColor: AppColors.textStrong,
                            style: const TextStyle(
                              color: AppColors.textStrong,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              hintText: '输入你的 API Key',
                              errorText: _hasTriedSave ? '请输入 API Key' : null,
                              suffixIcon: IconButton(
                                onPressed: () {
                                  setState(() {
                                    _obscureApiKey = !_obscureApiKey;
                                  });
                                },
                                tooltip: _obscureApiKey
                                    ? '显示 API Key'
                                    : '隐藏 API Key',
                                icon: Icon(
                                  _obscureApiKey
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 17,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 42,
                          child: AppButton(
                            key: const Key('test-model-connection'),
                            label: _isTesting ? '测试中...' : '测试连接',
                            onPressed: _isTesting ? null : _testConnection,
                            variant: AppButtonVariant.secondary,
                          ),
                        ),
                      ],
                    ),
                    if (_testMessage != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            _testSucceeded
                                ? Icons.check_circle_rounded
                                : Icons.error_outline_rounded,
                            size: 14,
                            color: _testSucceeded
                                ? AppColors.green600
                                : AppColors.red,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _testMessage!,
                              style: TextStyle(
                                color: _testSucceeded
                                    ? AppColors.green600
                                    : AppColors.red,
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    const Text(
                      '模型名称',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AppSelect<String>(
                      key: const Key('model-name-select'),
                      value: _modelName,
                      enabled: !_isTesting && _modelsFor(_supplier).isNotEmpty,
                      hint: '请先获取模型列表',
                      items: [
                        for (
                          var index = 0;
                          index < _modelsFor(_supplier).length;
                          index++
                        )
                          DropdownMenuItem(
                            key: Key('model-name-option-$index'),
                            value: _modelsFor(_supplier)[index],
                            child: Text(_modelsFor(_supplier)[index]),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _modelName = value);
                      },
                    ),
                    if (_supplier != _ModelSupplier.compatible &&
                        _modelsFor(_supplier).isEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        _isTesting
                            ? '正在从 ${_supplier.modelSourceLabel} 获取模型列表...'
                            : '输入 API Key 后点击“测试连接”获取模型列表。',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Icon(
                          Icons.swap_horiz_rounded,
                          size: 15,
                          color: AppColors.textMuted,
                        ),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            '保存后可在“已连接模型”区域切换默认模型。',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const AppDivider(color: AppColors.gray100),
                    const SizedBox(height: 16),
                    const Row(
                      children: [
                        Expanded(
                          child: Text(
                            '模型能力',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '能力以实际模型为准',
                          style: TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _ModelCapabilityWrap(
                      capabilities: _modelCapabilities(_supplier, _modelName),
                    ),
                  ],
                ),
              ),
            ),
            const AppDivider(color: AppColors.gray100),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 14, 24, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    label: '取消',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('save-model-button'),
                    label: '保存',
                    onPressed: _isTesting ? null : _save,
                    variant: AppButtonVariant.primary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDocumentation() async {
    final launched = await launchUrl(
      Uri.parse(_supplier.documentationUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!launched || !mounted) return;
  }
}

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
