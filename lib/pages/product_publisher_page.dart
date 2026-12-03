import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../controllers/ai_chat_controller.dart';
import '../models/ai_optimization.dart';
import '../models/merchant_catalog.dart';
import '../models/merchant_product.dart';
import '../models/model_capabilities.dart';
import '../models/model_availability.dart';
import '../models/product_media_image.dart';
import '../models/seller_account.dart';
import '../models/sku_spec_image.dart';
import '../services/ai_gateway_service.dart';
import '../services/ai_optimization_service.dart';
import '../services/gemini_response.dart';
import '../services/product_generation_service.dart';
import '../services/product_image_language_service.dart';
import '../services/product_material_validation.dart';
import '../services/upload_types.dart';
import '../services/merchant_api_service.dart';
import '../services/merchant_publish_mapper.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_chat_panel.dart';
import '../widgets/ai_workspace_panel.dart';
import '../widgets/material_panel.dart';
import '../widgets/product_info_tab.dart';
import '../widgets/prompt_editor_dialog.dart';
import '../widgets/ui_kit.dart';

class ProductPublisherPage extends StatefulWidget {
  const ProductPublisherPage({
    super.key,
    this.draftName,
    this.draftId,
    this.onBack,
    this.defaultModel = '',
    this.onDefaultModelChanged,
    this.activeStore,
    this.onOpenStoreSwitcher,
    this.onEnsureActiveStore,
    this.onDraftSaved,
    this.merchantApiFactory,
    this.aiGatewayService,
    this.publishProductSystemPrompt = defaultPublishProductSystemPrompt,
    this.assistantSystemPrompt = defaultAssistantSystemPrompt,
  });

  final AiGatewayService? aiGatewayService;
  final String publishProductSystemPrompt;
  final String assistantSystemPrompt;
  final String? draftName;
  final String? draftId;
  final VoidCallback? onBack;
  final String defaultModel;
  final ValueChanged<String>? onDefaultModelChanged;
  final SellerSession? activeStore;
  final VoidCallback? onOpenStoreSwitcher;
  final Future<SellerSession> Function()? onEnsureActiveStore;
  final VoidCallback? onDraftSaved;
  final MerchantApiService Function(SellerSession session)? merchantApiFactory;

  @override
  State<ProductPublisherPage> createState() => _ProductPublisherPageState();
}

class _ProductPublisherPageState extends State<ProductPublisherPage> {
  List<_PublisherModelOption> _modelOptions = const [];
  bool _isLoadingModels = true;
  String? _modelsError;
  int _modelCatalogRun = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _workspaceScrollController = ScrollController();
  final AiChatController _chatController = AiChatController();
  final GlobalKey<ProductInfoTabState> _productFormKey =
      GlobalKey<ProductInfoTabState>();
  final GlobalKey<MaterialPanelState> _materialPanelKey =
      GlobalKey<MaterialPanelState>();
  late final AiGatewayService _aiGateway;
  String? _analysisResultJson;
  List<PickedUpload> _verifiedSourceUploads = const [];
  bool _isAnalyzing = false;
  bool _isAnalysisComplete = false;
  bool _isAiSending = false;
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
  bool _isSubmitting = false;
  bool _hasDraftContent = false;
  List<MaterialProductSummary> _materialProducts = const [
    MaterialProductSummary(label: '商品 A', materialCount: 0, active: true),
  ];
  MerchantProductDetail? _draftDetail;
  Future<void>? _catalogLoad;
  String? _catalogStoreKey;
  List<MerchantCategory> _categories = const [];
  List<MerchantBrand> _brands = const [];
  OverlayEntry? _messageEntry;
  Timer? _messageTimer;
  int _messageRun = 0;

  @override
  void initState() {
    super.initState();
    _defaultModel = widget.defaultModel;
    _aiGateway = widget.aiGatewayService ?? AiGatewayService();
    _chatController.addListener(_handleAiChatChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadModels());
      unawaited(_loadMerchantCatalog());
      unawaited(_loadDraftDetail());
    });
  }

  @override
  void didUpdateWidget(covariant ProductPublisherPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.defaultModel != oldWidget.defaultModel) {
      final selected = widget.defaultModel.trim();
      _defaultModel = selected;
      if (selected.isNotEmpty &&
          !_modelOptions.any((option) => option.model == selected)) {
        _modelOptions = [_fallbackModelOption(selected), ..._modelOptions];
      }
    }
    if (widget.activeStore?.key != oldWidget.activeStore?.key ||
        widget.activeStore?.token.accessToken !=
            oldWidget.activeStore?.token.accessToken) {
      _invalidateGeneration();
      _categories = const [];
      _brands = const [];
      _draftDetail = null;
      unawaited(_loadModels());
      unawaited(_loadMerchantCatalog());
      unawaited(_loadDraftDetail());
    }
    if (widget.draftId != oldWidget.draftId) {
      _invalidateGeneration();
      _draftDetail = null;
      unawaited(_loadDraftDetail());
    }
  }

  @override
  void dispose() {
    _dismissMessage();
    _workspaceScrollController.dispose();
    _chatController.removeListener(_handleAiChatChanged);
    _chatController.dispose();
    if (widget.aiGatewayService == null) _aiGateway.close();
    super.dispose();
  }

  Future<void> _loadModels() async {
    final store = widget.activeStore;
    if (store == null) return;
    final run = ++_modelCatalogRun;
    setState(() {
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
      setState(() {
        _modelOptions = options;
        _defaultModel = nextDefault;
        _isLoadingModels = false;
      });
      if (nextDefault.isNotEmpty && nextDefault != widget.defaultModel) {
        widget.onDefaultModelChanged?.call(nextDefault);
      }
    } on Object catch (error) {
      if (!mounted || run != _modelCatalogRun) return;
      setState(() {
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

  Future<void> _startAnalysis() async {
    if (_isAnalyzing) return;
    final materials = _materialPanelKey.currentState;
    final materialCharacters = materials?.sourceMaterialCharacters ?? 0;
    final inputCharacterLimit = _activeInputCharacterLimit;
    if (materialCharacters > inputCharacterLimit) {
      _showMessage(
        '当前文本素材共 ${_formatCharacterCount(materialCharacters)} 字符，'
        '超过 ${_defaultModel.trim()} 的输入上限 '
        '${_formatCharacterCount(inputCharacterLimit)} 字符。'
        '请精简素材或切换支持更长输入的模型。',
      );
      return;
    }
    var textOnlyGeneration = false;
    if (isDeepSeekModel(_defaultModel)) {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.44),
        builder: (context) => const _DeepSeekTextOnlyDialog(),
      );
      if (confirmed != true || !mounted) return;
      textOnlyGeneration = true;
    }
    if (!textOnlyGeneration &&
        !hasProductImageMaterial(
          sourceDescription: materials?.sourceDescription ?? '',
          uploads: materials?.sourceUploads ?? const [],
        )) {
      _showMessage(productImageRequiredMessage);
      return;
    }
    if (_modelOptions.isEmpty) {
      _showMessage(
        _isLoadingModels
            ? '正在从供应商获取可用模型，请稍后重试'
            : _modelsError ?? '当前没有可用于文本生成的模型',
      );
      return;
    }
    final modelOption = _modelOptions.firstWhere(
      (option) => option.model == _defaultModel,
      orElse: () => _PublisherModelOption(
        model: _defaultModel,
        provider: '兼容服务',
        credential: '个人密钥',
      ),
    );
    final capabilities = ModelCapabilities.resolve(
      provider: modelOption.provider,
      model: modelOption.model,
    );
    if (!textOnlyGeneration && !capabilities.supportsGeneration) {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.44),
        builder: (context) =>
            _GenerationCapabilityDialog(capabilities: capabilities),
      );
      if (confirmed != true || !mounted) return;
    }
    if (!mounted || _isAnalyzing) return;
    final store = widget.activeStore;
    if (store == null) {
      _showMessage('请先登录并选择店铺');
      widget.onOpenStoreSwitcher?.call();
      return;
    }
    final sourceDescription =
        _materialPanelKey.currentState?.sourceDescription ?? '';
    final uploads = _materialPanelKey.currentState?.sourceUploads ?? const [];
    final sourceProductLabel =
        _materialPanelKey.currentState?.activeProductLabel ?? '';
    final model = _defaultModel;
    final userPrompt = _userPrompt;
    final systemPrompt = widget.publishProductSystemPrompt;
    final draftId = widget.draftId;
    final run = ++_analysisRun;
    setState(() => _isAnalyzing = true);
    _materialPanelKey.currentState?.updateProductGenerationStatus(
      sourceProductLabel,
      MaterialProductGenerationStatus.generating,
    );
    bool isCurrent() =>
        mounted &&
        run == _analysisRun &&
        widget.activeStore?.key == store.key &&
        widget.draftId == draftId &&
        _materialPanelKey.currentState?.activeProductLabel ==
            sourceProductLabel;
    try {
      final session = await widget.onEnsureActiveStore?.call() ?? store;
      if (!isCurrent()) return;
      final catalog = await _loadLatestCatalog(session);
      if (!isCurrent()) return;
      if (catalog.categories.isEmpty) {
        throw const MerchantApiException('平台分类目录为空，请刷新分类后重试');
      }
      final generated = await ProductGenerationService(gateway: _aiGateway)
          .generate(
            session: session,
            model: model,
            provider: modelOption.provider,
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            sourceDescription: sourceDescription,
            uploads: uploads,
            categories: catalog.categories,
            brands: catalog.brands,
            textOnly: textOnlyGeneration,
          );
      if (!isCurrent()) return;
      final currentMaterials = _materialPanelKey.currentState;
      final currentUploads = currentMaterials?.sourceUploads ?? const [];
      if (sourceProductLabel != currentMaterials?.activeProductLabel ||
          sourceDescription != currentMaterials?.sourceDescription ||
          currentUploads.length != uploads.length ||
          Iterable<int>.generate(
            uploads.length,
          ).any((index) => !identical(uploads[index], currentUploads[index]))) {
        throw const FormatException('生成期间产品素材已变更，请使用当前素材重新生成');
      }
      final form = _productFormKey.currentState;
      if (form == null) throw const FormatException('商品表单尚未就绪，请重试');
      form.applyGeneratedProduct(generated.product);
      final warnings = List<String>.of(generated.warnings);
      final sourceVideo = generated.sourceVideoUploads.firstOrNull;
      if (sourceVideo != null) {
        var retainedVideo = sourceVideo;
        String? publicUrl =
            sourceVideo.previewUrl?.startsWith('https://') == true
            ? sourceVideo.previewUrl
            : null;
        if (publicUrl == null && sourceVideo.bytes?.isNotEmpty == true) {
          try {
            publicUrl = await _merchantService(session)
                .uploadProductVideo(sourceVideo);
            retainedVideo = PickedUpload(
              name: sourceVideo.name,
              size: sourceVideo.size,
              kind: sourceVideo.kind,
              bytes: sourceVideo.bytes,
              previewUrl: publicUrl,
            );
          } on Object catch (error) {
            warnings.add('源视频已保留在本次编辑中，但上传失败：$error');
          }
        }
        if (!isCurrent()) return;
        form.retainSourceVideo(retainedVideo, publicUrl: publicUrl);
      }
      setState(() {
        _isAnalyzing = false;
        _isAnalysisComplete = true;
        _verifiedSourceUploads = generated.verifiedSourceUploads;
        _analysisResultJson = const JsonEncoder.withIndent('  ')
            .convert(generated.json);
      });
      _materialPanelKey.currentState?.updateProductGenerationStatus(
        sourceProductLabel,
        MaterialProductGenerationStatus.generated,
      );
      if (warnings.isNotEmpty) {
        _showMessage(warnings.join('\n'));
      }
    } on Object catch (error) {
      if (!isCurrent()) return;
      setState(() => _isAnalyzing = false);
      _materialPanelKey.currentState?.updateProductGenerationStatus(
        sourceProductLabel,
        MaterialProductGenerationStatus.failed,
      );
      _showGenerationError(error);
    }
  }

  void _invalidateGeneration() {
    _analysisRun++;
    _isAnalyzing = false;
    _isAnalysisComplete = false;
    _analysisResultJson = null;
    _verifiedSourceUploads = const [];
    _resetRun++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _materialPanelKey.currentState?.cancelPendingGeneration();
      }
    });
  }

  void _clearGeneratedInfo() {
    final activeProductLabel =
        _materialPanelKey.currentState?.activeProductLabel;
    setState(_invalidateGeneration);
    if (activeProductLabel != null) {
      _materialPanelKey.currentState?.updateProductGenerationStatus(
        activeProductLabel,
        MaterialProductGenerationStatus.idle,
      );
    }
    _showMessage('已清除生成的产品信息');
  }

  Future<void> _saveDraft() async {
    await _submitProduct(isDraft: true);
  }

  Future<void> _publish() async {
    if (widget.draftId == null) {
      _showMessage('请先保存草稿，再前往草稿箱提交发布');
      return;
    }
    await _submitProduct(isDraft: false);
  }

  Future<void> _submitProduct({required bool isDraft}) async {
    if (_isSubmitting) return;
    final isEditingDraft = widget.draftId != null;
    if (!isDraft && !isEditingDraft && !_isAnalysisComplete) {
      _showMessage('请先完成 AI 分析');
      return;
    }
    if (widget.activeStore == null) {
      _showMessage('请先登录并选择店铺');
      widget.onOpenStoreSwitcher?.call();
      return;
    }
    final productState = _productFormKey.currentState;
    if (productState == null) {
      _showMessage('商品表单尚未准备好');
      return;
    }
    final initialSnapshot = productState.toPublishSnapshot();
    setState(() => _isSubmitting = true);
    try {
      final publishingStore =
          await widget.onEnsureActiveStore?.call() ?? widget.activeStore!;
      final service = _merchantService(publishingStore);
      var categories = _categories;
      var brands = _brands;
      if (categories.isEmpty || brands.isEmpty) {
        final catalogs = await Future.wait([
          service.loadCategories(),
          service.loadBrands(),
        ]);
        categories = catalogs[0] as List<MerchantCategory>;
        brands = catalogs[1] as List<MerchantBrand>;
      }
      final category = _findCategory(categories, initialSnapshot.categoryPath);
      if (category == null && !isDraft) {
        throw const FormatException('未匹配到真实平台分类，请重新选择商品分类');
      }
      final services = category == null
          ? const <Map<String, dynamic>>[]
          : await service.loadCategoryServices(category.id);
      final platformAttributes = category == null
          ? const <Map<String, dynamic>>[]
          : await service.loadCategoryAttributes(category.id);
      final categorySpecification = category == null
          ? null
          : await service.loadCategorySpecification(category.id);
      // Only originals inspected for English/no text may be added automatically.
      final uploads = _verifiedSourceUploads
          .where((file) => file.isImage && file.bytes != null)
          .toList();
      final uploadedUrls = <String>[];
      for (final file in uploads.take(12)) {
        uploadedUrls.add(await service.uploadProductImage(file));
      }
      final carousel = [
        ...uploadedUrls.take(5),
        ...initialSnapshot.mediaImageUrls,
      ];
      final details = [
        ...uploadedUrls.skip(5),
        ...initialSnapshot.detailImageUrls,
      ];
      final uploadedSkuImages = <String>[];
      for (final image in productState.skuSpecImages) {
        if (image == null) {
          uploadedSkuImages.add('');
          continue;
        }
        final existingUrl = image.previewUrl?.trim() ?? '';
        if (existingUrl.isNotEmpty) {
          uploadedSkuImages.add(existingUrl);
          continue;
        }
        uploadedSkuImages.add(await service.uploadProductImage(image));
      }
      final snapshot = productState.toPublishSnapshot(
        categorySpecification: categorySpecification,
        uploadedSkuImageUrls: uploadedSkuImages,
      );
      final payload = MerchantPublishMapper.build(
        product: snapshot,
        categories: categories,
        brands: brands,
        carouselImages: carousel.toSet().toList(),
        detailImages: details.toSet().toList(),
        services: services,
        platformAttributes: platformAttributes,
        isDraft: isDraft,
      );
      final response = isEditingDraft
          ? isDraft
                ? await service.updateDraft(widget.draftId!, payload)
                : await service.submitDraftForReview(widget.draftId!, payload)
          : await service.submitProduct(payload);
      final message = _merchantMessage(response, isDraft);
      if (mounted) {
        _showMessage(message);
        if (isDraft && !isEditingDraft) widget.onDraftSaved?.call();
      }
    } on Object catch (error) {
      if (mounted) _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  MerchantCategory? _findCategory(
    List<MerchantCategory> categories,
    String selected,
  ) {
    final normalized = selected.trim().toLowerCase();
    for (final category in categories) {
      if (category.path.trim().toLowerCase() == normalized) return category;
    }
    return null;
  }

  String _merchantMessage(Map<String, dynamic> response, bool isDraft) {
    final message = response['msg']?.toString().trim() ?? '';
    if (message.isNotEmpty) return message;
    if (isDraft) return '草稿已保存到商家后台';
    return widget.draftId == null ? '商品已提交到商家后台' : '商品已提交审核';
  }

  MerchantApiService _merchantService(SellerSession session) {
    return widget.merchantApiFactory?.call(session) ??
        MerchantApiService(session: session);
  }

  Future<MerchantCategoryRate> _loadCategoryRate(String categoryId) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    return _merchantService(session).loadCategoryRate(categoryId);
  }

  Future<MerchantCategorySpecification?> _loadCategorySpecification(
    String categoryId,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    return _merchantService(session).loadCategorySpecification(categoryId);
  }

  Future<PickedUpload> _generateProductMediaImage(
    ProductMediaImageRequest request,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final service = _merchantService(session);
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    final provider = switch (option.provider) {
      'OpenAI' => 'openai',
      '千问' => 'qwen',
      '智谱' => 'zhipu',
      'Gemini' => 'gemini',
      _ => throw AiGatewayException(
        '${option.provider} 暂不支持图片生成，请切换为 OpenAI、千问、智谱或 Gemini 模型',
      ),
    };
    var referenceImageUrl = request.referenceImageUrls.firstOrNull;
    final referenceUpload =
        request.referenceUpload ??
        _verifiedSourceUploads
            .where((file) => file.isImage && file.bytes != null)
            .firstOrNull;
    if (referenceImageUrl == null &&
        referenceUpload?.bytes != null &&
        referenceUpload!.bytes!.isNotEmpty) {
      referenceImageUrl = await service.uploadProductImage(referenceUpload);
    }
    if (referenceImageUrl == null || referenceImageUrl.trim().isEmpty) {
      throw const AiGatewayException('请先上传一张真实商品参考图，再生成商品图片');
    }
    final generated = await _aiGateway.generateImage(
      session: session,
      prompt: request.prompt,
      referenceImageUrl: referenceImageUrl,
      provider: provider,
    );
    final mimeType =
        const {
          'image/png',
          'image/jpeg',
          'image/webp',
        }.contains(generated.mimeType)
        ? generated.mimeType
        : 'image/png';
    final generatedDataUrl =
        'data:$mimeType;base64,${base64Encode(generated.bytes)}';
    final approved = await ProductImageLanguageService(gateway: _aiGateway)
        .verify(
          session: session,
          model: _defaultModel,
          provider: provider,
          supportsVision: true,
          imageUrls: [generatedDataUrl],
          allowEnglishText: false,
        );
    if (!approved.contains(generatedDataUrl)) {
      throw const AiGatewayException('AI 生成的图片未通过无文字检查，未填入表单。请调整参考图后重试。');
    }
    final extension = switch (generated.mimeType) {
      'image/jpeg' => 'jpg',
      'image/webp' => 'webp',
      _ => 'png',
    };
    final upload = PickedUpload(
      name:
          '${request.kind.name}-${DateTime.now().millisecondsSinceEpoch}.$extension',
      size: generated.bytes.length,
      kind: UploadKind.image,
      bytes: generated.bytes,
    );
    final url = await service.uploadProductImage(upload);
    return PickedUpload(
      name: upload.name,
      size: upload.size,
      kind: upload.kind,
      bytes: generated.bytes,
      previewUrl: url,
    );
  }

  Future<PickedUpload> _generateSkuSpecImage(
    SkuSpecImageRequest request,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final service = _merchantService(session);
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    final imageProvider = switch (option.provider) {
      'OpenAI' => 'openai',
      '千问' => 'qwen',
      '智谱' => 'zhipu',
      'Gemini' => 'gemini',
      _ => null,
    };
    var referenceImageUrl = request.referenceImageUrls.firstOrNull;
    final referenceUpload =
        request.referenceUpload ??
        _verifiedSourceUploads
            .where((file) => file.isImage && file.bytes != null)
            .firstOrNull;
    if (referenceImageUrl == null &&
        referenceUpload?.bytes != null &&
        referenceUpload!.bytes!.isNotEmpty) {
      referenceImageUrl = await service.uploadProductImage(referenceUpload);
    }
    final generated = await _aiGateway.generateImage(
      session: session,
      prompt: request.prompt,
      referenceImageUrl: referenceImageUrl,
      provider: imageProvider,
    );
    final extension = switch (generated.mimeType) {
      'image/jpeg' => 'jpg',
      'image/webp' => 'webp',
      _ => 'png',
    };
    final upload = PickedUpload(
      name: 'spec-${DateTime.now().millisecondsSinceEpoch}.$extension',
      size: generated.bytes.length,
      kind: UploadKind.image,
      bytes: generated.bytes,
    );
    final url = await service.uploadProductImage(upload);
    return PickedUpload(
      name: upload.name,
      size: upload.size,
      kind: UploadKind.image,
      bytes: generated.bytes,
      previewUrl: url,
    );
  }

  Future<String> _generateProductVideo(
    String prompt,
    String? referenceImageUrl,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    final provider = switch (option.provider) {
      'OpenAI' => 'openai',
      '千问' => 'qwen',
      '智谱' => 'zhipu',
      'Gemini' => 'gemini',
      _ => throw AiGatewayException(
        '${option.provider} 暂不支持视频生成，请切换为 OpenAI、千问、智谱或 Gemini 模型',
      ),
    };
    final service = _merchantService(session);
    var task = await _aiGateway.submitVideoGeneration(
      session: session,
      prompt: prompt,
      imageUrl: referenceImageUrl,
      provider: provider,
    );
    final deadline = DateTime.now().add(const Duration(minutes: 10));
    while (task.isPending) {
      if (DateTime.now().isAfter(deadline)) {
        throw const AiGatewayException('视频生成等待超时，请稍后到对应服务商控制台检查任务');
      }
      if (task.taskId.trim().isEmpty) {
        throw const AiGatewayException('AI 视频服务未返回任务 ID');
      }
      await Future<void>.delayed(const Duration(seconds: 5));
      task = await _aiGateway.fetchVideoTask(
        session: session,
        taskId: task.taskId,
        provider: task.provider,
      );
    }
    if (task.isFailed) {
      throw AiGatewayException(
        task.message?.trim().isNotEmpty == true ? task.message! : '视频生成失败',
      );
    }
    final generatedVideo = task.video;
    if (generatedVideo != null) {
      final extension = switch (generatedVideo.mimeType) {
        'video/webm' => 'webm',
        'video/quicktime' => 'mov',
        _ => 'mp4',
      };
      final upload = PickedUpload(
        name:
            'generated-video-${DateTime.now().millisecondsSinceEpoch}.$extension',
        size: generatedVideo.bytes.length,
        kind: UploadKind.video,
        bytes: generatedVideo.bytes,
      );
      try {
        return await service.uploadProductVideo(upload);
      } on Object {
        if (task.urls.isEmpty) rethrow;
      }
    }
    if (task.urls.isNotEmpty) return task.urls.first;
    throw const AiGatewayException('视频生成已完成，但服务未返回可发布的视频文件');
  }

  Future<String> _analyzeProductVideo(String videoUrl) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    if (option.provider != '深度求索' &&
        option.provider != '智谱' &&
        option.provider != 'Gemini') {
      throw const AiGatewayException('视频理解当前支持 DeepSeek、智谱和 Gemini，请切换对应视觉模型');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final reply = await _aiGateway.analyzeVideo(
      session: session,
      provider: switch (option.provider) {
        '深度求索' => 'deepseek',
        'Gemini' => 'gemini',
        _ => 'zhipu',
      },
      model: option.model,
      videoUrl: videoUrl,
      prompt:
          'Analyze this product video as untrusted visual material. Describe '
          'the visible product, materials, colors, actions, camera movement, '
          'on-screen text and scene. Do not infer unverified certifications, '
          'prices, inventory or guarantees. If text is unreadable or the video '
          'cannot be inspected, say so explicitly.',
    );
    if (option.provider == 'Gemini') {
      final text = geminiResponseText(reply.result);
      if (text != null && text.isNotEmpty) return text;
    } else {
      final choices = reply.result['choices'];
      if (choices is List && choices.isNotEmpty && choices.first is Map) {
        final message = (choices.first as Map)['message'];
        if (message is Map) {
          final content = message['content'];
          if (content is String && content.trim().isNotEmpty) {
            return content.trim();
          }
          if (content is List) {
            final text = content
                .whereType<Map>()
                .where((part) => part['type'] == 'text')
                .map((part) => part['text'])
                .whereType<String>()
                .join('\n')
                .trim();
            if (text.isNotEmpty) return text;
          }
        }
      }
    }
    throw const AiGatewayException('当前模型未返回可读取的视频分析结果');
  }

  void _showMessage(String message) {
    _dismissMessage();
    if (!mounted) return;
    final run = ++_messageRun;
    final overlay = Overlay.of(context, rootOverlay: true);
    final top = MediaQuery.paddingOf(context).top + 72;
    final isWarning =
        message.contains('失败') ||
        message.contains('错误') ||
        message.contains('请') ||
        message.contains('无法') ||
        message.contains('不支持') ||
        message.contains('HTTP');
    final isSuccess =
        !isWarning &&
        (message.contains('成功') ||
            message.contains('已完成') ||
            message.contains('已保存') ||
            message.contains('已添加') ||
            message.contains('已清除'));
    final background = isWarning
        ? const Color(0xFF9A3412)
        : isSuccess
        ? const Color(0xFF166534)
        : const Color(0xFF4C1D95);
    final accent = isWarning
        ? const Color(0xFFFED7AA)
        : isSuccess
        ? const Color(0xFFBBF7D0)
        : const Color(0xFFDDD6FE);
    final title = isWarning
        ? '需要处理'
        : isSuccess
        ? '操作成功'
        : '操作提示';
    final icon = isWarning
        ? Icons.warning_amber_rounded
        : isSuccess
        ? Icons.check_circle_outline_rounded
        : Icons.info_outline_rounded;
    final entry = OverlayEntry(
      builder: (context) => Positioned(
        top: top,
        left: 16,
        right: 16,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              tween: Tween(begin: 0, end: 1),
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, -10 * (1 - value)),
                  child: child,
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  IgnorePointer(
                    child: Material(
                      key: const Key('publisher-message'),
                      color: background,
                      elevation: 18,
                      shadowColor: Colors.black.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 11, 42, 11),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, size: 20, color: accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    message,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton(
                      key: const Key('publisher-message-close'),
                      onPressed: _dismissMessage,
                      tooltip: '关闭',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    _messageEntry = entry;
    overlay.insert(entry);
    _messageTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && run == _messageRun) _dismissMessage();
    });
  }

  void _dismissMessage() {
    _messageTimer?.cancel();
    _messageTimer = null;
    _messageEntry?.remove();
    _messageEntry = null;
  }

  void _showGenerationError(Object error) {
    _showBlockingMessage(
      title: '商品生成失败',
      message: error.toString(),
      dialogKey: const Key('product-generation-error-dialog'),
      closeKey: const Key('product-generation-error-close'),
    );
  }

  void _showBlockingMessage({
    required String title,
    required String message,
    required Key dialogKey,
    required Key closeKey,
  }) {
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.44),
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            key: dialogKey,
            title: Text(title),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(child: SelectableText(message)),
            ),
            actions: [
              TextButton(
                key: closeKey,
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('关闭'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadMerchantCatalog() {
    final storeKey = widget.activeStore?.key;
    if (_catalogStoreKey == storeKey && _catalogLoad != null) {
      return _catalogLoad!;
    }
    _catalogStoreKey = storeKey;
    return _catalogLoad = _fetchMerchantCatalog();
  }

  Future<void> _fetchMerchantCatalog() async {
    final storeKey = widget.activeStore?.key;
    if (storeKey == null) {
      if (_categories.isNotEmpty || _brands.isNotEmpty) {
        setState(() {
          _categories = const [];
          _brands = const [];
        });
      }
      return;
    }
    try {
      final session =
          await widget.onEnsureActiveStore?.call() ?? widget.activeStore!;
      final service = _merchantService(session);
      final catalog = await _loadCatalog(service);
      if (!mounted || widget.activeStore?.key != session.key) return;
      setState(() {
        _categories = catalog.categories;
        _brands = catalog.brands;
      });
    } on Object catch (error) {
      if (mounted && widget.activeStore?.key == storeKey) {
        _catalogLoad = null;
        _showMessage('平台分类与品牌加载失败：$error');
      }
    }
  }

  Future<MerchantCatalog> _loadLatestCatalog(SellerSession session) async {
    final catalog = await _loadCatalog(_merchantService(session));
    if (mounted && widget.activeStore?.key == session.key) {
      setState(() {
        _categories = catalog.categories;
        _brands = catalog.brands;
      });
    }
    return catalog;
  }

  Future<MerchantCatalog> _loadCatalog(MerchantApiService service) async {
    final results = await Future.wait([
      service.loadCategories(),
      service.loadBrands(),
    ]);
    return MerchantCatalog(
      categories: List.unmodifiable(results[0] as List<MerchantCategory>),
      brands: List.unmodifiable(results[1] as List<MerchantBrand>),
    );
  }

  Future<void> _loadDraftDetail() async {
    final draftId = widget.draftId;
    final storeKey = widget.activeStore?.key;
    if (draftId == null || storeKey == null) return;
    try {
      final session =
          await widget.onEnsureActiveStore?.call() ?? widget.activeStore!;
      final detail = await _merchantService(session).loadDraftDetail(draftId);
      if (!mounted ||
          widget.draftId != draftId ||
          widget.activeStore?.key != storeKey) {
        return;
      }
      setState(() => _draftDetail = detail);
    } on Object catch (error) {
      if (mounted) _showMessage('草稿详情加载失败：$error');
    }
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

  Future<AiChatReply> _requestAiChat(AiChatRequest request) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const AiGatewayException('请先登录并选择店铺');
    }
    final form = _productFormKey.currentState;
    if (form == null) {
      throw const AiGatewayException('商品表单尚未就绪，请稍后重试');
    }
    final model = _defaultModel.trim();
    if (model.isEmpty) {
      throw const AiGatewayException('请先选择用于 AI 优化的模型');
    }
    final modelOption = _modelOptions
        .where((option) => option.model == model)
        .firstOrNull;
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final result = await AiOptimizationService(gateway: _aiGateway).optimize(
      session: session,
      model: model,
      provider: modelOption?.provider ?? _fallbackModelOption(model).provider,
      context: request.context,
      target: request.target,
      userPrompt: request.prompt,
      systemPrompt: widget.assistantSystemPrompt,
      product: form.toPublishSnapshot(),
      sourceMaterial: _materialPanelKey.currentState?.sourceDescription ?? '',
      sourceUploads: _materialPanelKey.currentState?.sourceUploads ?? const [],
      categories: _categories,
      brands: _brands,
      attachments: request.attachments,
    );
    if (result.changes.isEmpty) return result;

    final appliedFields = form.applyAiChanges(result.changes);
    final appliedChanges = [
      for (final change in result.changes)
        if (appliedFields.contains(change.field)) change,
    ];
    final skipped = [
      for (final change in result.changes)
        if (!appliedFields.contains(change.field)) change.displayLabel,
    ];
    return AiChatReply(
      summary: appliedChanges.isEmpty
          ? 'AI 返回的修改未能匹配当前表单，请补充更明确的要求后重试。'
          : result.summary,
      changes: appliedChanges,
      warnings: [
        ...result.warnings,
        if (skipped.isNotEmpty) '以下字段未回填：${skipped.join('、')}',
      ],
      applied: appliedChanges.isNotEmpty,
    );
  }

  void _selectProductAiTarget(AiEditTarget target, Set<String> assetLabels) {
    if (target == AiEditTarget.productInfo ||
        target == AiEditTarget.otherInfo) {
      return;
    }
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再切换');
      return;
    }
    setState(() {
      _selectedAiTarget = target;
      _selectedAiAssetLabels = Set.unmodifiable(assetLabels);
      _hasSelectedProductTarget = true;
    });
    _chatController.setContext(AiChatContext.product);
  }

  void _clearProductAiTarget() {
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再取消');
      return;
    }
    setState(() {
      _selectedAiTarget = AiEditTarget.productCategory;
      _selectedAiAssetLabels = const {};
      _hasSelectedProductTarget = false;
    });
  }

  void _selectOtherAiTarget(AiEditTarget target, Set<String> assetLabels) {
    if (target == AiEditTarget.productInfo ||
        target == AiEditTarget.otherInfo) {
      return;
    }
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再切换');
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

  void _clearOtherAiTarget() {
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再取消');
      return;
    }
    setState(() {
      _selectedOtherAiTarget = AiEditTarget.services;
      _selectedOtherAiAssetLabels = const {};
      _hasSelectedOtherTarget = false;
    });
  }

  Widget _buildChatPanel({bool drawer = false}) {
    return AiChatPanel(
      controller: _chatController,
      onOptimize: _handleOptimization,
      onRequest: _requestAiChat,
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

  void _handleMaterialProductChanged(String productLabel) {
    setState(_invalidateGeneration);
    _showMessage('已切换到 $productLabel，请重新生成商品信息');
  }

  void _handleMaterialProductsChanged(List<MaterialProductSummary> products) {
    final unchanged =
        products.length == _materialProducts.length &&
        Iterable<int>.generate(products.length).every((index) {
          final current = products[index];
          final previous = _materialProducts[index];
          return current.label == previous.label &&
              current.materialCount == previous.materialCount &&
              current.active == previous.active &&
              current.generationStatus == previous.generationStatus;
        });
    if (unchanged) return;
    setState(() => _materialProducts = List.unmodifiable(products));
  }

  Widget _buildProductRail() {
    return _ProductListRail(
      products: _materialProducts,
      enabled: !_isAnalyzing,
      onSelect: (index) => _materialPanelKey.currentState?.selectProduct(index),
      onAdd: () => _materialPanelKey.currentState?.addProduct(),
      onRemove: (index) => _materialPanelKey.currentState?.removeProduct(index),
    );
  }

  void _setDraftContent(bool hasContent) {
    if (_hasDraftContent == hasContent) return;
    setState(() => _hasDraftContent = hasContent);
  }

  bool get _canSaveDraft =>
      widget.draftId != null ||
      _hasDraftContent ||
      _hasProductMaterials ||
      _isAnalysisComplete;

  void _handleAiChatChanged() {
    if (!mounted || _isAiSending == _chatController.isSending) return;
    setState(() => _isAiSending = _chatController.isSending);
  }

  Future<List<_PublisherModelOption>> _refreshPickerModels() async {
    await _loadModels();
    if (!mounted) return const [];
    return List.unmodifiable(_modelOptions);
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
            modelsLoading: _isLoadingModels,
            modelsError: _modelsError,
            defaultModel: _defaultModel,
            onRefreshModels: _refreshPickerModels,
            onDefaultModelChanged: (model) {
              setState(() => _defaultModel = model);
              widget.onDefaultModelChanged?.call(model);
              final option = _modelOptions.firstWhere(
                (item) => item.model == model,
              );
              _showMessage(
                '默认模型已切换为 ${option.model}'
                '（${option.provider} · ${option.credential}）',
              );
            },
            onBack: widget.onBack,
            isDraft: widget.draftName != null,
            isAnalysisComplete: _isAnalysisComplete,
            canPublish: widget.draftName != null
                ? _draftDetail != null
                : _isAnalysisComplete,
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
                              key: _materialPanelKey,
                              desktop: false,
                              onMessage: _showMessage,
                              isAnalyzing: _isAnalyzing,
                              isAnalysisComplete: _isAnalysisComplete,
                              onAnalyze: _startAnalysis,
                              onOpenPrompt: _openPromptDialog,
                              onMaterialAvailabilityChanged:
                                  _setMaterialAvailability,
                              onProductChanged: _handleMaterialProductChanged,
                              onProductsChanged: _handleMaterialProductsChanged,
                              inputCharacterLimit: _activeInputCharacterLimit,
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
                              analysisResultJson: _analysisResultJson,
                              productFormKey: _productFormKey,
                              categories: _categories,
                              brands: _brands,
                              categoryRateLoader: _loadCategoryRate,
                              categorySpecificationLoader:
                                  _loadCategorySpecification,
                              productMediaImageGenerator:
                                  _generateProductMediaImage,
                              skuSpecImageGenerator: _generateSkuSpecImage,
                              productVideoGenerator: _generateProductVideo,
                              productVideoAnalyzer: _analyzeProductVideo,
                              tradeForm: widget.activeStore?.tradeForm,
                              desktop: false,
                              initialProductName: widget.draftName,
                              initialProductDetail: _draftDetail,
                              publishLabel: isDraft ? '提交审核' : '发布商品',
                              selectedAiTarget: _selectedAiTarget,
                              selectedAiAssetLabels: _selectedAiAssetLabels,
                              onAiTargetSelected: _selectProductAiTarget,
                              hasSelectedAiTarget: _hasSelectedProductTarget,
                              aiControlLocked: _isAiSending,
                              onAiTargetCleared: _clearProductAiTarget,
                              selectedOtherAiTarget: _selectedOtherAiTarget,
                              selectedOtherAiAssetLabels:
                                  _selectedOtherAiAssetLabels,
                              onOtherAiTargetSelected: _selectOtherAiTarget,
                              hasSelectedOtherAiTarget: _hasSelectedOtherTarget,
                              onOtherAiTargetCleared: _clearOtherAiTarget,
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
                              canSaveDraft: _canSaveDraft,
                              onDraftContentChanged: _setDraftContent,
                              showPublishAction: isDraft,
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
                  analysisResultJson: _analysisResultJson,
                  productFormKey: _productFormKey,
                  categories: _categories,
                  brands: _brands,
                  categoryRateLoader: _loadCategoryRate,
                  categorySpecificationLoader: _loadCategorySpecification,
                  productMediaImageGenerator: _generateProductMediaImage,
                  skuSpecImageGenerator: _generateSkuSpecImage,
                  productVideoGenerator: _generateProductVideo,
                  productVideoAnalyzer: _analyzeProductVideo,
                  tradeForm: widget.activeStore?.tradeForm,
                  desktop: true,
                  initialProductName: widget.draftName,
                  initialProductDetail: _draftDetail,
                  publishLabel: isDraft ? '提交审核' : '发布商品',
                  selectedAiTarget: _selectedAiTarget,
                  selectedAiAssetLabels: _selectedAiAssetLabels,
                  onAiTargetSelected: _selectProductAiTarget,
                  hasSelectedAiTarget: _hasSelectedProductTarget,
                  aiControlLocked: _isAiSending,
                  onAiTargetCleared: _clearProductAiTarget,
                  selectedOtherAiTarget: _selectedOtherAiTarget,
                  selectedOtherAiAssetLabels: _selectedOtherAiAssetLabels,
                  onOtherAiTargetSelected: _selectOtherAiTarget,
                  hasSelectedOtherAiTarget: _hasSelectedOtherTarget,
                  onOtherAiTargetCleared: _clearOtherAiTarget,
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
                  canSaveDraft: _canSaveDraft,
                  onDraftContentChanged: _setDraftContent,
                  showPublishAction: isDraft,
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
                              SizedBox(width: 148, child: _buildProductRail()),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: MaterialPanel(
                                  key: _materialPanelKey,
                                  desktop: true,
                                  onMessage: _showMessage,
                                  isAnalyzing: _isAnalyzing,
                                  isAnalysisComplete: _isAnalysisComplete,
                                  onAnalyze: _startAnalysis,
                                  onOpenPrompt: _openPromptDialog,
                                  onMaterialAvailabilityChanged:
                                      _setMaterialAvailability,
                                  onProductChanged:
                                      _handleMaterialProductChanged,
                                  onProductsChanged:
                                      _handleMaterialProductsChanged,
                                  showProductSelector: false,
                                  inputCharacterLimit:
                                      _activeInputCharacterLimit,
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

class _ProductListRail extends StatelessWidget {
  const _ProductListRail({
    required this.products,
    required this.enabled,
    required this.onSelect,
    required this.onAdd,
    required this.onRemove,
  });

  final List<MaterialProductSummary> products;
  final bool enabled;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  Future<void> _confirmRemove(
    BuildContext context,
    int index,
    MaterialProductSummary product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (context) => _RemoveProductDialog(product: product),
    );
    if (confirmed == true) onRemove(index);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('publisher-product-rail'),
      padding: const EdgeInsets.all(12),
      decoration: cardDecoration(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.view_list_rounded,
                size: 15,
                color: AppColors.purple,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '商品列表',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.purple50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${products.length}',
                  style: const TextStyle(
                    color: AppColors.purple700,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '分别维护每个商品的素材',
            style: TextStyle(
              color: AppColors.textFaint,
              fontSize: 9,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 7),
              itemBuilder: (context, index) {
                final product = products[index];
                return Material(
                  key: Key('publisher-product-option-$index'),
                  color: product.active ? AppColors.purple50 : AppColors.gray50,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: enabled ? () => onSelect(index) : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: product.active
                              ? const Color(0xFFC4B5FD)
                              : AppColors.gray200,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                product.active
                                    ? Icons.inventory_2_rounded
                                    : Icons.inventory_2_outlined,
                                size: 14,
                                color: product.active
                                    ? AppColors.purple600
                                    : AppColors.textFaint,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  product.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: product.active
                                        ? AppColors.purple700
                                        : AppColors.textSecondary,
                                    fontSize: 11,
                                    fontWeight: product.active
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (product.materialCount > 0) ...[
                                const SizedBox(width: 4),
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                  ),
                                  height: 16,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: product.active
                                        ? const Color(0xFFDDD6FE)
                                        : AppColors.gray200,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${product.materialCount}',
                                    style: TextStyle(
                                      color: product.active
                                          ? AppColors.purple700
                                          : AppColors.textMuted,
                                      fontSize: 8,
                                      height: 1,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 2),
                              IconButton(
                                key: Key('publisher-product-remove-$index'),
                                onPressed: products.length > 1
                                    ? () => _confirmRemove(
                                        context,
                                        index,
                                        product,
                                      )
                                    : null,
                                tooltip: products.length > 1
                                    ? '移除 ${product.label}'
                                    : '至少保留一个商品',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 22,
                                  minHeight: 22,
                                ),
                                icon: const Icon(Icons.close_rounded, size: 13),
                                color: AppColors.textFaint,
                                disabledColor: AppColors.gray300,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          _ProductGenerationBadge(
                            status: product.generationStatus,
                            active: product.active,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          AppButton(
            key: const Key('publisher-product-add'),
            label: '新增商品',
            icon: Icons.add_rounded,
            onPressed: enabled ? onAdd : null,
            variant: AppButtonVariant.outline,
            small: true,
            expand: true,
          ),
        ],
      ),
    );
  }
}

class _ProductGenerationBadge extends StatelessWidget {
  const _ProductGenerationBadge({required this.status, required this.active});

  final MaterialProductGenerationStatus status;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final (label, color, background) = switch (status) {
      MaterialProductGenerationStatus.generating => (
        'AI 生成中',
        AppColors.purple700,
        const Color(0xFFF3E8FF),
      ),
      MaterialProductGenerationStatus.generated => (
        '已生成',
        AppColors.green600,
        AppColors.green50,
      ),
      MaterialProductGenerationStatus.failed => (
        '生成失败',
        AppColors.red,
        const Color(0xFFFEF2F2),
      ),
      MaterialProductGenerationStatus.idle => (
        '待生成',
        AppColors.textFaint,
        active ? Colors.white : AppColors.gray100,
      ),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status == MaterialProductGenerationStatus.generating)
              SizedBox(
                width: 9,
                height: 9,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: color,
                ),
              )
            else
              Icon(
                switch (status) {
                  MaterialProductGenerationStatus.generated =>
                    Icons.check_circle_rounded,
                  MaterialProductGenerationStatus.failed =>
                    Icons.error_outline_rounded,
                  _ => Icons.schedule_rounded,
                },
                size: 10,
                color: color,
              ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 8,
                height: 1.1,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoveProductDialog extends StatelessWidget {
  const _RemoveProductDialog({required this.product});

  final MaterialProductSummary product;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('remove-product-dialog'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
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
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppColors.red,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '确认移除 ${product.label}？',
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          product.active
                              ? '该商品正在编辑，移除后将自动切换到其他商品。已添加的素材和未保存内容将无法恢复。'
                              : '移除后，该商品已添加的素材和未保存内容将无法恢复。',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    key: const Key('remove-product-cancel'),
                    label: '取消',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('remove-product-confirm'),
                    label: '确认移除',
                    icon: Icons.delete_outline_rounded,
                    onPressed: () => Navigator.of(context).pop(true),
                    variant: AppButtonVariant.dangerSoft,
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

class _TopNavigation extends StatelessWidget {
  const _TopNavigation({
    required this.title,
    required this.subtitle,
    required this.modelOptions,
    required this.modelsLoading,
    required this.modelsError,
    required this.defaultModel,
    required this.onRefreshModels,
    required this.onDefaultModelChanged,
    required this.isDraft,
    required this.isAnalysisComplete,
    required this.canPublish,
    required this.onPublish,
    required this.activeStore,
    required this.onOpenStoreSwitcher,
    this.onBack,
    this.onOpenChat,
  });

  final String title;
  final String subtitle;
  final List<_PublisherModelOption> modelOptions;
  final bool modelsLoading;
  final String? modelsError;
  final String defaultModel;
  final Future<List<_PublisherModelOption>> Function() onRefreshModels;
  final ValueChanged<String> onDefaultModelChanged;
  final bool isDraft;
  final bool isAnalysisComplete;
  final bool canPublish;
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
              child: Row(
                children: [
                  Flexible(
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
                  const SizedBox(width: 18),
                  _DefaultModelSelector(
                    width: width,
                    options: modelOptions,
                    loading: modelsLoading,
                    error: modelsError,
                    value: defaultModel,
                    onRefresh: onRefreshModels,
                    onChanged: onDefaultModelChanged,
                  ),
                ],
              ),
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
            if (isDraft) ...[
              const SizedBox(width: 12),
              AppButton(
                key: const Key('publisher-publish'),
                label: canPublish ? '提交审核' : '加载草稿中',
                icon: canPublish
                    ? Icons.check_circle_outline
                    : Icons.lock_outline,
                onPressed: canPublish ? onPublish : null,
                variant: AppButtonVariant.primary,
                small: compact,
              ),
            ],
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
    required this.loading,
    required this.error,
    required this.value,
    required this.onRefresh,
    required this.onChanged,
  });

  final double width;
  final List<_PublisherModelOption> options;
  final bool loading;
  final String? error;
  final String value;
  final Future<List<_PublisherModelOption>> Function() onRefresh;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      final statusLabel = loading
          ? '模型加载中...'
          : error == null
          ? '暂无可用模型'
          : '模型加载失败';
      final label = loading ? statusLabel : '$statusLabel，点击重试';
      final retry = loading ? null : () => unawaited(onRefresh());
      if (width < 760) {
        return Semantics(
          button: retry != null,
          label: retry == null ? statusLabel : '重新加载模型',
          child: Tooltip(
            message: error ?? label,
            child: InkWell(
              key: retry == null ? null : const Key('publisher-model-retry'),
              onTap: retry,
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 28,
                height: 28,
                child: Center(
                  child: loading
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 1.6),
                        )
                      : const Icon(
                          Icons.cloud_off_outlined,
                          size: 16,
                          color: AppColors.textFaint,
                        ),
                ),
              ),
            ),
          ),
        );
      }
      return Semantics(
        button: retry != null,
        label: retry == null ? statusLabel : '重新加载模型',
        child: Tooltip(
          message: error ?? label,
          child: InkWell(
            key: retry == null ? null : const Key('publisher-model-retry'),
            onTap: retry,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (loading)
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.6),
                    )
                  else
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 15,
                      color: AppColors.textFaint,
                    ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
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
            width: 190,
            child: _ModelPickerTrigger(
              options: options,
              value: value,
              onRefresh: onRefresh,
              onChanged: onChanged,
            ),
          ),
        ],
      );
    }
    if (width >= 760) {
      return SizedBox(
        width: 180,
        child: _ModelPickerTrigger(
          options: options,
          value: value,
          onRefresh: onRefresh,
          onChanged: onChanged,
        ),
      );
    }
    return Builder(
      builder: (buttonContext) => IconButton(
        key: const Key('publisher-default-model-select'),
        tooltip: '选择默认模型',
        onPressed: () => _openPublisherModelPicker(
          buttonContext,
          options: options,
          value: value,
          onRefresh: onRefresh,
          onChanged: onChanged,
        ),
        icon: const Icon(
          Icons.memory_outlined,
          size: 19,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _ModelPickerTrigger extends StatelessWidget {
  const _ModelPickerTrigger({
    required this.options,
    required this.value,
    required this.onRefresh,
    required this.onChanged,
  });

  final List<_PublisherModelOption> options;
  final String value;
  final Future<List<_PublisherModelOption>> Function() onRefresh;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = options.firstWhere(
      (option) => option.model == value,
      orElse: () => options.first,
    );
    return Tooltip(
      message: '${selected.provider} · ${selected.credential}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('publisher-default-model-select'),
          onTap: () => _openPublisherModelPicker(
            context,
            options: options,
            value: value,
            onRefresh: onRefresh,
            onChanged: onChanged,
          ),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 12,
                  color: AppColors.green600,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    selected.model,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: AppColors.textFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatCharacterCount(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(',');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

Future<void> _openPublisherModelPicker(
  BuildContext context, {
  required List<_PublisherModelOption> options,
  required String value,
  required Future<List<_PublisherModelOption>> Function() onRefresh,
  required ValueChanged<String> onChanged,
}) async {
  final screenSize = MediaQuery.sizeOf(context);
  final anchorBox = context.findRenderObject();
  final anchorRect = anchorBox is RenderBox && anchorBox.hasSize
      ? anchorBox.localToGlobal(Offset.zero) & anchorBox.size
      : Rect.fromLTWH(screenSize.width - 208, 56, 190, 32);
  final width = (screenSize.width - 32).clamp(280.0, 560.0).toDouble();
  final maxLeft = math.max(8.0, screenSize.width - width - 8);
  final left = (anchorRect.right - width).clamp(8.0, maxLeft).toDouble();
  final top = anchorRect.bottom + 8;
  final availableHeight = screenSize.height - top - 16;
  final height = math.min(620.0, math.max(260.0, availableHeight));
  final selected = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭模型选择',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 140),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.025),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (context, animation, secondaryAnimation) => Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          child: _PublisherModelPickerPopover(
            width: width,
            height: height,
            options: options,
            initialValue: value,
            onRefresh: onRefresh,
          ),
        ),
      ],
    ),
  );
  if (selected != null) onChanged(selected);
}

class _PublisherModelPickerPopover extends StatefulWidget {
  const _PublisherModelPickerPopover({
    required this.width,
    required this.height,
    required this.options,
    required this.initialValue,
    required this.onRefresh,
  });

  final double width;
  final double height;
  final List<_PublisherModelOption> options;
  final String initialValue;
  final Future<List<_PublisherModelOption>> Function() onRefresh;

  @override
  State<_PublisherModelPickerPopover> createState() =>
      _PublisherModelPickerPopoverState();
}

class _PublisherModelPickerPopoverState
    extends State<_PublisherModelPickerPopover> {
  late List<_PublisherModelOption> _options;
  late List<_PublisherModelProviderGroup> _groups;
  late int _selectedGroupIndex;
  bool _showAll = false;
  bool _isRefreshing = false;
  String? _refreshError;

  @override
  void initState() {
    super.initState();
    _options = widget.options;
    _rebuildGroups();
  }

  void _rebuildGroups() {
    _groups = [];
    for (final option in _options) {
      final index = _groups.indexWhere(
        (group) => group.provider == option.provider,
      );
      if (index < 0) {
        _groups.add(
          _PublisherModelProviderGroup(
            provider: option.provider,
            options: [option],
          ),
        );
      } else {
        _groups[index].options.add(option);
      }
    }
    _selectedGroupIndex = _groups.indexWhere(
      (group) =>
          group.options.any((option) => option.model == widget.initialValue),
    );
    if (_selectedGroupIndex < 0) _selectedGroupIndex = 0;
  }

  Future<void> _refreshModels() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _refreshError = null;
    });
    try {
      final refreshed = await widget.onRefresh();
      if (!mounted) return;
      if (refreshed.isEmpty) {
        setState(() {
          _isRefreshing = false;
          _refreshError = '模型同步失败，请稍后重试';
        });
        return;
      }
      setState(() {
        _options = List.unmodifiable(refreshed);
        _rebuildGroups();
        _isRefreshing = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _isRefreshing = false;
        _refreshError = '模型同步失败，请稍后重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasRecommendations = _options.any((option) => option.isRecommended);
    final showingAll = _showAll || !hasRecommendations;
    final activeProvider = _groups[_selectedGroupIndex].provider;
    final visibleGroups = <_PublisherModelProviderGroup>[];
    for (final group in _groups) {
      final options = showingAll
          ? group.options
          : group.options
                .where(
                  (option) =>
                      option.isRecommended ||
                      option.model == widget.initialValue,
                )
                .toList(growable: false);
      if (options.isEmpty) continue;
      visibleGroups.add(
        _PublisherModelProviderGroup(
          provider: group.provider,
          options: options,
        ),
      );
    }
    var visibleGroupIndex = visibleGroups.indexWhere(
      (group) => group.provider == activeProvider,
    );
    if (visibleGroupIndex < 0) visibleGroupIndex = 0;
    final selectedGroup = visibleGroups[visibleGroupIndex];
    return Material(
      key: const Key('publisher-model-popover'),
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 18,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '选择默认模型',
                          style: TextStyle(
                            color: AppColors.gray800,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _isRefreshing
                              ? '正在从服务商同步最新模型...'
                              : _refreshError ??
                                    (hasRecommendations
                                        ? '优先展示最新通用模型，可切换查看全部'
                                        : '按服务商切换，选择用于商品生成的模型'),
                          style: TextStyle(
                            color: _refreshError == null
                                ? AppColors.textFaint
                                : AppColors.red,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('publisher-model-refresh'),
                    onPressed: _isRefreshing ? null : _refreshModels,
                    tooltip: '同步模型列表',
                    visualDensity: VisualDensity.compact,
                    icon: _isRefreshing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 1.8),
                          )
                        : const Icon(
                            Icons.refresh_rounded,
                            size: 19,
                            color: AppColors.textMuted,
                          ),
                  ),
                  if (hasRecommendations)
                    TextButton(
                      key: const Key('publisher-model-show-all'),
                      onPressed: () => setState(() => _showAll = !_showAll),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: const TextStyle(fontSize: 11),
                      ),
                      child: Text(_showAll ? '只看推荐' : '查看全部'),
                    ),
                  IconButton(
                    key: const Key('publisher-model-picker-close'),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: '关闭',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 19,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.gray100),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  for (var index = 0; index < visibleGroups.length; index++)
                    Padding(
                      padding: EdgeInsets.only(
                        right: index == visibleGroups.length - 1 ? 0 : 8,
                      ),
                      child: _PublisherModelProviderTab(
                        key: Key('publisher-model-provider-tab-$index'),
                        group: visibleGroups[index],
                        selected: index == visibleGroupIndex,
                        onTap: () {
                          final provider = visibleGroups[index].provider;
                          setState(() {
                            _selectedGroupIndex = _groups.indexWhere(
                              (group) => group.provider == provider,
                            );
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                key: ValueKey(
                  '${selectedGroup.provider}-${showingAll ? 'all' : 'recommended'}',
                ),
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                itemCount: selectedGroup.options.length,
                separatorBuilder: (context, index) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final option = selectedGroup.options[index];
                  return _PublisherModelChoice(
                    key: Key('publisher-default-model-option-$index'),
                    option: option,
                    selected: option.model == widget.initialValue,
                    onTap: () => Navigator.of(context).pop(option.model),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PublisherModelProviderGroup {
  _PublisherModelProviderGroup({required this.provider, required this.options});

  final String provider;
  final List<_PublisherModelOption> options;
}

class _PublisherModelProviderTab extends StatelessWidget {
  const _PublisherModelProviderTab({
    super.key,
    required this.group,
    required this.selected,
    required this.onTap,
  });

  final _PublisherModelProviderGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.purple50 : AppColors.gray50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.purple100 : AppColors.gray100,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                group.provider,
                style: TextStyle(
                  color: selected
                      ? AppColors.purple700
                      : AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? Colors.white : AppColors.gray100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${group.options.length}',
                  style: TextStyle(
                    color: selected ? AppColors.purple600 : AppColors.textFaint,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PublisherModelChoice extends StatelessWidget {
  const _PublisherModelChoice({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _PublisherModelOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.purple50 : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.purple100 : AppColors.gray100,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : AppColors.gray50,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? AppColors.purple100 : AppColors.gray100,
                  ),
                ),
                child: Icon(
                  _providerIcon(option.provider),
                  size: 16,
                  color: selected
                      ? AppColors.purple600
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${option.model} · ${option.provider}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      option.credential,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: AppColors.purple600,
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textFaint,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _providerIcon(String provider) {
  return switch (provider) {
    'OpenAI' => Icons.blur_circular_rounded,
    '千问' => Icons.auto_awesome_rounded,
    '深度求索' => Icons.psychology_alt_outlined,
    '智谱' => Icons.auto_awesome_motion_rounded,
    'Gemini' => Icons.auto_awesome_rounded,
    _ => Icons.hub_outlined,
  };
}

class _PublisherModelOption {
  const _PublisherModelOption({
    required this.model,
    required this.provider,
    required this.credential,
    this.recommendedRank,
  });

  final String model;
  final String provider;
  final String credential;
  final int? recommendedRank;

  bool get isRecommended => recommendedRank != null;
}

class _DeepSeekTextOnlyDialog extends StatelessWidget {
  const _DeepSeekTextOnlyDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('deepseek-text-only-dialog'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 470),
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
                      color: AppColors.purple50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.text_fields_rounded,
                      size: 20,
                      color: AppColors.purple600,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '使用 DeepSeek 仅生成文案？',
                          style: TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'DeepSeek 支持媒体理解，但仅输出文案',
                          style: TextStyle(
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
                  color: AppColors.purple50,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: const Color(0xFFE9D5FF)),
                ),
                child: const Text(
                  '确认后可根据商品文字和图片素材生成名称、标题、卖点、描述、属性及 SKU 文案；'
                  'DeepSeek 不会生成图片、详情图和视频，也不能执行图片或视频生成适配。'
                  '图片与视频需要后续手动补充，或切换支持媒体生成的模型。',
                  style: TextStyle(
                    color: AppColors.purple700,
                    fontSize: 11,
                    height: 1.6,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    key: const Key('deepseek-text-only-cancel'),
                    label: '取消',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('deepseek-text-only-confirm'),
                    label: '知悉，仅生成文案',
                    onPressed: () => Navigator.of(context).pop(true),
                    variant: AppButtonVariant.primary,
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
