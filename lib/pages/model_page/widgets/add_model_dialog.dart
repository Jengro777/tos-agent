part of '../model_page.dart';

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
                  Expanded(
                    child: Text(
                      context.tr('ui.add_model', '添加模型'),
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('close-add-model-dialog'),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: context.tr('common.close', '关闭'),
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
                        Expanded(
                          child: Text(
                            context.tr(
                              'ui.provider_openai_943dc3',
                              '供应商（仅支持 OpenAI 兼容协议 API）',
                            ),
                            style: const TextStyle(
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                context.tr('ui.view_docs', '查看文档'),
                                style: const TextStyle(fontSize: 11),
                              ),
                              const SizedBox(width: 3),
                              const Icon(Icons.north_east_rounded, size: 12),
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
                                Text(context.localizeFallback(supplier.label)),
                              ],
                            ),
                          ),
                      ],
                      onChanged: _changeSupplier,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      context.tr('model.credential_name', '凭据名称'),
                      style: const TextStyle(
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
                        hintText: context.tr(
                          'ui.example_work_account_backup',
                          '例如：工作账号、备用密钥',
                        ),
                        errorText:
                            _hasTriedSave &&
                                _credentialLabelController.text.trim().isEmpty
                            ? context.tr('ui.enter_credential_name', '请输入凭据名称')
                            : null,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'API Key',
                      style: const TextStyle(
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
                              hintText: context.tr(
                                'ui.enter_api_key',
                                '输入你的 API Key',
                              ),
                              errorText: _hasTriedSave
                                  ? context.tr(
                                      'ui.enter_api_key_e679',
                                      '请输入 API Key',
                                    )
                                  : null,
                              suffixIcon: IconButton(
                                onPressed: () {
                                  setState(() {
                                    _obscureApiKey = !_obscureApiKey;
                                  });
                                },
                                tooltip: _obscureApiKey
                                    ? context.tr(
                                        'ui.show_api_key',
                                        '显示 API Key',
                                      )
                                    : context.tr(
                                        'ui.hide_api_key',
                                        '隐藏 API Key',
                                      ),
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
                            label: _isTesting
                                ? context.tr('ui.testing', '测试中...')
                                : context.tr('ui.test_connection', '测试连接'),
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
                              context.localizeFallback(_testMessage!),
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
                    Text(
                      context.tr('model.name', '模型名称'),
                      style: const TextStyle(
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
                      hint: context.tr('ui.fetch_model_list_first', '请先获取模型列表'),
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
                        context.l10n.isEnglish
                            ? _isTesting
                                  ? 'Fetching models from '
                                        '${context.localizeFallback(_supplier.modelSourceLabel)}...'
                                  : 'Enter an API Key and select "Test connection" '
                                        'to fetch models.'
                            : _isTesting
                            ? '正在从 ${_supplier.modelSourceLabel} 获取模型列表...'
                            : '输入 API Key 后点击“测试连接”获取模型列表。',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.swap_horiz_rounded,
                          size: 15,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            context.tr(
                              'ui.after_saving_switch_default',
                              '保存后可在“已连接模型”区域切换默认模型。',
                            ),
                            style: const TextStyle(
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('model.capabilities', '模型能力'),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          context.tr(
                            'ui.capabilities_depend_dc9395',
                            '能力以实际模型为准',
                          ),
                          style: const TextStyle(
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
                    label: context.tr('common.cancel', '取消'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('save-model-button'),
                    label: context.tr('common.save', '保存'),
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
