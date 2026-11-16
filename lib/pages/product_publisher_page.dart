import 'package:flutter/material.dart';

import '../controllers/ai_chat_controller.dart';
import '../models/ai_optimization.dart';
import '../models/model_capabilities.dart';
import '../models/seller_account.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_chat_panel.dart';
import '../widgets/ai_workspace_panel.dart';
import '../widgets/material_panel.dart';
import '../widgets/prompt_editor_dialog.dart';
import '../widgets/ui_kit.dart';

class ProductPublisherPage extends StatefulWidget {
  const ProductPublisherPage({
    super.key,
    this.draftName,
    this.onBack,
    this.defaultModel = 'DeepSeek Flash',
    this.onDefaultModelChanged,
    this.activeStore,
    this.onOpenStoreSwitcher,
    this.onEnsureActiveStore,
  });

  final String? draftName;
  final VoidCallback? onBack;
  final String defaultModel;
  final ValueChanged<String>? onDefaultModelChanged;
  final SellerSession? activeStore;
  final VoidCallback? onOpenStoreSwitcher;
  final Future<SellerSession> Function()? onEnsureActiveStore;

  @override
  State<ProductPublisherPage> createState() => _ProductPublisherPageState();
}

class _ProductPublisherPageState extends State<ProductPublisherPage> {
  static const _modelOptions = [
    _PublisherModelOption(model: 'DeepSeek Flash', provider: '深度求索'),
    _PublisherModelOption(model: 'DeepSeek V4 Pro', provider: '深度求索'),
    _PublisherModelOption(model: 'GPT-6.1 Terra', provider: 'OpenAI'),
    _PublisherModelOption(model: 'GPT-6.1 Sol', provider: 'OpenAI'),
    _PublisherModelOption(model: 'GPT-6 Astra', provider: 'OpenAI'),
    _PublisherModelOption(model: 'GPT-5.6', provider: 'OpenAI'),
  ];

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _workspaceScrollController = ScrollController();
  final AiChatController _chatController = AiChatController();
  bool _isAnalyzing = false;
  bool _isAnalysisComplete = false;
  int _analysisRun = 0;
  int _resetRun = 0;
  int _optimizationRevision = 0;
  int _activeEditorTab = 0;
  AiOptimizationKind? _optimizationKind;
  AiEditTarget _selectedAiTarget = AiEditTarget.productCategory;
  Set<String> _selectedAiAssetLabels = const {};
  AiEditTarget _selectedOtherAiTarget = AiEditTarget.services;
  Set<String> _selectedOtherAiAssetLabels = const {};
  late String _defaultModel;
  String _userPrompt = defaultUserPrompt;
  bool _hasProductMaterials = false;
  bool _hasSelectedProductTarget = false;
  bool _hasSelectedOtherTarget = false;

  @override
  void initState() {
    super.initState();
    _defaultModel = widget.defaultModel;
  }

  @override
  void didUpdateWidget(covariant ProductPublisherPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.defaultModel != oldWidget.defaultModel) {
      _defaultModel = widget.defaultModel;
    }
  }

  @override
  void dispose() {
    _workspaceScrollController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _startAnalysis() async {
    if (_isAnalyzing) return;
    final modelOption = _modelOptions.firstWhere(
      (option) => option.model == _defaultModel,
      orElse: () =>
          _PublisherModelOption(model: _defaultModel, provider: '兼容服务'),
    );
    final capabilities = ModelCapabilities.resolve(
      provider: modelOption.provider,
      model: modelOption.model,
    );
    if (!capabilities.supportsGeneration) {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.44),
        builder: (context) =>
            _GenerationCapabilityDialog(capabilities: capabilities),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      _isAnalyzing = true;
      _isAnalysisComplete = false;
      _analysisRun++;
    });
    await Future<void>.delayed(const Duration(milliseconds: 1350));
    if (!mounted) return;
    setState(() {
      _isAnalyzing = false;
      _isAnalysisComplete = true;
    });
  }

  void _clearGeneratedInfo() {
    setState(() {
      _isAnalyzing = false;
      _isAnalysisComplete = false;
      _resetRun++;
    });
    _showMessage('已清除生成的产品信息');
  }

  void _saveDraft() {
    _showMessage(widget.draftName == null ? '草稿已保存' : '草稿修改已保存');
  }

  Future<void> _publish() async {
    if (!_isAnalysisComplete) {
      _showMessage('请先完成 AI 分析');
      return;
    }
    final store = widget.activeStore;
    if (store == null) {
      _showMessage('请先登录并选择店铺');
      widget.onOpenStoreSwitcher?.call();
      return;
    }
    SellerSession publishingStore;
    try {
      publishingStore =
          await widget.onEnsureActiveStore?.call() ?? widget.activeStore!;
    } on Object catch (error) {
      if (mounted) _showMessage(error.toString());
      return;
    }
    if (!mounted) return;
    _showMessage(
      widget.draftName == null
          ? '商品发布请求已提交到 ${publishingStore.displayName}'
          : '草稿已提交到 ${publishingStore.displayName} 审核',
    );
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

  void _openPromptDialog() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (context) => PromptEditorDialog(
        initialPrompt: _userPrompt,
        onSave: (prompt) => setState(() => _userPrompt = prompt),
      ),
    );
  }

  void _handleOptimization(AiOptimizationKind kind, AiChatContext context) {
    setState(() {
      _optimizationKind = kind;
      _optimizationRevision++;
      _activeEditorTab = context == AiChatContext.other ? 1 : 0;
    });
  }

  void _selectProductAiTarget(AiEditTarget target, Set<String> assetLabels) {
    if (target == AiEditTarget.productInfo ||
        target == AiEditTarget.otherInfo) {
      return;
    }
    setState(() {
      _selectedAiTarget = target;
      _selectedAiAssetLabels = Set.unmodifiable(assetLabels);
      _hasSelectedProductTarget = true;
    });
    _chatController.setContext(AiChatContext.product);
  }

  void _selectOtherAiTarget(AiEditTarget target, Set<String> assetLabels) {
    if (target == AiEditTarget.productInfo ||
        target == AiEditTarget.otherInfo) {
      return;
    }
    setState(() {
      _selectedOtherAiTarget = target;
      _selectedOtherAiAssetLabels = Set.unmodifiable(assetLabels);
      _activeEditorTab = 1;
      _hasSelectedOtherTarget = true;
    });
    _chatController.setContext(AiChatContext.other);
  }

  Widget _buildChatPanel({bool drawer = false}) {
    return AiChatPanel(
      controller: _chatController,
      onOptimize: _handleOptimization,
      selectedTarget: _selectedAiTarget,
      selectedAssetLabels: _selectedAiAssetLabels,
      selectedOtherTarget: _selectedOtherAiTarget,
      selectedOtherAssetLabels: _selectedOtherAiAssetLabels,
      hasProductMaterials:
          _hasProductMaterials ||
          _isAnalysisComplete ||
          widget.draftName != null,
      hasSelectedProductTarget: _hasSelectedProductTarget,
      hasSelectedOtherTarget: _hasSelectedOtherTarget,
      drawer: drawer,
      onClose: drawer
          ? () => _scaffoldKey.currentState?.closeEndDrawer()
          : null,
    );
  }

  void _setMaterialAvailability(bool available) {
    if (_hasProductMaterials == available) return;
    setState(() => _hasProductMaterials = available);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    // The app-level navigation leaves less horizontal room for the workspace.
    final showInlineChat = screenWidth >= 1620;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      endDrawer: showInlineChat
          ? null
          : Drawer(
              width: screenWidth < 440 ? screenWidth : 400,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(),
              child: _buildChatPanel(drawer: true),
            ),
      body: Column(
        children: [
          _TopNavigation(
            title: widget.draftName == null ? '发布商品' : '编辑草稿',
            subtitle: widget.draftName ?? 'AI 智能商品生成',
            modelOptions: _modelOptions,
            defaultModel: _defaultModel,
            onDefaultModelChanged: (model) {
              setState(() => _defaultModel = model);
              widget.onDefaultModelChanged?.call(model);
              final option = _modelOptions.firstWhere(
                (item) => item.model == model,
              );
              _showMessage('默认模型已切换为 ${option.model}（${option.provider}）');
            },
            onBack: widget.onBack,
            isDraft: widget.draftName != null,
            isAnalysisComplete: _isAnalysisComplete,
            onSaveDraft: _saveDraft,
            onPublish: _publish,
            activeStore: widget.activeStore,
            onOpenStoreSwitcher: widget.onOpenStoreSwitcher,
            onOpenChat: showInlineChat
                ? null
                : () => _scaffoldKey.currentState?.openEndDrawer(),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 1024;
                final isDraft = widget.draftName != null;
                if (!isDesktop) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                    child: Column(
                      children: [
                        if (!isDraft) ...[
                          SizedBox(
                            height: 620,
                            child: MaterialPanel(
                              desktop: false,
                              onMessage: _showMessage,
                              isAnalyzing: _isAnalyzing,
                              isAnalysisComplete: _isAnalysisComplete,
                              onAnalyze: _startAnalysis,
                              onOpenPrompt: _openPromptDialog,
                              onMaterialAvailabilityChanged:
                                  _setMaterialAvailability,
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: isDraft ? 820 : double.infinity,
                            ),
                            child: AiWorkspacePanel(
                              desktop: false,
                              initialProductName: widget.draftName,
                              publishLabel: isDraft ? '提交审核' : '发布商品',
                              selectedAiTarget: _selectedAiTarget,
                              selectedAiAssetLabels: _selectedAiAssetLabels,
                              onAiTargetSelected: _selectProductAiTarget,
                              selectedOtherAiTarget: _selectedOtherAiTarget,
                              selectedOtherAiAssetLabels:
                                  _selectedOtherAiAssetLabels,
                              onOtherAiTargetSelected: _selectOtherAiTarget,
                              activeTab: _activeEditorTab,
                              onTabChanged: (tab) {
                                setState(() => _activeEditorTab = tab);
                              },
                              isAnalyzing: _isAnalyzing,
                              isAnalysisComplete: _isAnalysisComplete,
                              analysisRun: _analysisRun,
                              resetRun: _resetRun,
                              optimizationRevision: _optimizationRevision,
                              optimizationKind: _optimizationKind,
                              onClear: _clearGeneratedInfo,
                              onSaveDraft: _saveDraft,
                              onPublish: _publish,
                              onMessage: _showMessage,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final horizontalPadding = constraints.maxWidth >= 1600
                    ? 24.0
                    : 16.0;
                final contentWidth = constraints.maxWidth > 1920
                    ? 1920.0
                    : constraints.maxWidth;
                final chatWidth = constraints.maxWidth >= 1700 ? 380.0 : 330.0;
                final chatSpace = showInlineChat ? chatWidth + 16 : 0.0;
                final draftWorkspaceWidth =
                    (((contentWidth - horizontalPadding * 2 - 24 - chatSpace) *
                                2 /
                                3)
                            .clamp(360.0, 900.0))
                        .toDouble();
                final desktopWorkspace = AiWorkspacePanel(
                  desktop: true,
                  initialProductName: widget.draftName,
                  publishLabel: isDraft ? '提交审核' : '发布商品',
                  selectedAiTarget: _selectedAiTarget,
                  selectedAiAssetLabels: _selectedAiAssetLabels,
                  onAiTargetSelected: _selectProductAiTarget,
                  selectedOtherAiTarget: _selectedOtherAiTarget,
                  selectedOtherAiAssetLabels: _selectedOtherAiAssetLabels,
                  onOtherAiTargetSelected: _selectOtherAiTarget,
                  activeTab: _activeEditorTab,
                  onTabChanged: (tab) {
                    setState(() => _activeEditorTab = tab);
                  },
                  scrollController: _workspaceScrollController,
                  isAnalyzing: _isAnalyzing,
                  isAnalysisComplete: _isAnalysisComplete,
                  analysisRun: _analysisRun,
                  resetRun: _resetRun,
                  optimizationRevision: _optimizationRevision,
                  optimizationKind: _optimizationKind,
                  onClear: _clearGeneratedInfo,
                  onSaveDraft: _saveDraft,
                  onPublish: _publish,
                  onMessage: _showMessage,
                );
                return Scrollbar(
                  controller: _workspaceScrollController,
                  thumbVisibility: true,
                  interactive: true,
                  thickness: 8,
                  radius: const Radius.circular(20),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: contentWidth,
                      height: constraints.maxHeight,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          22,
                          horizontalPadding,
                          20,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: isDraft
                              ? MainAxisAlignment.center
                              : MainAxisAlignment.start,
                          children: [
                            if (!isDraft) ...[
                              Expanded(
                                flex: 3,
                                child: MaterialPanel(
                                  desktop: true,
                                  onMessage: _showMessage,
                                  isAnalyzing: _isAnalyzing,
                                  isAnalysisComplete: _isAnalysisComplete,
                                  onAnalyze: _startAnalysis,
                                  onOpenPrompt: _openPromptDialog,
                                  onMaterialAvailabilityChanged:
                                      _setMaterialAvailability,
                                ),
                              ),
                              const SizedBox(width: 24),
                            ],
                            if (isDraft)
                              SizedBox(
                                width: draftWorkspaceWidth,
                                child: desktopWorkspace,
                              )
                            else
                              Expanded(flex: 6, child: desktopWorkspace),
                            if (showInlineChat) ...[
                              const SizedBox(width: 16),
                              SizedBox(
                                width: chatWidth,
                                child: _buildChatPanel(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TopNavigation extends StatelessWidget {
  const _TopNavigation({
    required this.title,
    required this.subtitle,
    required this.modelOptions,
    required this.defaultModel,
    required this.onDefaultModelChanged,
    required this.isDraft,
    required this.isAnalysisComplete,
    required this.onSaveDraft,
    required this.onPublish,
    required this.activeStore,
    required this.onOpenStoreSwitcher,
    this.onBack,
    this.onOpenChat,
  });

  final String title;
  final String subtitle;
  final List<_PublisherModelOption> modelOptions;
  final String defaultModel;
  final ValueChanged<String> onDefaultModelChanged;
  final bool isDraft;
  final bool isAnalysisComplete;
  final VoidCallback onSaveDraft;
  final VoidCallback onPublish;
  final SellerSession? activeStore;
  final VoidCallback? onOpenStoreSwitcher;
  final VoidCallback? onBack;
  final VoidCallback? onOpenChat;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 760;
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.gray200)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            if (onBack == null)
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.purple600,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.smart_toy_outlined,
                  size: 17,
                  color: Colors.white,
                ),
              )
            else
              IconButton(
                key: const Key('draft-editor-back'),
                onPressed: onBack,
                tooltip: '返回草稿箱',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.gray800,
                      fontSize: 17,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 10,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _DefaultModelSelector(
              width: width,
              options: modelOptions,
              value: defaultModel,
              onChanged: onDefaultModelChanged,
            ),
            const SizedBox(width: 14),
            if (width < 900 && onOpenStoreSwitcher != null) ...[
              IconButton(
                key: const Key('compact-store-switcher'),
                onPressed: onOpenStoreSwitcher,
                tooltip: activeStore == null
                    ? '登录店铺'
                    : '当前店铺：${activeStore!.displayName}',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  activeStore == null
                      ? Icons.storefront_outlined
                      : Icons.storefront_rounded,
                  size: 19,
                  color: activeStore == null
                      ? AppColors.textFaint
                      : AppColors.purple600,
                ),
              ),
              const SizedBox(width: 5),
            ],
            if (onOpenChat != null) ...[
              AppButton(
                key: const Key('ai-chat-open'),
                label: width < 520 ? 'AI' : 'AI 对话',
                icon: Icons.forum_outlined,
                onPressed: onOpenChat,
                small: compact,
              ),
              const SizedBox(width: 8),
            ],
            if (width >= 620) ...[
              AppButton(label: '存草稿', onPressed: onSaveDraft, small: compact),
              const SizedBox(width: 12),
            ],
            AppButton(
              key: const Key('publisher-publish'),
              label: isAnalysisComplete
                  ? (isDraft ? '提交审核' : '确认发布商品')
                  : '等待分析完成',
              icon: isAnalysisComplete
                  ? Icons.check_circle_outline
                  : Icons.lock_outline,
              onPressed: isAnalysisComplete ? onPublish : null,
              variant: AppButtonVariant.primary,
              small: compact,
            ),
          ],
        ),
      ),
    );
  }
}

class _DefaultModelSelector extends StatelessWidget {
  const _DefaultModelSelector({
    required this.width,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final double width;
  final List<_PublisherModelOption> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    if (width >= 1300) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '默认模型',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 210,
            child: AppSelect<String>(
              key: const Key('publisher-default-model-select'),
              value: value,
              small: true,
              items: [
                for (var index = 0; index < options.length; index++)
                  DropdownMenuItem(
                    key: Key('publisher-default-model-option-$index'),
                    value: options[index].model,
                    child: Text(
                      '${options[index].model} · ${options[index].provider}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (model) {
                if (model != null) onChanged(model);
              },
            ),
          ),
        ],
      );
    }
    if (width >= 760) {
      return SizedBox(
        width: 155,
        child: AppSelect<String>(
          key: const Key('publisher-default-model-select'),
          value: value,
          small: true,
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option.model,
                child: Text(
                  '${option.model} · ${option.provider}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (model) {
            if (model != null) onChanged(model);
          },
        ),
      );
    }
    return PopupMenuButton<String>(
      key: const Key('publisher-default-model-menu'),
      tooltip: '选择默认模型',
      initialValue: value,
      onSelected: onChanged,
      color: Colors.white,
      surfaceTintColor: Colors.white,
      icon: const Icon(
        Icons.memory_outlined,
        size: 19,
        color: AppColors.textSecondary,
      ),
      itemBuilder: (context) => [
        for (final option in options)
          PopupMenuItem(
            value: option.model,
            child: Text('${option.model} · ${option.provider}'),
          ),
      ],
    );
  }
}

class _PublisherModelOption {
  const _PublisherModelOption({required this.model, required this.provider});

  final String model;
  final String provider;
}

class _GenerationCapabilityDialog extends StatelessWidget {
  const _GenerationCapabilityDialog({required this.capabilities});

  final ModelCapabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final unsupported = capabilities.unsupportedGenerationCapabilities;
    final unsupportedText = unsupported.join('、');
    return Dialog(
      key: const Key('model-capability-confirm-dialog'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.amber50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      size: 20,
                      color: AppColors.amber700,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unsupported.length == 2
                              ? '当前模型不支持图片和视频生成'
                              : '当前模型不支持$unsupportedText',
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${capabilities.model} · ${capabilities.provider}',
                          style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amber50,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.amber200),
                ),
                child: Text(
                  '当前模型无法生成$unsupportedText。继续后仍可生成商品文案、结构化数据和图片 brief，但不会直接生成对应图片或视频。',
                  style: const TextStyle(
                    color: AppColors.amber700,
                    fontSize: 11,
                    height: 1.55,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '你可以取消并切换支持生成能力的模型，或确认继续当前流程。',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    key: const Key('model-capability-cancel'),
                    label: '取消',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('model-capability-confirm'),
                    label: '仍然继续',
                    icon: Icons.arrow_forward_rounded,
                    variant: AppButtonVariant.primary,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
