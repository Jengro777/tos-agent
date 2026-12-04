part of '../product_publisher_page.dart';

extension _ProductPublisherGeneration on _ProductPublisherPageState {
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
    _updateState(() => _isAnalyzing = true);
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
      _updateState(() {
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
      _updateState(() => _isAnalyzing = false);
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
    _updateState(_invalidateGeneration);
    if (activeProductLabel != null) {
      _materialPanelKey.currentState?.updateProductGenerationStatus(
        activeProductLabel,
        MaterialProductGenerationStatus.idle,
      );
    }
    _showMessage('已清除生成的产品信息');
  }
}
